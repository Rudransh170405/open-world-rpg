class_name LockFollow
extends OrbitFollow
## The fight camera: behind him, looking at the enemy he has locked on to. The mouse still tilts,
## and leans the picture a little; a flick changes the enemy (LockOn).

@export var turn_rate := 5.0
@export var tilt := -11.0           ## degrees it comes to rest at

var lock: LockOn
var _lean := 0.0

func update_rig(rig: CameraRig, delta: float, look: Vector2) -> void:
	if lock == null or not lock.on():
		super.update_rig(rig, delta, look)
		return
	lock.look(look.x, delta)
	var t := lock.target.get_global_transform_interpolated().origin
	var to := t - rig.target_position()
	var d := Vector2(to.x, to.z).length()
	_lean = lerpf(clampf(_lean + look.x, -0.35, 0.35), 0.0, 1.0 - exp(-2.5 * delta))
	var side := lerpf(0.34, 0.1, clampf((d - 1.0) / 6.0, 0.0, 1.0))   # close: from the side, so both are seen
	var yaw := atan2(-to.x, -to.z) + side + _lean if d > 0.6 else rig.yaw
	rig.yaw = lerp_angle(rig.yaw, yaw, 1.0 - exp(-turn_rate * clampf(d / 2.0, 0.35, 1.0) * delta))
	var want := deg_to_rad(tilt) + clampf(atan2(to.y, maxf(d, 1.0)) * 0.6, -0.6, 0.6)
	rig.pitch = lerpf(clampf(rig.pitch + look.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg)), want, 1.0 - exp(-2.0 * delta))
	var right := Basis(Vector3.UP, rig.yaw) * Vector3.RIGHT
	rig.move_pivot(rig.target_position() + Vector3.UP * pivot_height + right * shoulder_offset * 0.8, 14.0, delta)
	rig.set_arm(lerpf(3.5, 4.8, clampf((d - 2.0) / 8.0, 0.0, 1.0)), fov, delta)
