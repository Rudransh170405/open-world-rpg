class_name CharacterAnimator
extends AnimationTree
## Feeds the locomotion AnimationTree from gameplay state (CharacterMotor), never from input.
## Root motion is off: velocity is code-driven (Architecture §3.4).

const RUN_SPEED_REF := 5.0   # speed at which the Run clip plays at 1×

@export var motor_path: NodePath = ^"../Motor"
var motor: CharacterMotor

func _ready() -> void:
	motor = get_node(motor_path) as CharacterMotor
	active = true

func _process(_delta: float) -> void:
	if motor == null:
		return
	var speed := motor.horizontal_speed()
	var airborne := motor.state == CharacterMotor.State.AIRBORNE
	set("parameters/conditions/airborne", airborne)
	set("parameters/conditions/grounded", not airborne)
	set("parameters/Locomotion/speed/blend_position", speed)
	set("parameters/Locomotion/rate/scale", maxf(speed / RUN_SPEED_REF, 1.0))

func current_state() -> StringName:
	var playback: AnimationNodeStateMachinePlayback = get("parameters/playback")
	return playback.get_current_node()
