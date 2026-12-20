class_name EnemyController
extends Node
## An AI enemy (a Shade, the supernatural enemies of DECISIONS): it possesses a CharacterPawn and
## writes its PawnIntent each physics tick, exactly like the player's controller (Architecture
## §3.2), so it moves, fights, blocks and dodges with the same body and moves as the player.
##   BRAWLER: closes in and fights hand to hand (punch and kick strings), blocks and dodges some
##            of the player's attacks; at most MAX_ATTACKERS brawlers attack at once, the rest
##            circle at a distance waiting for their turn (readable fights).
##   ARCHER:  keeps 9-18 m away, aims the bow at the player (the same aim and fire as the player)
##            and shoots every few seconds.
## Decisions run at THINK_HZ with a minimum time per state, so they don't flicker.

enum Kind { BRAWLER, ARCHER }
enum State { IDLE, CHASE, WAIT, ATTACK, BACK_OFF, DEAD }

const SIGHT := 35.0            ## m: notices the player this close
const ATTACK_RANGE := 1.45     ## m: starts a string this close
const WAIT_RANGE := 3.6        ## m: circles here without an attack turn
const MAX_ATTACKERS := 2
const THINK_HZ := 10.0
const MIN_STATE_TIME := 0.35
const FACTION := &"shade"

@export var kind := Kind.BRAWLER
var pawn: CharacterPawn
var target: CharacterPawn
var state := State.IDLE
var transitions := 0           ## state changes (flicker check in tests)

var _state_t := 0.0
var _think_t := 0.0
var _attack_cd := 0.0
var _presses_left := 0
var _press_t := 0.0
var _kick := false
var _strafe := 1.0
var _guard_t := 0.0
var _seen_swing := false
var _aim_t := -1.0
var _shot_cd := 2.0
var _aim_error := Vector3.ZERO
var rng := RandomNumberGenerator.new()

static var _attackers: Array[EnemyController] = []

func possess(p: CharacterPawn) -> void:
	pawn = p
	pawn.controller = self
	pawn.faction = FACTION
	pawn.add_to_group(&"enemies")
	rng.randomize()
	_strafe = 1.0 if rng.randf() < 0.5 else -1.0
	_attack_cd = rng.randf_range(0.3, 1.2)
	_shot_cd = rng.randf_range(1.5, 3.0)
	if pawn.health != null:
		pawn.health.died.connect(func(_e: DamageEvent) -> void: _set_state(State.DEAD))
	if kind == Kind.ARCHER:
		pawn.intent.select_weapon = 3   # the bow

func _exit_tree() -> void:
	_attackers.erase(self)

## Attack turns held right now (tests).
static func attackers() -> int:
	return _attackers.size()

func _physics_process(delta: float) -> void:
	if pawn == null or not is_instance_valid(pawn):
		_attackers.erase(self)
		return
	var it := pawn.intent
	it.move = Vector3.ZERO
	it.sprint = false
	it.block = false
	it.aim = false
	_state_t += delta
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if state == State.DEAD or (pawn.health != null and pawn.health.dead):
		if state != State.DEAD:
			_set_state(State.DEAD)
		_attackers.erase(self)
		return
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 1.0 / THINK_HZ
		_think()
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - pawn.global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	it.face_direction = dir
	it.aim_direction = dir
	if kind == Kind.ARCHER:
		_tick_archer(delta, d, dir)
	else:
		_tick_brawler(delta, d, dir)

## Picks the target and the state (10 Hz).
func _think() -> void:
	target = _find_player()
	if target == null:
		_set_state(State.IDLE)
		return
	var d := pawn.global_position.distance_to(target.global_position)
	if state == State.IDLE and d > SIGHT:
		return
	if _state_t < MIN_STATE_TIME:
		return
	if kind == Kind.ARCHER:
		_set_state(State.ATTACK if d <= SIGHT else State.CHASE)
		return
	var mine := self in _attackers
	if not mine and _attackers.size() < MAX_ATTACKERS and d < 9.0:
		_attackers.append(self)
		mine = true
	if state == State.BACK_OFF and _state_t < 0.8:
		return
	if mine:
		_set_state(State.ATTACK if d <= WAIT_RANGE + 0.5 else State.CHASE)
	else:
		_set_state(State.WAIT if d <= WAIT_RANGE + 2.5 else State.CHASE)

func _tick_brawler(delta: float, d: float, dir: Vector3) -> void:
	var it := pawn.intent
	var side := Vector3(-dir.z, 0, dir.x) * _strafe
	_defend(delta, d)
	match state:
		State.CHASE:
			it.move = dir
			it.sprint = d > 7.0
		State.WAIT:
			# circle at WAIT_RANGE, holding the distance
			var radial := clampf((d - WAIT_RANGE) * 0.8, -0.6, 0.6)
			it.move = (side * 0.55 + dir * radial).limit_length(1.0)
			if rng.randf() < delta * 0.3:
				_strafe = -_strafe
		State.ATTACK:
			if _presses_left > 0:
				_press_t -= delta
				if _press_t <= 0.0 and not pawn.weapons.approaching():
					if _kick:
						it.kick_pressed = true
					else:
						it.fire_pressed = true
					_presses_left -= 1
					_press_t = rng.randf_range(0.35, 0.55)
					if _presses_left == 0:
						_attack_cd = rng.randf_range(1.0, 2.2)
						if rng.randf() < 0.4:
							_set_state(State.BACK_OFF)
				return
			if d > ATTACK_RANGE:
				it.move = dir * (1.0 if d > 2.2 else 0.6)
			elif _attack_cd <= 0.0 and not pawn.weapons.is_swinging():
				_kick = rng.randf() < 0.35
				_presses_left = rng.randi_range(1, 4)
				_press_t = 0.0
			else:
				it.move = side * 0.35
		State.BACK_OFF:
			it.move = (-dir * 0.8 + side * 0.4).limit_length(1.0)
			if _state_t > 0.8:
				_attackers.erase(self)

## Blocks or dodges some of the player's swings (decided once per swing).
func _defend(delta: float, d: float) -> void:
	var it := pawn.intent
	_guard_t = maxf(_guard_t - delta, 0.0)
	if _guard_t > 0.0:
		it.block = true
		it.move *= 0.3
	var w := target.weapons
	var swinging := w != null and w.is_swinging() and d < 3.0
	if swinging and not _seen_swing and _presses_left == 0:
		var r := rng.randf()
		if r < 0.3:
			_guard_t = 0.7
		elif r < 0.42:
			it.dodge_pressed = true
	_seen_swing = swinging

func _tick_archer(delta: float, d: float, dir: Vector3) -> void:
	var it := pawn.intent
	var side := Vector3(-dir.z, 0, dir.x) * _strafe
	if d < 9.0:
		it.move = -dir * 0.9 + side * 0.3
	elif d > 18.0:
		it.move = dir
	elif _aim_t < 0.0:
		it.move = side * 0.4
		if rng.randf() < delta * 0.25:
			_strafe = -_strafe
	if pawn.weapons.current() == null or pawn.weapons.current().aim_move == null:
		it.select_weapon = 3
		return
	_shot_cd -= delta
	if _aim_t < 0.0 and _shot_cd <= 0.0 and d <= SIGHT:
		_aim_t = 0.0
		var miss := clampf(d / 40.0, 0.05, 0.6)
		_aim_error = Vector3(rng.randf_range(-miss, miss), rng.randf_range(-miss, miss) * 0.5, rng.randf_range(-miss, miss))
	if _aim_t >= 0.0:
		_aim_t += delta
		it.move *= 0.2
		var eye := pawn.global_position + Vector3.UP * CharacterPawn.EYE_HEIGHT
		var chest := target.global_position + Vector3.UP * 1.25 + _aim_error
		it.aim = true
		it.aim_origin = eye
		it.aim_direction = (chest - eye).normalized()
		if _aim_t >= 0.9 and not pawn.weapons.is_swinging():
			it.fire_pressed = true
		if _aim_t >= 1.9:
			_aim_t = -1.0
			_shot_cd = rng.randf_range(2.0, 3.5)

func _set_state(s: State) -> void:
	if s == state:
		return
	state = s
	_state_t = 0.0
	transitions += 1
	if s != State.ATTACK:
		_presses_left = 0

func _find_player() -> CharacterPawn:
	var best: CharacterPawn = null
	var best_d := INF
	for n in pawn.get_tree().get_nodes_in_group(&"player"):
		var c := n as CharacterPawn
		if c == null or c.health == null or c.health.dead:
			continue
		var dd := c.global_position.distance_squared_to(pawn.global_position)
		if dd < best_d:
			best_d = dd
			best = c
	return best
