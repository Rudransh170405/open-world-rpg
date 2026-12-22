class_name Stairwell
extends StaticBody3D
## The way from Cole's flat to the street: over the roof terrace, through the stairs' little house,
## down twelve flights past everybody's bicycles, and out of the front door. All of it is really
## there and walked. CityLots leaves the staircase its room in the house; Flat stands on the roof.
## Built when the game starts, in the frame of the lot (+z = the street).

const LEFT := 7.0                ## the hole in the house, from the lot's middle
const RIGHT := 11.6
const BACK := 1.4
const FRONT := 9.0
const FLIGHTS := 12
const RISE := Flat.ROOF / FLIGHTS
const RUN_BACK := 3.7            ## the flights run between these two landings
const RUN_FRONT := 6.7
const LANES := [8.2, 10.4]       ## x of the flights that go to the back, and to the front
const LANE := 2.1
const DOOR_X := 9.3
const HOUSE := Vector2(18.66, 13.0)   ## half the roof
const TOP := Flat.ROOF + 2.7

const CREAM := Color(0.83, 0.79, 0.68)
const GREEN := Color(0.27, 0.4, 0.34)
const STONE := Color(0.56, 0.54, 0.5)
const STEP := Color(0.47, 0.45, 0.42)
const PLASTER := Color(0.7, 0.62, 0.52)
const IRON := Color(0.16, 0.17, 0.18)

## The way down as points to walk (tests, and anybody who follows him), in the world.
static func way_down() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(3.0, 21.6, -9.0), Vector3(5.8, 21.5, -9.0), Vector3(5.8, 21.5, 7.85), Vector3(8.2, 21.5, 7.85)]
	for i in range(FLIGHTS - 1, -1, -1):
		var x: float = LANES[i % 2]
		var from_front := i % 2 == 1   # going down: the odd ones begin at the front landing
		var a := RUN_FRONT + 1.1 if from_front else RUN_BACK - 1.1
		var b := RUN_BACK - 1.1 if from_front else RUN_FRONT + 1.1
		out.append(Vector3(x, (i + 1) * RISE, a))
		out.append(Vector3(x, i * RISE, b))
	out.append(Vector3(DOOR_X, 0, 7.9))
	out.append(Vector3(DOOR_X, 0, 10.6))
	for i in out.size():
		out[i] += Vector3(Flat.LOT.x, 0, Flat.LOT.y)
	return out

## In front of the house door.
static func doorstep() -> Vector3:
	return Vector3(Flat.LOT.x + 7.6, 0, Flat.LOT.y + 11.6)

static func inside(p: Vector3) -> bool:
	var q := p - Vector3(Flat.LOT.x, 0, Flat.LOT.y)
	return q.x > LEFT and q.x < RIGHT and q.z > BACK and q.z < FRONT and q.y < TOP

var _st := {}
var _small := SmallSolids.new()

func _ready() -> void:
	name = "Stairwell"
	position = Vector3(Flat.LOT.x, 0, Flat.LOT.y)
	collision_layer = Layers.WORLD_STATIC
	collision_mask = 0
	add_child(_small)
	_walls()
	_stairs()
	_terrace()
	for k: int in [1, 3, 5]:   # under the landings
		_lamp(Vector3(DOOR_X, k * RISE * 2.0 - 0.52, 7.8))
		_lamp(Vector3(DOOR_X, (k * 2 + 1) * RISE - 0.52, 2.6))
	_lamp(Vector3(DOOR_X, TOP - 0.4, 6.5))
	_commit()
	_door(Vector3(DOOR_X, 0, FRONT + 0.02), 0.0, Color(0.35, 0.12, 0.1))
	_door(Vector3(LEFT - 0.02, Flat.ROOF, 7.85), PI * 0.5, Color(0.2, 0.3, 0.34))
	for k in FLIGHTS / 2 + 1:
		_words("%d" % k if k > 0 else "MIND THE STEP", Vector3(LEFT + 0.12, k * RISE * 2.0 + 1.9, 6.2 if k > 0 else 4.4), PI * 0.5, 0.5 if k > 0 else 0.16)
	_words("14", Vector3(DOOR_X + 0.95, 2.0, FRONT + 0.1), 0.0, 0.32)

func _walls() -> void:
	var mid := (LEFT + RIGHT) * 0.5
	var wide := RIGHT - LEFT
	var deep := FRONT - BACK
	for part: Array in [[0.0, 1.2, GREEN], [1.2, TOP, CREAM]]:   # a green dado at the bottom
		var h: float = part[1] - part[0]
		var y: float = (part[1] + part[0]) * 0.5
		_box(Vector3(RIGHT - 0.04, y, (BACK + FRONT) * 0.5), Vector3(0.08, h, deep), part[2])
		_box(Vector3(mid, y, BACK + 0.04), Vector3(wide, h, 0.08), part[2])
	# the left wall lets him out onto the roof
	_box(Vector3(LEFT + 0.04, Flat.ROOF * 0.5, (BACK + FRONT) * 0.5), Vector3(0.08, Flat.ROOF, deep), CREAM)
	var up := TOP - Flat.ROOF
	_box(Vector3(LEFT + 0.04, Flat.ROOF + up * 0.5, (BACK + 7.35) * 0.5), Vector3(0.08, up, 7.35 - BACK), CREAM)
	_box(Vector3(LEFT + 0.04, Flat.ROOF + up * 0.5, (FRONT + 8.35) * 0.5), Vector3(0.08, up, FRONT - 8.35), CREAM)
	_box(Vector3(LEFT + 0.04, Flat.ROOF + (up + 2.1) * 0.5, 7.85), Vector3(0.08, up - 2.1, 1.0), CREAM)
	# the outside of the little house on the roof
	var o := PLASTER
	_box(Vector3(RIGHT + 0.06, Flat.ROOF + up * 0.5, (BACK + FRONT) * 0.5), Vector3(0.12, up, deep), o)
	_box(Vector3(mid, Flat.ROOF + up * 0.5, BACK - 0.06), Vector3(wide, up, 0.12), o)
	_box(Vector3(LEFT - 0.06, Flat.ROOF + up * 0.5, (BACK + 7.35) * 0.5), Vector3(0.12, up, 7.35 - BACK), o)
	_box(Vector3(LEFT - 0.06, Flat.ROOF + up * 0.5, (FRONT + 8.35) * 0.5), Vector3(0.12, up, FRONT - 8.35), o)
	_box(Vector3(LEFT - 0.06, Flat.ROOF + (up + 2.1) * 0.5, 7.85), Vector3(0.12, up - 2.1, 1.0), o)
	_box(Vector3(mid, TOP + 0.08, (BACK + FRONT) * 0.5), Vector3(wide + 0.5, 0.16, deep + 0.5), IRON)
	# the front: the house door, and a window on every landing
	for s: float in [-1.0, 1.0]:
		_box(Vector3(mid + s * (wide * 0.5 + 0.5) * 0.5, TOP * 0.5, FRONT - 0.06), Vector3(wide * 0.5 - 0.5, TOP, 0.16), o)
	var y0 := 2.1
	for k in range(1, FLIGHTS / 2 + 1):
		var sill := k * RISE * 2.0 + 0.95
		_box(Vector3(mid, (y0 + sill) * 0.5, FRONT - 0.06), Vector3(1.0, sill - y0, 0.16), o)
		_solid(Vector3(mid, sill + 0.65, FRONT - 0.06), Vector3(1.0, 1.3, 0.1))
		_box(Vector3(mid, sill + 0.02, FRONT + 0.02), Vector3(1.2, 0.06, 0.34), STONE, false)
		_box(Vector3(mid, sill + 0.65, FRONT - 0.06), Vector3(0.05, 1.3, 0.05), IRON, false)
		y0 = sill + 1.3
	_box(Vector3(mid, (y0 + TOP) * 0.5, FRONT - 0.06), Vector3(1.0, TOP - y0, 0.16), o)
	_box(Vector3(mid, 2.25, FRONT + 0.4), Vector3(1.8, 0.1, 0.9), IRON, false)   # a roof over the door

func _stairs() -> void:
	var mid := (LEFT + RIGHT) * 0.5
	var wide := RIGHT - LEFT
	_box(Vector3(mid, 0.03, (BACK + FRONT) * 0.5), Vector3(wide, 0.06, FRONT - BACK), Color(0.38, 0.34, 0.3))
	for i in FLIGHTS:
		var y := i * RISE
		var back := i % 2 == 0   # going up, the even ones go to the back
		var x: float = LANES[i % 2]
		var z0 := RUN_FRONT if back else RUN_BACK
		var z1 := RUN_BACK if back else RUN_FRONT
		# the landing it leads to
		var lz := (BACK + RUN_BACK) * 0.5 if back else (FRONT + RUN_FRONT) * 0.5
		var ld := RUN_BACK - BACK if back else FRONT - RUN_FRONT
		_box(Vector3(mid, y + RISE - 0.09, lz), Vector3(wide, 0.18, ld), STONE)
		# steps to look at, a slope to walk on
		var n := 10
		for k in n:
			var top := y + RISE * (k + 1) / n
			_box(Vector3(x, top - 0.13, lerpf(z0, z1, (k + 0.5) / n)), Vector3(LANE, 0.26, 3.0 / n + 0.03), STEP if k % 2 == 0 else STEP.darkened(0.05), false)
		var a := Vector3(x, y, z0)
		var b := Vector3(x, y + RISE, z1)
		_slope(a, b, LANE, 0.2, -0.1 + 0.04)
		# the banister between the lanes
		var rail := Vector3(mid - x, 0, 0)
		_slope(a + rail, b + rail, 0.06, 1.0, 0.5)
		_bar(a + rail + Vector3.UP * 0.98, b + rail + Vector3.UP * 0.98, 0.07, Color(0.42, 0.27, 0.16))
		for k in 7:
			var p := a.lerp(b, (k + 0.5) / 7.0) + rail
			_box(p + Vector3.UP * 0.5, Vector3(0.025, 0.95, 0.025), IRON, false)
	# on top nothing leads further up: a rail keeps him from the drop
	_box(Vector3(LANES[0], Flat.ROOF + 0.98, RUN_FRONT), Vector3(LANE + 0.1, 0.07, 0.07), Color(0.42, 0.27, 0.16), false)
	_solid(Vector3(LANES[0], Flat.ROOF + 0.5, RUN_FRONT), Vector3(LANE + 0.1, 1.0, 0.08))
	for k in 8:
		_box(Vector3(LANES[0] - 0.95 + k * 0.27, Flat.ROOF + 0.48, RUN_FRONT), Vector3(0.025, 0.95, 0.025), IRON, false)
	# letter boxes, a bicycle nobody has moved for years, plants, mats, somebody's shoes
	for k in 10:
		_box(Vector3(RIGHT - 0.14, 1.35 + 0.3 * (k / 5), 7.2 + 0.32 * (k % 5)), Vector3(0.14, 0.26, 0.29), Color(0.5, 0.52, 0.54) if k != 7 else Color(0.75, 0.6, 0.2), false)
		_box(Vector3(RIGHT - 0.22, 1.4 + 0.3 * (k / 5), 7.2 + 0.32 * (k % 5)), Vector3(0.02, 0.03, 0.2), IRON, false)
	_small.add(Vector3(RIGHT - 0.15, 1.5, 7.84), Vector3(0.16, 0.6, 1.6))
	_small.add(Vector3(11.2, 0.5, 5.15), Vector3(0.14, 1.0, 1.8))
	for z: float in [4.6, 5.7]:
		_wheel(Vector3(11.2, 0.4, z))
	_bar(Vector3(11.2, 0.4, 4.6), Vector3(11.2, 0.85, 5.0), 0.04, Color(0.15, 0.4, 0.5))
	_bar(Vector3(11.2, 0.85, 5.0), Vector3(11.2, 0.8, 5.55), 0.04, Color(0.15, 0.4, 0.5))
	_bar(Vector3(11.2, 0.4, 5.05), Vector3(11.2, 0.8, 5.55), 0.04, Color(0.15, 0.4, 0.5))
	_bar(Vector3(11.2, 0.4, 5.7), Vector3(11.2, 1.0, 5.5), 0.04, Color(0.15, 0.4, 0.5))
	_box(Vector3(11.2, 0.93, 4.95), Vector3(0.12, 0.06, 0.24), IRON, false)
	for k in range(1, FLIGHTS / 2):   # the neighbours' doors, on the landings at the back
		var y := (k * 2 - 1) * RISE
		var c: Color = [Color(0.3, 0.2, 0.14), Color(0.18, 0.28, 0.4), Color(0.42, 0.34, 0.16), Color(0.25, 0.35, 0.25)][k % 4]
		for x: float in [LEFT + 1.1, RIGHT - 1.1]:
			_box(Vector3(x, y + 1.02, BACK + 0.1), Vector3(0.95, 2.04, 0.06), c if x < mid else c.lightened(0.12), false)
			_box(Vector3(x + 0.36, y + 1.0, BACK + 0.15), Vector3(0.05, 0.05, 0.06), Color(0.8, 0.7, 0.35), false)
			_box(Vector3(x, y + 0.012, BACK + 0.45), Vector3(0.8, 0.024, 0.45), [Color(0.45, 0.2, 0.16), Color(0.3, 0.32, 0.2)][k % 2], false)
		if k % 2 == 0:
			_plant(Vector3(mid, y, BACK + 0.35), 0.9)
		else:
			for s: float in [0.0, 0.12]:
				_box(Vector3(RIGHT - 1.7 - s, y + 0.05, BACK + 0.3), Vector3(0.09, 0.1, 0.26), Color(0.5, 0.15, 0.12), false)
	for k in range(1, FLIGHTS / 2 + 1):
		_plant(Vector3(RIGHT - 0.4, k * RISE * 2.0, FRONT - 0.45), 0.6 + 0.12 * (k % 3))

## The roof he shares with the pigeons: a wall round it, a table for the evening, the washing.
func _terrace() -> void:
	var r := Flat.ROOF
	var c := PLASTER.darkened(0.1)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * (HOUSE.x - 0.12), r + 0.5, -4), Vector3(0.24, 1.0, HOUSE.y * 2), c)
	_box(Vector3(0, r + 0.5, -4 - HOUSE.y + 0.12), Vector3(HOUSE.x * 2, 1.0, 0.24), c)
	_box(Vector3((LEFT - HOUSE.x) * 0.5, r + 0.5, FRONT - 0.12), Vector3(LEFT + HOUSE.x, 1.0, 0.24), c)
	_box(Vector3((RIGHT + HOUSE.x) * 0.5, r + 0.5, FRONT - 0.12), Vector3(HOUSE.x - RIGHT, 1.0, 0.24), c)
	# the path from his door to the stairs, in old boards
	for k in 6:
		_box(Vector3(5.8, r + 0.02, -8.4 + k * 2.9), Vector3(1.3, 0.04, 2.7), Color(0.5, 0.38, 0.26), false)
	_box(Vector3(4.1, r + 0.02, -9.0), Vector3(2.2, 0.04, 1.3), Color(0.5, 0.38, 0.26), false)
	# two chairs and a crate, looking out over the city
	for z: float in CHAIRS:
		_small.add(Vector3(-9.0, r + 0.22, z), Vector3(0.46, 0.44, 0.46))
		_small.add(Vector3(-9.24, r + 0.72, z), Vector3(0.05, 0.5, 0.48))
		_box(Vector3(-9.0, r + 0.44, z), Vector3(0.48, 0.05, 0.48), Color(0.75, 0.4, 0.2), false)
		_box(Vector3(-9.24, r + 0.72, z), Vector3(0.04, 0.5, 0.48), Color(0.75, 0.4, 0.2), false)
		for a: float in [-0.2, 0.2]:
			for b: float in [-0.2, 0.2]:
				_box(Vector3(-9.0 + a, r + 0.21, z + b), Vector3(0.03, 0.42, 0.03), IRON, false)
	_box(Vector3(-9.0, r + 0.22, (CHAIRS[0] + CHAIRS[1]) * 0.5), Vector3(0.5, 0.44, 0.5), Color(0.5, 0.36, 0.22))
	# the washing line
	for x: float in [-16.0, -10.5]:
		_box(Vector3(x, r + 1.05, -13.0), Vector3(0.07, 2.1, 0.07), IRON)
	_box(Vector3(-13.25, r + 2.05, -13.0), Vector3(5.5, 0.015, 0.015), Color(0.85, 0.85, 0.85), false)
	for k in 5:
		_box(Vector3(-15.3 + k * 1.0, r + 1.62, -13.0), Vector3(0.62, 0.85 - 0.15 * (k % 2), 0.02), [Color(0.85, 0.86, 0.88), Color(0.3, 0.4, 0.6), Color(0.75, 0.3, 0.25), Color(0.85, 0.75, 0.4), Color(0.4, 0.55, 0.45)][k], false)
	_small.add(Vector3(-13.3, r + 1.62, -13.0), Vector3(4.6, 0.85, 0.06))
	_small.add(Vector3(15.5, r + 0.6, -14.0), Vector3(1.5, 1.2, 1.5))
	# a water tank, an air unit, tubs with something green
	for a: float in [-0.7, 0.7]:
		for b: float in [-0.7, 0.7]:
			_box(Vector3(15.5 + a, r + 0.6, -14.0 + b), Vector3(0.1, 1.2, 0.1), IRON, false)
	_box(Vector3(15.5, r + 2.0, -14.0), Vector3(2.0, 1.7, 2.0), Color(0.42, 0.3, 0.2))
	_box(Vector3(14.5, r + 0.5, 3.0), Vector3(1.6, 1.0, 1.2), Color(0.62, 0.64, 0.66))
	for p: Vector3 in [Vector3(5.3, r, 8.3), Vector3(1.2, r, -8.2), Vector3(-7.6, r, 7.9), Vector3(-10.6, r, 7.9), Vector3(6.7, r, -15.8)]:
		_plant(p, 1.1)

const CHAIRS := [4.2, 5.7]

## The chairs on the roof, for whoever wants to sit: [place, yaw].
static func chairs() -> Array:
	var out := []
	for z: float in CHAIRS:
		out.append([Vector3(Flat.LOT.x - 8.98, Flat.ROOF, Flat.LOT.y + z), -PI * 0.5])
	return out

# --- building ------------------------------------------------------------------------------------------

func _surface(c: Color) -> SurfaceTool:
	if not _st.has(c):
		_st[c] = SurfaceTool.new()
		_st[c].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _st[c]

func _box(c: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var b := BoxMesh.new()
	b.size = size
	_surface(color).append_from(b, 0, Transform3D(Basis(), c))
	if solid:
		_solid(c, size)

func _solid(c: Vector3, size: Vector3, basis_ := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.transform = Transform3D(basis_, c)
	add_child(cs)

static func _along(a: Vector3, b: Vector3) -> Basis:
	return Basis.looking_at((b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)

## An unseen slab from a to b, `up` above the line between them.
func _slope(a: Vector3, b: Vector3, wide: float, thick: float, up: float) -> void:
	_solid((a + b) * 0.5 + Vector3.UP * up, Vector3(wide, thick, a.distance_to(b) + 0.06), _along(a, b))

func _bar(a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(thick, thick, a.distance_to(b))
	_surface(color).append_from(m, 0, Transform3D(_along(a, b), (a + b) * 0.5))

func _wheel(at: Vector3) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.31
	t.outer_radius = 0.35
	t.rings = 20
	t.ring_segments = 6
	_surface(IRON).append_from(t, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), at))

func _plant(at: Vector3, high: float) -> void:
	_small.add(at + Vector3(0, high * 0.45, 0), Vector3(0.3, high * 0.9, 0.3))
	_box(at + Vector3(0, 0.14, 0), Vector3(0.3, 0.28, 0.3), Color(0.62, 0.33, 0.22), false)
	for k in 7:
		var a := k * 2.4
		var m := BoxMesh.new()
		m.size = Vector3(0.09, high * 0.7, 0.03)
		_surface(Color(0.2, 0.4, 0.16)).append_from(m, 0, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.32), at + Vector3(sin(a) * 0.1, 0.25 + high * 0.33, cos(a) * 0.1)))

func _lamp(at: Vector3) -> void:
	_box(at + Vector3(0, 0.3, 0), Vector3(0.3, 0.06, 0.3), Color(1.0, 0.95, 0.82), false)
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = 6.5
	l.light_energy = 0.9
	l.light_color = Color(1.0, 0.88, 0.7)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 25.0
	l.distance_fade_length = 10.0
	add_child(l)

func _door(at: Vector3, yaw: float, c: Color) -> void:
	var d := SwingDoor.new()
	d.color = c
	d.position = at
	d.rotation.y = yaw
	add_child(d)

func _words(t: String, at: Vector3, yaw: float, high: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = high / 64.0
	l.modulate = Color(0.2, 0.22, 0.2)
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 40.0
	add_child(l)

func _commit() -> void:
	for c: Color in _st:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.9
		var mi := MeshInstance3D.new()
		mi.mesh = (_st[c] as SurfaceTool).commit()
		mi.material_override = mat
		add_child(mi)
	_st.clear()
