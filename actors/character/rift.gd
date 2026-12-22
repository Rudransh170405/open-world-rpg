class_name Rift
extends Node
## The Rift Eye (step 2e-6): bends space and time on its own meter (0..100, refills when idle).
## Hold Caps Lock for Rift mode (time slows): right click selects the enemy, person or prop under
## the crosshair, left click swaps places with it (owner's call). V blinks ahead any time; B swaps
## at once with the selection, else with the nearest enemy or prop he faces.

signal used(kind: StringName)

const MAX := 100.0
const REGEN := 9.0                ## per s after REGEN_DELAY
const REGEN_DELAY := 1.2
const BLINK_COST := 25.0
const BLINK_RANGE := 14.0
const SWAP_COST := 25.0
const SWAP_RANGE := 40.0
const SWAP_CONE := 40.0           ## degrees
const PROP_RANGE := 25.0
const PICK_ANGLE := 7.0           ## degrees off the crosshair a thing can still be selected
const SLOW_START := 20.0          ## needed to start the slow
const SLOW_DRAIN := 12.0          ## per real s while held
const SLOW_SCALE := 0.3
const BEAT_SCALE := 0.4           ## the beat of slow-motion after a blink or swap
const BEAT_TIME := 0.5            ## real s
const PURPLE := Color(0.7, 0.3, 1.0)

var pawn: CharacterPawn
var value := MAX
var slowing := false
var mode := false                 ## Caps Lock held: the mouse selects and swaps
var hover: Node3D = null          ## what a right click would select now
var marked: Node3D = null         ## selected to swap with
var _wait := 0.0
var _beat_id := 0

func fraction() -> float:
	return value / MAX

func tick_input(intent: PawnIntent) -> void:
	if pawn.health != null and pawn.health.dead or pawn.suspended:
		_end_slow()
		return
	mode = intent.rift_slow
	if marked != null and not _swappable(marked):
		marked = null
	hover = pick(intent) if mode else null
	if intent.rift_select:
		marked = hover   # on nothing: clears the selection
		if marked != null:
			_sound(&"rift_select", pawn.global_position)
	if intent.rift_blink:
		blink(intent)
	elif intent.rift_confirm:
		if marked != null:
			swap(intent)
	elif intent.rift_swap:
		swap(intent)
	if intent.rift_slow and (slowing or value >= SLOW_START):
		_begin_slow()
	else:
		_end_slow()
	if not mode:
		marked = null

func _physics_process(delta: float) -> void:
	if slowing:
		value = maxf(value - SLOW_DRAIN * delta / maxf(Engine.time_scale, 0.05), 0.0)
		_wait = REGEN_DELAY
		if value <= 0.0:
			_end_slow()
	_wait = maxf(_wait - delta, 0.0)
	if _wait <= 0.0 and not slowing:
		value = minf(value + REGEN * delta, MAX)

func _spend(cost: float) -> bool:
	if value < cost:
		return false
	value -= cost
	_wait = REGEN_DELAY
	return true

## Teleports straight ahead (the way he steers, else the way he faces) up to BLINK_RANGE, stopping
## short of a wall.
func blink(intent: PawnIntent) -> bool:
	if not _spend(BLINK_COST):
		return false
	var dir := Vector3(intent.move.x, 0, intent.move.z)
	if dir.length_squared() < 0.04:
		dir = -pawn.global_basis.z
	dir = dir.normalized()
	var from := pawn.global_position
	var chest := from + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * BLINK_RANGE,
			Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE, [pawn.get_rid()])
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(q)
	var dist := BLINK_RANGE if hit.is_empty() else maxf((hit.position - chest).length() - 0.7, 0.0)
	var dest := from + dir * dist
	dest.y = _ground_at(dest, from.y)
	_rift_fx(from)
	pawn.teleport(dest, atan2(-dir.x, -dir.z))
	pawn.motor.body.velocity = Vector3.ZERO
	_rift_fx(dest)
	_sound(&"rift_blink", dest)
	_beat()
	used.emit(&"blink")
	return true

## Alive (or a loose prop), in range and not himself.
func _swappable(n: Node3D) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree() or n == pawn:
		return false
	var c := n as CharacterPawn
	if c != null and (c.suspended or c.health != null and c.health.dead):
		return false
	var prop := n as ThrowableProp
	if prop != null and prop.freeze:
		return false
	return n.global_position.distance_to(pawn.global_position) <= SWAP_RANGE

## The middle of a thing: what the crosshair is measured against and the HUD draws around.
static func centre_of(n: Node3D) -> Vector3:
	return n.global_position + (Vector3.UP * 1.0 if n is CharacterPawn else Vector3.ZERO)

## The enemy, person or prop closest to the crosshair (within PICK_ANGLE of it), else null.
func pick(intent: PawnIntent) -> Node3D:
	var dir := intent.aim_direction if intent.aim_direction.length_squared() > 0.0001 else -pawn.global_basis.z
	var from := intent.aim_origin if intent.aim_origin != Vector3.ZERO else pawn.eye_position()
	var best: Node3D = null
	var best_a := deg_to_rad(PICK_ANGLE)
	for g: StringName in [&"enemies", &"peds", &"throwable"]:
		for n in pawn.get_tree().get_nodes_in_group(g):
			var t := n as Node3D
			if t == null or not _swappable(t):
				continue
			var a := (centre_of(t) - from).angle_to(dir)
			if a < best_a:
				best_a = a
				best = t
	return best

## Swaps places with the selection, else the enemy he faces (the nearest in a cone; else a prop). The enemy lands
## where he stood, facing him.
func swap(intent: PawnIntent) -> bool:
	var look := intent.aim_direction if intent.aim_direction.length_squared() > 0.0001 else -pawn.global_basis.z
	var flat := Vector3(look.x, 0, look.z).normalized()
	var target := marked as CharacterPawn
	var prop := marked as ThrowableProp
	if marked == null:
		target = _pick_enemy(flat)
	if target == null and prop == null:
		prop = _pick_prop(flat)
		if prop == null:
			return false
	if not _spend(SWAP_COST):
		return false
	var mine := pawn.global_position
	var yaw := pawn.rotation.y
	if target != null:
		var theirs := target.global_position
		_rift_fx(mine)
		_rift_fx(theirs)
		pawn.teleport(theirs, yaw)
		var back := mine - theirs
		target.teleport(mine, atan2(-back.x, -back.z) + PI)   # faces him
		pawn.motor.body.velocity = Vector3.ZERO
	else:
		var theirs := prop.global_position
		_rift_fx(mine)
		_rift_fx(theirs)
		var lift := Vector3.UP * 0.1
		pawn.teleport(Vector3(theirs.x, _ground_at(theirs, mine.y), theirs.z), yaw)
		prop.global_position = mine + lift + Vector3.UP * 0.6
		prop.linear_velocity = Vector3.ZERO
		prop.angular_velocity = Vector3.ZERO
	marked = null
	_sound(&"rift_swap", mine)
	_beat()
	used.emit(&"swap")
	return true

func _pick_enemy(flat: Vector3) -> CharacterPawn:
	if pawn.fight == null:
		return null
	var best: CharacterPawn = null
	var best_score := INF
	for t in pawn.fight.living_targets(SWAP_RANGE):
		var c := t as CharacterPawn
		if c == null or c == pawn or c.suspended:
			continue
		var to := c.global_position - pawn.global_position
		to.y = 0.0
		var d := to.length()
		if d < 1.0 or to.normalized().dot(flat) < cos(deg_to_rad(SWAP_CONE)):
			continue
		var score := d * (2.0 - to.normalized().dot(flat))
		if score < best_score:
			best_score = score
			best = c
	return best

func _pick_prop(flat: Vector3) -> ThrowableProp:
	var best: ThrowableProp = null
	var best_score := INF
	for n in pawn.get_tree().get_nodes_in_group(&"throwable"):
		var p := n as ThrowableProp
		if p == null or p.freeze:
			continue
		var to := p.global_position - pawn.global_position
		to.y = 0.0
		var d := to.length()
		if d < 1.0 or d > PROP_RANGE or to.normalized().dot(flat) < cos(deg_to_rad(SWAP_CONE)):
			continue
		if d < best_score:
			best_score = d
			best = p
	return best

func _ground_at(p: Vector3, fallback_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 12.0,
			Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC, [pawn.get_rid()])
	var h := pawn.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y + 0.05 if not h.is_empty() else fallback_y

# --- time -----------------------------------------------------------------------------------

func _begin_slow() -> void:
	if slowing:
		return
	slowing = true
	_beat_id += 1
	Engine.time_scale = SLOW_SCALE
	_sound(&"rift_slow_on", pawn.global_position)
	used.emit(&"slow")

func _end_slow() -> void:
	if not slowing:
		return
	slowing = false
	_beat_id += 1
	Engine.time_scale = 1.0
	_sound(&"rift_slow_off", pawn.global_position)

## A beat of slow-motion after a blink or swap.
func _beat() -> void:
	if slowing:
		return
	_beat_id += 1
	var id := _beat_id
	Engine.time_scale = BEAT_SCALE
	var t := pawn.get_tree().create_timer(BEAT_TIME, true, false, true)
	t.timeout.connect(func() -> void:
		if id == _beat_id and not slowing:
			Engine.time_scale = 1.0)

# --- looks and sound ------------------------------------------------------------------------

func _fx() -> bool:
	return pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree()

func _rift_fx(at: Vector3) -> void:
	if _fx():
		RingFx.spawn(pawn.get_parent(), at + Vector3.UP * 0.1, 2.2, PURPLE)
		Burst.spawn(pawn.get_parent(), at + Vector3.UP * 1.0, 1.0, PURPLE)

func _sound(s: StringName, at: Vector3) -> void:
	if _fx():
		Sfx.play(pawn.get_parent(), s, at + Vector3.UP * 1.2, 0.0, 0.02)

func reset() -> void:
	_end_slow()
	mode = false
	marked = null
	hover = null
	value = MAX
