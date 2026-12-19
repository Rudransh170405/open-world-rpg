class_name OrbitFollow
extends CameraBehaviour
## On-foot third-person orbit: free yaw/pitch around a shoulder-height pivot.

@export var pivot_height := 1.6
@export var distance := 4.0
@export var fov := 70.0
@export var min_pitch_deg := -80.0
@export var max_pitch_deg := 45.0
@export var follow_rate := 20.0   # 1/s, pivot smoothing

func update_rig(rig: CameraRig, delta: float, look: Vector2) -> void:
	rig.yaw += look.x
	rig.pitch = clampf(rig.pitch + look.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	var want := rig.target_position() + Vector3.UP * pivot_height
	rig.move_pivot(want, follow_rate, delta)
	rig.set_arm(distance, fov, delta)
