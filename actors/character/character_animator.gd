class_name CharacterAnimator
extends AnimationTree
## Feeds the character AnimationTree from gameplay state (CharacterMotor, WeaponHolder), never
## from input. Root motion is off: velocity is code-driven (Architecture §3.4).
## Tree (tools/anim/build_character_tree.gd): base = locomotion state machine, then the melee
## one-shots (the move's clip from the "melee" library, full body when standing or for kicks,
## upper body for punches on the move) and `emote`: a clip of the owner's mocap ("mocap"
## library) on the whole body, played where it makes sense (FightState says when): an opener when
## a fight starts, the knockdown + get-up + blood wipe after a heavy hit (controls locked until he
## is up), a taunt after a win, a fighting flourish when standing still in a fight, tai chi when
## calm, crowd talk near a crowd. T plays a taunt that fits the moment; F7 (debug) browses every
## clip. Moving, jumping or striking ends a clip (except while knocked down).
## Strafing with a gun up: the model turns toward the walking direction (up to LEG_MAX) and
## UpperBodyTwist turns the chest back to the aim; walking backwards plays the run in reverse.

const RUN_SPEED_REF := 7.5   # top speed: the loco clips are retimed to their speeds, faster plays faster
const LEG_RATE := 10.0       # 1/s, legs turning toward the walking direction
const LEG_MAX := deg_to_rad(75.0)
const BACKPEDAL_FROM := deg_to_rad(110.0)
const LOCO_LIB := preload("res://actors/character/anims/loco_anims.res")
const MOCAP_LIB := preload("res://actors/character/anims/mocap_anims.res")
const MELEE_LIB := preload("res://actors/character/anims/melee_anims.res")
const MELEE_SHOTS := ["melee_up", "melee_full"]
## Which mocap clips play in which moment (one picked, never the same twice in a row).
const OPENERS := [&"Kata_Bow", &"Samurai_Draw", &"Taunt_ComeOn", &"Taunt_Finish"]
const WIN_TAUNTS := [&"Taunt_Point", &"Taunt_RaiseFist", &"Taunt_Swagger", &"BringIt"]
const FIGHT_FLOURISHES := [&"Samurai_Slash", &"Kata_Strikes", &"Kata_Blocks"]
const CROWD_TALK := [&"crossStage_Talk_tk01", &"teaching_Guestures_tk01", &"fingerWave_atAudience_tk01"]
const TAUNT_IN_FIGHT := [&"Taunt_ComeOn", &"BringIt", &"Taunt_RaiseFist"]
const TAUNT_AFTER_WIN := [&"Taunt_Point", &"Taunt_Swagger"]
const CALM_SEQUENCE := [&"TaiChi_Open", &"TaiChi_Push", &"TaiChi_Close"]
const KNOCKED := &"KnockedDown"     ## fall, lie, get up, wipe the blood off the mouth (one take)
const KNOCKED_LOCK := 12.1          ## s of KNOCKED until he is standing: controls locked till then
const FIGHT_STILL := 1.5            ## s standing still in a fight before a flourish
const CALM_AFTER := 30.0            ## s without a fight before tai chi can play
const CALM_STILL := 12.0            ## s standing still (calm) before tai chi
const CROWD_STILL := 1.0            ## s standing still near a crowd before he addresses it
const CROWD_AGAIN := 20.0           ## s before he addresses a crowd again

signal emote_started(clip: StringName)

@export var motor_path: NodePath = ^"../Motor"
@export var weapons_path: NodePath = ^"../Weapons"
@export var model_path: NodePath = ^"../Model"
var motor: CharacterMotor
var weapons: WeaponHolder
var model: Node3D
var twist: UpperBodyTwist
var leg_yaw := 0.0
var backpedal := false
var _model_yaw := 0.0
var emote := &""            ## mocap clip playing, &"" = none
var browsing := false       ## the clip came from the F7 clip browser (the HUD shows its name)
var fight: FightState
var _emote_left := 0.0
var _emote_index := -1      ## last clip stepped to by the F7 browser
var _still := 0.0           ## s standing still with nothing playing
var _queue: Array = []      ## clips to play after the current one (sequences)
var _locked_left := 0.0     ## s left of a knockdown during which nothing cancels it
var _last_pick := {}        ## list (by first clip) -> last clip picked from it
var _crowd_wait := 0.0      ## s before the next crowd talk may play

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
	for lib: Array in [[&"loco", LOCO_LIB], [&"mocap", MOCAP_LIB], [&"melee", MELEE_LIB]]:
		if ap != null and not ap.has_animation_library(lib[0]):
			ap.add_animation_library(lib[0], lib[1])
	if weapons != null:
		weapons.swung.connect(_on_swung)
	fight = get_node_or_null(^"../FightState") as FightState
	if fight != null:
		fight.fight_started.connect(_on_fight_started)
		fight.fight_won.connect(func() -> void: play_emote(pick(WIN_TAUNTS)))
		fight.knocked_down.connect(knock_down)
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
	_tick_emote(delta, speed, airborne)

## Plays mocap clip `clip` on the whole body until it ends or the character acts.
func play_emote(clip: StringName, from_browser := false) -> void:
	if not MOCAP_LIB.has_animation(clip) or knocked_down():
		return
	_queue.clear()
	_start_clip(clip, from_browser)

## Plays `clips` one after another (a cancel stops the rest too).
func play_sequence(clips: Array) -> void:
	if clips.is_empty() or knocked_down():
		return
	play_emote(clips[0])
	_queue = clips.slice(1)

func _start_clip(clip: StringName, from_browser := false) -> void:
	emote = clip
	browsing = from_browser
	_emote_left = MOCAP_LIB.get_animation(clip).length
	set("parameters/emote_pick/transition_request", String(clip))
	set("parameters/emote_speed/scale", 1.0)
	set("parameters/emote/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	emote_started.emit(clip)

func stop_emote() -> void:
	if knocked_down():
		return
	if emote != &"":
		set("parameters/emote/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	emote = &""
	browsing = false
	_emote_left = 0.0
	_queue.clear()

## A heavy hit: falls, lies, gets up and wipes the blood off his mouth. Nothing cancels it until
## he is standing (KNOCKED_LOCK); the blood wipe after that ends if he moves.
func knock_down() -> void:
	if not MOCAP_LIB.has_animation(KNOCKED):
		return
	_locked_left = 0.0
	_queue.clear()
	_start_clip(KNOCKED)
	_locked_left = minf(KNOCKED_LOCK, _emote_left)

## True while knocked down and not yet standing: the pawn ignores move and fight input.
func knocked_down() -> bool:
	return _locked_left > 0.0

## One clip of `list`, never the one picked from it last time.
func pick(list: Array) -> StringName:
	if list.is_empty():
		return &""
	var key: StringName = list[0]
	var options := list.filter(func(c: StringName) -> bool: return c != _last_pick.get(key, &"") and MOCAP_LIB.has_animation(c))
	if options.is_empty():
		options = list
	var c: StringName = options[randi() % options.size()]
	_last_pick[key] = c
	return c

## The taunt key: a taunt that fits the moment, nothing outside a fight.
func context_taunt() -> StringName:
	if fight == null:
		return &""
	if fight.in_fight:
		play_emote(pick(TAUNT_IN_FIGHT))
	elif fight.just_won():
		play_emote(pick(TAUNT_AFTER_WIN))
	else:
		return &""
	return emote

## Debug clip browser (F7): the next clip of the owner's mocap, in library order, wrapping round.
func next_emote() -> StringName:
	var clips := MOCAP_LIB.get_animation_list()
	if clips.is_empty():
		return &""
	_emote_index = (_emote_index + 1) % clips.size()
	play_emote(clips[_emote_index], true)
	return emote

func _on_fight_started() -> void:
	if motor != null and motor.horizontal_speed() < 0.6 and emote == &"" and not knocked_down():
		play_emote(pick(OPENERS))

func _tick_emote(delta: float, speed: float, airborne: bool) -> void:
	var busy := speed > 0.6 or airborne or (weapons != null and weapons.is_swinging())
	if _locked_left > 0.0:
		_locked_left = maxf(_locked_left - delta, 0.0)
	if emote != &"":
		_emote_left -= delta
		if _emote_left <= 0.0 and not _queue.is_empty():
			_start_clip(_queue.pop_front())
		elif _emote_left <= 0.0 or (busy and not knocked_down()):
			_locked_left = 0.0
			stop_emote()
		_still = 0.0
		return
	_still = 0.0 if busy else _still + delta
	_crowd_wait = maxf(_crowd_wait - delta, 0.0)
	if fight == null:
		return
	if not fight.in_fight and fight.crowd >= FightState.CROWD_MIN and _still >= CROWD_STILL and _crowd_wait <= 0.0:
		_still = 0.0
		_crowd_wait = CROWD_AGAIN
		play_emote(pick(CROWD_TALK))
	elif fight.in_fight and _still >= FIGHT_STILL:
		_still = 0.0
		play_emote(pick(FIGHT_FLOURISHES))
	elif not fight.in_fight and fight.calm_time >= CALM_AFTER and _still >= CALM_STILL:
		_still = 0.0
		play_sequence(CALM_SEQUENCE)

func _on_swung(move: MeleeMove, _step: int) -> void:
	stop_emote()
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
