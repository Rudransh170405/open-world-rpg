class_name TalkShot
extends CameraBehaviour
## The conversation camera: over his shoulder at her face; from the side, both in frame, for a hug,
## a kiss or two people at a table.

var from: Node3D          ## him
var to: Node3D            ## her
var side_on := false
var low := false          ## they sit
var _side := 1.0

func setup(a: Node3D, b: Node3D) -> void:
	from = a
	to = b
	side_on = false
	low = false

func update_rig(rig: CameraRig, delta: float, _look: Vector2) -> void:
	if not is_instance_valid(from) or not is_instance_valid(to):
		return
	var a := from.global_position
	var b := to.global_position
	var dir := b - a
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
	var eye := 1.18 if low else 1.5
	var k := 1.0 - exp(-5.0 * delta)
	if side_on:
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + PI * 0.5 * _side * 0.9, k)
		rig.move_pivot((a + b) * 0.5 + Vector3.UP * (eye - 0.05), 6.0, delta)
		rig.set_arm(2.6 if low else 2.1, 42.0, delta)
	else:
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + 0.42, k)
		rig.move_pivot(b.lerp(a, 0.2) + Vector3.UP * eye, 6.0, delta)
		rig.set_arm(1.9, 42.0, delta)
	rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), k)
