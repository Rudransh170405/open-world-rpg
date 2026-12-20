class_name OrbitFollow
extends CameraBehaviour
## On-foot third-person orbit: free yaw/pitch around a shoulder-height pivot.

@export var pivot_height := 1.6      # chest-to-eye level (avatar 1.91 m): head to feet in view, face readable
@export var shoulder_offset := 0.5   # m to the right: the character sits left of centre
@export var distance := 3.2       # owner: closer, so the character and face read clearly
@export var fov := 60.0
@export var min_pitch_deg := -80.0
@export var max_pitch_deg := 45.0
@export var follow_rate := 20.0   # 1/s, pivot smoothing

func update_rig(rig: CameraRig, delta: float, look: Vector2) -> void:
	rig.yaw += look.x
	rig.pitch = clampf(rig.pitch + look.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	var right := Basis(Vector3.UP, rig.yaw) * Vector3.RIGHT
	var want := rig.target_position() + Vector3.UP * pivot_height + right * shoulder_offset
	rig.move_pivot(want, follow_rate, delta)
	rig.set_arm(distance, fov, delta)
