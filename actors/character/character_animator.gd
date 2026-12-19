class_name CharacterAnimator
extends AnimationTree
## Feeds the character AnimationTree from gameplay state (CharacterMotor, WeaponHolder), never
## from input. Root motion is off: velocity is code-driven (Architecture §3.4).
## Tree (tools/anim/build_character_tree.gd): base = locomotion state machine, then upper-body
## layers: `aim` (gun raised, hold pose) and `punch` (one-shot on a melee swing).

const RUN_SPEED_REF := 5.0   # speed at which the Run clip plays at 1×
const AIM_RATE := 14.0       # 1/s, raise/lower the gun arm
const COMBAT_LIB := preload("res://actors/character/anims/combat_anims.tres")

@export var motor_path: NodePath = ^"../Motor"
@export var weapons_path: NodePath = ^"../Weapons"
var motor: CharacterMotor
var weapons: WeaponHolder
var aim_amount := 0.0

func _ready() -> void:
	motor = get_node(motor_path) as CharacterMotor
	weapons = get_node_or_null(weapons_path) as WeaponHolder
	var ap := get_node_or_null(anim_player) as AnimationPlayer
	if ap != null and not ap.has_animation_library(&"combat"):
		ap.add_animation_library(&"combat", COMBAT_LIB)
	if weapons != null:
		weapons.swung.connect(_on_swung)
	active = true

func _process(delta: float) -> void:
	if motor == null:
		return
	var speed := motor.horizontal_speed()
	var airborne := motor.state == CharacterMotor.State.AIRBORNE
	set("parameters/base/conditions/airborne", airborne)
	set("parameters/base/conditions/grounded", not airborne)
	set("parameters/base/Locomotion/speed/blend_position", speed)
	set("parameters/base/Locomotion/rate/scale", maxf(speed / RUN_SPEED_REF, 1.0))
	var want := 1.0 if weapons != null and weapons.gun_raised() else 0.0
	aim_amount = lerpf(aim_amount, want, 1.0 - exp(-AIM_RATE * delta))
	set("parameters/aim/blend_amount", aim_amount)

func _on_swung() -> void:
	set("parameters/punch/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func current_state() -> StringName:
	var playback: AnimationNodeStateMachinePlayback = get("parameters/base/playback")
	return playback.get_current_node()

func punching() -> bool:
	return get("parameters/punch/active")
