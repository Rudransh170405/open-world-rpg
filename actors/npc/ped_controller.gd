class_name PedController
extends Node
## A pedestrian's brain: walks sidewalk to sidewalk, stops to stand about, runs from trouble. Like
## every controller it only writes the pawn's PawnIntent. Hit by the player, the pedestrian becomes
## an enemy (PopulationManager swaps this brain for an EnemyController).

enum State { WALK, IDLE, FLEE }

const THINK_HZ_FULL := 8.0
const THINK_HZ_CHEAP := 3.0
const ARRIVE := 1.6
const STUCK_TIME := 1.6

var pawn: CharacterPawn
var state := State.IDLE
var goal := Vector3.ZERO
var full := true                ## near the player: thinks faster
var points: Callable            ## () -> PackedVector3Array of nearby sidewalk points
var rng := RandomNumberGenerator.new()
var transitions := 0
var yelled := false

var _t := 0.0
var _think := 0.0
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _last_pos := Vector3.ZERO
var _stuck_t := 0.0
var _speed_pick := 0.0

func possess(p: CharacterPawn) -> void:
	pawn = p
	pawn.controller = self
	pawn.faction = &"civilian"
	pawn.add_to_group(&"peds")
	rng.randomize()
	_t = rng.randf_range(0.2, 2.5)
	_last_pos = pawn.global_position
	_speed_pick = rng.randf()

## Runs from `from` for `secs` (a fight, a shot, a scream nearby).
func scare(from: Vector3, secs := 6.0) -> void:
	_flee_from = from
	_flee_t = maxf(_flee_t, secs)
	if state != State.FLEE:
		_go(State.FLEE)
		if not yelled and rng.randf() < 0.6:
			yelled = true
			Sfx.play(pawn, "ped_yell", pawn.global_position + Vector3.UP * 1.5, -2.0, 0.15)

func _go(s: State) -> void:
	if s != state:
		state = s
		transitions += 1

func _physics_process(delta: float) -> void:
	if pawn == null or not is_instance_valid(pawn):
		return
	var it := pawn.intent
	it.move = Vector3.ZERO
	it.sprint = false
	if pawn.health != null and pawn.health.dead:
		return
	_t -= delta
	_flee_t = maxf(0.0, _flee_t - delta)
	_think -= delta
	if _think <= 0.0:
		_think = 1.0 / (THINK_HZ_FULL if full else THINK_HZ_CHEAP)
		_decide()
	var pos := pawn.global_position
	match state:
		State.WALK:
			_steer(it, goal - pos, 0.0)
			it.sprint = false
		State.FLEE:
			var away := pos - _flee_from
			away.y = 0.0
			_steer(it, away if away.length() > 0.1 else Vector3.FORWARD, 0.0)
			it.sprint = true
	if state != State.IDLE:
		_stuck_t += delta
		if _stuck_t >= STUCK_TIME:
			_stuck_t = 0.0
			if pos.distance_to(_last_pos) < 0.4:
				_unstick()
			_last_pos = pos

func _steer(it: PawnIntent, dir: Vector3, _unused: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.05:
		return
	it.move = dir.normalized() * (0.55 if state == State.WALK else 1.0)   # world space; a stroll is slower than a jog

func _decide() -> void:
	var pos := pawn.global_position
	match state:
		State.IDLE:
			if _t <= 0.0:
				if _pick_goal():
					_go(State.WALK)
				else:
					_t = 2.0
		State.WALK:
			var flat := goal - pos
			flat.y = 0.0
			if flat.length() < ARRIVE:
				_t = rng.randf_range(1.0, 6.0)
				_go(State.IDLE)
		State.FLEE:
			if _flee_t <= 0.0:
				yelled = false
				_t = rng.randf_range(1.0, 3.0)
				_go(State.IDLE)

func _pick_goal() -> bool:
	if not points.is_valid():
		return false
	var pts: PackedVector3Array = points.call()
	var pos := pawn.global_position
	var best := Vector3.INF
	for k in 6:   # a few random tries for a point 8-70 m away
		if pts.is_empty():
			return false
		var p := pts[rng.randi() % pts.size()]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d > 8.0 and d < 70.0:
			best = p
			break
	if best == Vector3.INF:
		return false
	goal = best
	return true

func _unstick() -> void:
	if state == State.WALK:
		_t = rng.randf_range(0.5, 1.5)
		_go(State.IDLE)
