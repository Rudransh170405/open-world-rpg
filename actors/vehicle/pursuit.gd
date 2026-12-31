class_name Pursuit
extends Node
## Drives a car after Cole for Meridian (Hunt): along the streets to where he was seen last, straight
## at him when the way is clear, along his trail in the country. Stops beside him and lets the men
## out when he is on foot or his car stands. Further out in the country than the ground is solid, the
## car is carried along instead of driven.

const TOP := 23.0
const OUT_TOP := 30.0
const CORNER := 7.5
const STOP_FOOT := 12.0        ## m from him when he is on foot
const SOLID := 46.0            ## m: outside the city the ground is only solid near him

var hunt: Hunt
var car: VehiclePawn
var crew: Array = []           ## what each of them is: &"b", &"a" or &"x" (the one with powers)
var leaving := false
var ground: Callable
var _from := Vector2i.ZERO     ## junctions
var _to := Vector2i.ZERO
var _on_road := false
var _stand := 0.0
var _back := 0.0
var _tries := 0
var _side := 1.0
var _horn := 2.0
var _look := 0.0
var _clear := false
var _bias := 0.0
var _near := 1.0
var _least := INF             ## m: the nearest it has been to _goal
var _goal := Vector3.INF

func _ready() -> void:
	car.possess(self)
	car.add_to_group(&"pursuit")

static func nearest_line(v: float) -> int:
	return clampi(roundi((v + CityLayout.ROAD_EXTENT) / CityLayout.ROAD_PITCH), 0, 11)

static func in_city(p: Vector3) -> bool:
	return maxf(absf(p.x), absf(p.z)) < CityLayout.ROAD_EXTENT + 14.0

func start(from: Vector2i, to: Vector2i) -> void:
	_from = from
	_to = to
	_on_road = true

func _physics_process(delta: float) -> void:
	if not is_instance_valid(car):
		queue_free()
		return
	if car.driver != null:   # he has taken it from under them
		_all_out()
		return
	var it := car.intent
	it.throttle = 0.0
	it.brake = 0.0
	it.steer = 0.0
	it.handbrake = false
	if hunt.idle():
		it.brake = 1.0 if car.forward_speed() > 0.5 else 0.0
		it.handbrake = true
		return
	if not in_city(car.global_position) and _carried(delta):
		return
	if car.global_basis.y.y < 0.35:   # on its roof
		_all_out()
		return
	var here := car.global_position
	var goal := here + (here - hunt.last).normalized() * 80.0 if leaving else hunt.last
	var his := hunt.car()
	var d := MissionRunner._flat(goal, here)
	var v := car.forward_speed()
	_look -= delta
	if _look <= 0.0:
		_look = 0.15
		_clear = not leaving and d < 60.0 and _free(here, goal, Layers.WORLD_STATIC)
		if not leaving and hunt.can_see(here + Vector3.UP * 0.9, car.global_basis.z):
			hunt.spotted(car)
		_feel(v)
	# there: out they get
	if not leaving and _clear and absf(goal.y - here.y) < 6.0:
		if his == null and d < STOP_FOOT or his != null and d < 9.0 and his.linear_velocity.length() < 1.5 and hunt.seen():
			it.brake = 1.0 if v > 0.5 else 0.0
			it.handbrake = true
			if absf(v) < 1.5:
				_all_out()
			return
	if _goal == Vector3.INF or _goal.distance_to(goal) > 10.0:
		_goal = goal
		_least = INF
	_least = minf(_least, d)
	if his == null and not leaving and in_city(here) and d < 80.0 and d > _least + 3.0:   # the street comes no nearer: on foot from here
		it.brake = 1.0 if v > 0.5 else 0.0
		it.handbrake = true
		if absf(v) < 1.5:
			_all_out()
		return
	var aim := _aim(goal, his, d, v)
	var top := _top(aim, v)
	if his == null and _clear and not leaving:
		top = minf(top, sqrt(2.0 * 5.0 * maxf(d - STOP_FOOT + 3.0, 0.5)))
	_steer(aim, top, v)
	_unstick(delta, v, d)
	_horn -= delta
	if _horn < 0.0 and d < 60.0:
		_horn = randf_range(3.0, 7.0)
		it.horn_pressed = true

## The point to drive at.
func _aim(goal: Vector3, his: VehiclePawn, d: float, v: float) -> Vector3:
	var here := car.global_position
	if _clear and d < 45.0:
		_on_road = false
		return goal + (his.linear_velocity * clampf(d / 40.0, 0.0, 0.7) if his != null else Vector3.ZERO)
	if not in_city(here) or not in_city(goal):
		var gate := _gate(goal) if in_city(here) else Vector3.INF
		if gate == Vector3.INF or MissionRunner._flat(here, gate) < 30.0:
			_on_road = false
			return _trail(goal)
		goal = gate
	if not _on_road:
		_join(goal)
	var end := Traffic.junction(_to)
	if MissionRunner._flat(end, here) < 9.0:
		_next(goal)
		end = Traffic.junction(_to)
	var dir := Traffic._dir(_from, _to)
	var start_at := Traffic.junction(_from)
	var along := (here - start_at).dot(dir) + 9.0 + absf(v) * 0.6
	along = minf(along, CityLayout.ROAD_PITCH)
	return start_at + dir * along + Traffic._right(dir) * 0.4   # the middle: between the queues

## Where a road leaves the city, on his side of it.
static func _gate(goal: Vector3) -> Vector3:
	if in_city(goal):
		return Vector3.INF
	var e := CityLayout.ROAD_EXTENT
	if absf(goal.x) > absf(goal.z):
		return Vector3(signf(goal.x) * e, 0, 64.0)
	return Vector3(64.0, 0, signf(goal.z) * e)

## Along the way he took (he was seen on it), else straight there.
func _trail(goal: Vector3) -> Vector3:
	var here := car.global_position
	var best := -1
	var near := 55.0
	for i in hunt.crumbs.size():
		var d := MissionRunner._flat(hunt.crumbs[i], here)
		if d < near:
			near = d
			best = i
	if best < 0:
		return goal
	return hunt.crumbs[mini(best + 2, hunt.crumbs.size() - 1)] if best < hunt.crumbs.size() - 1 else goal

func _join(goal: Vector3) -> void:
	var here := car.global_position
	var i := nearest_line(here.x)
	var j := nearest_line(here.z)
	_from = Vector2i(i, j)
	var best := INF
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := _from + step
		if n.x < 0 or n.y < 0 or n.x > 11 or n.y > 11:
			continue
		var s := MissionRunner._flat(Traffic.junction(n), goal)
		if s < best:
			best = s
			_to = n
	# on that street already? else first to its corner
	var dir := Traffic._dir(_from, _to)
	var off := absf((here - Traffic.junction(_from)).dot(Traffic._right(dir)))
	if off > 7.0:
		_to = _from
		_from = _to - Vector2i(roundi(dir.z), roundi(dir.x)) * (1 if (Traffic.junction(_to) - here).dot(Vector3(dir.z, 0, dir.x)) > 0.0 else -1)
	_on_road = true

func _next(goal: Vector3) -> void:
	var back := _from
	_from = _to
	var best := INF
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := _from + step
		if n.x < 0 or n.y < 0 or n.x > 11 or n.y > 11:
			continue
		var s := MissionRunner._flat(Traffic.junction(n), goal) + (45.0 if n == back else 0.0)
		if s < best:
			best = s
			_to = n

## As fast as the bend and the room ahead allow.
func _top(aim: Vector3, _v: float) -> float:
	var top := TOP if in_city(car.global_position) else OUT_TOP
	var to := car.to_local(aim)
	var err := absf(atan2(to.x, to.z))
	if err > 0.3:
		top = minf(top, CORNER)
	if _on_road:
		var left := MissionRunner._flat(Traffic.junction(_to), car.global_position)
		top = minf(top, sqrt(CORNER * CORNER + 2.0 * 6.0 * maxf(left - 14.0, 0.0)))
	return minf(top, lerpf(4.0, top, _near))

func _steer(aim: Vector3, top: float, v: float) -> void:
	var it := car.intent
	if _back > 0.0:
		it.brake = 1.0
		it.steer = _side
		return
	var to := car.to_local(aim)
	it.steer = clampf(atan2(to.x, to.z) * 2.3 + _bias, -1.0, 1.0)
	if v > top + 1.0:
		it.brake = clampf((v - top) * 0.3, 0.2, 1.0)
	else:
		it.throttle = clampf((top - v) * 0.5, 0.0, 1.0)

## What stands in the way: which side is freer, and how near it is.
func _feel(v: float) -> void:
	var here := car.global_position
	var far := car.half_length() + 4.0 + absf(v) * 0.55
	var free := [0.0, 0.0, 0.0]
	for i in 3:
		var dir := car.global_basis.z.rotated(Vector3.UP, [-0.3, 0.0, 0.3][i])
		var hit := _ray(here, here + dir * far, Layers.WORLD_STATIC | Layers.VEHICLE)
		free[i] = 1.0 if hit.is_empty() else here.distance_to(hit.position) / far
	_near = 1.0 if free[1] >= 1.0 else clampf(free[1] * 1.3 - 0.25, 0.0, 1.0)
	_bias = 0.0
	if free[1] < 1.0 or minf(free[0], free[2]) < 0.6:
		_bias = 0.8 * (1.0 - minf(free[1], minf(free[0], free[2]))) * (1.0 if free[2] >= free[0] else -1.0)

func _ray(a: Vector3, b: Vector3, mask: int) -> Dictionary:
	var ex: Array[RID] = [car.get_rid()]
	if hunt.car() != null:
		ex.append(hunt.car().get_rid())
	return car.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, ex))

func _free(a: Vector3, b: Vector3, mask: int) -> bool:
	return _ray(a + Vector3.UP * 0.4, Vector3(b.x, maxf(b.y, a.y) + 0.4, b.z), mask).is_empty()

func _unstick(delta: float, v: float, d: float) -> void:
	if _back > 0.0:
		_back -= delta
		return
	_stand = _stand + delta if absf(v) < 0.8 else 0.0
	if _stand < 1.6:
		if v > 6.0:
			_tries = 0
		return
	_stand = 0.0
	_tries += 1
	_side = -_side
	_back = 0.9 + 0.35 * _tries
	_on_road = false
	if _tries > 2 and (d < 45.0 or _tries > 5):
		_all_out()

## Outside the city, too far from him for solid ground: it is moved along the way. True while so.
func _carried(delta: float) -> bool:
	var here := car.global_position
	var me := hunt.story.player.global_position
	var far := MissionRunner._flat(here, me) > SOLID
	if not far:
		if car.freeze:
			car.freeze = false
			car.linear_velocity = car.global_basis.z * 20.0
		return false
	if not ground.is_valid():
		return false
	if not car.freeze:
		car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		car.freeze = true
	var goal := here + (here - hunt.last).normalized() * 80.0 if leaving else hunt.last
	var to := _trail(goal) - here
	to.y = 0.0
	if to.length() < 1.0:
		return true
	var ahead := here + to.normalized() * 21.0 * delta
	ahead.y = maxf(float(ground.call(ahead)), Land.WATER) + CarModel.GROUND
	var dir := (ahead - here).normalized()
	car.global_transform = Transform3D(car.global_basis.orthonormalized().slerp(Basis.looking_at(-dir, Vector3.UP), minf(1.0, delta * 4.0)), ahead)
	return true

## The men get out, and the car is just a car.
func _all_out() -> void:
	car.freeze = false
	hunt.get_out(self)
