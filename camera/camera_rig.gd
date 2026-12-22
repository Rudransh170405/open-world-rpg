class_name CameraRig
extends Node3D
## The single game camera (Architecture §3.3). Pivot -> Arm (collision) -> Camera3D.
## Follows the target's interpolated transform in _process, smooths with 1 - exp(-rate*dt),
## clamps pitch, and hard-cuts on teleport. Behaviour children decide placement.
##
## It never leaves the room he is in: the pivot is reached from his own head (nothing solid may lie
## between), and the arm is measured from the pivot, both for every picture.

const TELEPORT_DISTANCE := 10.0   # target jumped further than this in one frame -> cut
const ARM_RATE := 10.0            # 1/s, arm length and FOV smoothing
const TRAUMA_DECAY := 1.8         # 1/s
const SHAKE_OFFSET := 0.12        # m at full trauma
const SHAKE_ROLL := deg_to_rad(2.5)
const NEAR_HIM := 9.0             # m
const HEAD := 1.5                 # m, where the way to the pivot begins
const TOO_CLOSE := 0.42           # m from his middle: the camera would be inside him, so he isn't drawn

@export var target: Node3D
@onready var pivot: Node3D = $Pivot
@onready var arm: CameraArm = $Pivot/Arm
@onready var camera: Camera3D = $Pivot/Arm/Camera3D

var yaw := 0.0
var pitch := deg_to_rad(-15.0)
var behaviour: CameraBehaviour
var trauma := 0.0   ## 0..1, shake = trauma² (`game-feel` skill)
var _noise := FastNoiseLite.new()
var _shake_t := 0.0
var _last_target := Vector3.INF
var _cut := true
var _shown := Transform3D.IDENTITY   ## where the camera was in the last picture
var _seen := false
var _left := 0.0                  ## s of a glide still to go
var _long := 1.0
var _was := Transform3D.IDENTITY  ## where the glide began
var _was_fov := 60.0
var _via := PackedVector3Array()
var _want := Vector3.ZERO         ## where the pivot would be if there were no walls
var _ball := SphereShape3D.new()
var _hidden: Node3D               ## his model, while the camera is too close
var _in_sight := false            ## a glide that begins on his side of the walls stays there

func _ready() -> void:
	top_level = true
	# Moved in _process from the target's interpolated transform, so the rig itself must not be
	# physics-interpolated (that is what triggers "Interpolated Camera3D ... outside physics process").
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arm.collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.CAMERA_BLOCK
	_ball.radius = CameraArm.BALL + 0.03
	behaviour = get_node_or_null("OrbitFollow") as CameraBehaviour
	_noise.frequency = 0.25

func set_target(t: Node3D) -> void:
	target = t
	if t is CollisionObject3D:
		arm.clear_excluded_objects()
		arm.add_excluded_object((t as CollisionObject3D).get_rid())
	cut()

func set_behaviour(b: CameraBehaviour) -> void:
	behaviour = b
	if target != null:
		b.enter(self)

func behaviour_named(n: String) -> CameraBehaviour:
	return get_node_or_null(n) as CameraBehaviour

## Shake the camera; hits add more than shots. Decays by itself.
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _apply_shake(delta: float) -> void:
	if trauma <= 0.0:
		if camera.h_offset != 0.0 or camera.v_offset != 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
			camera.rotation.z = 0.0
		return
	# real time, so hit-stop (time scale near 0) still shakes
	_shake_t += delta / maxf(Engine.time_scale, 0.01) * 60.0
	var s := trauma * trauma
	var room := 1.0 if arm.get_hit_length() > arm.spring_length * 0.97 else 0.0   # against a wall it only rolls
	camera.h_offset = SHAKE_OFFSET * room * s * _noise.get_noise_2d(_shake_t, 0.0)
	camera.v_offset = SHAKE_OFFSET * room * s * _noise.get_noise_2d(0.0, _shake_t)
	camera.rotation.z = SHAKE_ROLL * s * _noise.get_noise_2d(_shake_t, _shake_t)
	trauma = maxf(trauma - TRAUMA_DECAY * delta / maxf(Engine.time_scale, 0.01), 0.0)

## Next frame snaps instead of smoothing (teleport, respawn, cutscene end).
func cut() -> void:
	_cut = true

## Whatever the camera does from now on, it gets there in one smooth move from where it is: no cut
## and no black screen between two places, two scenes, a scene and the game. `via` = points on the
## way (out through a window).
func glide(secs: float, via := PackedVector3Array()) -> void:
	_was = _shown if _seen else camera.global_transform   # (between two pictures the arm has moved the camera to its end)
	_was_fov = camera.fov
	_long = maxf(secs, 0.01)
	_left = _long
	_via = via
	_in_sight = via.is_empty() and target != null and _was.origin.distance_to(target_position()) < NEAR_HIM and _reach(target_position() + Vector3.UP * HEAD, _was.origin) >= 1.0

## Seconds until it is there.
func gliding() -> float:
	return _left

func _apply_glide(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	var length := arm.get_hit_length()
	if _left <= 0.0:
		return
	var e := smoothstep(0.0, 1.0, 1.0 - _left / _long)
	var to := arm.global_transform * Transform3D(Basis(), Vector3(0, 0, length))
	var at := _was.origin.lerp(to.origin, e)
	if not _via.is_empty():
		var way := Curve3D.new()
		way.add_point(_was.origin)
		for i in _via.size():
			var before := _was.origin if i == 0 else _via[i - 1]
			var after := to.origin if i == _via.size() - 1 else _via[i + 1]
			var bend := (after - before).normalized() * minf(_via[i].distance_to(before), _via[i].distance_to(after)) * 0.3
			way.add_point(_via[i], -bend, bend)
		way.add_point(to.origin)
		at = way.sample_baked(e * way.get_baked_length())
	elif _in_sight and to.origin.distance_to(target_position()) < NEAR_HIM:   # round the corner of a wall, not through it
		var head := target_position() + Vector3.UP * HEAD
		at = head.lerp(at, _reach(head, at))
	camera.global_transform = Transform3D(Basis(_was.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)), at)
	camera.fov = lerpf(_was_fov, camera.fov, e)

func target_position() -> Vector3:
	return target.get_global_transform_interpolated().origin

## The pivot goes to `want`, as far as the walls let it: from `root` (the head of whoever the
## picture is about; the target's when left out). root = want: a place that is known to be free.
func move_pivot(want: Vector3, rate: float, delta: float, root := Vector3.INF) -> void:
	_want = want if _cut else _want.lerp(want, 1.0 - exp(-rate * delta))
	if root == Vector3.INF:
		root = target_position() + Vector3.UP * minf(HEAD, maxf(want.y - target_position().y, 0.3))
	pivot.global_position = _want if root == want else root.lerp(_want, _reach(root, _want))
	pivot.global_rotation = Vector3(pitch, yaw, 0.0)

func _reach(from: Vector3, to: Vector3) -> float:
	return CameraArm.reach(get_world_3d().direct_space_state, from, to, _ball, arm.collision_mask, arm._not)

func set_arm(length: float, fov: float, delta: float) -> void:
	var k := 1.0 if _cut else 1.0 - exp(-ARM_RATE * delta)
	arm.spring_length = lerpf(arm.spring_length, length, k)
	camera.fov = lerpf(camera.fov, fov, k)

func _process(delta: float) -> void:
	if target == null or behaviour == null:
		return
	var now := target_position()
	if _last_target != Vector3.INF and now.distance_to(_last_target) > TELEPORT_DISTANCE:
		_cut = true
		_in_sight = false
	_last_target = now
	var look := Vector2.ZERO
	if InputContexts.current() != InputContexts.Context.MENU:
		look = InputContexts.take_look(delta)
	behaviour.update_rig(self, delta, look)
	arm.measure(delta, _cut)
	camera.transform = Transform3D(Basis(), Vector3(0, 0, arm.get_hit_length()))
	_apply_shake(delta)
	_cut = false
	_apply_glide(delta)
	_see_past_him()
	_shown = camera.global_transform
	_seen = true

## Pressed against a wall the camera may end up inside his head: then he isn't drawn.
func _see_past_him() -> void:
	var model: Node3D = target.get_node_or_null(^"Model") if target is CharacterPawn else null
	var d := camera.global_position - target_position()
	var inside := model != null and Vector2(d.x, d.z).length() < TOO_CLOSE and d.y > 0.0 and d.y < 2.05
	if _hidden != null and (not inside or _hidden != model):
		if is_instance_valid(_hidden):
			_hidden.visible = true
		_hidden = null
	if inside and _hidden == null and model.visible:
		model.visible = false
		_hidden = model
