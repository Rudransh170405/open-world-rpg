class_name CharacterMovementDef
extends Resource
## Tuning for CharacterMotor. Values are starting points; M1 step 8 records the measured results.

@export_group("Speeds (m/s)")
@export var walk_speed := 1.8       # stick below walk_threshold
@export var run_speed := 5.0
@export var sprint_speed := 7.5
@export var walk_threshold := 0.5   # stick length below this walks
@export var aim_speed := 2.6        # top speed while aiming (no sprint)
@export var guard_speed := 1.5      # blocking: walking in guard (the owner's guard walk stride)
@export var guard_run_speed := 3.4  # blocking + sprint: the guard run / strafe run
@export var crouch_speed := 1.2
@export_group("Crouch")
@export var crouch_height := 1.2    # capsule height while crouched (standing: the scene's)
@export_group("Acceleration (m/s²)")
@export var ground_accel := 30.0
@export var ground_decel := 40.0
@export var air_accel := 8.0
@export var turn_rate := 12.0       # 1/s, facing follows the move direction
@export var aim_turn_rate := 25.0   # 1/s, facing follows the aim direction
@export_group("Jump")
@export var gravity := 22.0
@export var jump_height := 1.2      # metres, full hold
@export var jump_cut := 0.5         # vertical speed kept when the button is released early
@export var coyote_time := 0.1
@export var jump_buffer := 0.1
@export var max_fall_speed := 40.0
@export_group("Ground")
@export var max_slope_deg := 45.0
@export var step_height := 0.35
@export var floor_snap := 0.4

func jump_velocity() -> float:
	return sqrt(2.0 * gravity * jump_height)
