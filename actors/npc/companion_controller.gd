class_name CompanionController
extends Node
## The woman who comes along: walks beside him at his pace, runs when he runs, catches up when
## he flies or drives off (rides along in the car), and fights the enemies near him hand to hand.
## She can't die: badly hurt she kneels for a while and gets up again. Like every controller it
## only writes the pawn's PawnIntent.

enum State { FOLLOW, FIGHT, DOWN }

const SIDE := 1.25            ## m to his right
const CATCH_UP := 45.0        ## m: further than this she appears near him
const FIGHT_RANGE := 14.0     ## m round him: enemies she takes on
const REACH := 1.45
const DAMAGE_SCALE := 0.7
const DOWN_TIME := 8.0
const DEFAULT_MOVEMENT := preload("res://actors/character/default_movement.tres")

signal went_down
signal fight_began
signal fight_ended

var pawn: CharacterPawn
var anim: PedAnimator
var leader: CharacterPawn
var vehicle: Callable          ## () -> the VehiclePawn he drives, or null
var state := State.FOLLOW
var staying := false           ## he asked her to wait here
var offended: Callable         ## he hit her
var hand := false              ## she may take his hand
var _close: Array[Closeness] = []
var held := false              ## a conversation has her
var foe: CharacterPawn
var rng := RandomNumberGenerator.new()
var _think := 0.0
var _down_t := 0.0
var _calm_t := 0.0
var _press_t := 0.0
var _left := 0
var _rest_t := 0.0
var _riding := false
var _layers := Vector2i.ZERO
var _idle := "idle_neutral_01"
var _idle_t := 0.0
var _side := 1.0
var _stuck := 0.0

func possess(p: CharacterPawn, a: PedAnimator, who: CharacterPawn) -> void:
	pawn = p
	anim = a
	leader = who
	pawn.controller = self
	pawn.faction = &"player"
	pawn.pinned = false
	pawn.remove_from_group(&"peds")
	pawn.add_to_group(&"companions")
	rng.randomize()
	_calm()
	pawn.weapons.damage_scale = DAMAGE_SCALE
	pawn.health.damage_filter = _soften
	_layers = Vector2i(pawn.collision_layer, pawn.collision_mask)

## Nobody kills her: what would, brings her to her knees. His own blows never touch her.
func _soften(e: DamageEvent) -> float:
	if e.source != null and e.source == leader:
		if offended.is_valid():
			offended.call()
		return 0.0
	if state == State.DOWN or _riding or held:
		return 0.0
	if e.amount >= pawn.health.health - 1.0:
		_go_down.call_deferred()
		return 0.0
	return 1.0

## Hand in hand right now.
func holding() -> bool:
	return not _close.is_empty() and _close[0].kind == Closeness.Kind.HANDS

func _take_hand(on: bool) -> void:
	if on == holding():
		return
	if on:
		_close = Closeness.pair(leader, pawn)
		_close[0].right_hand = true
		_close[1].right_hand = false
		_side = 1.0
		pawn.add_collision_exception_with(leader)
	for c in _close:
		if is_instance_valid(c):
			c.kind = Closeness.Kind.HANDS if on else Closeness.Kind.NONE
	if not on:
		_close.clear()
		if is_instance_valid(leader):
			pawn.remove_collision_exception_with(leader)

func _exit_tree() -> void:
	for c in _close:
		if is_instance_valid(c):
			c.kind = Closeness.Kind.NONE

func help_up() -> void:
	if state == State.DOWN:
		_down_t = 0.0

func _go_down() -> void:
	if state == State.DOWN:
		return
	state = State.DOWN
	_down_t = DOWN_TIME
	pawn.set_meta(&"down", true)
	anim.wake()
	pawn.motor.def = DEFAULT_MOVEMENT
	pawn.animator.play_action(&"Defeated", 1.0, DOWN_TIME, 0.0, -1.0, true)
	went_down.emit()

## Own pace, light animation.
func _calm() -> void:
	state = State.FOLLOW
	foe = null
	pawn.motor.def = DEFAULT_MOVEMENT.duplicate()
	pawn.motor.def.turn_rate = 7.0
	pawn.motor.def.ground_accel = 14.0
	pawn.motor.def.ground_decel = 16.0
	anim.rest()

func _physics_process(delta: float) -> void:
	if pawn == null or not is_instance_valid(pawn) or not is_instance_valid(leader):
		return
	var it := pawn.intent
	it.move = Vector3.ZERO
	it.sprint = false
	it.block = false
	it.face_direction = Vector3.ZERO
	if held or state != State.FOLLOW or staying or _riding or not hand or leader.motor.state != CharacterMotor.State.GROUNDED or leader.motor.horizontal_speed() > 2.6:
		_take_hand(false)
	if held:
		return
	var car: Node3D = vehicle.call() if vehicle.is_valid() else null
	if car != null or _riding:
		_ride(car)
		if _riding:
			return
	if state == State.DOWN:
		_down_t -= delta
		if _down_t <= 0.0:
			pawn.health.reset()
			pawn.remove_meta(&"down")
			_calm()
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_look()
	if state == State.FIGHT:
		_fight(delta)
	else:
		_follow(delta)

func _look() -> void:
	foe = null
	var best := FIGHT_RANGE
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as CharacterPawn
		if e == null or e.health == null or e.health.dead or e.global_position.distance_to(leader.global_position) > FIGHT_RANGE:
			continue
		var d := e.global_position.distance_to(pawn.global_position)
		if d < best:
			best = d
			foe = e
	if foe != null:
		_calm_t = 2.0
		if state == State.FOLLOW:
			state = State.FIGHT
			anim.wake()
			pawn.motor.def = DEFAULT_MOVEMENT
			fight_began.emit()
	elif state == State.FIGHT:
		_calm_t -= 0.2
		if _calm_t <= 0.0 and not pawn.weapons.is_swinging():
			_calm()
			fight_ended.emit()

func _fight(delta: float) -> void:
	if foe == null or not is_instance_valid(foe):
		return
	var it := pawn.intent
	var to := foe.global_position - pawn.global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	it.face_direction = dir
	it.aim_direction = dir
	_rest_t -= delta
	if _left > 0:
		_press_t -= delta
		if _press_t <= 0.0 and not pawn.weapons.approaching():
			if rng.randf() < 0.35:
				it.kick_pressed = true
			else:
				it.fire_pressed = true
			_left -= 1
			_press_t = rng.randf_range(0.35, 0.55)
			if _left == 0:
				_rest_t = rng.randf_range(0.9, 1.8)
		return
	if _rest_t > 0.0:
		it.move = dir.cross(Vector3.UP) * 0.5 if d < 3.0 else dir * 0.6
	elif d > REACH:
		it.move = dir
		it.sprint = d > 6.0
	elif not pawn.weapons.is_swinging():
		_left = rng.randi_range(2, 4)
		_press_t = 0.0

func _follow(delta: float) -> void:
	var it := pawn.intent
	if staying:
		_stand(delta)
		return
	var lv := Vector3(leader.velocity.x, 0, leader.velocity.z)
	var fwd := lv.normalized() if lv.length() > 0.5 else -leader.global_basis.z
	var spot := leader.global_position + fwd.cross(Vector3.UP) * SIDE * _side - fwd * 0.35
	var gap := spot - pawn.global_position
	gap.y = 0.0
	var far := gap.length()
	if leader.global_position.distance_to(pawn.global_position) > CATCH_UP and not leader.motor.flying():
		appear_near()
		return
	if leader.motor.flying() and far < 25.0:   # she watches him go
		it.face_direction = (leader.global_position - pawn.global_position).slide(Vector3.UP).normalized()
		anim.play("idle_look_around_01")
		return
	if hand and leader.motor.state == CharacterMotor.State.GROUNDED and leader.motor.horizontal_speed() < 2.6 and not leader.has_node(^"PedAnimator"):
		var right := (-leader.global_basis.z).cross(Vector3.UP).normalized()
		gap = (leader.global_position + right * 0.6 - pawn.global_position) * Vector3(1, 0, 1)
		far = gap.length()
		if far < 1.3 and not holding():
			_take_hand(true)
		if holding():
			if far > 1.6:
				_take_hand(false)
			else:
				_beside(gap, lv)
				return
	else:
		_take_hand(false)
	var speed := clampf(lv.length() + (far - 0.3) * 1.3, 0.0, 8.2)
	if (lv.length() < 0.5 and far < 1.1) or speed < 0.4:
		_stand(delta)
		return
	it.move = gap.normalized() * 0.4
	var v := Vector2(pawn.velocity.x, pawn.velocity.z).length()
	_stuck = _stuck + delta if v < speed * 0.25 else 0.0
	if _stuck > 1.0:   # something is in the way: the other side of him
		_stuck = 0.0
		_side = -_side
		if far > 8.0:
			appear_near()
	pawn.motor.def.walk_speed = speed
	anim.play("walk_neutral_01" if v < 1.9 else ("run_slow_01" if v < 3.6 else "run_fast_01"), -1.0, 0.25)
	anim.match_speed(v)

## At his side, step for step.
func _beside(gap: Vector3, lv: Vector3) -> void:
	var it := pawn.intent
	var v := lv + gap * 4.0
	it.face_direction = -leader.global_basis.z
	if v.length() > 0.25:
		it.move = v.normalized() * 0.4
		pawn.motor.def.walk_speed = minf(v.length(), 3.0)
	var s := Vector2(pawn.velocity.x, pawn.velocity.z).length()
	if s > 0.4:
		anim.play("walk_neutral_01", -1.0, 0.25)
		anim.match_speed(s)
	else:
		anim.play("idle_neutral_01", -1.0, 0.3)

func _stand(delta: float) -> void:
	_idle_t -= delta
	if _idle_t <= 0.0:
		_idle = ["idle_neutral_01", "idle_neutral_02", "idle_look_around_01", "idle_touch_hair_01", "idle_neutral_03"][rng.randi() % 5]
		_idle_t = anim.length(_idle)
	anim.play(_idle)

## Next to him again (he flew, drove or blinked away): behind his back, on the ground.
func appear_near() -> void:
	var back := leader.global_basis.z
	for d: float in [4.0, 2.5, 1.3]:
		var p := leader.global_position + back * d + Vector3.UP * 2.0
		var hit := pawn.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 8.0, Layers.WORLD_STATIC | Layers.TERRAIN))
		if not hit.is_empty():
			pawn.teleport((hit.position as Vector3) + Vector3.UP * 0.05, leader.rotation.y)
			return

## In his car: out of sight, coming along.
func _ride(car: Node3D) -> void:
	if car != null and not _riding:
		if pawn.global_position.distance_to(car.global_position) > 12.0 and state == State.FIGHT:
			return
		_riding = true
		if state == State.FIGHT:
			_calm()
		pawn.visible = false
		pawn.pinned = true
		pawn.collision_layer = 0
		pawn.collision_mask = 0
	elif car == null and _riding:
		get_out()
	if car != null and _riding:
		pawn.global_position = car.global_position

func get_out() -> void:
	if not _riding:
		return
	_riding = false
	pawn.visible = true
	pawn.pinned = false
	pawn.collision_layer = _layers.x
	pawn.collision_mask = _layers.y
	appear_near()
