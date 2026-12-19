class_name CharacterAnimator
extends AnimationTree
## Feeds the character AnimationTree from gameplay state (CharacterMotor, WeaponHolder), never
## from input. Root motion is off: velocity is code-driven (Architecture §3.4).
## Tree (tools/anim/build_character_tree.gd): base = locomotion state machine, then upper-body
## `aim` (gun raised, hold pose) and the melee one-shots: the move's clip from the "melee"
## library, full body when standing or for kicks, upper body for punches on the move.
## Strafing with a gun up: the model turns toward the walking direction (up to LEG_MAX) and
## UpperBodyTwist turns the chest back to the aim; walking backwards plays the run in reverse.

const RUN_SPEED_REF := 5.0   # speed at which the Run clip plays at 1×
const AIM_RATE := 14.0       # 1/s, raise/lower the gun arm
const LEG_RATE := 10.0       # 1/s, legs turning toward the walking direction
const LEG_MAX := deg_to_rad(75.0)
const BACKPEDAL_FROM := deg_to_rad(110.0)
const COMBAT_LIB := preload("res://actors/character/anims/combat_anims.tres")
const MELEE_LIB := preload("res://actors/character/anims/melee_anims.tres")
const MELEE_SHOTS := ["melee_up", "melee_full"]

@export var motor_path: NodePath = ^"../Motor"
@export var weapons_path: NodePath = ^"../Weapons"
@export var model_path: NodePath = ^"../Model"
var motor: CharacterMotor
var weapons: WeaponHolder
var model: Node3D
var twist: UpperBodyTwist
var aim_amount := 0.0
var leg_yaw := 0.0
var backpedal := false
var _model_yaw := 0.0

func _ready() -> void:
	motor = get_node(motor_path) as CharacterMotor
	weapons = get_node_or_null(weapons_path) as WeaponHolder
	model = get_node_or_null(model_path) as Node3D
	if model != null:
		_model_yaw = model.rotation.y
		var found := model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			twist = UpperBodyTwist.new()
			twist.name = "UpperBodyTwist"
			(found[0] as Skeleton3D).add_child(twist)
	var ap := get_node_or_null(anim_player) as AnimationPlayer
	if ap != null and not ap.has_animation_library(&"combat"):
		ap.add_animation_library(&"combat", COMBAT_LIB)
	if ap != null and not ap.has_animation_library(&"melee"):
		ap.add_animation_library(&"melee", MELEE_LIB)
	if weapons != null:
		weapons.swung.connect(_on_swung)
	active = true

## Leg offset for walking direction `angle` (radians from the body's facing, + = to the left):
## returns [offset, backwards].
static func leg_offset(angle: float) -> Array:
	if absf(angle) <= BACKPEDAL_FROM:
		return [clampf(angle, -LEG_MAX, LEG_MAX), false]
	var back := angle - signf(angle) * PI
	return [clampf(back, -LEG_MAX, LEG_MAX), true]

func _process(delta: float) -> void:
	if motor == null:
		return
	var speed := motor.horizontal_speed()
	var airborne := motor.state == CharacterMotor.State.AIRBORNE
	var raised := weapons != null and weapons.gun_raised()
	var want_leg := 0.0
	backpedal = false
	if raised and speed > 0.3 and not airborne:
		var body := motor.body
		var f := -body.global_basis.z
		f.y = 0.0
		var v := Vector3(body.velocity.x, 0, body.velocity.z)
		var angle := atan2(f.cross(v).y, f.dot(v))
		var r := leg_offset(angle)
		want_leg = r[0]
		backpedal = r[1]
	leg_yaw = lerp_angle(leg_yaw, want_leg, 1.0 - exp(-LEG_RATE * delta))
	if model != null:
		model.rotation.y = _model_yaw + leg_yaw
	if twist != null:
		twist.twist = -leg_yaw
	set("parameters/base/conditions/airborne", airborne)
	set("parameters/base/conditions/grounded", not airborne)
	set("parameters/base/Locomotion/speed/blend_position", speed)
	var rate := maxf(speed / RUN_SPEED_REF, 1.0)
	set("parameters/base/Locomotion/rate/scale", -rate if backpedal else rate)
	var want := 1.0 if raised else 0.0
	aim_amount = lerpf(aim_amount, want, 1.0 - exp(-AIM_RATE * delta))
	set("parameters/aim/blend_amount", aim_amount)

func _on_swung(move: MeleeMove, _step: int) -> void:
	var moving := motor != null and motor.horizontal_speed() > 1.0 and not (weapons != null and weapons.lunging())
	var n := "melee_up" if moving and not move.full_body else "melee_full"
	for other: String in MELEE_SHOTS:
		if other != n:
			set("parameters/%s/request" % other, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	set("parameters/%s_pick/transition_request" % n, String(move.anim))
	set("parameters/%s_speed/scale" % n, move.speed)
	set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func current_state() -> StringName:
	var playback: AnimationNodeStateMachinePlayback = get("parameters/base/playback")
	return playback.get_current_node()

func punching() -> bool:
	for n: String in MELEE_SHOTS:
		if get("parameters/%s/active" % n):
			return true
	return false
