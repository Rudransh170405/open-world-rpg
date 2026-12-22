class_name TalkShot
extends CameraBehaviour
## The conversation camera: over his shoulder at her face; from the side, both in frame, for a hug,
## a kiss or two people at a table.

var from: Node3D          ## him
var to: Node3D            ## her
var side_on := false
var low := false          ## they sit
var snap := false         ## the next frame cuts instead of gliding
var solo := false         ## only `to`, seen from the front
var fixed := false        ## a shot of a place: from `eye`, looking at `aim`
var stroll: Stroll = null     ## they walk: the camera goes ahead of them
var eye := Vector3.ZERO
var aim := Vector3.ZERO
var _side := 1.0
var _drift := 0.0

func setup(a: Node3D, b: Node3D) -> void:
	from = a
	to = b
	side_on = false
	low = false
	solo = false
	fixed = false

func update_rig(rig: CameraRig, delta: float, _look: Vector2) -> void:
	if stroll != null:
		if not is_instance_valid(stroll.him) or not is_instance_valid(stroll.her):
			return
		var d := stroll.dir
		var side := 1.0 if to == stroll.her else -1.0
		if snap:
			rig.cut()
		var g := 1.0 if snap else 1.0 - exp(-3.0 * delta)
		snap = false
		rig.yaw = lerp_angle(rig.yaw, atan2(d.x, d.z) + 0.38 * side, g)
		rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), g)
		rig.move_pivot(stroll.centre + d * 0.2 + Vector3.UP * 1.42, 12.0, delta)
		rig.set_arm(2.5, 42.0, delta)
		return
	if fixed:
		_drift += delta
		var d := aim - eye
		var flat := Vector2(d.x, d.z).length()
		rig.yaw = atan2(-d.x, -d.z)
		rig.pitch = atan2(d.y, flat)
		rig.cut()
		rig.move_pivot(eye + Vector3(-d.z, 0, d.x).normalized() * _drift * 0.12, 6.0, delta)
		rig.set_arm(0.05, 50.0, delta)
		return
	_drift = 0.0
	if not is_instance_valid(from) or not is_instance_valid(to):
		return
	if snap:
		rig.cut()
	var a := from.global_position
	var b := to.global_position
	var dir := b - a
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
	var eye_h := 1.18 if low else 1.5
	var k := 1.0 if snap else 1.0 - exp(-5.0 * delta)
	snap = false
	if solo:
		var f := to.global_basis.z   # he looks along -z: the camera stands before him
		rig.yaw = lerp_angle(rig.yaw, atan2(f.x, f.z) + PI + 0.35, k)
		rig.move_pivot(b + Vector3.UP * eye_h, 6.0, delta)
		rig.set_arm(1.7, 42.0, delta)
		rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), k)
		return
	if side_on:
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + PI * 0.5 * _side * 0.9, k)
		rig.move_pivot((a + b) * 0.5 + Vector3.UP * (eye_h - 0.05), 6.0, delta)
		rig.set_arm(2.6 if low else 2.1, 42.0, delta)
	else:
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + 0.42, k)
		rig.move_pivot(b.lerp(a, 0.2) + Vector3.UP * eye_h, 6.0, delta)
		rig.set_arm(1.9, 42.0, delta)
	rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), k)
