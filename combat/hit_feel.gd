class_name HitFeel
extends Node
## Game feel for the player's fighting (`game-feel` skill): hit-stop (a few frames of near-frozen
## time) on melee hits and kills, camera shake on shots and hits, and the HUD hit marker.
## Listens to one WeaponHolder; changes no gameplay values.

const STOP_SCALE := 0.05
const STOP_PUNCH := 0.06       ## s of real time
const STOP_HOOK := 0.12
const STOP_KILL_EXTRA := 0.05
const SHAKE_SHOT := {&"pistol": 0.18, &"rifle": 0.1}
const SHAKE_PUNCH := 0.3
const SHAKE_HOOK := 0.55

var rig: CameraRig
var hud: CombatHud
var _stop_until := 0

func bind(holder: WeaponHolder) -> void:
	if not holder.hit_landed.is_connected(_on_hit):
		holder.hit_landed.connect(_on_hit)
		holder.fired.connect(_on_fired.bind(holder))

func _on_fired(_m: Vector3, _e: Vector3, _h: Dictionary, holder: WeaponHolder) -> void:
	if rig != null:
		rig.add_trauma(SHAKE_SHOT.get(holder.current().id, 0.12))

func _on_hit(_target: Node, dealt: float, melee: bool, finisher: bool, killed: bool) -> void:
	if dealt <= 0.0:
		return
	if hud != null:
		hud.hit_marker(killed)
	if not melee:
		return
	if rig != null:
		rig.add_trauma(SHAKE_HOOK if finisher else SHAKE_PUNCH)
	hit_stop((STOP_HOOK if finisher else STOP_PUNCH) + (STOP_KILL_EXTRA if killed else 0.0))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## Freeze time for `seconds` of real time (overlapping stops extend, never stack).
func hit_stop(seconds: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	Engine.time_scale = STOP_SCALE

func stopped() -> bool:
	return _stop_until > 0

## Restored against the real clock every frame, so time can never stay frozen.
func _process(_delta: float) -> void:
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = 1.0

func _exit_tree() -> void:
	Engine.time_scale = 1.0
