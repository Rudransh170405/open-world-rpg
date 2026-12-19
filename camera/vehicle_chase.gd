class_name VehicleChase
extends CameraBehaviour
## Behind the car: yaw eases back behind the car's heading after the player stops looking around,
## distance and FOV grow with speed (Architecture §3.3).

@export var pivot_height := 1.4
@export var near_distance := 6.0
@export var far_distance := 8.5
@export var near_fov := 70.0
@export var far_fov := 84.0
@export var speed_for_far := 40.0     # m/s
@export var follow_rate := 25.0
@export var recentre_rate := 3.0      # 1/s
@export var recentre_delay := 1.5     # s after the last look input
@export var pitch_deg := -12.0

var _idle := 0.0

func enter(rig: CameraRig) -> void:
	_idle = recentre_delay
	reset_behind(rig)

func reset_behind(rig: CameraRig) -> void:
	rig.yaw = _behind_yaw(rig)
	rig.pitch = deg_to_rad(pitch_deg)

func _behind_yaw(rig: CameraRig) -> float:
	# Car drives along +z; the camera sits on the pivot's +z, so face the pivot opposite.
	return rig.target.get_global_transform_interpolated().basis.get_euler().y + PI

func update_rig(rig: CameraRig, delta: float, look: Vector2) -> void:
	if look.length_squared() > 0.0:
		_idle = 0.0
		rig.yaw += look.x
		rig.pitch = clampf(rig.pitch + look.y, deg_to_rad(-60.0), deg_to_rad(20.0))
	else:
		_idle += delta
	var speed := 0.0
	if rig.target is RigidBody3D:
		speed = (rig.target as RigidBody3D).linear_velocity.length()
	if _idle >= recentre_delay:
		var k := 1.0 - exp(-recentre_rate * delta)
		rig.yaw = lerp_angle(rig.yaw, _behind_yaw(rig), k)
		rig.pitch = lerpf(rig.pitch, deg_to_rad(pitch_deg), k)
	var t := clampf(speed / speed_for_far, 0.0, 1.0)
	rig.move_pivot(rig.target_position() + Vector3.UP * pivot_height, follow_rate, delta)
	rig.set_arm(lerpf(near_distance, far_distance, t), lerpf(near_fov, far_fov, t), delta)
