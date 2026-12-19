class_name CameraRig
extends Node3D
## The single game camera (Architecture §3.3). Pivot -> SpringArm3D (collision) -> Camera3D.
## Follows the target's interpolated transform in _process, smooths with 1 - exp(-rate*dt),
## clamps pitch, and hard-cuts on teleport. Behaviour children decide placement.

const TELEPORT_DISTANCE := 10.0   # target jumped further than this in one frame -> cut
const ARM_RATE := 10.0            # 1/s, arm length and FOV smoothing

@export var target: Node3D
@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm3D
@onready var camera: Camera3D = $Pivot/SpringArm3D/Camera3D

var yaw := 0.0
var pitch := deg_to_rad(-15.0)
var behaviour: CameraBehaviour
var _last_target := Vector3.INF
var _cut := true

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

## Next frame snaps instead of smoothing (teleport, respawn, cutscene end).
func cut() -> void:
	_cut = true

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
	if _cut:
		arm.force_update_transform()
	_cut = false
