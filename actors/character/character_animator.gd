class_name CharacterAnimator
extends AnimationTree
## Feeds the character AnimationTree from gameplay state (CharacterMotor, WeaponHolder, Health),
## never from input. Root motion is off: velocity is code-driven (Architecture §3.4).
## Tree (tools/anim/build_character_tree.gd): base = locomotion state machine (Locomotion, Guard,
## Crouch, Air), guard_up (the block arms), the melee one-shots, `emote` and `action`.
## - emote: a clip of the owner's takes ("mocap") or avatar clips ("avatar") on the whole body,
##   played where it makes sense (FightState says when): an opener when a fight starts, the
##   knockdown + get-up + blood wipe after a heavy hit (controls locked until he is up), a taunt
##   after a win, a flourish standing still in a fight, tai chi or a dance when calm, an idle
##   flourish, the hurt idle, Defeated after a fight that left him badly hurt, crowd talk near a
##   crowd. T plays a taunt that fits the moment; F7 (debug) browses every clip. Moving, jumping
##   or striking ends an emote (except while knocked down).
## - action: quick full-body clips gameplay asks for: dodges (roll, back-step, aerial evade), hit
##   reactions, block impacts, being thrown, deaths (held on the last frame), take-offs, hard
##   landings, turns (running, walking and guard turns) and crouching down / standing up. An
##   action may lock the controls for part of its length (input_locked()).
## Strafing with a gun up: the model turns toward the walking direction (up to LEG_MAX) and
## UpperBodyTwist turns the chest back to the aim; walking backwards plays the run in reverse.

const RUN_SPEED_REF := 7.5   # top speed: the loco clips are retimed to their speeds, faster plays faster
const LEG_RATE := 10.0       # 1/s, legs turning toward the walking direction
const LEG_MAX := deg_to_rad(75.0)
const BACKPEDAL_FROM := deg_to_rad(110.0)
const LOCO_LIB := preload("res://actors/character/anims/loco_anims.res")
const MOCAP_LIB := preload("res://actors/character/anims/mocap_anims.res")
const MELEE_LIB := preload("res://actors/character/anims/melee_anims.res")
const AVATAR_LIB := preload("res://actors/character/anims/avatar_anims.res")
const MELEE_SHOTS := ["melee_up", "melee_full"]
## Which clips play in which moment (one picked, never the same twice in a row).
const OPENERS := [&"Kata_Bow", &"Samurai_Draw", &"Taunt_ComeOn", &"Taunt_Finish", &"Standing Taunt Battlecry"]
const WIN_TAUNTS := [&"Taunt_Point", &"Taunt_RaiseFist", &"Taunt_Swagger", &"BringIt"]
const FIGHT_FLOURISHES := [&"Samurai_Slash", &"Kata_Strikes", &"Kata_Blocks"]
const CROWD_TALK := [&"crossStage_Talk_tk01", &"teaching_Guestures_tk01", &"fingerWave_atAudience_tk01"]
const TAUNT_IN_FIGHT := [&"Taunt_ComeOn", &"BringIt", &"Taunt_RaiseFist", &"Sword And Shield Power Up"]
const TAUNT_AFTER_WIN := [&"Taunt_Point", &"Taunt_Swagger"]
const CALM_SEQUENCE := [&"TaiChi_Open", &"TaiChi_Push", &"TaiChi_Close"]
## Calm moments take turns: tai chi first, then the dances.
const CALM_SEQUENCES := [CALM_SEQUENCE, [&"Hip Hop Dancing"], [&"Silly Dancing"]]
const IDLE_FLOURISHES := [&"Sword And Shield Idle", &"Sword And Shield Idle 2", &"Sword And Shield Idle 3",
	&"Sword And Shield Idle 4"]
const HURT_IDLE := &"Nervously Look Around"   ## standing still while badly hurt
const DEFEATED := &"Defeated"                 ## a fight ended and left him badly hurt
const KNOCKED := &"KnockedDownQuick"   ## fall, get up, wipe the blood off the mouth (the long lie cut out)
const KNOCKED_SPEED := 1.7          ## played faster (owner: getting up took too long under arrows)
const KNOCKED_LOCK := 6.5 / KNOCKED_SPEED   ## s until he is standing (about 3.8 s): controls locked till then
const FIGHT_STILL := 1.5            ## s standing still in a fight before a flourish
const CALM_AFTER := 30.0            ## s without a fight before tai chi can play
const CALM_STILL := 12.0            ## s standing still (calm) before tai chi
const IDLE_STILL := 7.0             ## s standing still before an idle flourish
const IDLE_AGAIN := 15.0            ## s before the next idle flourish
const HURT_BELOW := 0.35            ## health fraction counted as badly hurt
const CROWD_STILL := 1.0            ## s standing still near a crowd before he addresses it
const CROWD_AGAIN := 20.0           ## s before he addresses a crowd again
## Actions (the owner's avatar clips).
const REACTIONS := [&"Sword And Shield Impact", &"Sword And Shield Impact 2", &"Sword And Shield Impact 3"]
const HEAD_REACTION := &"Reaction"
const BIG_REACTION := &"Shoved Reaction With Spin"    ## a hit taking BIG_HIT of his health
const BIG_HIT := 0.15
const BODY_BLOW := &"Big Body Blow"     ## a big hit to the body from the front: doubled over, knocked back
const BLOCK_REACTIONS := [&"Sword And Shield Block", &"Sword And Shield Block 2", &"Sword And Shield Block Pack"]
const THROWN := &"Getting Thrown"
const THROWN_LOCK := 3.6
const DEATHS_FRONT := [&"Dying", &"Two Handed Sword Death", &"Sword And Shield Death"]   ## hit from the front: falls back
const DEATHS_BACK := [&"Falling Forward Death", &"Sword And Shield Death 2"]            ## hit from behind
const DODGE_ROLL := &"Quick Roll To Run"
const DODGE_BACK := &"Standing Dodge Backward"
const DODGE_AIR := &"Aerial Evade"
const JUMP_STAND := &"Sword And Shield Jump 2"
const JUMP_RUN := &"Running Jump"
const JUMP_SPRINT := &"Jumping"
const JUMPS := [JUMP_STAND, JUMP_RUN, JUMP_SPRINT]
const LAND_HARD := &"Jumping Down"
const HARD_LANDING := 11.0          ## m/s falling: a hard landing
const TURN_RUN := &"Run Turn"          ## Running To Turn with its turn moved out of the hips (loco)
const TURN_WALK := &"Walk Turn"        ## Change Direction, the same way
const TURN_GUARD_180 := [&"Sword And Shield 180 Turn", &"Sword And Shield 180 Turn 2"]
const TURN_GUARD_LEFT := &"Sword And Shield Turn 2"
const TURN_GUARD_RIGHT := &"Sword And Shield Turn"
const TURN_FROM := deg_to_rad(125.0)   ## reversing more than this while moving plays a turn
const CROUCH_DOWN := &"Sword And Shield Crouch"
const CROUCH_UP := &"Crouch To Stand"
const GUARD_ARMS := &"Standing Block Idle"
const GUARD_ARMS_CROUCHED := &"Sword And Shield Crouch Block Idle"

signal emote_started(clip: StringName)
signal action_started(clip: StringName)

@export var motor_path: NodePath = ^"../Motor"
@export var weapons_path: NodePath = ^"../Weapons"
@export var model_path: NodePath = ^"../Model"
@export var health_path: NodePath = ^"../Health"
var motor: CharacterMotor
var weapons: WeaponHolder
var model: Node3D
var health: HealthComponent
var twist: UpperBodyTwist
var hands: HandRelax
var _fists_left := 0.0      ## s his fists stay closed after a blow
const FISTS_STAY := 1.2
var leg_yaw := 0.0
var backpedal := false
var _model_yaw := 0.0
var emote := &""            ## emote clip playing, &"" = none
var browsing := false       ## the clip came from the F7 clip browser (the HUD shows its name)
var action := &""           ## action clip playing, &"" = none
var fight: FightState
var _emote_left := 0.0
var _emote_index := -1      ## last clip stepped to by the F7 browser
var _still := 0.0           ## s standing still with nothing playing
var _queue: Array = []      ## clips to play after the current one (sequences)
var _locked_left := 0.0     ## s left of a knockdown during which nothing cancels it
var _last_pick := {}        ## list (by first clip) -> last clip picked from it
var _crowd_wait := 0.0      ## s before the next crowd talk may play
var _idle_wait := 0.0       ## s before the next idle flourish may play
var _calm_turn := 0         ## which calm sequence plays next
var _action_left := 0.0     ## s of the action clip left (at its speed)
var _action_lock := 0.0     ## s the controls stay locked by the action
var _action_hold := false   ## freeze the action on its last frame (deaths)
var _action_cancel := false ## moving ends the action once the lock is over
var _action_speed := 1.0
var _iframes := 0.0         ## s of a dodge during which hits do nothing
var _turn_offset := 0.0
var _turn_curve := PackedFloat32Array()   ## the playing turn's yaw over time (30 Hz), or empty
var _turn_from := 0.0       ## model offset when the turn started (old facing - new)
var _turn_t := 0.0          ## s into the turn clip     ## model yaw offset while a turn clip plays (the clip does the turning)
var _air_dodged := false    ## one aerial evade per jump
var _guard_on := false
var _guard_arms := &""
var _guard_t := 0.0
var _pending_hit: Array = []   ## [event, dealt] waiting a frame (FightState may knock him down)
var _pending_front := true  ## the pending hit came from in front
var _blocked := false       ## the last hit was blocked
var _dead := false

var _win_pending := false   ## won during a move: taunt once it ends

## Bare hands aiming a power: one hand reaching out (the powers' own poses come with them).
const AIM_POSE_BARE := &"Standing 1H Magic Attack 02"
const AIM_POSE_BARE_T := 0.3

func _ready() -> void:
	motor = get_node(motor_path) as CharacterMotor
	weapons = get_node_or_null(weapons_path) as WeaponHolder
	model = get_node_or_null(model_path) as Node3D
	health = get_node_or_null(health_path) as HealthComponent
	if model != null:
		_model_yaw = model.rotation.y
		var found := model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			twist = UpperBodyTwist.new()
			twist.name = "UpperBodyTwist"
			(found[0] as Skeleton3D).add_child(twist)
			hands = HandRelax.new()
			hands.name = "HandRelax"
			if hands.setup(found[0]):
				(found[0] as Skeleton3D).add_child(hands)
			else:
				hands.free()
				hands = null
	var ap := get_node_or_null(anim_player) as AnimationPlayer
	for lib: Array in [[&"loco", LOCO_LIB], [&"mocap", MOCAP_LIB], [&"melee", MELEE_LIB], [&"avatar", AVATAR_LIB]]:
		if ap != null and not ap.has_animation_library(lib[0]):
			ap.add_animation_library(lib[0], lib[1])
	if weapons != null:
		weapons.swung.connect(_on_swung)
		weapons.switched.connect(_on_switched)
	if motor != null:
		motor.jumped.connect(_on_jumped)
		motor.took_off.connect(_on_took_off)
		motor.landed.connect(_on_landed)
	if health != null:
		health.damaged.connect(func(e: DamageEvent, dealt: float) -> void: _pending_hit = [e, dealt, _from_front(e)])
		health.died.connect(_on_died)
	fight = get_node_or_null(^"../FightState") as FightState
	if fight != null:
		fight.fight_started.connect(_on_fight_started)
		fight.fight_won.connect(_on_fight_won)
		fight.knocked_down.connect(knock_down)
		fight.fight_over.connect(_on_fight_over)
	active = true

## Leg offset for walking direction `angle` (radians from the body's facing, + = to the left):
## returns [offset, backwards].
static func leg_offset(angle: float) -> Array:
	if absf(angle) <= BACKPEDAL_FROM:
		return [clampf(angle, -LEG_MAX, LEG_MAX), false]
	var back := angle - signf(angle) * PI
	return [clampf(back, -LEG_MAX, LEG_MAX), true]

## The library a clip of the emote / action layers is in.
static func clip_library(clip: StringName) -> AnimationLibrary:
	if MOCAP_LIB.has_animation(clip):
		return MOCAP_LIB
	if AVATAR_LIB.has_animation(clip):
		return AVATAR_LIB
	if clip in [TURN_RUN, TURN_WALK] and LOCO_LIB.has_animation(clip):
		return LOCO_LIB
	return null

static func has_clip(clip: StringName) -> bool:
	return clip_library(clip) != null

static func clip(c: StringName) -> Animation:
	var lib := clip_library(c)
	return lib.get_animation(c) if lib != null else null

func _process(delta: float) -> void:
	if motor == null:
		return
	if _dead and health != null and not health.dead:
		revive()
	var speed := motor.horizontal_speed()
	var airborne := motor.state == CharacterMotor.State.AIRBORNE
	var swimming := motor.state == CharacterMotor.State.SWIMMING
	var flying := motor.state == CharacterMotor.State.FLYING or swimming   # he lies in the water as he does in the air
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
	if not _turn_curve.is_empty() and action in [TURN_RUN, TURN_WALK]:
		_turn_t += delta * _action_speed
		var f := _turn_t * 30.0
		var k := mini(int(f), _turn_curve.size() - 1)
		var y := lerpf(_turn_curve[k], _turn_curve[mini(k + 1, _turn_curve.size() - 1)], f - k)
		_turn_offset = _turn_from * (1.0 - clampf(y / _turn_curve[-1], 0.0, 1.0))
	elif action == &"" or _action_left <= 0.0:
		_turn_curve = PackedFloat32Array()
		_turn_offset = wrapf(lerp_angle(_turn_offset, 0.0, 1.0 - exp(-12.0 * delta)), -PI, PI)
	if model != null:
		model.rotation.y = _model_yaw + leg_yaw + _turn_offset
	if twist != null:
		twist.twist = -leg_yaw
	if not airborne:
		_air_dodged = false
	var mode := &"crouch" if motor.crouched else (&"guard" if motor.guarding or motor.strafing else &"plain")
	for m: StringName in [&"plain", &"guard", &"crouch"]:
		set("parameters/base/conditions/" + m, m == mode and not airborne)
	set("parameters/base/conditions/airborne", airborne)
	set("parameters/base/conditions/grounded", not airborne and not flying)
	set("parameters/base/conditions/flying", flying)
	if flying:
		set("parameters/base/Fly/speed/blend_position", clampf(speed * 7.0, 0.0, CharacterMotor.FLY_SPEED) if swimming else speed)
		set("parameters/base/Fly/rate/scale", 1.0)
	set("parameters/base/Locomotion/speed/blend_position", speed)
	var rate := maxf(speed / RUN_SPEED_REF, 1.0)
	set("parameters/base/Locomotion/rate/scale", -rate if backpedal else rate)
	set("parameters/base/Guard/speed/blend_position", local_velocity())
	set("parameters/base/Guard/rate/scale", 1.0)
	set("parameters/base/Crouch/speed/blend_position", speed)
	set("parameters/base/Crouch/rate/scale", maxf(speed / motor.def.crouch_speed, 1.0) if speed > 0.1 else 1.0)
	_tick_guard()
	_tick_hit()
	_tick_action(delta, speed)
	_tick_hands(delta, speed, airborne or flying)
	_tick_emote(delta, speed, airborne or flying)

## What his hands do in clips that have no fingers: fists in a fight and round a hilt, half closed
## when he runs; empty hanging hands turn to his thighs.
func _tick_hands(delta: float, speed: float, aloft: bool) -> void:
	if hands == null:
		return
	var bare := weapons == null or weapons.index <= 0
	var hits := weapons != null and weapons.is_swinging() and weapons.swing_move != null and weapons.swing_move.power == &"" and weapons.swing_move.ranged <= 0.0
	_fists_left = FISTS_STAY if hits else maxf(_fists_left - delta, 0.0)
	var close := 0.8 if not bare else (1.0 if _fists_left > 0.0 or motor.guarding or motor.strafing else 0.0)
	if not aloft:
		close = maxf(close, 0.5 * smoothstep(2.6, 5.5, speed))
	hands.fist = move_toward(hands.fist, close, delta * (14.0 if close > hands.fist else 5.0))
	var hangs := bare and not aloft and _fists_left <= 0.0 and action == &"" and emote == &"" and not motor.guarding and not motor.strafing and not motor.crouched
	hands.roll = move_toward(hands.roll, 1.0 if hangs else 0.0, delta * 6.0)

## Velocity in the body's frame for the guard blend space: x = to his left, y = forward (m/s).
func local_velocity() -> Vector2:
	var body := motor.body
	var v := body.global_basis.inverse() * body.velocity
	return Vector2(-v.x, -v.z)

# --- emotes -----------------------------------------------------------------------------------

## Plays clip `clip` (owner's takes or avatar clips) on the whole body until it ends or he acts.
func play_emote(clip_name: StringName, from_browser := false) -> void:
	if not has_clip(clip_name) or knocked_down() or _dead:
		return
	_queue.clear()
	_start_clip(clip_name, from_browser)

## Plays `clips` one after another (a cancel stops the rest too).
func play_sequence(clips: Array) -> void:
	if clips.is_empty() or knocked_down():
		return
	play_emote(clips[0])
	_queue = clips.slice(1)

func _start_clip(clip_name: StringName, from_browser := false, speed := 1.0) -> void:
	emote = clip_name
	browsing = from_browser
	_emote_left = clip(clip_name).length / speed
	set("parameters/emote_pick/transition_request", String(clip_name))
	set("parameters/emote_speed/scale", speed)
	set("parameters/emote/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	emote_started.emit(clip_name)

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
	var e := health.last_event if health != null else null
	if e != null and _pawn().fall(_away(e) * 4.0 + Vector3.UP * 1.2, e.hit_point, e.source as CharacterPawn):
		stop_action()
		return
	if not MOCAP_LIB.has_animation(KNOCKED) or _dead:
		return
	stop_action()
	_locked_left = 0.0
	_queue.clear()
	_start_clip(KNOCKED, false, KNOCKED_SPEED)
	_locked_left = minf(KNOCKED_LOCK, _emote_left)

## True while knocked down and not yet standing: the pawn ignores move and fight input.
func knocked_down() -> bool:
	return _locked_left > 0.0 or motor != null and (motor.body as CharacterPawn).fallen()

## True while the controls are locked: knocked down, dead, or an action that commits him.
func input_locked() -> bool:
	return knocked_down() or _dead or _action_lock > 0.0

## One clip of `list`, never the one picked from it last time.
func pick(list: Array) -> StringName:
	if list.is_empty():
		return &""
	var key: StringName = list[0]
	var options := list.filter(func(c: StringName) -> bool: return c != _last_pick.get(key, &"") and has_clip(c))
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

## Every clip the F7 browser steps through: the owner's takes, then the avatar clips.
static func browser_clips() -> Array[StringName]:
	var out: Array[StringName] = []
	out.append_array(MOCAP_LIB.get_animation_list())
	out.append_array(AVATAR_LIB.get_animation_list())
	return out

## Debug clip browser (F7): the next clip, in library order, wrapping round.
func next_emote() -> StringName:
	var clips := browser_clips()
	if clips.is_empty():
		return &""
	_emote_index = (_emote_index + 1) % clips.size()
	play_emote(clips[_emote_index], true)
	return emote

func _on_fight_started() -> void:
	if motor != null and motor.horizontal_speed() < 0.6 and emote == &"" and action == &"" and not input_locked():
		play_emote(pick(OPENERS))

## The win taunt waits until the finishing move has played out (the hammer reaches the ground).
func _on_fight_won() -> void:
	if weapons != null and weapons.is_swinging():
		_win_pending = true
	else:
		play_emote(pick(WIN_TAUNTS))

func _on_fight_over() -> void:
	if health != null and not _dead and health.fraction() < HURT_BELOW and emote == &"" and action == &"":
		play_emote(DEFEATED)

func _hurt() -> bool:
	return health != null and health.fraction() < HURT_BELOW

func _tick_emote(delta: float, speed: float, airborne: bool) -> void:
	var busy := speed > 0.6 or airborne or (weapons != null and weapons.is_swinging()) or action != &"" \
			or motor.guarding or motor.crouched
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
	if _win_pending and not (weapons != null and weapons.is_swinging()):
		_win_pending = false
		if not _dead:
			play_emote(pick(WIN_TAUNTS))
			return
	_still = 0.0 if busy else _still + delta
	_crowd_wait = maxf(_crowd_wait - delta, 0.0)
	_idle_wait = maxf(_idle_wait - delta, 0.0)
	if fight == null or _dead:
		return
	if not fight.in_fight and fight.crowd >= FightState.CROWD_MIN and _still >= CROWD_STILL and _crowd_wait <= 0.0:
		_still = 0.0
		_crowd_wait = CROWD_AGAIN
		play_emote(pick(CROWD_TALK))
	elif fight.in_fight and motor.strafing:
		_still = 0.0   # locked on: he watches him, no flourishes
	elif fight.in_fight and _still >= FIGHT_STILL:
		_still = 0.0
		play_emote(pick(FIGHT_FLOURISHES))
	elif not fight.in_fight and fight.calm_time >= CALM_AFTER and _still >= CALM_STILL:
		_still = 0.0
		play_sequence(CALM_SEQUENCES[_calm_turn % CALM_SEQUENCES.size()])
		_calm_turn += 1
	elif not fight.in_fight and _hurt() and _still >= IDLE_STILL * 0.5 and _idle_wait <= 0.0:
		_still = 0.0
		_idle_wait = IDLE_AGAIN
		play_emote(HURT_IDLE)
	elif not fight.in_fight and _still >= IDLE_STILL and _idle_wait <= 0.0 and fight.fought and fight.calm_time < CALM_AFTER:
		_still = 0.0
		_idle_wait = IDLE_AGAIN
		play_emote(pick(IDLE_FLOURISHES))

# --- actions ----------------------------------------------------------------------------------

## Plays `clip_name` on the action layer at `speed`, from `from` s, for `length` s of the clip
## (-1 = to its end). `lock`: s the controls stay locked. `hold`: freeze on the last frame.
## `cancel`: moving ends it once the lock is over.
func play_action(clip_name: StringName, speed := 1.0, lock := 0.0, from := 0.0, length := -1.0,
		hold := false, cancel := false) -> void:
	var a := clip(clip_name)
	if a == null:
		return
	stop_emote()
	action = clip_name
	_action_speed = speed
	var span := (a.length - from) if length < 0.0 else minf(length, a.length - from)
	_action_left = span / speed
	_action_lock = lock
	_action_hold = hold
	_action_cancel = cancel
	set("parameters/action_pick/transition_request", String(clip_name))
	set("parameters/action_seek/seek_request", from)
	set("parameters/action_speed/scale", speed)
	set("parameters/action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	action_started.emit(clip_name)

func stop_action() -> void:
	if action != &"":
		set("parameters/action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	action = &""
	_action_left = 0.0
	_action_lock = 0.0
	_action_hold = false

func _tick_action(delta: float, speed: float) -> void:
	_iframes = maxf(_iframes - delta, 0.0)
	if health != null:
		health.invulnerable = _iframes > 0.0
	if action == &"":
		return
	_action_lock = maxf(_action_lock - delta, 0.0)
	_action_left -= delta
	if _action_hold:
		if _action_left <= 0.05:
			set("parameters/action_speed/scale", 0.0)   # held on the last frame
		return
	if _action_left <= 0.0 or (_action_cancel and _action_lock <= 0.0 and speed > 0.8):
		stop_action()

## Invulnerable frames from outside (Focus's auto-dodge).
func grant_iframes(t: float) -> void:
	_iframes = maxf(_iframes, t)

## True during a dodge's invulnerable frames.
func dodging() -> bool:
	return _iframes > 0.0

## The dodge key: a roll when moving, a back-step when standing, an aerial evade in the air
## (once a jump). `move` is the wanted direction (world, horizontal); `face` the way to face for
## the back-step (a target), or ZERO.
func dodge(move: Vector3, face := Vector3.ZERO) -> bool:
	if input_locked() or _dead or motor == null:
		return false
	var body := motor.body
	move.y = 0.0
	if motor.state != CharacterMotor.State.GROUNDED:
		if _air_dodged:
			return false
		_air_dodged = true
		var dir := move.normalized() if move.length() > 0.2 else -body.global_basis.z
		play_action(DODGE_AIR, 1.8, 0.45, 0.0, -1.0, false, false)
		_sfx(&"dodge")
		motor.burst(dir * 5.0, 0.45)
		_iframes = 0.4
		return true
	if move.length() > 0.2:
		var dir := move.normalized()
		body.rotation.y = atan2(-dir.x, -dir.z)
		var a := clip(DODGE_ROLL)
		var t: Vector3 = a.get_meta("travel", Vector3(0, 0, 5.85))
		var spd := 1.25
		play_action(DODGE_ROLL, spd, 0.75)
		_sfx(&"dodge")
		motor.burst(dir * minf(t.length() / a.length * spd, 7.0), 0.75)
		_iframes = 0.5
		return true
	if face.length() > 0.1:
		face.y = 0.0
		body.rotation.y = atan2(-face.x, -face.z)
	play_action(DODGE_BACK, 1.3, 0.8)
	_sfx(&"dodge")
	motor.burst(body.global_basis.z * 3.4, 0.6)   # +Z of the body = backwards
	_iframes = 0.45
	return true

## Turns: reversing direction while moving plays a turn clip (the body snaps to the new way at
## once; the model is held at the old way by the offset and the clip turns it round). In guard,
## a target off to the side or behind plays a guard turn. Returns true when a turn started.
func try_turn(want: Vector3) -> bool:
	if input_locked() or action != &"" or motor == null or motor.state != CharacterMotor.State.GROUNDED:
		return false
	if weapons != null and weapons.is_swinging():
		return false
	want.y = 0.0
	if want.length() < 0.5:
		return false
	var body := motor.body
	var old := body.rotation.y
	var new_yaw := atan2(-want.x, -want.z)
	var d := wrapf(new_yaw - old, -PI, PI)
	var speed := motor.horizontal_speed()
	var c := &""
	var rate := 1.0
	if motor.guarding:
		if absf(d) > deg_to_rad(135.0):
			c = pick(TURN_GUARD_180)
			rate = 1.3
		elif absf(d) > deg_to_rad(60.0) and speed < 0.6:
			c = TURN_GUARD_LEFT if d > 0.0 else TURN_GUARD_RIGHT
			rate = 1.4
	elif absf(d) > TURN_FROM and not motor.crouched:
		if speed > 3.0:
			c = TURN_RUN
			rate = 1.35
		elif speed > 1.0:
			c = TURN_WALK
			rate = 1.5
	if c == &"":
		return false
	var a := clip(c)
	body.rotation.y = new_yaw
	_turn_offset = wrapf(old - new_yaw, -PI, PI)
	if a.has_meta("yaw_curve"):
		# run / walk turns: he keeps moving (no lock); the model turns with the clip's own turn
		# curve, and the clip plays on a little past the turn into the run, then blends out
		_turn_curve = a.get_meta("yaw_curve")
		_turn_from = _turn_offset
		_turn_t = 0.0
		var done := 0
		while done < _turn_curve.size() - 1 and absf(_turn_curve[done]) < absf(_turn_curve[-1]) * 0.97:
			done += 1
		var length := minf(done / 30.0 + 0.3, a.length)
		play_action(c, rate, 0.0, 0.0, length, false, false)
		return true
	_turn_curve = PackedFloat32Array()
	var at: float = a.get_meta("turned_at", a.length)
	play_action(c, rate, at / rate * 0.8, 0.0, at, false, false)
	return true

## Crouch / stand up (the motor already changed the capsule).
func on_crouch(crouched: bool) -> void:
	if action != &"" or input_locked():
		return
	if crouched:
		play_action(CROUCH_DOWN, 1.6, 0.0, 0.0, -1.0, false, true)
	else:
		play_action(CROUCH_UP, 2.2, 0.0, 0.6, -1.0, false, true)

## The weapon in hand (or null).
func weapon() -> WeaponDef:
	return weapons.current() if weapons != null else null

## The block arms: crouched, the weapon's guard, else the bare-hands guard.
func guard_arms() -> StringName:
	if motor.crouched:
		return GUARD_ARMS_CROUCHED
	var w := weapon()
	return w.guard_arms if w != null and w.guard_arms != &"" and has_clip(w.guard_arms) else GUARD_ARMS

## The upper-body pose while aiming (raising the hammer, drawing the bow), or none.
func aim_pose() -> StringName:
	var owner_pawn := get_parent() as CharacterPawn
	var cr: Carry = owner_pawn.carry if owner_pawn != null else null
	if cr != null and cr.holding() and not _dead:
		return Carry.POSE if has_clip(Carry.POSE) else &""
	if weapons == null or not weapons.aiming or weapons.aim_move() == null or weapons.is_swinging() or _dead:
		return &""
	var w := weapon()
	var pose: StringName = w.aim_pose if w != null and w.aim_pose != &"" else AIM_POSE_BARE
	return pose if has_clip(pose) else &""

func _tick_guard() -> void:
	var aim := aim_pose()
	var want := (motor.guarding or aim != &"") and not _dead
	var arms := aim if aim != &"" else guard_arms()
	var w := weapon()
	var carrying := aim == Carry.POSE
	var rate := (Carry.POSE_RATE if carrying else (w.aim_pose_rate if w != null else 1.5)) if aim != &"" else 1.0
	if want and (not _guard_on or arms != _guard_arms):
		set("parameters/guard_up_pick/transition_request", String(arms))
		set("parameters/guard_up_speed/scale", rate)
		set("parameters/guard_up/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_guard_arms = arms
		_guard_t = 0.0
	if want:
		# a guard that is a motion (the great sword's) holds its last pose; an aim pose holds at
		# its aim point (hammer raised, bow drawn)
		_guard_t += get_process_delta_time()
		var a := clip(arms)
		var hold_at := a.length - 0.05 if a != null else 0.0
		if aim != &"":
			hold_at = (Carry.POSE_TIME if carrying else (w.aim_pose_time if w != null and w.aim_pose_time > 0.0 else AIM_POSE_BARE_T)) / rate
		elif a != null:
			hold_at = (a.length - 0.05)
		if a != null and (aim != &"" or a.loop_mode == Animation.LOOP_NONE) and _guard_t >= hold_at:
			set("parameters/guard_up_speed/scale", 0.0)
	elif not want and _guard_on:
		set("parameters/guard_up/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_guard_on = want

## The pawn's block check let a hit through at reduced damage: the next reaction is a block.
func blocked_hit() -> void:
	_blocked = true

func _tick_hit() -> void:
	if _pending_hit.is_empty():
		return
	var e: DamageEvent = _pending_hit[0]
	var dealt: float = _pending_hit[1]
	_pending_front = _pending_hit[2]
	_pending_hit = []
	var was_blocked := _blocked
	_blocked = false
	if _dead or (health != null and health.dead):
		return
	_pain_voice(e, dealt, was_blocked)
	if not was_blocked and e.type != DamageEvent.Type.FALL:
		_give_way(e, dealt)
	if knocked_down():
		return
	var player := motor != null and motor.body.is_in_group(&"player")
	if e.throw and not player:
		play_action(THROWN, 1.0, THROWN_LOCK)
		return
	if was_blocked:
		var w := weapon()
		var list: Array = w.block_reactions if w != null and not w.block_reactions.is_empty() else BLOCK_REACTIONS
		play_action(pick(list), 1.2, 0.2, 0.0, -1.0, false, true)
		return
	if weapons != null and weapons.is_swinging():
		return   # he is mid-strike: no flinch (the hit still counts)
	if player:
		# the player only flinches (he never falls down until he dies); the head gets its own flinch
		play_action(HEAD_REACTION if e.part == Hurtbox.Part.HEAD else pick(REACTIONS), 1.3, 0.2, 0.0, -1.0, false, true)
	elif health != null and dealt >= health.max_health * BIG_HIT:
		if e.part == Hurtbox.Part.TORSO and _pending_front:
			play_action(BODY_BLOW, 1.2, 0.9, 0.0, -1.0, false, true)
		else:
			play_action(BIG_REACTION, 1.4, 0.7, 0.0, 1.6, false, true)
	elif e.part == Hurtbox.Part.HEAD:
		play_action(HEAD_REACTION, 1.3, 0.3, 0.0, 1.0, false, true)
	else:
		play_action(pick(REACTIONS), 1.2, 0.25, 0.0, -1.0, false, true)

const PAIN_GAP := 0.45          ## s between pain voices of one character
var _pain_t := -10.0

## A man's grunt for a hit (a longer groan for a big one); nothing for a blocked hit.
func _pain_voice(_e: DamageEvent, dealt: float, blocked: bool) -> void:
	if blocked or motor == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _pain_t < PAIN_GAP:
		return
	_pain_t = now
	var big := health != null and dealt >= health.max_health * BIG_HIT
	Sfx.play(motor.body, (&"pain_grunt_f" if _woman() else (&"pain_groan" if big else &"pain_grunt")), motor.body.global_position + Vector3.UP * 1.5, 1.0, 0.06)

func _woman() -> bool:
	return motor.body.get_meta(&"female", false)

func _on_died(e: DamageEvent) -> void:
	_dead = true
	if motor != null:
		Sfx.play(motor.body, &"pain_grunt_f" if _woman() else &"pain_groan", motor.body.global_position + Vector3.UP * 1.5, 2.0, 0.05)
	_pending_hit = []
	_locked_left = 0.0
	stop_emote()
	var front := true
	if e != null and e.source is Node3D and motor != null:
		var to := (e.source as Node3D).global_position - motor.body.global_position
		front = to.dot(-motor.body.global_basis.z) >= 0.0
	var w := weapon()
	var list: Array = DEATHS_FRONT if front else DEATHS_BACK
	if w != null and not w.deaths.is_empty():
		list = w.deaths
	play_action(pick(list), 1.0, INF, 0.0, -1.0, true)
	if e != null:
		_pawn().fall(_fall_speed(e), e.hit_point, e.source as CharacterPawn if is_instance_valid(e.source) else null)

func _pawn() -> CharacterPawn:
	return motor.body as CharacterPawn

## Flat, away from who did it.
func _away(e: DamageEvent) -> Vector3:
	var from := motor.body.global_basis.z * -1.0
	if is_instance_valid(e.source) and e.source is Node3D and e.source != motor.body:
		from = (e.source as Node3D).global_position - motor.body.global_position
	elif e.hit_point != Vector3.ZERO:
		from = e.hit_point - motor.body.global_position
	from.y = 0.0
	return -from.normalized() if from.length() > 0.05 else motor.body.global_basis.z

## How a dying man is thrown.
func _fall_speed(e: DamageEvent) -> Vector3:
	var dir := _away(e)
	match e.type:
		DamageEvent.Type.EXPLOSION:
			return dir * 7.0 + Vector3.UP * 3.0
		DamageEvent.Type.VEHICLE:
			return dir * 6.0 + Vector3.UP * 2.0
		DamageEvent.Type.FALL:
			return Vector3.DOWN
	var push := e.impulse * Vector3(1, 0, 1)
	return (push.normalized() if push.length() > 0.5 else dir) * clampf(1.6 + e.impulse.length() * 0.35, 1.6, 5.5) + Vector3.UP * 0.6

var _flex: HitFlex

func _give_way(e: DamageEvent, dealt: float) -> void:
	if _flex == null and hands != null:
		_flex = HitFlex.new()
		_flex.name = "HitFlex"
		hands.get_parent().add_child(_flex)
	if _flex != null:
		_flex.hit(_away(e), clampf(0.35 + dealt / 40.0, 0.35, 1.0), e.part == Hurtbox.Part.HEAD)

## A new weapon in hand: its draw (cancelled by moving), and its draw sound.
func _on_switched(w: WeaponDef) -> void:
	if w == null or _dead or input_locked() or not is_inside_tree():
		return
	if w.draw_clip != &"" and has_clip(w.draw_clip) and motor.horizontal_speed() < 1.0 \
			and motor.state != CharacterMotor.State.AIRBORNE:
		play_action(w.draw_clip, w.draw_speed, 0.0, 0.0, -1.0, false, true)
	if w.draw_sound != null and weapons.effects:
		Sfx.play(motor.body, w.draw_sound, motor.body.global_position + Vector3.UP * 1.2)

## Back on his feet after a respawn (health reset).
func revive() -> void:
	_dead = false
	if _pawn().ragdoll != null:
		_pawn().ragdoll.stop()
	stop_action()

func dead() -> bool:
	return _dead

func _on_jumped() -> void:
	if input_locked():
		return
	var speed := motor.horizontal_speed()
	var c := JUMP_STAND if speed < 1.0 else (JUMP_RUN if speed < 6.0 else JUMP_SPRINT)
	play_action(c, 1.0 if c != JUMP_SPRINT else 1.3, 0.0, 0.0, -1.0, false, false)

## Where a hard landing starts in LAND_HARD: the first frame after the drop with the hips low.
static func hard_landing_from() -> float:
	var a := clip(LAND_HARD)
	if a == null:
		return 0.0
	var hp := a.find_track(NodePath("AvatarRoot/Skeleton3D:Hips"), Animation.TYPE_POSITION_3D)
	if hp < 0:
		return 0.0
	var y0: float = (a.position_track_interpolate(hp, 0.0) as Vector3).y
	var low := INF
	for k in a.track_get_key_count(hp):
		low = minf(low, (a.track_get_key_value(hp, k) as Vector3).y)
	var t := a.length * 0.4
	while t < a.length:
		if (a.position_track_interpolate(hp, t) as Vector3).y < lerpf(low, y0, 0.35):
			return t
		t += 1.0 / 30.0
	return a.length * 0.65

## Flight (step 2e-3): the take-off spring from the ground; the hero landing (one knee down)
## when he flies into the ground or drops out of flight.
const FLY_TAKE_OFF := &"FlyTakeOff"
const FLY_LAND := &"FlyLand"
const FLY_LAND_LOCK := 0.5

func _on_took_off() -> void:
	_air_dodged = false
	if _dead:
		return
	stop_emote()
	if motor.body.is_on_floor():
		play_action(FLY_TAKE_OFF, 1.3, 0.0, 0.9, -1.0, false, false)
	_sfx(&"dodge")

func _on_landed(fall_speed: float) -> void:
	if action in JUMPS or action == DODGE_AIR or action == FLY_TAKE_OFF:
		stop_action()
	if motor.from_flight and not _dead:
		play_action(FLY_LAND, 1.5, FLY_LAND_LOCK, 0.15, -1.0, false, true)
		_sfx(&"land_hard")
		return
	if fall_speed >= HARD_LANDING and not _dead:
		play_action(LAND_HARD, 1.2, 0.35, hard_landing_from(), -1.0, false, true)
		_sfx(&"land_hard")

func _on_swung(move: MeleeMove, _step: int) -> void:
	stop_emote()
	stop_action()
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

## A sound at his feet (placeholder audio).
func _sfx(sound: StringName) -> void:
	if motor != null and motor.body.is_inside_tree() and (weapons == null or weapons.effects):
		Sfx.play(motor.body, sound, motor.body.global_position + Vector3.UP * 0.3)

## True when the hit came from in front of him.
func _from_front(e: DamageEvent) -> bool:
	if e == null or not is_instance_valid(e.source) or not (e.source is Node3D) or motor == null:
		return true
	var to := (e.source as Node3D).global_position - motor.body.global_position
	return to.dot(-motor.body.global_basis.z) >= 0.0
