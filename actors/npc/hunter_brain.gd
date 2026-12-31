class_name HunterBrain
extends BossBrain
## One of Meridian's collectors. He fights like anybody else, but he only knows what he has seen or
## what the others tell him over the radio (Hunt): without that he goes to where Cole was seen last
## and looks round there. `human` = false: the one who has powers himself (BossBrain's tricks).

const NEAR_RADIO := 14.0       ## m: told by the others, he finds him this close without seeing him
const FIGHT := 24.0            ## m
const PROBE := 2.4             ## m he looks ahead for something in the way
const BENDS := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]

var hunt: Hunt
var leaving := false
var sees := false
var _corner := Vector4i.ZERO
var _by_corner := false
var _direct := 0.0
var _bend := 0.0
var _feel := 0.0
var _spot := Vector3.INF
var _look := 0.0
var _grab := 0.0
var _still := 0.0
var _was := Vector3.INF

func _init() -> void:
	human = true

func _find_player() -> CharacterPawn:
	if leaving or hunt == null or hunt.idle() or hunt.car() != null:
		return null
	if not sees and not (hunt.seen() and hunt.last.distance_to(pawn.global_position) < NEAR_RADIO):
		return null
	var p := super()
	return p if p != null and p.global_position.distance_to(pawn.global_position) < FIGHT else null   # (he runs there first)

func _think() -> void:
	sees = hunt != null and not leaving and not hunt.idle() and hunt.can_see(pawn.global_position + Vector3.UP * CharacterPawn.EYE_HEIGHT, -pawn.global_basis.z)
	if sees:
		hunt.spotted(pawn)
	super()

func _physics_process(delta: float) -> void:
	super(delta)
	if pawn == null or not is_instance_valid(pawn) or state == State.DEAD or pawn.health.dead or hunt == null:
		return
	if target != null and is_instance_valid(target):
		_spot = Vector3.INF
		return
	_attackers.erase(self)
	if hunt.idle():
		return
	var here := pawn.global_position
	if leaving:
		_go(here + PedController._flat(here - hunt.last).normalized() * 60.0, false, delta)
		return
	var c := hunt.car()
	if c != null and hunt.seen():
		var d := PedController._flat(c.global_position - here).length()
		if d < c.half_length() + 1.3 and c.linear_velocity.length() < 2.5:
			pawn.intent.face_direction = PedController._flat(c.global_position - here).normalized()
			_grab += delta
			if _grab > 1.3:
				_grab = 0.0
				hunt.pull_out(pawn)
			return
		_grab = 0.0
		_go(c.global_position, true, delta)
	elif hunt.seen():
		_go(hunt.last, true, delta)
	else:
		_search(delta)

## Where he was seen last, then round about there, further out with time.
func _search(delta: float) -> void:
	var here := pawn.global_position
	if _spot == Vector3.INF:
		_spot = hunt.last
	var d := PedController._flat(_spot - here).length()
	if d < 1.8 or _look > 0.0:
		_look += delta
		pawn.intent.face_direction = (-pawn.global_basis.z).rotated(Vector3.UP, sin(_look * 1.7) * 0.9)
		if _look > 2.4:
			_look = 0.0
			var out := rng.randf_range(5.0, 10.0 + minf(hunt.lost, 30.0) * 0.6)
			_spot = hunt.last + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * out
		return
	_go(_spot, d > 16.0, delta)

## Walks or runs to `to`: over the pavements when it is far, round whatever is in the way.
func _go(to: Vector3, run: bool, delta: float) -> void:
	var here := pawn.global_position
	var aim := to
	_direct = maxf(0.0, _direct - delta)
	if _direct <= 0.0 and PedController._flat(to - here).length() > 62.0 and maxf(absf(here.x), absf(here.z)) < Land.EDGE:
		if not _by_corner:
			_corner = Sidewalks.nearest(here)
			var least := INF
			for n: Vector4i in [_corner] + Sidewalks.neighbours(_corner):   # not back the way he came
				var way := PedController._flat(Sidewalks.pos(n) - here).length() + PedController._flat(Sidewalks.pos(n) - to).length()
				if way < least:
					least = way
					_corner = n
			_by_corner = true
		if PedController._flat(Sidewalks.pos(_corner) - here).length() < 2.0:
			var best := _corner
			for n in Sidewalks.neighbours(_corner):
				if PedController._flat(Sidewalks.pos(n) - to).length() < PedController._flat(Sidewalks.pos(best) - to).length() - 0.5:
					best = n
			if best == _corner:   # no corner is nearer: across the yards from here
				_direct = 9.0
				_by_corner = false
			_corner = best
		if PedController._flat(Sidewalks.pos(_corner) - here).length() > 2.0:
			aim = Sidewalks.pos(_corner)
	else:
		_by_corner = false
	var dir := PedController._flat(aim - here)
	if dir.length() < 0.4:
		return
	dir = dir.normalized()
	_feel -= delta
	if _feel <= 0.0:
		_feel = 0.12
		_bend = _way(dir, minf(PROBE, PedController._flat(aim - here).length()))
	pawn.intent.move = dir.rotated(Vector3.UP, _bend) * (1.0 if run else 0.4)
	pawn.intent.sprint = run
	pawn.intent.face_direction = Vector3.ZERO
	_still += delta
	if _still > 1.3:
		_still = 0.0
		if _was.distance_to(here) < 0.5:
			pawn.intent.jump_pressed = true   # over it, if it is low
			_by_corner = false
			_spot = Vector3.INF if not hunt.seen() else _spot
		_was = here

## The smallest turn that is free; it stays on the side it took.
func _way(dir: Vector3, far: float) -> float:
	var space := pawn.get_world_3d().direct_space_state
	var from := pawn.global_position + Vector3.UP * 0.8
	var opts := BENDS.duplicate()
	opts.sort_custom(func(a: float, b: float) -> bool: return absf(a) + (0.6 if a * _bend < 0.0 else 0.0) < absf(b) + (0.6 if b * _bend < 0.0 else 0.0))
	for a: float in opts:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir.rotated(Vector3.UP, a) * far, Layers.WORLD_STATIC | Layers.VEHICLE, [pawn.get_rid()])
		if space.intersect_ray(q).is_empty():
			return a
	return PI
