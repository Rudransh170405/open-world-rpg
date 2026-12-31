class_name Traffic
extends Node
## Cars that drive through the city: right-hand lanes, one each way, turning at the junctions,
## stopping at red lights and for people, cars and whatever else is in the way, honking when it
## takes too long and going round what doesn't move. They are ordinary cars (VehiclePawn), moved
## along their lane without physics until somebody rams one or takes it: then they are real.

const LANE := 2.0                 ## m from the road's centreline
const MOUTH := 8.0                ## m from the junction's centre: here a turn begins and ends
const STOP := 13.2                ## m from the junction's centre: the stop line
const CRUISE := 11.0              ## m/s (40 km/h)
const TURN := 5.0
const PULL := 2.6                 ## m/s²
const BRAKE := 7.0
const LOOK := 26.0                ## m
const GAP := 2.2                  ## m kept to whoever is in front
const NEAR := 45.0                ## m: turning wheels and engine sound
const APPEAR := Vector2(55, 150)
const VANISH := 175.0
const TAKE_SPEED := 4.0           ## m/s: slower than this and he can pull the door open
const RESUME := 3.0               ## s after a knock before the driver goes on

class Car:
	var pawn: VehiclePawn
	var long := 2.2              ## half its length
	var wide := 0.95
	var from := Vector2i.ZERO    ## junctions (indices of the road lines)
	var to := Vector2i.ZERO
	var after := Vector2i.ZERO   ## where it goes from `to`
	var turning := false         ## on the crossing at `to`
	var s := 0.0                 ## m along this piece of the way
	var v := 0.0
	var side := 0.0              ## m left of its lane, going round something
	var side_to := 0.0
	var gap := INF               ## m free ahead
	var held_by: Car = null
	var thing: Variant = null     ## what is in the way
	var wait := 0.0
	var honk := 0.0
	var look := 0.0
	var temper := 1.0            ## drives a bit faster or slower than the rest
	var loose := false           ## knocked out of its lane: a real body
	var still := 0.0
	var lean := 0.0              ## steering while it changes sides
	var turn_by := 0.0           ## straightening up after a knock

@export var max_cars := 14             ## adjustable: --traffic=N on the command line
var actors: Node3D
var focus: Callable                    ## -> Node3D, what the player controls
var camera: Camera3D
var streamer: WorldStreamer
var population: PopulationManager
var car_park: CarPark
var ring := true                       ## the ring road too (not on the perf routes, which drive there)
var cars: Array[Car] = []
var _tick := 0.0
var _first := true
var _was := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _box := BoxShape3D.new()

func _ready() -> void:
	_rng.randomize()

# --- the way ----------------------------------------------------------------------------------

static func junction(j: Vector2i) -> Vector3:
	return Vector3(Signals.line(j.x), 0, Signals.line(j.y))

static func _dir(a: Vector2i, b: Vector2i) -> Vector3:
	return Vector3(signi(b.x - a.x), 0, signi(b.y - a.y))

static func _right(d: Vector3) -> Vector3:
	return d.cross(Vector3.UP)

func _inside(j: Vector2i) -> bool:
	var lo := 0 if ring else 1
	return j.x >= lo and j.y >= lo and j.x <= 11 - lo and j.y <= 11 - lo

## Where to go on at `at`, coming from `from`: mostly straight, never back.
func _choose(from: Vector2i, at: Vector2i) -> Vector2i:
	var ahead := at - from
	var opts: Array[Vector2i] = []
	var w := PackedFloat32Array()
	for d: Vector2i in [ahead, Vector2i(-ahead.y, ahead.x), Vector2i(ahead.y, -ahead.x)]:
		if _inside(at + d):
			opts.append(at + d)
			w.append(2.4 if d == ahead else 1.0)
	return opts[_rng.rand_weighted(w)]

static func _long(c: Car) -> float:
	if not c.turning:
		return CityLayout.ROAD_PITCH - MOUTH * 2.0
	var d := _dir(c.from, c.to)
	var e := _dir(c.to, c.after)
	if d == e:
		return MOUTH * 2.0
	return PI * 0.5 * (MOUTH - LANE if _right(d) == e else MOUTH + LANE)

## Point and direction `s` metres along the piece the car is on.
static func _on_way(c: Car, s: float) -> Array:
	var d := _dir(c.from, c.to)
	if not c.turning:
		return [junction(c.from) + d * (MOUTH + s) + _right(d) * LANE, d]
	var e := _dir(c.to, c.after)
	var mid := junction(c.to)
	var a := mid - d * MOUTH + _right(d) * LANE
	if d == e:
		return [a + d * s, d]
	var right := _right(d) == e
	var r := MOUTH - LANE if right else MOUTH + LANE
	var hub := a + (_right(d) if right else -_right(d)) * r
	var t := clampf(s / r, 0.0, PI * 0.5)
	return [hub + (a - hub) * cos(t) + d * r * sin(t), (d * cos(t) + e * sin(t)).normalized()]

# --- every frame ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not focus.is_valid():
		return
	var me := focus.call() as Node3D
	if me == null:
		return
	var here := me.global_position
	for c: Car in cars.duplicate():
		if not is_instance_valid(c.pawn):
			cars.erase(c)
		elif c.pawn.driver != null:
			_taken(c)
		elif c.loose:
			_loose(c, delta)
		else:
			_drive(c, here, me, delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.4
		if here.distance_to(_was) > 60.0:
			_first = true
		_was = here
		if population != null and population.empty:   # the other side: nothing drives there
			_stop_all()
		else:
			_clear(here)
			_fill(here)
			_first = false

func _drive(c: Car, here: Vector3, me: Node3D, delta: float) -> void:
	if not is_instance_valid(c.thing):
		c.thing = null
	var pawn := c.pawn
	var away := pawn.global_position.distance_to(here)
	c.look -= delta
	if c.look <= 0.0:
		c.look = 0.1 if away < 70.0 else 0.25
		_look(c)
	var top := (TURN if _bends(c) else CRUISE) * c.temper
	if not c.turning and _dir(c.from, c.to) != _dir(c.to, c.after):   # slow down in time for a turn
		top = minf(top, sqrt(TURN * TURN + 2.0 * 2.0 * maxf(0.0, _long(c) - c.s)))
	if absf(c.side_to - c.side) > 0.1:
		top = minf(top, 4.0)
	var free := maxf(0.0, c.gap - (GAP if not c.thing is VehiclePawn or c.side_to > 0.0 else 5.0))
	top = minf(top, sqrt(2.0 * BRAKE * 0.55 * free))
	c.v = move_toward(c.v, top, (PULL if top > c.v else BRAKE) * delta)
	c.gap -= c.v * delta
	c.s += c.v * delta
	if c.s >= _long(c):
		c.s -= _long(c)
		if c.turning:
			c.from = c.to
			c.to = c.after
			c.after = _choose(c.from, c.to)
		c.turning = not c.turning
	c.side = move_toward(c.side, c.side_to, c.v * 0.6 * delta)
	c.turn_by = move_toward(c.turn_by, 0.0, c.v * 0.12 * delta)
	var way := _on_way(c, c.s)
	var d: Vector3 = way[1]
	c.lean = move_toward(c.lean, clampf((c.side_to - c.side) * 0.8, -0.5, 0.5), c.v * 0.5 * delta)
	pawn.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + c.lean + c.turn_by), (way[0] as Vector3) - _right(d) * c.side + Vector3.UP * CarModel.GROUND)
	pawn.cruise = c.v
	pawn.show_wheels(away < NEAR, c.v * delta)
	pawn.audio.hum(away < NEAR * 1.3, c.v, 0.6 if top > c.v + 0.2 else 0.1)
	if c.v > 1.0 and away < 60.0:
		pawn.hit_people(delta, d * c.v)
	_patience(c, away, delta)
	var other := me as VehiclePawn
	if other != null and away < 9.0 and _rams(c, other):
		_knock(c, d * c.v)

static func _bends(c: Car) -> bool:
	return c.turning and _dir(c.from, c.to) != _dir(c.to, c.after)

## How far it can go: other traffic, the light, and anybody or anything solid.
func _look(c: Car) -> void:
	c.gap = LOOK + c.v
	c.held_by = null
	c.thing = null
	var xf := c.pawn.global_transform
	var ahead := xf.basis.z
	for o in cars:
		if o == c or not is_instance_valid(o.pawn) or o.loose:
			continue
		var to := o.pawn.global_position - xf.origin
		var f := to.dot(ahead)
		if f < 0.5 or f > c.gap + 8.0:
			continue
		var turned := absf(o.pawn.global_basis.z.dot(ahead))
		var deep := lerpf(o.wide, o.long, turned)
		var across := lerpf(o.long, o.wide, turned) + c.wide + 0.25
		if absf(to.dot(xf.basis.x)) > across or o.held_by == c and o.get_instance_id() > c.get_instance_id():
			continue
		var g := f - c.long - deep
		if g < c.gap:
			c.gap = maxf(g, 0.0)
			c.held_by = o
	if not c.turning:
		var line := CityLayout.ROAD_PITCH - MOUTH - STOP - c.long - c.s   # to the stop line
		if line > -1.0:
			var red := Signals.state(c.to.x, c.to.y, c.from.y == c.to.y)
			var stop := red == Signals.RED or red == Signals.YELLOW and line > c.v * c.v / (2.0 * BRAKE * 0.55) or _give_way(c) or _full(c)
			if stop and line + GAP < c.gap:
				c.gap = maxf(line + GAP, 0.0)
				c.held_by = null
				c.wait = 0.0
	_feel_ahead(c, xf, ahead)

## Turning left across a car that comes the other way: that one goes first.
func _give_way(c: Car) -> bool:
	var d := _dir(c.from, c.to)
	if _dir(c.to, c.after) != -_right(d):
		return false
	var mid := junction(c.to)
	for o in cars:
		if o == c or o.loose or o.to != c.to or _dir(o.from, o.to) != -d or _dir(o.to, o.after) == -_right(-d):
			continue
		if o.v > 1.0 and o.pawn.global_position.distance_to(mid) < 34.0:
			return true
	return false

## No room behind the junction: don't stand on it.
func _full(c: Car) -> bool:
	for o in cars:
		if o != c and not o.loose and not o.turning and o.from == c.to and o.to == c.after and o.s < 9.0 and o.v < 2.0:
			return true
	return false

func _feel_ahead(c: Car, xf: Transform3D, ahead: Vector3) -> void:
	var ring := get_tree().get_first_node_in_group(&"boss_arena") as BossArena
	if ring != null:   # nobody drives into that
		c.gap = minf(c.gap, maxf(ring.gap_to(xf.origin, ahead) - c.long, 0.0))
	var reach := minf(c.gap, 7.0 + c.v * 1.5)
	if reach < 0.3:
		return
	_box.size = Vector3(c.wide * 2.0 + 0.2, 1.2, reach)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	var shift := (c.side_to - c.side) * xf.basis.x   # x is the car's left
	q.transform = Transform3D(xf.basis, xf.origin + ahead * (c.long + reach * 0.5) + shift + Vector3.UP * 0.3)
	q.collision_mask = Layers.PLAYER | Layers.NPC | Layers.VEHICLE | Layers.WORLD_DYNAMIC
	q.exclude = [c.pawn.get_rid()]
	for hit in c.pawn.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var o := hit.collider as Node3D
		if o == null or o is StaticBody3D or o is VehiclePawn and (o as VehiclePawn).cruise >= 0.0:
			continue   # traffic is dealt with above; posts and chairs stand beside the road, never on it
		var p := o as CharacterPawn
		if p != null and p.health != null and p.health.dead:
			continue
		var deep := 0.5
		if o is VehiclePawn:
			deep = lerpf(1.0, 2.3, absf(o.global_basis.z.dot(ahead)))
		var g := maxf(0.0, (o.global_position - xf.origin).dot(ahead) - c.long - deep)
		if g < c.gap:
			c.gap = g
			c.thing = o
			c.held_by = null

## Waiting for somebody: honk, and in the end go round it if the other lane is free.
func _patience(c: Car, away: float, delta: float) -> void:
	c.honk = maxf(0.0, c.honk - delta)
	if c.v < 0.4 and c.thing != null:
		c.wait += delta
	elif c.v > 2.0:
		c.wait = 0.0
	if c.wait > 1.6 and c.honk <= 0.0:
		c.honk = _rng.randf_range(2.5, 6.0)
		if away < 60.0:
			c.pawn.horn.emit()
	if c.turning:
		c.side_to = 0.0
		return
	if c.side_to == 0.0:
		if c.wait > 3.5 and c.thing != null and c.s < _long(c) - 24.0 and _other_lane_free(c):
			c.side_to = LANE * 2.0
			c.wait = 0.0
			c.look = 0.0
			c.v = maxf(c.v, 0.5)
	elif c.s > _long(c) - 14.0 or _lane_free(c):
		c.side_to = 0.0

func _other_lane_free(c: Car) -> bool:
	for o in cars:
		if o != c and o.from == c.to and o.to == c.from and not o.turning and o.pawn.global_position.distance_to(c.pawn.global_position) < 45.0 \
				and (o.pawn.global_position - c.pawn.global_position).dot(c.pawn.global_basis.z) > -6.0:
			return false
	return true

## Back into its own lane as soon as there is room in it.
func _lane_free(c: Car) -> bool:
	if c.side < LANE * 1.6:
		return false
	var way := _on_way(c, c.s)
	var d: Vector3 = way[1]
	_box.size = Vector3(c.wide * 2.0 + 0.3, 1.2, c.long * 2.0 + 9.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	q.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (way[0] as Vector3) + d * 3.0 + Vector3.UP * 0.9)
	q.collision_mask = Layers.PLAYER | Layers.NPC | Layers.VEHICLE
	q.exclude = [c.pawn.get_rid()]
	return c.pawn.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# --- knocks, and the player ---------------------------------------------------------------------

func _rams(c: Car, other: VehiclePawn) -> bool:
	var rel := other.linear_velocity - c.pawn.global_basis.z * c.v
	if rel.length() < 1.5:
		return false
	var to := other.to_local(c.pawn.global_position)
	var push := other.global_basis.inverse() * rel * 0.12
	var turned := absf(other.global_basis.z.dot(c.pawn.global_basis.z))
	return absf(to.z - push.z) < 2.3 + lerpf(c.wide, c.long, turned) and absf(to.x - push.x) < 1.0 + lerpf(c.long, c.wide, turned)

## From here on it is a real car with its own weight.
func _knock(c: Car, v: Vector3) -> void:
	c.loose = true
	c.still = 0.0
	var p := c.pawn
	p.cruise = -1.0
	p.audio.hum(false, 0.0, 0.0)
	p.set_parked(false)
	p.linear_velocity = v
	p.intent.brake = 0.0
	p.horn.emit()

## Stands still after a knock: the driver shakes his head and goes on, if the car stands right.
func _loose(c: Car, delta: float) -> void:
	c.still = c.still + delta if c.pawn.linear_velocity.length() < 0.4 else 0.0
	if c.still < RESUME:
		return
	c.still = 0.0
	if c.turning or c.pawn.global_basis.y.y < 0.97:
		return
	var d := _dir(c.from, c.to)
	var s := (c.pawn.global_position - junction(c.from)).dot(d) - MOUTH
	var off := -(c.pawn.global_position - (_on_way(c, s)[0] as Vector3)).dot(_right(d))
	var by := angle_difference(atan2(d.x, d.z), c.pawn.global_rotation.y)
	if absf(off) > 1.9 or absf(by) > 0.6 or s < 4.0 or s > _long(c) - 22.0:
		return
	c.loose = false
	c.s = s
	c.v = 0.0
	c.side = off
	c.side_to = 0.0
	c.turn_by = by
	_on_rails(c.pawn)

func _on_rails(p: VehiclePawn) -> void:
	p.set_parked(true)
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.cruise = 0.0

## He pulls the door open and takes it. The driver ends up in the street.
func _taken(c: Car) -> void:
	cars.erase(c)
	var p := c.pawn
	var v := p.global_basis.z * maxf(p.cruise, 0.0)
	p.cruise = -1.0
	p.audio.hum(false, 0.0, 0.0)
	p.set_parked(false)
	p.linear_velocity = v
	if car_park != null:
		car_park.own.append(p)
	if c.loose or population == null:
		return
	var at := (p.get_node(^"ExitPassenger") as Node3D).global_position
	var driver := population.spawn_at(Vector3(at.x, 0.05, at.z))
	Sfx.play(driver, "ped_scream" if driver.get_meta(&"female", false) else "ped_yell", at + Vector3.UP * 1.5, 0.0, 0.1)
	(driver.get_node(^"Brain") as PedController).scare(p.global_position, 8.0)

# --- coming and going ---------------------------------------------------------------------------

func _stop_all() -> void:
	for c: Car in cars:
		if is_instance_valid(c.pawn) and c.pawn.driver == null:
			c.pawn.queue_free()
	cars.clear()
	_first = true

func _clear(here: Vector3) -> void:
	for c: Car in cars.duplicate():
		var p := c.pawn.global_position
		if p.distance_to(here) > VANISH or not streamer.is_active(WorldGrid.cell_of(p)) and not _seen(p):
			cars.erase(c)
			c.pawn.queue_free()

func _fill(here: Vector3) -> void:
	var tries := 60 if _first else 6
	while cars.size() < max_cars and tries > 0:
		tries -= 1
		var ang := _rng.randf() * TAU
		var p := here + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(18.0 if _first else APPEAR.x, APPEAR.y)
		var j := Vector2i(roundi((p.x + CityLayout.ROAD_EXTENT) / CityLayout.ROAD_PITCH), roundi((p.z + CityLayout.ROAD_EXTENT) / CityLayout.ROAD_PITCH))
		var step: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][_rng.randi() % 4]
		if not _inside(j) or not _inside(j + step):
			continue
		var c := Car.new()
		c.from = j
		c.to = j + step
		c.s = _rng.randf_range(6.0, CityLayout.ROAD_PITCH - MOUTH * 2.0 - 30.0)
		var way := _on_way(c, c.s)
		var at: Vector3 = way[0]
		var d := at.distance_to(here)
		if d < (18.0 if _first else APPEAR.x) or d > APPEAR.y or not streamer.is_active(WorldGrid.cell_of(at)) or not _first and _seen(at):
			continue
		if _crowded(at):
			continue
		_add(c)

func _crowded(at: Vector3) -> bool:
	if cars.any(func(o: Car) -> bool: return o.pawn.global_position.distance_to(at) < 16.0):
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	_box.size = Vector3(3, 1.2, 3)
	q.shape = _box
	q.transform = Transform3D(Basis(), at + Vector3.UP * 1.2)
	q.collision_mask = Layers.PLAYER | Layers.NPC | Layers.VEHICLE
	return not actors.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Puts a car on its way (`from`, `to` and `s` are set).
func _add(c: Car) -> Car:
	var weights := PackedFloat32Array()
	for k: Array in CityLots.STREET:
		weights.append(k[1])
	var kind: StringName = CityLots.STREET[_rng.rand_weighted(weights)][0]
	c.pawn = CarModel.make(kind, CityLots.PAINTS[_rng.randi() % CityLots.PAINTS.size()])
	var size := CarModel.spec(kind)
	c.long = size.len * 0.5
	c.wide = size.wid * 0.5
	c.after = _choose(c.from, c.to)
	c.v = CRUISE * 0.6
	c.temper = _rng.randf_range(0.82, 1.12)
	var way := _on_way(c, c.s)
	var d: Vector3 = way[1]
	c.pawn.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (way[0] as Vector3) + Vector3.UP * CarModel.GROUND)
	actors.add_child(c.pawn)
	_on_rails(c.pawn)
	cars.append(c)
	return c

func _seen(p: Vector3) -> bool:
	if camera == null or not camera.is_inside_tree():
		return false
	var to := p - camera.global_position
	return to.length() < 130.0 and (-camera.global_basis.z).dot(to.normalized()) > 0.4
