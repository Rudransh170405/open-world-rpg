class_name CityBits
extends Node3D
## What the baked city can't hold: the seats of the swings, which move, and the light in the rooms
## that are open to the street (Rooms). Only what is near him exists.

const SEE := 70.0                ## m, a swing is there from here
const LIT := 34.0                ## m, a room is lit from here
const LAMPS := 5
const ROPE := 0.46               ## m, the seat hangs this high over the ground

var focus: Callable              ## -> Vector3
var _bars: Array[Vector3] = []
var _rooms: Array[Dictionary] = []
var _swings := {}                ## bar -> Swing
var _lamps: Array[OmniLight3D] = []
var _tick := 0.0

func _ready() -> void:
	for v in CityLots.everywhere():
		_bars.append_array(v.swings)
		_rooms.append_array(v.rooms)
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.84, 0.62)
		l.omni_range = 9.0
		l.visible = false
		add_child(l)
		_lamps.append(l)

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	var here: Vector3 = focus.call()
	for b in _bars:
		var near := b.distance_to(here) < SEE
		if near and not _swings.has(b):
			var s := Swing.new()
			s.name = "Swing"
			add_child(s)
			s.hang(b)
			_swings[b] = s
		elif not near and _swings.has(b):
			_swings[b].queue_free()
			_swings.erase(b)
	var close: Array = _rooms.filter(func(r: Dictionary) -> bool: return r.pos.distance_to(here) < LIT)
	close.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_squared_to(here) < b.pos.distance_squared_to(here))
	for i in LAMPS:
		_lamps[i].visible = i < close.size()
		if i < close.size():
			_lamps[i].global_position = close[i].pos
			_lamps[i].light_energy = 1.6 * (1.0 - smoothstep(LIT * 0.6, LIT, (close[i].pos as Vector3).distance_to(here)))

func swing_at(bar: Vector3) -> Swing:
	return _swings.get(bar)

class Swing extends Node3D:
	var angle := 0.0
	var long := 2.0
	var _solid := SmallSolids.new()

	func hang(bar: Vector3) -> void:
		global_position = bar
		long = bar.y - ROPE
		_part(Vector3(0, -long, 0), Vector3(0.6, 0.05, 0.28), Venues.WOOD.darkened(0.3))
		for x: float in [-0.25, 0.25]:
			_part(Vector3(x, -long * 0.5, 0), Vector3(0.024, long, 0.024), Venues.STEEL)
		_solid.add(Vector3(0, -long, 0), Vector3(0.6, 0.12, 0.28))
		add_child(_solid)

	## Somebody sits on it: it doesn't push him off.
	func taken(on: bool) -> void:
		_solid.collision_layer = 0 if on else Layers.WORLD_DYNAMIC

	func _part(at: Vector3, size: Vector3, c: Color) -> void:
		var m := BoxMesh.new()
		m.size = size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		m.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = at
		add_child(mi)

	func set_angle(a: float) -> void:   ## forward (towards `ahead`) is positive
		angle = a
		rotation.x = -a

	## Where the seat is now, in the world.
	func seat() -> Vector3:
		return to_global(Vector3(0, -long, 0))
