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
var _looked := Vector3.INF
var _looked_at := Vector3.INF
var _clear := Vector3.ZERO    ## `eye`, or this side of the wall before it
var _drift := 0.0
var _lamp: OmniLight3D        ## a soft light on the face when it is dark (Daylight.dark)
var _on := 0.0

func setup(a: Node3D, b: Node3D) -> void:
	from = a
	to = b
	side_on = false
	low = false
	solo = false
	fixed = false

## How high his head really is: the picture hangs from it, so nobody loses his hair to the film bars.
static func head(p: Node3D, otherwise: float) -> float:
	if not p is CharacterPawn:
		return otherwise
	var sk: Skeleton3D = p.get_meta(&"skeleton") if p.has_meta(&"skeleton") else null
	if not is_instance_valid(sk):
		var found := p.find_children("*", "Skeleton3D", true, false)
		if found.is_empty():
			return otherwise
		sk = found[0]
		p.set_meta(&"skeleton", sk)
	var b := sk.find_bone("Head")
	if b < 0:
		return otherwise
	return clampf((sk.global_transform * sk.get_bone_global_pose(b)).origin.y - p.global_position.y, 0.9, 2.0)

## A lamp beside the camera, on nobody's nose: faces are seen at night too. It goes when the talk does.
func _light_up(rig: CameraRig, delta: float) -> void:
	if _lamp == null:
		if Daylight.dark <= 0.0 or rig.camera == null:
			return
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.9, 0.8)
		_lamp.omni_range = 6.0
		_lamp.omni_attenuation = 0.7
		_lamp.light_specular = 0.15
		_lamp.position = Vector3(-0.9, 0.5, 0.2)
		rig.camera.add_child(_lamp)
	_on = move_toward(_on, Daylight.dark, delta * 3.0)
	_lamp.visible = true
	_lamp.light_energy = LAMP * _on

func _process(_delta: float) -> void:
	if _lamp != null and _lamp.visible and _seen_at < Engine.get_process_frames() - 3 and _tick_at < Engine.get_physics_frames() - 3:
		_lamp.visible = false
		_on = 0.0

const LAMP := 0.6
var _seen_at := 0
var _tick_at := 0

func update_rig(rig: CameraRig, delta: float, _look: Vector2) -> void:
	_seen_at = Engine.get_process_frames()
	_tick_at = Engine.get_physics_frames()
	_light_up(rig, delta)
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
		rig.move_pivot(stroll.centre + d * 0.2 + Vector3.UP * 1.42, 12.0, delta, stroll.centre + Vector3.UP * 1.42)
		rig.set_arm(2.5, 42.0, delta)
		return
	if fixed:
		_drift += delta
		if eye != _looked or aim != _looked_at:   # not from behind a wall
			_looked = eye
			_looked_at = aim
			_clear = eye
			var wall := rig.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(aim, eye, Layers.WORLD_STATIC))
			if not wall.is_empty() and aim.distance_to(wall.position) > 1.2:
				_clear = aim.lerp(wall.position, 0.9)
		var d := aim - _clear
		var flat := Vector2(d.x, d.z).length()
		rig.yaw = atan2(-d.x, -d.z)
		rig.pitch = atan2(d.y, flat)
		rig.cut()
		rig.move_pivot(_clear + Vector3(-d.z, 0, d.x).normalized() * _drift * minf(0.12, d.length() * 0.02), 6.0, delta, _clear)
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
	var tall := head(to, 1.62)
	var eye_h := 1.18 if low else (clampf(tall - 0.22, 0.65, 1.1) if tall < 1.15 else clampf(tall - 0.1, 1.3, 1.6))   # on his knees: the picture goes down with him
	var k := 1.0 if snap else 1.0 - exp(-5.0 * delta)
	snap = false
	var size := float(to.get_meta(&"size", 1.0))
	if size > 1.2:   # past his shoulder, up at something much bigger than he is
		var at := a - dir * 1.7 + dir.cross(Vector3.UP) * 0.75 + Vector3.UP * 1.35
		var up := b + Vector3.UP * (size * 1.45) - at
		rig.yaw = lerp_angle(rig.yaw, atan2(-up.x, -up.z), k)
		rig.pitch = lerpf(rig.pitch, atan2(up.y, Vector2(up.x, up.z).length()), k)
		rig.move_pivot(at, 6.0, delta, a + Vector3.UP * 1.5)
		rig.set_arm(0.05, 48.0, delta)
		return
	if solo:
		var f := to.global_basis.z   # he looks along -z: the camera stands before him
		rig.yaw = lerp_angle(rig.yaw, atan2(f.x, f.z) + PI + 0.35, k)
		rig.move_pivot(b + Vector3.UP * eye_h, 6.0, delta, b + Vector3.UP * (eye_h - 0.1))
		rig.set_arm(1.7, 42.0, delta)
		rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), k)
		return
	if side_on:
		var way := _side
		if low:   # side by side on a bench: from the front, not through its back
			var out := Vector3.BACK.rotated(Vector3.UP, atan2(-dir.x, -dir.z) + PI * 0.5 * 0.9)
			way = 1.0 if out.dot(-from.global_basis.z - to.global_basis.z) >= -0.05 else -1.0
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + PI * 0.5 * way * 0.9, k)
		rig.move_pivot((a + b) * 0.5 + Vector3.UP * (eye_h - 0.02), 6.0, delta, a + Vector3.UP * eye_h)
		rig.set_arm(2.6 if low else 2.1, 42.0, delta)
	else:
		rig.yaw = lerp_angle(rig.yaw, atan2(-dir.x, -dir.z) + 0.42, k)
		rig.move_pivot(b.lerp(a, 0.2) + Vector3.UP * eye_h, 6.0, delta, b + Vector3.UP * eye_h)
		rig.set_arm(1.9, 42.0, delta)
	rig.pitch = lerpf(rig.pitch, deg_to_rad(-3.0), k)
