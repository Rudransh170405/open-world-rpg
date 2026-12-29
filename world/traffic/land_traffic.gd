class_name LandTraffic
extends Traffic
## Cars on the country roads: the highway loop, the four roads into the city and the coast road.
## Each car follows a line of points laid down ahead of it (its lane, with a curve at the junctions),
## slower in bends. Where a road ends in the city, the car goes on as one of Traffic's.

const ROADS: Array[StringName] = [&"loop", &"east", &"south", &"west", &"north", &"coast"]
const FAST := {&"loop": 21.0, &"coast": 13.5}
const NORMAL := 16.0
const AHEAD := 26             ## points of 4 m kept laid down
const CUT := 3                ## points left out on each side of a junction
const RINGS := {&"east": Vector2i(11, 6), &"west": Vector2i(0, 6), &"south": Vector2i(6, 11), &"north": Vector2i(6, 0)}

class LandCar extends Traffic.Car:
	var road := &""
	var k := 0                ## the point laid down last
	var step := 1             ## +1 or -1 along the line
	var way := PackedVector3Array()
	var ring := Vector2i(-1, -1)   ## comes into the city there
	var pitch := 0.0

static var _joins := {}       ## road -> [[point, other road, its point, other's end]]
var city: Traffic

static func joins(id: StringName) -> Array:
	if _joins.is_empty():
		for r in ROADS:
			_joins[r] = []
		for r in ROADS:
			if r == &"loop":
				continue
			var l := Land.line(r)
			for end: int in [0, l.size() - 1]:
				for o in ROADS:
					if o == r:
						continue
					var ol := Land.line(o)
					var best := 0
					for i in ol.size():
						if ol[i].distance_squared_to(l[end]) < ol[best].distance_squared_to(l[end]):
							best = i
					if ol[best].distance_to(l[end]) < 9.0:
						_joins[r].append([end, o, best])
						if o == &"loop":
							_joins[o].append([best, r, end])
	return _joins[id]

func _lane(id: StringName, i: int, step: int) -> Vector3:
	var l := Land.line(id)
	var h := Land.heights(id)
	var n := l.size()
	var closed: bool = Land.ROADS[id][1]
	var a := l[posmod(i - 1, n) if closed else clampi(i - 1, 0, n - 1)]
	var b := l[posmod(i + 1, n) if closed else clampi(i + 1, 0, n - 1)]
	var d := (b - a).normalized() * step
	var p := l[posmod(i, n) if closed else clampi(i, 0, n - 1)] + Vector2(-d.y, d.x) * LANE
	return Vector3(p.x, h[posmod(i, n) if closed else clampi(i, 0, n - 1)] + 0.06, p.y)

## Lays down more of its way.
func _extend(c: LandCar) -> void:
	while c.way.size() < AHEAD and c.ring.x < 0:
		var n := Land.line(c.road).size()
		var closed: bool = Land.ROADS[c.road][1]
		var next := c.k + c.step
		var cross: Array = []
		for j: Array in joins(c.road):
			var to: int = (int(j[0]) - c.k) * c.step
			if closed:
				to = posmod(to, n)
			if to == CUT + 1:
				cross.append(j)
		if closed:
			next = posmod(next, n)
		var end := not closed and (next <= CUT - 1 or next >= n - CUT)
		if cross.is_empty() and end and RINGS.has(c.road) and next < CUT:   # the city
			for i in range(c.k - 1, -1, -1):
				c.way.append(_lane(c.road, i, c.step))
			c.ring = RINGS[c.road]
			return
		if not cross.is_empty() and (end or _rng.randf() < 0.3):
			_turn_into(c, cross[_rng.randi() % cross.size()])
			continue
		if end and cross.is_empty():
			c.ring = Vector2i(99, 99)   # nothing goes on here: it will stop and be taken away
			return
		c.k = next
		c.way.append(_lane(c.road, c.k, c.step))

func _turn_into(c: LandCar, j: Array) -> void:
	var o: StringName = j[1]
	var n := Land.line(o).size()
	var at: int = j[2]
	var step := 1 if _rng.randf() < 0.5 else -1
	if not Land.ROADS[o][1]:
		step = 1 if at < n / 2 else -1
	var from := _lane(c.road, c.k, c.step)
	var before := _lane(c.road, c.k - c.step, c.step)
	c.road = o
	c.step = step
	c.k = at + step * (CUT + 1)
	if Land.ROADS[o][1]:
		c.k = posmod(c.k, n)
	var to := _lane(o, c.k, step)
	var after := _lane(o, c.k + step, step)
	var pull := from.distance_to(to) * 0.42
	var p1 := from + (from - before).normalized() * pull
	var p2 := to - (after - to).normalized() * pull
	for i in range(1, 7):
		c.way.append(from.bezier_interpolate(p1, p2, to, i / 6.0))

# --- every frame ----------------------------------------------------------------------------------

func _drive(c: Traffic.Car, here: Vector3, me: Node3D, delta: float) -> void:
	var o := c as LandCar
	if not is_instance_valid(o.thing):
		o.thing = null
	var pawn := o.pawn
	var away := pawn.global_position.distance_to(here)
	_extend(o)
	o.look -= delta
	if o.look <= 0.0:
		o.look = 0.12 if away < 90.0 else 0.35
		_look(o)
	var top := float(FAST.get(o.road, NORMAL)) * o.temper
	var run := 0.0
	for i in range(1, mini(o.way.size() - 1, 14)):   # the bends ahead
		var a := o.way[i] - o.way[i - 1]
		var b := o.way[i + 1] - o.way[i]
		run += a.length()
		var turn := Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))
		var r := maxf(b.length(), 0.5) / maxf(absf(turn), 0.001)
		top = minf(top, sqrt(3.2 * r + 2.0 * 2.5 * maxf(run - 4.0, 0.0)))
	var free := maxf(0.0, o.gap - 3.5)
	top = minf(top, sqrt(2.0 * BRAKE * 0.55 * free))
	o.v = move_toward(o.v, top, (PULL if top > o.v else BRAKE) * delta)
	o.gap -= o.v * delta
	o.s += o.v * delta
	while o.way.size() > 2 and o.s >= o.way[0].distance_to(o.way[1]):
		o.s -= o.way[0].distance_to(o.way[1])
		o.way.remove_at(0)
	if o.way.size() <= 2 and o.ring.x >= 0:
		if o.ring.x < 90 and city != null:
			_hand_over(o)
		else:
			o.v = 0.0
		return
	if o.way.size() < 3:
		return
	var span := o.way[0].distance_to(o.way[1])
	var t := clampf(o.s / maxf(span, 0.01), 0.0, 1.0)
	var d := (o.way[1] - o.way[0]).normalized().slerp((o.way[2] - o.way[1]).normalized(), t).normalized()
	pawn.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), o.way[0].lerp(o.way[1], t) + Vector3.UP * CarModel.GROUND)
	pawn.cruise = o.v
	pawn.show_wheels(away < NEAR, o.v * delta)
	pawn.audio.hum(away < NEAR * 1.6, o.v, 0.6 if top > o.v + 0.2 else 0.15)
	if o.v > 1.0 and away < 60.0:
		pawn.hit_people(delta, d * o.v)
	o.honk = maxf(0.0, o.honk - delta)
	o.wait = o.wait + delta if o.v < 0.4 and o.thing != null else 0.0
	if o.wait > 1.4 and o.honk <= 0.0:
		o.honk = _rng.randf_range(2.5, 6.0)
		if away < 70.0:
			pawn.horn.emit()
	var other := me as VehiclePawn
	if other != null and away < 9.0 and _rams(o, other):
		_knock(o, d * o.v)

func _look(c: Traffic.Car) -> void:
	c.gap = LOOK + c.v * 2.2
	c.thing = null
	var xf := c.pawn.global_transform
	var ahead := xf.basis.z
	for o in cars:
		if o == c or not is_instance_valid(o.pawn) or o.loose:
			continue
		var to := o.pawn.global_position - xf.origin
		var f := to.dot(ahead)
		if f < 0.5 or f > c.gap + 8.0 or absf(to.dot(xf.basis.x)) > 1.9:
			continue
		if o.pawn.global_basis.z.dot(ahead) < -0.3:
			continue
		c.gap = minf(c.gap, maxf(f - c.long - o.long, 0.0))
	var lc := c as LandCar
	if lc.ring.x >= 0 and lc.ring.x < 90:   # the city's first traffic light
		var left := 0.0
		for i in lc.way.size() - 1:
			left += lc.way[i].distance_to(lc.way[i + 1])
		left -= STOP + c.long + lc.s
		var red := Signals.state(lc.ring.x, lc.ring.y, lc.road == &"east" or lc.road == &"west")
		if left > -1.0 and red != Signals.GREEN:
			c.gap = minf(c.gap, maxf(left + 3.5, 0.0))
	_feel_ahead(c, xf, ahead)

func _loose(_c: Traffic.Car, _delta: float) -> void:
	pass   # it stays where it was knocked to

## Into the city: from the junction on it is one of Traffic's cars.
func _hand_over(o: LandCar) -> void:
	cars.erase(o)
	var c := Traffic.Car.new()
	for k: String in ["pawn", "long", "wide", "temper", "v"]:
		c.set(k, o.get(k))
	var out := Vector2i(signi(o.ring.x - 5) if o.ring.x in [0, 11] else 0, signi(o.ring.y - 5) if o.ring.y in [0, 11] else 0)
	c.from = o.ring + out        # it comes from outside, over the junction, and straight on
	c.to = o.ring
	c.after = o.ring - out
	c.turning = true
	c.s = MOUTH - 4.0            # its line ran out a point before the middle
	city.cars.append(c)

func _fill(here: Vector3) -> void:
	var tries := 24 if _first else 5
	if maxf(absf(here.x), absf(here.z)) < 640.0:
		return
	while cars.size() < max_cars and tries > 0:
		tries -= 1
		var id := &""
		var k := 0
		var d := 0.0
		for t in 60:   # look for a piece of road in reach
			id = ROADS[_rng.randi() % ROADS.size()]
			var l := Land.line(id)
			k = _rng.randi_range(CUT + 2, l.size() - CUT - 3)
			d = Vector2(here.x, here.z).distance_to(l[k])
			if d > 70.0 and d < 300.0:
				break
		if d < 70.0 or d > 300.0 or joins(id).any(func(j: Array) -> bool: return absi(int(j[0]) - k) < 12):
			continue
		var step := 1 if _rng.randf() < 0.5 else -1
		var at := _lane(id, k, step)
		if d < 190.0 and _seen(at) and not _first or _crowded(at):
			continue
		var c := LandCar.new()
		c.road = id
		c.k = k
		c.step = step
		c.way = PackedVector3Array([at])
		_put(c)

func _put(c: LandCar) -> void:
	_extend(c)
	if c.way.size() < 3:
		return
	var weights := PackedFloat32Array()
	for k: Array in CityLots.STREET:
		weights.append(k[1])
	var kind: StringName = CityLots.STREET[_rng.rand_weighted(weights)][0]
	c.pawn = CarModel.make(kind, CityLots.PAINTS[_rng.randi() % CityLots.PAINTS.size()])
	var size := CarModel.spec(kind)
	c.long = size.len * 0.5
	c.wide = size.wid * 0.5
	c.temper = _rng.randf_range(0.82, 1.1)
	c.v = 9.0
	var d := (c.way[1] - c.way[0]).normalized()
	c.pawn.transform = Transform3D(Basis.looking_at(-d, Vector3.UP), c.way[0] + Vector3.UP * CarModel.GROUND)
	actors.add_child(c.pawn)
	_on_rails(c.pawn)
	cars.append(c)

func _clear(here: Vector3) -> void:
	for c: Traffic.Car in cars.duplicate():
		var d := c.pawn.global_position.distance_to(here)
		if d > 340.0 or d > 60.0 and (c as LandCar).ring.x > 90 and c.v < 0.1 and not _seen(c.pawn.global_position):
			cars.erase(c)
			c.pawn.queue_free()
