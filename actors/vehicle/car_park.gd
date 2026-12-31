class_name CarPark
extends Node
## The parked cars around the player, every one of them drivable. Cars appear at their spots
## (CarSpots) out of sight, stand frozen until somebody comes near, and are taken away again far
## behind him. A car he has driven stays where he left it until he is a long way off.

const NEAR := 26.0           ## m: closer cars are live physics bodies
const APPEAR := 135.0
const VANISH := 165.0
const FORGET := 380.0        ## m: a car he drove
const PER_TICK := 2

@export var max_cars := 22

var actors: Node3D
var focus: Callable          ## -> Node3D, what the player controls
var camera: Camera3D
var streamer: WorldStreamer
var own: Array[VehiclePawn] = []   ## cars that don't belong to a spot (the player's first one)
var cars := {}               ## spot index -> VehiclePawn
var kept := {}              ## spot index -> true: kept free (his own place, Garage)
var _moved := {}             ## spot index -> true: he took this one (the spot stays empty)
var _tick := 0.0
var _first := true
var _was := Vector3.INF

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not focus.is_valid():
		return
	_tick = 0.3
	var me := focus.call() as Node3D
	if me == null:
		return
	var here := me.global_position
	if here.distance_to(_was) > 60.0:   # a jump across the city: the street is as it was before he came
		_first = true
	_was = here
	_update(here, me)
	_fill(here)
	_first = false

func _update(here: Vector3, me: Node3D) -> void:
	var fast := me is VehiclePawn
	for k: int in cars.keys():
		var car := cars[k] as VehiclePawn
		if not is_instance_valid(car):
			cars.erase(k)
			continue
		var d := car.global_position.distance_to(here)
		var spot: Dictionary = CarSpots.all()[k]
		if car.driver != null:
			_moved[k] = true
		if d > (FORGET if _moved.has(k) else VANISH) and car.driver == null:
			_moved.erase(k)
			cars.erase(k)
			car.queue_free()
			continue
		_wake(car, d, fast)
		if d > NEAR * 2.0 and not _moved.has(k) and car.global_position.distance_to(spot.pos) > 2.5:
			_moved[k] = true   # knocked away: it stays there
	for car: Variant in own.duplicate():
		if not is_instance_valid(car):
			own.erase(car)
			continue
		var d := (car as VehiclePawn).global_position.distance_to(here)
		if d > FORGET and car.driver == null and own.find(car) > 0:   # taken from the traffic; the first one is his
			own.erase(car)
			car.queue_free()
			continue
		_wake(car, d, fast)

## A driven car needs the ones ahead awake earlier, so they give way when he hits them.
func _wake(car: VehiclePawn, d: float, fast: bool) -> void:
	var far := car.driver == null and d > NEAR * (2.2 if fast else 1.0) and car.linear_velocity.length() < 0.4
	if car.freeze != far:
		car.set_parked(far)

func _fill(here: Vector3) -> void:
	var room := max_cars - cars.size()
	var open: Array = []
	var spots := CarSpots.all()
	for i in spots.size():
		if cars.has(i) or kept.has(i):
			continue
		var p: Vector3 = spots[i].pos
		if absf(p.x - here.x) > APPEAR or absf(p.z - here.z) > APPEAR:
			continue
		var d := p.distance_to(here)
		if d < APPEAR and streamer.is_active(WorldGrid.cell_of(p)) and (_first or not _seen(p)):
			open.append([d, i])
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if open.is_empty():
		return
	if room <= 0 and not _first:   # he has moved on: the furthest car makes way for one close by
		_release(here, open[0][0] + 25.0)
		return
	for row: Array in open.slice(0, mini(room, max_cars if _first else PER_TICK)):
		_park(row[1], row[0])

func _release(here: Vector3, beyond: float) -> void:
	var gone := -1
	for k: int in cars:
		var car := cars[k] as VehiclePawn
		var d := car.global_position.distance_to(here)
		if d > beyond and not _moved.has(k) and car.driver == null and not _seen(car.global_position):
			beyond = d
			gone = k
	if gone >= 0:
		(cars[gone] as Node).queue_free()
		cars.erase(gone)

func _park(i: int, d: float) -> void:
	var s: Dictionary = CarSpots.all()[i]
	var car := CarModel.make(s.kind, s.paint)
	car.name = "Car%d" % i
	car.position = (s.pos as Vector3) + Vector3.UP * CarModel.GROUND
	car.rotation.y = s.yaw
	actors.add_child(car)
	car.set_parked(d > NEAR)
	cars[i] = car

## On screen and close enough to notice it appear.
func _seen(p: Vector3) -> bool:
	if camera == null or not camera.is_inside_tree():
		return false
	var to := p - camera.global_position
	return to.length() < 110.0 and (-camera.global_basis.z).dot(to.normalized()) > 0.45
