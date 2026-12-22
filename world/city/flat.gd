class_name Flat
extends StaticBody3D
## Cole's flat: two rooms' worth of living in one, on the roof of the house on the corner (the
## lot "flats" of CityLots keeps that roof clear). Built when the game starts; always there, seen
## from the street too. Its window looks over the city.

const ROOF := 21.5                                   ## m, the roof of the house under it
const LOT := Vector2(-3 * CityLayout.ROAD_PITCH - CityLayout.LOT_OFFSET, CityLayout.ROAD_PITCH + CityLayout.LOT_OFFSET)
const ORIGIN := Vector3(LOT.x, ROOF + 0.12, LOT.y - 4.0)
const HALF := Vector2(4.5, 3.5)
const TALL := 2.8
const DOOR := Vector3(3.0, 0, -3.6)                  ## out to the roof terrace and the stairs (Stairwell)
## Where he stands or sits (place, way he looks: 0 = the window, 90 = left of it... in degrees).
const MARKS := {
	&"bed": [Vector3(-2.72, 0, -1.7), -90.0],
	&"window": [Vector3(1.6, 0, 2.35), 180.0],
	&"door": [Vector3(3.0, 0, -2.6), 180.0],
	&"table": [Vector3(0.2, 0, -0.4), 180.0],
}
const CLUES: Array[Vector3] = [Vector3(2.9, 1.15, 3.0), Vector3(-1.6, 1.0, 3.0), Vector3(1.9, 1.0, -3.1)]
const WOOD := Color(0.45, 0.3, 0.19)
const PAPER := Color(0.52, 0.6, 0.5)

var _st := {}                    ## colour -> SurfaceTool

func _ready() -> void:
	name = "Flat"
	position = ORIGIN
	collision_layer = Layers.WORLD_STATIC
	collision_mask = 0
	var w := HALF.x
	var d := HALF.y
	_box(Vector3(0, -0.06, 0), Vector3(w * 2 + 0.4, 0.12, d * 2 + 0.4), Color(0.42, 0.29, 0.19))
	_box(Vector3(0, TALL + 0.1, 0), Vector3(w * 2 + 0.9, 0.2, d * 2 + 0.9), Color(0.3, 0.3, 0.32))
	_box(Vector3(0, TALL - 0.02, 0), Vector3(w * 2, 0.03, d * 2), Color(0.8, 0.78, 0.74), false)
	for s: float in [-1.0, 1.0]:
		_wall(Vector3(s * (w + 0.1), TALL * 0.5, 0), Vector3(0.2, TALL, d * 2 + 0.4))
	# the back wall, with the way out
	_wall(Vector3((DOOR.x - 0.5 - w) * 0.5, TALL * 0.5, -d - 0.1), Vector3(DOOR.x - 0.5 + w, TALL, 0.2))
	_wall(Vector3((DOOR.x + 0.5 + w) * 0.5, TALL * 0.5, -d - 0.1), Vector3(w - DOOR.x - 0.5, TALL, 0.2))
	_wall(Vector3(DOOR.x, (TALL + 2.12) * 0.5, -d - 0.1), Vector3(1.0, TALL - 2.12, 0.2))
	var door := SwingDoor.new()
	door.color = Color(0.35, 0.12, 0.1)
	door.position = DOOR
	add_child(door)
	# the window side: a sill, a strip above, and the glass between
	_wall(Vector3(0, 0.42, d + 0.1), Vector3(w * 2, 0.84, 0.2))
	_wall(Vector3(0, TALL - 0.2, d + 0.1), Vector3(w * 2, 0.4, 0.2))
	for x: float in [-3.9, -0.3, 3.9]:
		_wall(Vector3(x, 1.6, d + 0.1), Vector3(1.2 if absf(x) > 1.0 else 0.16, 1.6, 0.2))
	_solid(Vector3(0, 1.6, d + 0.1), Vector3(w * 2, 1.6, 0.1))
	_box(Vector3(0, 0.87, d - 0.05), Vector3(w * 2 - 0.6, 0.05, 0.42), Color(0.86, 0.85, 0.8), false)
	# the bed, slept in
	_box(Vector3(-3.45, 0.2, -1.7), Vector3(1.75, 0.3, 2.3), WOOD)
	_box(Vector3(-3.45, 0.4, -1.7), Vector3(1.65, 0.13, 2.2), Color(0.88, 0.87, 0.84), false)
	_box(Vector3(-3.6, 0.48, -1.3), Vector3(1.35, 0.09, 1.3), Color(0.24, 0.34, 0.5), false)
	_box(Vector3(-3.95, 0.52, -2.5), Vector3(0.5, 0.14, 0.62), Color.WHITE, false)
	# the kitchen along the right wall, the kettle that still works
	_box(Vector3(4.1, 0.45, 0.4), Vector3(0.75, 0.9, 2.6), Color(0.72, 0.73, 0.7))
	_box(Vector3(4.1, 0.92, 0.4), Vector3(0.8, 0.05, 2.7), Color(0.25, 0.24, 0.23), false)
	_box(Vector3(4.05, 1.03, 0.9), Vector3(0.2, 0.2, 0.2), Color(0.75, 0.2, 0.15), false)
	_box(Vector3(4.3, 1.9, 0.4), Vector3(0.35, 0.65, 2.4), Color(0.72, 0.73, 0.7), false)
	_box(Vector3(4.1, 0.9, -1.45), Vector3(0.72, 1.8, 0.75), Color(0.85, 0.86, 0.87))
	# a table for two, one chair too many jackets
	_box(Vector3(0.2, 0.74, 0.75), Vector3(1.1, 0.05, 0.8), WOOD.lightened(0.15))
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.32, 0.32]:
			_box(Vector3(0.2 + x, 0.36, 0.75 + z), Vector3(0.05, 0.72, 0.05), WOOD, false)
	_box(Vector3(-0.75, 0.45, 0.75), Vector3(0.42, 0.05, 0.42), WOOD, false)
	_box(Vector3(-0.95, 0.75, 0.75), Vector3(0.04, 0.6, 0.42), WOOD, false)
	_box(Vector3(-0.92, 0.8, 0.75), Vector3(0.14, 0.45, 0.5), Color(0.25, 0.27, 0.32), false)
	_box(Vector3(0.05, 0.79, 0.65), Vector3(0.1, 0.1, 0.1), Color(0.9, 0.86, 0.75), false)
	# shelf, books, the photograph
	_box(Vector3(-1.9, 1.5, -3.36), Vector3(1.6, 0.04, 0.26), WOOD)
	for i in 9:
		_box(Vector3(-2.55 + i * 0.13, 1.67, -3.36), Vector3(0.09, 0.24 + 0.05 * (i * 7 % 3), 0.18), Color.from_hsv(fposmod(i * 0.27, 1.0), 0.45, 0.55), false)
	_box(Vector3(-1.6, 1.0, 3.32), Vector3(0.34, 0.26, 0.04), Color(0.2, 0.16, 0.12), false)
	_box(Vector3(-1.6, 1.0, 3.295), Vector3(0.28, 0.2, 0.02), Color(0.6, 0.75, 0.85), false)
	# the plant that is on its way out
	_box(Vector3(2.9, 0.99, 3.28), Vector3(0.2, 0.2, 0.2), Color(0.66, 0.34, 0.22), false)
	for i in 5:
		_box(Vector3(2.9 + sin(i * 2.1) * 0.11, 1.17 - 0.02 * i, 3.28 + cos(i * 2.1) * 0.08), Vector3(0.05, 0.22, 0.05), Color(0.45, 0.45, 0.16), false)
	# what is only to look at above, and still in his way
	var small := SmallSolids.new()
	small.add(Vector3(-0.75, 0.24, 0.75), Vector3(0.42, 0.48, 0.42))
	small.add(Vector3(-0.91, 0.78, 0.75), Vector3(0.16, 0.56, 0.5))
	small.add(Vector3(0.2, 0.36, 0.75), Vector3(0.95, 0.72, 0.7))
	small.add(Vector3(-3.45, 0.26, -1.7), Vector3(1.65, 0.52, 2.2))
	small.add(Vector3(0, 0.95, d - 0.05), Vector3(w * 2 - 0.6, 0.2, 0.42))
	small.add(Vector3(4.3, 1.9, 0.4), Vector3(0.35, 0.65, 2.4))
	add_child(small)
	# rug, lamp, posters, the door and Lena's coat on the hook
	_box(Vector3(0.0, 0.01, -0.6), Vector3(2.8, 0.02, 1.9), Color(0.5, 0.2, 0.18), false)
	_box(Vector3(-0.2, 1.75, -3.47), Vector3(0.7, 1.0, 0.03), Color(0.82, 0.55, 0.2), false)
	_box(Vector3(-0.2, 1.85, -3.45), Vector3(0.4, 0.4, 0.02), Color(0.12, 0.15, 0.25), false)
	_box(Vector3(2.12, 1.32, -3.38), Vector3(0.42, 0.95, 0.12), Color(0.78, 0.62, 0.2), false)
	_box(Vector3(1.72, 0.95, -3.4), Vector3(0.06, 0.8, 0.06), Color(0.06, 0.06, 0.07), false)
	for c: Color in _st:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.9
		var mi := MeshInstance3D.new()
		mi.mesh = (_st[c] as SurfaceTool).commit()
		mi.material_override = mat
		add_child(mi)
	_st.clear()
	for at: Vector3 in [Vector3(-1.2, 2.45, 0.2), Vector3(3.2, 2.3, 0.3)]:
		var l := OmniLight3D.new()
		l.position = at
		l.omni_range = 6.5
		l.light_energy = 0.75
		l.light_color = Color(1.0, 0.87, 0.7)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 25.0
		l.distance_fade_length = 10.0
		add_child(l)

func _wall(c: Vector3, size: Vector3) -> void:
	_box(c, size, PAPER)

func _box(c: Vector3, size: Vector3, color: Color, solid := true) -> void:
	if not _st.has(color):
		_st[color] = SurfaceTool.new()
		_st[color].begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := BoxMesh.new()
	b.size = size
	(_st[color] as SurfaceTool).append_from(b, 0, Transform3D(Basis(), c))
	if solid:
		_solid(c, size)

func _solid(c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = c
	add_child(cs)

## World place and yaw of a mark.
static func mark(id: StringName) -> Array:
	return [ORIGIN + (MARKS[id][0] as Vector3), deg_to_rad(MARKS[id][1])]

static func inside(p: Vector3) -> bool:
	return absf(p.x - ORIGIN.x) < HALF.x + 0.3 and absf(p.z - ORIGIN.z) < HALF.y + 0.3 and absf(p.y - ORIGIN.y) < 3.0
