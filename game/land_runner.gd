class_name LandRunner
extends CityRunner
## `--perf-route=land`: M2b's exit check. The autopilot drives from the harbour in the east through
## the city and the village to the coast road in the west, about 5 km, as fast as the bends allow;
## the PERF line says how long the frames took, above all those in which cells were loaded.

const FROM := 8                ## points of 4 m past the end of the harbour road
const UNTIL := 1150.0          ## z at which the coast road is left
const BEND := 5.5              ## m/s² sideways in a bend

var way := PackedVector2Array()
var _at := 0

static func build_way() -> PackedVector2Array:
	var out := PackedVector2Array()
	var put := func(l: PackedVector2Array, back: bool) -> void:
		for i in l.size():
			var p := l[l.size() - 1 - i if back else i]
			if out.is_empty() or out[-1].distance_to(p) > 2.0:
				out.append(p)
	put.call(Land.line(&"harbour"), true)
	put.call(Land.line(&"east"), true)
	for i in 353:
		put.call(PackedVector2Array([Vector2(704.0 - i * 4.0, 64.0)]), false)
	put.call(Land.line(&"west"), false)
	for p: Vector2 in _reversed(Land.line(&"coast")):
		if p.x < -1900.0 and p.y > UNTIL:
			break
		put.call(PackedVector2Array([p]), false)
	return out

static func _reversed(l: PackedVector2Array) -> PackedVector2Array:
	var r := l.duplicate()
	r.reverse()
	return r

func _ready() -> void:
	super()
	label = "land"
	way = build_way()
	_at = FROM
	game.traffic.max_cars = 0   # it is the land that is measured
	var car: VehiclePawn = game.car
	var a := way[_at]
	var d := (way[_at + 1] - a).normalized()
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(a.x, game.country.ground(Vector3(a.x, 0, a.y)) + 1.0, a.y))
	car.linear_velocity = Vector3.ZERO
	game.streamer.focus = car
	game.terrain.collision_target = car
	game.streamer.prime()

func _off(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var best := INF
	for i in range(maxi(_at - 12, 0), mini(_at + 12, way.size() - 1)):
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, way[i], way[i + 1]).distance_to(q))
	return best

func _autopilot(car: VehiclePawn, v: float) -> void:
	var here := Vector2(car.global_position.x, car.global_position.z)
	while _at < way.size() - 1 and way[_at + 1].distance_squared_to(here) < way[_at].distance_squared_to(here):
		_at += 1
	if _at > way.size() - 12:
		_finish("")
		return
	var want := 60.0
	for i in range(_at + 1, mini(_at + 40, way.size() - 2)):   # the bends ahead
		var a := way[i] - way[i - 1]
		var b := way[i + 1] - way[i]
		var r := b.length() / maxf(absf(a.angle_to(b)), 0.001)
		want = minf(want, sqrt(BEND * r + 2.0 * BRAKE_DECEL * 0.6 * maxf((i - _at) * 4.0 - 8.0, 0.0)))
	var aim := way[mini(_at + 2 + int(absf(v) * 0.16), way.size() - 1)] - here
	var f := car.global_basis.z
	var err := Vector3(f.x, 0, f.z).normalized().signed_angle_to(Vector3(aim.x, 0, aim.y).normalized(), Vector3.UP)
	car.intent.steer = clampf(err * 2.2, -1.0, 1.0)
	car.intent.handbrake = false
	car.intent.brake = 1.0 if v > want + 1.0 else 0.0
	car.intent.throttle = 0.0 if v > want else 1.0
