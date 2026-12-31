class_name HitFeel
extends Node
## Game feel for the player's fighting (`game-feel` skill): hit-stop (a few frames of near-frozen
## time) on melee hits and kills, camera shake on shots and hits, and the HUD hit marker.
## Listens to one WeaponHolder; changes no gameplay values.

const STOP_SCALE := 0.05
const STOP_KILL_EXTRA := 0.05  ## s of real time (each move sets its own stop and shake)
const SHAKE_SHOT := {&"pistol": 0.18, &"rifle": 0.1}

var rig: CameraRig
var hud: CombatHud
var _stop_until := 0
var _slow_until := 0           ## the last blow of a fight, seen slowly

const LAST_SCALE := 0.3
const LAST_TIME := 0.75        ## s of real time
const POWER_SHAKE := {&"fireball": 0.16, &"energy_blast": 0.4, &"telekinesis": 0.15, &"shockwave": 0.7}

func bind(holder: WeaponHolder) -> void:
	if not holder.hit_landed.is_connected(_on_hit):
		holder.hit_landed.connect(_on_hit.bind(holder))
		holder.fired.connect(_on_fired.bind(holder))
		holder.power_fired.connect(func(m: MeleeMove, _a: Vector3, _b: Vector3, _h: Hurtbox, charge: float) -> void:
			if rig != null:
				rig.add_trauma(float(POWER_SHAKE.get(m.power, 0.0)) * (1.0 + charge * 0.6)))
		var fight: FightState = holder.pawn().fight
		if fight != null:
			fight.fight_won.connect(last_blow)

func _on_fired(_m: Vector3, _e: Vector3, _h: Dictionary, holder: WeaponHolder) -> void:
	if rig != null:
		rig.add_trauma(SHAKE_SHOT.get(holder.current().id, 0.12))

func _on_hit(_target: Node, dealt: float, melee: bool, _finisher: bool, killed: bool, holder: WeaponHolder) -> void:
	if dealt <= 0.0:
		return
	if hud != null:
		hud.hit_marker(killed)
	if not melee:
		return
	var move := holder.swing_move
	if move == null:
		return
	if rig != null:
		rig.add_trauma(move.shake)
	hit_stop(move.hit_stop + (STOP_KILL_EXTRA if killed else 0.0))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"hit_feel")

## Freeze time for `seconds` of real time (overlapping stops extend, never stack).
func hit_stop(seconds: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	Engine.time_scale = STOP_SCALE

## The last one of them goes down: a moment in slow motion.
func last_blow() -> void:
	if not is_equal_approx(Engine.time_scale, 1.0) and _stop_until == 0:
		return   # somebody else has the time just now
	_slow_until = Time.get_ticks_msec() + int(LAST_TIME * 1000.0)
	if _stop_until == 0:
		Engine.time_scale = LAST_SCALE

func stopped() -> bool:
	return _stop_until > 0 or _slow_until > 0

## Restored against the real clock every frame, so time can never stay frozen.
func _process(_delta: float) -> void:
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = LAST_SCALE if _slow_until > 0 else 1.0
	if _slow_until > 0 and _stop_until == 0:
		var left := _slow_until - Time.get_ticks_msec()
		if left <= 0:
			_slow_until = 0
			Engine.time_scale = 1.0
		elif left < 250 and Engine.time_scale < 1.0:
			Engine.time_scale = lerpf(1.0, LAST_SCALE, left / 250.0)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
