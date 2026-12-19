class_name AimShoulder
extends CameraBehaviour
## Aiming on foot: a close over-the-right-shoulder view with a narrower FOV and slower look,
## so the crosshair (screen centre) is where shots go (Architecture §3.3, `camera-systems` skill).

@export var pivot_height := 1.95    # eye line above the head top (1.73 m)
@export var shoulder_offset := 0.75   # m to the right: clear of the big Quaternius head
@export var distance := 2.4
@export var fov := 55.0
@export var look_scale := 0.65        # look sensitivity while aiming
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 60.0
@export var follow_rate := 30.0

func update_rig(rig: CameraRig, delta: float, look: Vector2) -> void:
	rig.yaw += look.x * look_scale
	rig.pitch = clampf(rig.pitch + look.y * look_scale, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	var right := Basis(Vector3.UP, rig.yaw) * Vector3.RIGHT
	var want := rig.target_position() + Vector3.UP * pivot_height + right * shoulder_offset
	rig.move_pivot(want, follow_rate, delta)
	rig.set_arm(distance, fov, delta)
