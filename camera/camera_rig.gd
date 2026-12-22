class_name CameraRig
extends Node3D
## The single game camera (Architecture §3.3). Pivot -> SpringArm3D (collision) -> Camera3D.
## Follows the target's interpolated transform in _process, smooths with 1 - exp(-rate*dt),
## clamps pitch, and hard-cuts on teleport. Behaviour children decide placement.

const TELEPORT_DISTANCE := 10.0   # target jumped further than this in one frame -> cut
const ARM_RATE := 10.0            # 1/s, arm length and FOV smoothing
const TRAUMA_DECAY := 1.8         # 1/s
const SHAKE_OFFSET := 0.12        # m at full trauma
const SHAKE_ROLL := deg_to_rad(2.5)

@export var target: Node3D
@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm3D
@onready var camera: Camera3D = $Pivot/SpringArm3D/Camera3D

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

func _ready() -> void:
	top_level = true
	# Moved in _process from the target's interpolated transform, so the rig itself must not be
	# physics-interpolated (that is what triggers "Interpolated Camera3D ... outside physics process").
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arm.collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.CAMERA_BLOCK
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	arm.shape = sphere
	arm.margin = 0.05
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
	camera.h_offset = SHAKE_OFFSET * s * _noise.get_noise_2d(_shake_t, 0.0)
	camera.v_offset = SHAKE_OFFSET * s * _noise.get_noise_2d(0.0, _shake_t)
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

## Seconds until it is there.
func gliding() -> float:
	return _left

func _apply_glide(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	var length := arm.get_hit_length()
	if _left <= 0.0:
		camera.transform = Transform3D(Basis(), Vector3(0, 0, length))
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
	camera.global_transform = Transform3D(Basis(_was.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)), at)
	camera.fov = lerpf(_was_fov, camera.fov, e)

func target_position() -> Vector3:
	return target.get_global_transform_interpolated().origin

func move_pivot(want: Vector3, rate: float, delta: float) -> void:
	if _cut:
		pivot.global_position = want
	else:
		pivot.global_position = pivot.global_position.lerp(want, 1.0 - exp(-rate * delta))
	pivot.global_rotation = Vector3(pitch, yaw, 0.0)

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
	_last_target = now
	var look := Vector2.ZERO
	if InputContexts.current() != InputContexts.Context.MENU:
		look = InputContexts.take_look(delta)
	behaviour.update_rig(self, delta, look)
	_apply_shake(delta)
	if _cut:
		arm.force_update_transform()
	_cut = false
	_apply_glide(delta)
	_shown = camera.global_transform
	_seen = true
