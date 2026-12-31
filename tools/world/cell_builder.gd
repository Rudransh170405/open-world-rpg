class_name CellBuilder
extends SceneTree
## What the two world builders share (build_city_core.gd: the city's cells; build_land.gd: all the
## others): the meshes and bodies of a cell from the shapes of its places, the country roads and
## bridges, and the cell's HLOD.

const DETAIL_RANGE := 270.0       # m from the middle of a quarter cell to where its details go
const WIDE := 300.0               # m²: grounds bigger than this are seen from afar as well
const ASPHALT := Color(0.18, 0.18, 0.2)
var _mat_shadow: ShaderMaterial
var _mat_building: ShaderMaterial
var _mat_road: ShaderMaterial
var _by_cell := {}   # cell -> the places that have something in it

func _materials() -> void:
	_mat_shadow = _material("res://world/city/materials/surface.tres", ["asphalt", "asphalt_n", "meadow", "paving", "paving_n", "plaster"], {planks = "res://assets/scans/planks.webp"})
	_mat_building = _material("res://world/city/materials/building.tres", ["plaster", "plaster_n", "brick", "brick_n"])
	_mat_road = _material("res://world/land/materials/road.tres", ["asphalt", "asphalt_n"], {earth = "res://assets/ground/dirt.webp", earth_n = "res://assets/ground/dirt_n.webp"})

## A material of the world, one file that every cell shares: its shader has the same name.
func _material(path: String, textures: Array, more := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path.replace(".tres", ".gdshader"))
	for t: String in textures:
		m.set_shader_parameter(t, load("res://assets/ground/%s.webp" % t))
	for t: String in more:
		m.set_shader_parameter(t, load(more[t]))
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--cells")):
		BuildKit.save(m, path)
	return ResourceLoader.load(path)

## Paint on the streets (the city has some).
func _plan_paint(_c: Vector2i) -> Array:
	return []

# --- country roads ----------------------------------------------------------------------------------

const RAIL := Color(0.62, 0.63, 0.64)
const DECK := Color(0.5, 0.49, 0.47)

## The pieces of the roads out of the city that lie in this cell, as ribbons on the ground, and
## the bridges. `far`: the simple form for the HLOD.
func _add_land_roads(parent: Node3D, c: Vector2i, far: bool) -> void:
	var o := WorldGrid.cell_origin(c)
	var box := Rect2(o.x, o.z, WorldGrid.CELL_SIZE, WorldGrid.CELL_SIZE)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var bridge := false
	var body: StaticBody3D = null
	var rank := 0
	for id: StringName in Land.ROADS:
		rank += 1
		var line := Land.line(id)
		var y := Land.heights(id)
		var n := line.size()
		var closed: bool = Land.ROADS[id][1]
		var kind: int = Land.ROADS[id][0]
		var lift := 0.075 if rank == 1 else 0.045 + 0.0012 * rank
		var half := Land.width(id) * 0.5
		var step := 2 if far else 1
		for i in range(0, n - 1, step):
			var j := mini(i + step, n - 1)
			if not box.has_point(line[i]):
				continue
			any = true
			var p := [_road_point(line, y, i, closed, o, lift), _road_point(line, y, j, closed, o, lift)]
			var q: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for e in 2:
				for s: float in [-half, half]:
					q.append(p[e][0] + p[e][1] * s)
					uv.append(Vector2(s, (i if e == 0 else j) * Land.PITCH))
			for k: int in [0, 3, 1, 0, 2, 3]:
				st.set_color(Color(kind * 0.5, 0, 0))
				st.set_uv(uv[k])
				st.set_normal(Vector3.UP)
				st.add_vertex(q[k])
			var over: bool = Land.data().bridges[id].any(func(sp: Vector2i) -> bool: return i >= sp.x and i < sp.y)
			if not over:
				continue
			bridge = true
			var wide := half + 0.7
			_bar(rails, p[0][0] - Vector3(0, 0.55 + lift, 0), p[1][0] - Vector3(0, 0.55 + lift, 0), Vector2(wide * 2.0, 1.0), DECK)
			for s: float in [-1.0, 1.0]:
				var a: Vector3 = p[0][0] + p[0][1] * s * (wide - 0.2)
				var b: Vector3 = p[1][0] + p[1][1] * s * (wide - 0.2)
				_bar(rails, a + Vector3(0, 0.2, 0), b + Vector3(0, 0.2, 0), Vector2(0.4, 0.5), DECK)
				if not far:
					_bar(rails, a + Vector3(0, 1.0, 0), b + Vector3(0, 1.0, 0), Vector2(0.09, 0.12), RAIL)
					_bar(rails, a, a + Vector3(0, 1.0, 0), Vector2(0.08, 0.08), RAIL)
			if i % 4 == 0:   # piers
				var foot: Vector3 = p[0][0]
				_bar(rails, foot - Vector3(0, 1.0, 0), Vector3(foot.x, Land.WATER - 9.0, foot.z), Vector2(half * 1.3, 1.1), DECK.darkened(0.15))
			if far:
				continue
			if body == null:
				body = BuildKit.child(parent, StaticBody3D.new(), "Bridge") as StaticBody3D
				body.collision_layer = Layers.WORLD_STATIC
				body.collision_mask = 0
			var mid: Vector3 = (p[0][0] + p[1][0]) * 0.5 - Vector3(0, lift, 0)
			var turn := Basis.looking_at(p[1][0] - p[0][0])
			for w: Array in [[Vector3(0, -0.5, 0), Vector3(wide * 2.0, 1.0, Land.PITCH + 0.3)], [Vector3(wide - 0.2, 0.55, 0), Vector3(0.4, 1.1, Land.PITCH + 0.2)], [Vector3(0.2 - wide, 0.55, 0), Vector3(0.4, 1.1, Land.PITCH + 0.2)]]:
				var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%03d" % body.get_child_count()) as CollisionShape3D
				cs.shape = BoxShape3D.new()
				cs.shape.size = w[1]
				cs.transform = Transform3D(turn, mid + turn * (w[0] as Vector3))
	if any:
		_ribbon(parent, st, _mat_road, "LandRoads")
	if bridge:
		_ribbon(parent, rails, _mat_shadow, "Bridges", not far)

func _ribbon(parent: Node3D, st: SurfaceTool, m: Material, called: String, cast := false) -> void:
	st.index()
	if m == _mat_road:
		st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	var mi := BuildKit.child(parent, MeshInstance3D.new(), called) as MeshInstance3D
	mi.mesh = mesh
	if not cast:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## [middle, direction to the right] of a road at point i of its line, cell space.
func _road_point(line: PackedVector2Array, y: PackedFloat32Array, i: int, closed: bool, o: Vector3, lift: float) -> Array:
	var n := line.size()
	var a := line[(i - 1 + n - 1) % (n - 1)] if closed else line[maxi(i - 1, 0)]
	var b := line[(i + 1) % (n - 1)] if closed else line[mini(i + 1, n - 1)]
	var d := (b - a).normalized()
	return [Vector3(line[i].x, y[i] + lift, line[i].y) - o, Vector3(-d.y, 0, d.x)]

## A square bar from a to b: wide x high.
func _bar(st: SurfaceTool, a: Vector3, b: Vector3, size: Vector2, color: Color) -> void:
	var d := (b - a).normalized()
	var x := Vector3.UP.cross(d)
	x = Vector3.RIGHT if x.length() < 0.01 else x.normalized()
	var up := d.cross(x)
	var q: Array[Vector3] = []
	for e: Vector3 in [a, b]:
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			q.append(e + x * k.x * size.x * 0.5 + up * k.y * size.y * 0.5)
	var mid := (a + b) * 0.5
	for f: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [0, 1, 2, 3], [4, 5, 6, 7]]:
		var nr := (q[f[1]] - q[f[0]]).cross(q[f[2]] - q[f[0]]).normalized()
		var order := [0, 2, 1, 0, 3, 2]
		if nr.dot((q[f[0]] + q[f[2]]) * 0.5 - mid) < 0.0:
			nr = -nr
			order = [0, 1, 2, 0, 2, 3]
		for k: int in order:
			st.set_color(color)
			st.set_normal(nr)
			st.add_vertex(q[f[k]])

# --- cells -------------------------------------------------------------------------------------------

func _remove_tree(abs_dir: String) -> void:
	for d in DirAccess.get_directories_at(abs_dir):
		_remove_tree(abs_dir.path_join(d))
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)

## The buildings of the venues and lots whose centre lies in this cell: [{centre, size, color}], cell space.
func _plan_buildings(c: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := WorldGrid.cell_origin(c)
	for v in _places(c):
		for b in v.buildings:
			if WorldGrid.cell_of(b.centre) == c:
				out.append({centre = b.centre - o, size = b.size, color = b.color, level = v.origin.y})
	return out

func _places(c: Vector2i) -> Array:
	if _by_cell.is_empty():
		var all: Array[Venues] = []
		all.append_array(Venues.all())
		all.append_array(CityLots.lots())
		all.append_array(LandPlaces.all())
		for v in all:
			var cells := {WorldGrid.cell_of(v.origin): true}
			for sh in v.shapes:
				cells[WorldGrid.cell_of(sh.centre)] = true
			for b in v.buildings:
				cells[WorldGrid.cell_of(b.centre)] = true
			for t in v.trees:
				cells[WorldGrid.cell_of(t.pos)] = true
			for sg in v.signs:
				cells[WorldGrid.cell_of(sg.pos)] = true
			for so in v.solids():
				cells[WorldGrid.cell_of(so.shape.centre)] = true
			for k: Vector2i in cells:
				if not _by_cell.has(k):
					_by_cell[k] = []
				_by_cell[k].append(v)
	return _by_cell.get(c, [])

## Things that are seen from afar too, so they are in the cell and in its HLOD: gables and spires
## (roofs) and the wide grounds (lawns, yards).
func _far_shapes(c: Vector2i, roofs: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v in _places(c):
		for sh in v.shapes:
			if WorldGrid.cell_of(sh.centre) == c and (_is_roof(sh) if roofs else _is_wide(sh)):
				out.append(sh)
	return out

func _is_roof(sh: Dictionary) -> bool:
	return sh.type == &"roof" or sh.type == &"cone"

func _is_wide(sh: Dictionary) -> bool:
	return sh.type == &"box" and sh.size.y < 0.1 and sh.size.x * sh.size.z > WIDE

func _keep(st: SurfaceTool, path: String) -> ArrayMesh:
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _mat_shadow)
	m.resource_path = ""
	BuildKit.save(m, path)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)

func _cylinder(r: float, h: float, sides: int, top := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r if top < 0.0 else top
	m.bottom_radius = r
	m.height = h
	m.radial_segments = sides
	m.rings = 0
	return m

func _sphere(sides: int, rings: int) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = sides
	m.rings = rings
	return m

func _paint(out: Array, c: Vector2i, o: Vector3, across: bool, t: float, off: float, long: float, wide: float, color: Color) -> void:
	var p := Vector3(off, 0.04, t) if across else Vector3(t, 0.04, off)
	if WorldGrid.cell_of(p) == c:
		out.append([p - o, Vector3(wide, 0.085, long) if across else Vector3(long, 0.085, wide), color])

## Roads and wide grounds, flat, in one mesh.
func _add_flat(st: SurfaceTool, c: Vector2i, roads: Array, wide: Array[Dictionary]) -> void:
	for r: Array in roads:
		BuildKit.add_box(st, r[0], r[1], ASPHALT)
	for sh in wide:
		BuildKit.add_box(st, sh.centre - WorldGrid.cell_origin(c), sh.size, sh.color)

## Everything smaller in this cell (furniture, balconies, awnings, signs, open halls, paint on the
## roads): four meshes, one per quarter, that go away in the distance; one static body for what is
## solid; the trees as instances. Returns the solid shapes (cell-local {centre, size}) for the nav bake.
func _add_details(cell: Node3D, c: Vector2i) -> Array[Dictionary]:
	var solids: Array[Dictionary] = []
	var o := WorldGrid.cell_origin(c)
	var tools: Array[SurfaceTool] = []
	var used := [false, false, false, false]
	for i in 4:
		tools.append(SurfaceTool.new())
		tools[i].begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := BuildKit.child(cell, StaticBody3D.new(), "Venues") as StaticBody3D
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	# chairs, posts, goods: as solid as the rest, but they don't push the camera about
	var small := BuildKit.child(cell, StaticBody3D.new(), "Small") as StaticBody3D
	small.collision_layer = Layers.WORLD_DYNAMIC
	small.collision_mask = 0
	var shapes := {}   # size -> Shape3D
	var trees := _no_trees()
	for p: Array in _plan_paint(c):
		var q := _quarter(p[0])
		used[q] = true
		BuildKit.add_box(tools[q], p[0], p[1], p[2])
	for v in _places(c):
		for sh in v.shapes:
			if WorldGrid.cell_of(sh.centre) != c or _is_roof(sh) or _is_wide(sh) or sh.type == &"block":
				continue
			var at: Vector3 = sh.centre - o
			var q := _quarter(at)
			used[q] = true
			_add_shape(tools[q], sh, at)
		for so in v.solids():
			if WorldGrid.cell_of(so.shape.centre) == c:
				_add_solid(small if so.small else body, shapes, solids, so.box.get_center() - o, so.box.size, so.round)
		for sg in v.signs:
			if WorldGrid.cell_of(sg.pos) == c:
				var at: Vector3 = sg.pos - o
				used[_quarter(at)] = true
				_add_text(tools[_quarter(at)], sg, at)
		if WorldGrid.cell_of(v.origin) == c and v is LandPlaces:   # firm ground, before the terrain's own is there
			for r: Rect2 in (v as LandPlaces).slabs():
				_add_solid(body, shapes, [] as Array[Dictionary], v.origin - o + Vector3(r.get_center().x, -0.5, r.get_center().y), Vector3(r.size.x, 1.0, r.size.y))
		for t in v.trees:
			if WorldGrid.cell_of(t.pos) != c:
				continue
			var at: Vector3 = t.pos - o
			_plant(trees, at, t.h, t.kind, fposmod(at.x * 1.7 + at.z, TAU))
			if t.kind != 4:   # a hedge has its own body
				_add_solid(body, shapes, solids, at + Vector3(0, 1.25, 0), Vector3(0.36, 2.5, 0.36))
	cell.set("trees", trees)
	for i in 4:
		if not used[i]:
			continue
		tools[i].index()
		var m := tools[i].commit()
		m.surface_set_material(0, _mat_shadow)
		var mi := BuildKit.child(cell, MeshInstance3D.new(), "Details%d" % i) as MeshInstance3D
		mi.mesh = m
		mi.visibility_range_end = DETAIL_RANGE
	return solids

## One more tree (bush, stone) among the instances of this cell.
func _plant(trees: Array[PackedFloat32Array], at: Vector3, h: float, kind: int, turn: float) -> void:
	var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * h)
	trees[_quarter(at) * Cell.TREES.size() + kind].append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])

func _no_trees() -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for i in 4 * Cell.TREES.size():
		out.append(PackedFloat32Array())
	return out

func _quarter(p: Vector3) -> int:
	return (1 if p.x > WorldGrid.CELL_SIZE * 0.5 else 0) + (2 if p.z > WorldGrid.CELL_SIZE * 0.5 else 0)

func _add_solid(body: StaticBody3D, shapes: Dictionary, solids: Array[Dictionary], at: Vector3, box: Vector3, round_ := false) -> void:
	var key := Vector4(box.x, box.y, box.z, 1.0 if round_ else 0.0).snapped(Vector4.ONE * 0.001)
	if not shapes.has(key):
		if round_:
			shapes[key] = CylinderShape3D.new()
			shapes[key].radius = box.x * 0.5
			shapes[key].height = box.y
		else:
			shapes[key] = BoxShape3D.new()
			shapes[key].size = box
	var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%03d" % body.get_child_count()) as CollisionShape3D
	cs.shape = shapes[key]
	cs.position = at
	if at.y - box.y * 0.5 < 1.8:
		solids.append({centre = at, size = box})

## Draws one shape at `at`.
func _add_shape(st: SurfaceTool, sh: Dictionary, at: Vector3) -> void:
	match sh.type:
		&"box":
			BuildKit.add_box(st, at, sh.size, sh.color, at.y > 0.6)
		&"rod":
			var r: float = sh.size.x
			var len: float = sh.size.y
			var turn := Basis()
			if sh.get("lie", &"") == &"x":
				turn = Basis(Vector3.BACK, PI * 0.5)
			elif sh.get("lie", &"") == &"z":
				turn = Basis(Vector3.RIGHT, PI * 0.5)
			_add_mesh(st, _cylinder(r, len, 20 if r > 1.0 else (10 if r > 0.1 else 6)), Transform3D(turn, at), sh.color)
		&"ball":
			var big: bool = sh.size.x > 1.0
			_add_mesh(st, _sphere(12 if big else 7, 6 if big else 3), Transform3D(Basis.from_scale(sh.size), at), sh.color)
		&"cone":
			var m := _cylinder(0.7071, 1.0, 4, 0.0)
			_add_mesh(st, m, Transform3D(Basis.from_scale(sh.size) * Basis(Vector3.UP, PI * 0.25), at), sh.color)
		&"roof":
			_add_gable(st, at, sh.size, sh.color, sh.lie == &"x")

## A gable roof: the ridge runs along x or z; the gable ends keep the colour of the roof.
func _add_gable(st: SurfaceTool, at: Vector3, size: Vector3, color: Color, along_x: bool) -> void:
	var h := size * 0.5
	var turn := Basis() if along_x else Basis(Vector3.UP, PI * 0.5)
	if not along_x:
		h = Vector3(h.z, h.y, h.x)
	var a := Vector3(-h.x, -h.y, h.z); var b := Vector3(h.x, -h.y, h.z)
	var c := Vector3(h.x, -h.y, -h.z); var d := Vector3(-h.x, -h.y, -h.z)
	var e := Vector3(-h.x, h.y, 0); var f := Vector3(h.x, h.y, 0)
	for t: Array in [[a, b, f], [a, f, e], [c, d, e], [c, e, f], [b, c, f], [d, a, e], [a, d, c], [a, c, b]]:
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
		for i: int in [0, 2, 1]:   # clockwise seen from outside
			st.set_color(color)
			st.set_normal(turn * n)
			st.add_vertex(at + turn * (t[i] as Vector3))

## A sign's letters as flat shapes, a few centimetres off the wall behind it.
func _add_text(st: SurfaceTool, sg: Dictionary, at: Vector3) -> void:
	var tm := TextMesh.new()
	tm.text = sg.text
	tm.font_size = 32
	tm.pixel_size = sg.size / 32.0
	tm.depth = 0.0
	tm.curve_step = 3.0
	var turn := Basis(Vector3.UP, sg.yaw)
	_add_mesh(st, tm, Transform3D(turn, at + turn.z * 0.03), sg.color)

func _add_mesh(st: SurfaceTool, m: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var nb := xf.basis.inverse().transposed()
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(color)
		st.set_normal((nb * nr[i]).normalized())
		st.add_vertex(xf * v[i])

func _building_mesh(c: Vector2i, buildings: Array[Dictionary], roofs: Array[Dictionary], with_bottom: bool) -> ArrayMesh:
	if buildings.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in buildings:
		st.set_uv(Vector2(0, b.level))
		BuildKit.add_box(st, b.centre, b.size, b.color, with_bottom, (b.color as Color).darkened(0.35))
	for sh in roofs:
		var plain: Dictionary = sh.duplicate()
		plain.color = Color(sh.color, CityLots.BLANK)
		_add_shape(st, plain, sh.centre - WorldGrid.cell_origin(c))
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _mat_building)
	return m

## HLOD: the cell's buildings and roads as two meshes, no collision, no shadows, no props.
func _save_hlod(c: Vector2i, buildings: Array[Dictionary], roads: Array, roofs: Array[Dictionary], wide: Array[Dictionary], trees: Array[PackedFloat32Array] = []) -> bool:
	var h := Node3D.new()
	h.set_script(CellFar)
	h.set("trees", trees)
	h.name = "HLOD_" + WorldGrid.cell_name(c)
	h.position = WorldGrid.cell_origin(c)
	var bm := _building_mesh(c, buildings, roofs, false)
	if bm != null:
		var mi := BuildKit.child(h, MeshInstance3D.new(), "Buildings") as MeshInstance3D
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not roads.is_empty() or not wide.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_flat(st, c, roads, wide)
		st.index()
		var rm := st.commit()
		rm.surface_set_material(0, _mat_shadow)
		var rmi := BuildKit.child(h, MeshInstance3D.new(), "Roads") as MeshInstance3D
		rmi.mesh = rm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_land_roads(h, c, true)
	var ok := BuildKit.save_scene(h, WorldGrid.cell_hlod_path(c)) == OK
	h.free()
	return ok

