extends SceneTree
## Builds the M2 city core from CityLayout. Seeded per cell, so a rebuild is byte-identical.
## Run:  godot --headless --path . --import   (once, for the class cache)
##       godot --headless --path . -s tools/world/build_city_core.gd
## Writes: world/city/terrain/*.res, world/city/city_core.tscn and, per core cell,
##         world/cells/x_z/{cell.scn, cell_hlod.scn, cell_nav.res, cell_data.tres}.

const TERRAIN_DIR := "res://world/city/terrain"
const SCENE_PATH := "res://world/city/city_core.tscn"
const MESH_DIR := "res://world/city/meshes"
const PAINT := Color(0.82, 0.82, 0.8)
const YELLOW := Color(0.78, 0.6, 0.18)
const DETAIL_RANGE := 270.0       # m from the middle of a quarter cell to where its details go
const WIDE := 300.0               # m²: grounds bigger than this are seen from afar as well
## Small street props that break: size, tint, weight.
const SMALL := {
	"bin": [Vector3(0.55, 1.0, 0.55), Color(0.15, 0.45, 0.22), 4.0],
	"hydrant": [Vector3(0.3, 0.8, 0.3), Color(0.75, 0.12, 0.1), 2.0],
	"mailbox": [Vector3(0.55, 1.25, 0.45), Color(0.12, 0.25, 0.6), 1.5],
	"news": [Vector3(0.45, 1.05, 0.4), Color(0.85, 0.6, 0.1), 1.0],
}
const ASPHALT := Color(0.18, 0.18, 0.2)
const LAMP_SIZE := Vector3(0.25, 5.0, 0.25)

var _mat_shadow: StandardMaterial3D
var _mat_flat: StandardMaterial3D
var _mat_building: ShaderMaterial
var _lamp_shape := BoxShape3D.new()
var _small_shapes := {}
var _lamp_mesh: ArrayMesh

func _init() -> void:
	_build.call_deferred()

func _build() -> void:
	_mat_shadow = BuildKit.vertex_color_material()
	_mat_flat = BuildKit.vertex_color_material(false)
	_mat_building = ShaderMaterial.new()
	_mat_building.shader = load("res://world/city/materials/building.gdshader")
	_lamp_shape.size = LAMP_SIZE
	for k: String in SMALL:
		_small_shapes[k] = BoxShape3D.new()
		_small_shapes[k].size = SMALL[k][0]
	Venues.baking = true
	CityLots.lots()
	_build_meshes()
	var ok := true
	var t0 := Time.get_ticks_msec()
	var cells_dir := ProjectSettings.globalize_path(WorldGrid.CELLS_DIR)
	if DirAccess.dir_exists_absolute(cells_dir):
		_remove_tree(cells_dir)
	var total_buildings := 0
	var total_props := 0
	for c in CityLayout.core_cells():
		var r := _build_cell(c)
		ok = ok and r.ok
		total_buildings += r.buildings
		total_props += r.props
	ok = ok and await _build_city_scene()
	print("city: cells=%d buildings=%d props=%d time=%.1fs result=%s" % [CityLayout.core_cells().size(),
			total_buildings, total_props, (Time.get_ticks_msec() - t0) / 1000.0, "ok" if ok else "FAIL"])
	quit(0 if ok else 1)

func _remove_tree(abs_dir: String) -> void:
	for d in DirAccess.get_directories_at(abs_dir):
		_remove_tree(abs_dir.path_join(d))
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)

# --- City scene: environment, resident terrain, markers --------------------------------------

func _build_city_scene() -> bool:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	BuildKit.add_environment(world)
	var noise := CityLayout.make_noise()
	var terrain := await BuildKit.add_terrain(self, world, TERRAIN_DIR, CityLayout.TERRAIN_PIXELS,
			CityLayout.VERTEX_SPACING, CityLayout.TERRAIN_ORIGIN,
			func(x: float, z: float) -> float: return CityLayout.height_at(x, z, noise))
	_add_ground_texture(terrain)
	# Streams world/cells around the possessed pawn (game.gd sets the focus). The script goes on
	# after the node is in the tree, so its _ready (which adds the HLODs) never runs at build time.
	BuildKit.child(world, Node3D.new(), "WorldStreamer").set_script(WorldStreamer)
	var markers := BuildKit.child(world, Node3D.new(), "Markers")
	var spawn := BuildKit.child(markers, Marker3D.new(), "PlayerSpawn") as Marker3D
	spawn.position = CityLayout.PLAYER_SPAWN
	spawn.rotation_degrees.y = CityLayout.PLAYER_SPAWN_YAW_DEG
	var car := BuildKit.child(markers, Marker3D.new(), "CarSpawn") as Marker3D
	car.position = CityLayout.CAR_SPAWN
	car.rotation_degrees.y = CityLayout.CAR_SPAWN_YAW_DEG
	BuildKit.child(world, Node3D.new(), "Actors")
	terrain.data.save_directory(TERRAIN_DIR)
	var err := BuildKit.save_scene(world, SCENE_PATH)
	print("city scene: regions=%d save=%s" % [terrain.data.get_region_count(), error_string(err)])
	world.free()
	return err == OK

## One generated ground texture (pavement grey with seeded noise), so Terrain3D shows ground
## instead of its no-texture checkerboard. Ours (generated here), so no licence to track.
func _add_ground_texture(terrain: Node3D) -> void:
	var size := 64
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED
	for y in size:
		for x in size:
			var v := 0.34 + rng.randf_range(-0.03, 0.03)
			img.set_pixel(x, y, Color(v, v * 0.98, v * 0.94, 0.5))   # alpha = height for blending
	img.generate_mipmaps()
	var asset: Resource = ClassDB.instantiate("Terrain3DTextureAsset")
	asset.name = "Pavement"
	asset.albedo_texture = ImageTexture.create_from_image(img)
	asset.uv_scale = 0.25
	terrain.assets.set_texture_asset(0, asset)

# --- One cell ---------------------------------------------------------------------------------

func _rng_for(c: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([CityLayout.SEED, c.x, c.y])
	return rng

## The buildings of the venues and lots whose centre lies in this cell: [{centre, size, color}], cell space.
func _plan_buildings(c: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := WorldGrid.cell_origin(c)
	for v in _places():
		for b in v.buildings:
			if WorldGrid.cell_of(b.centre) == c:
				out.append({centre = b.centre - o, size = b.size, color = b.color})
	return out

func _places() -> Array[Venues]:
	var out: Array[Venues] = []
	out.append_array(Venues.all())
	out.append_array(CityLots.lots())
	return out

## Things that are seen from afar too, so they are in the cell and in its HLOD: gables and spires
## (roofs) and the wide grounds (lawns, yards).
func _far_shapes(c: Vector2i, roofs: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v in _places():
		for sh in v.shapes:
			if WorldGrid.cell_of(sh.centre) == c and (_is_roof(sh) if roofs else _is_wide(sh)):
				out.append(sh)
	return out

func _is_roof(sh: Dictionary) -> bool:
	return sh.type == &"roof" or sh.type == &"cone"

func _is_wide(sh: Dictionary) -> bool:
	return sh.type == &"box" and sh.size.y < 0.1 and sh.size.x * sh.size.z > WIDE

# --- Shared meshes ------------------------------------------------------------------------------

## The three trees (1 m high, scaled per tree) and the street lamp (a unit box in size, scaled by
## the prop: 0.25 × 5 × 0.25 m).
func _build_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	var leaf := Venues.LEAF
	var bark := Venues.WOOD.darkened(0.3)
	var kinds := [
		[[0.44, 0.03], [Vector3(0, 0.66, 0), Vector3(0.62, 0.52, 0.62), 0.0], [Vector3(0.17, 0.52, 0.1), Vector3(0.42, 0.34, 0.42), 0.12], [Vector3(-0.16, 0.55, -0.12), Vector3(0.44, 0.36, 0.44), 0.06]],
		[[0.5, 0.022], [Vector3(0, 0.7, 0), Vector3(0.42, 0.56, 0.42), 0.0], [Vector3(0.05, 0.56, -0.05), Vector3(0.36, 0.3, 0.36), 0.12]],
		[[0.2, 0.03], [Vector3(0, 0.55, 0), Vector3(0.2, 0.9, 0.2), 0.25], [Vector3(0, 0.32, 0), Vector3(0.25, 0.5, 0.25), 0.32]],
	]
	for i in kinds.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var k: Array = kinds[i]
		_add_mesh(st, _cylinder(k[0][1], k[0][0], 5), Transform3D(Basis(), Vector3(0, k[0][0] * 0.5, 0)), bark)
		for b: Array in k.slice(1):
			_add_mesh(st, _sphere(8, 4), Transform3D(Basis.from_scale(b[1]), b[0]), leaf.darkened(b[2]))
		_keep(st, Cell.TREES[i])
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.16, 0.17, 0.18)
	BuildKit.add_box(lamp, Vector3(0, 0, 0), Vector3(0.45, 1.0, 0.45), dark, false)
	BuildKit.add_box(lamp, Vector3(0, -0.45, 0), Vector3(1.0, 0.1, 1.0), dark, false)
	BuildKit.add_box(lamp, Vector3(0, 0.49, 3.0), Vector3(0.36, 0.018, 6.0), dark, true)
	BuildKit.add_box(lamp, Vector3(0, 0.478, 6.0), Vector3(1.1, 0.022, 2.6), Color(0.95, 0.93, 0.82), true)
	_lamp_mesh = _keep(lamp, MESH_DIR + "/lamp.res")

func _keep(st: SurfaceTool, path: String) -> ArrayMesh:
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _mat_shadow.duplicate())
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

## Road strips inside the cell: N-S and E-W, each cut to the cell bounds. Cell-local [centre, size].
func _plan_roads(c: Vector2i) -> Array:
	var out := []
	var o := WorldGrid.cell_origin(c)
	var s := WorldGrid.CELL_SIZE
	var lim := CityLayout.ROAD_EXTENT + CityLayout.ROAD_WIDTH * 0.5
	var lo_x := maxf(o.x, -lim); var hi_x := minf(o.x + s, lim)
	var lo_z := maxf(o.z, -lim); var hi_z := minf(o.z + s, lim)
	for v in CityLayout.road_lines():
		if v > o.x and v < o.x + s and hi_z > lo_z:   # N-S road at x = v
			out.append([Vector3(v - o.x, 0.03, (lo_z + hi_z) * 0.5 - o.z), Vector3(CityLayout.ROAD_WIDTH, 0.06, hi_z - lo_z)])
		if v > o.z and v < o.z + s and hi_x > lo_x:   # E-W road at z = v (a hair higher: no z-fight)
			out.append([Vector3((lo_x + hi_x) * 0.5 - o.x, 0.035, v - o.z), Vector3(hi_x - lo_x, 0.07, CityLayout.ROAD_WIDTH)])
	return out

## Paint on the roads of a cell: the middle line, stop lines and zebra crossings. [centre, size, color].
func _plan_paint(c: Vector2i) -> Array:
	var out := []
	var o := WorldGrid.cell_origin(c)
	var lines := CityLayout.road_lines()
	for across: bool in [false, true]:   # the road runs along x (false) or z (true)
		for r in lines:
			for i in lines.size():
				# from this junction on to the next one: the line in the middle
				if i + 1 < lines.size():
					var t := lines[i] + 14.5
					while t < lines[i + 1] - 14.0:
						_paint(out, c, o, across, t + 1.5, r, 3.0, 0.16, YELLOW)
						t += 6.0
				for s: float in [-1.0, 1.0]:
					if absf(lines[i] + s * 14.0) > CityLayout.ROAD_EXTENT:
						continue
					_paint(out, c, o, across, lines[i] + s * 13.0, r + s * 3.0, 0.45, 5.4, PAINT)
					for k in 9:
						_paint(out, c, o, across, lines[i] + s * 10.2, r - 5.2 + k * 1.3, 3.0, 0.55, PAINT)
	return out

func _paint(out: Array, c: Vector2i, o: Vector3, across: bool, t: float, off: float, long: float, wide: float, color: Color) -> void:
	var p := Vector3(off, 0.04, t) if across else Vector3(t, 0.04, off)
	if WorldGrid.cell_of(p) == c:
		out.append([p - o, Vector3(wide, 0.085, long) if across else Vector3(long, 0.085, wide), color])

## Props: lamp posts along both sides of each road, bins on some lot corners. Cell-local positions.
func _plan_props(c: Vector2i, rng: RandomNumberGenerator) -> Array:
	var out := []   # [kind, position]
	var o := WorldGrid.cell_origin(c)
	var s := WorldGrid.CELL_SIZE
	var p := CityLayout.LAMP_PITCH
	for v in CityLayout.road_lines():
		for side in [-1.0, 1.0]:
			var t := p * 0.5
			while t < s:
				var along_world_x := o.x + t
				var along_world_z := o.z + t
				# Skip lamps inside an intersection.
				var near_cross_x := absf(fposmod(along_world_x - CityLayout.ROAD_OFFSET + 64.0, CityLayout.ROAD_PITCH) - 64.0) < 10.0
				var near_cross_z := absf(fposmod(along_world_z - CityLayout.ROAD_OFFSET + 64.0, CityLayout.ROAD_PITCH) - 64.0) < 10.0
				if v > o.x and v < o.x + s and absf(along_world_z) < CityLayout.ROAD_EXTENT and not near_cross_z:
					out.append(["lamp", Vector3(v - o.x + side * CityLayout.LAMP_SIDE, LAMP_SIZE.y * 0.5, t), -side * PI * 0.5])
				if v > o.z and v < o.z + s and absf(along_world_x) < CityLayout.ROAD_EXTENT and not near_cross_x:
					out.append(["lamp", Vector3(t, LAMP_SIZE.y * 0.5, v - o.z + side * CityLayout.LAMP_SIDE), PI if side > 0.0 else 0.0])
				t += p
	var weights := PackedFloat32Array()
	for k: String in SMALL:
		weights.append(SMALL[k][2])
	for bx in range(-5, 6):   # small things on the pavements, between the kerb and the walkers
		for bz in range(-5, 6):
			for k in 4:
				for t: float in [-41.0, -10.5, 10.5, 41.0]:
					var here := rng.randf() < 0.5
					var what: String = SMALL.keys()[rng.rand_weighted(weights)]
					var dir := Vector3(0, 0, 1).rotated(Vector3.UP, k * PI * 0.5).round()
					var w := Vector3(bx, 0, bz) * CityLayout.ROAD_PITCH + dir * 56.7 + Vector3(dir.z, 0, -dir.x) * t
					if here and WorldGrid.cell_of(w) == c and w.distance_to(CityLayout.PLAYER_SPAWN) > 4.0:
						out.append([what, w - o + Vector3(0, SMALL[what][0].y * 0.5, 0), 0.0])
	return out

func _build_cell(c: Vector2i) -> Dictionary:
	var rng := _rng_for(c)
	var buildings := _plan_buildings(c)
	var roads := _plan_roads(c)
	var props := _plan_props(c, rng)
	var roofs := _far_shapes(c, true)
	var wide := _far_shapes(c, false)
	var dir := WorldGrid.cell_dir(c)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))

	var cell := Node3D.new()
	cell.name = "Cell_" + WorldGrid.cell_name(c)
	cell.set_script(Cell)
	cell.set("cell", c)
	cell.position = WorldGrid.cell_origin(c)

	# Buildings: one merged mesh + one static body holding a box shape per building.
	var body := BuildKit.child(cell, StaticBody3D.new(), "Buildings") as StaticBody3D
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	var bmesh := _building_mesh(c, buildings, roofs, true)
	if bmesh != null:
		(BuildKit.child(body, MeshInstance3D.new(), "Mesh") as MeshInstance3D).mesh = bmesh
	# Occluder boxes are stored as data; Cell._ready makes the OccluderInstance3Ds on the main
	# thread (the raycast occlusion culler isn't safe to feed from the instantiate worker).
	var occ_centres := PackedVector3Array()
	var occ_sizes := PackedVector3Array()
	for i in buildings.size():
		var b: Dictionary = buildings[i]
		var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%02d" % i) as CollisionShape3D
		var shape := BoxShape3D.new()
		shape.size = b.size
		cs.shape = shape
		cs.position = b.centre
		if b.size.y >= 12.0:
			occ_centres.append(b.centre)
			occ_sizes.append(b.size * 0.95)   # a little inside the walls so it never hides its own faces
	cell.set("occluder_centres", occ_centres)
	cell.set("occluder_sizes", occ_sizes)

	# Roads: visual only (the car drives on the terrain collision beneath).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_flat(st, c, roads, wide)
	if not roads.is_empty():
		var rmi := BuildKit.child(cell, MeshInstance3D.new(), "Roads") as MeshInstance3D
		st.index()
		var rm := st.commit()
		rm.surface_set_material(0, _mat_shadow)
		rmi.mesh = rm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var solids := _add_details(cell, c)

	# Props: one MultiMesh for every visual, one StaticBody3D (Prop) per prop for collision + state.
	var props_node := BuildKit.child(cell, Node3D.new(), "Props")
	var unit := BoxMesh.new()
	unit.material = _mat_shadow
	for which: Array in [["Visual", unit], ["Lamps", _lamp_mesh]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = which[1]
		mm.instance_count = 0   # Cell._ready fills it from the Prop nodes (each loaded copy gets its own)
		(BuildKit.child(props_node, MultiMeshInstance3D.new(), which[0]) as MultiMeshInstance3D).multimesh = mm
	var lamps := 0
	var data := CellData.new()
	data.cell = c
	data.building_count = buildings.size()
	for i in props.size():
		var kind: String = props[i][0]
		var pos: Vector3 = props[i][1]
		var lamp := kind == "lamp"
		var pb := BuildKit.child(props_node, StaticBody3D.new(), "P%03d" % i) as StaticBody3D
		pb.set_script(Prop)
		pb.set("prop_id", i)
		pb.set("mm_index", lamps if lamp else i - lamps)
		pb.set("lamp", lamp)
		lamps += 1 if lamp else 0
		pb.set("tint", Color.WHITE if lamp else SMALL[kind][1])
		pb.position = pos
		pb.rotation.y = props[i][2]
		pb.collision_layer = Layers.WORLD_DYNAMIC
		pb.collision_mask = 0
		(BuildKit.child(pb, CollisionShape3D.new(), "Shape") as CollisionShape3D).shape = _lamp_shape if lamp else _small_shapes[kind]
		data.prop_ids.append(i)

	# Spawn points: road centres every 64 m (cars), sidewalk points beside them (people). World space.
	for r in roads:
		var centre: Vector3 = r[0] + cell.position
		var size: Vector3 = r[1]
		var along_x := size.x > size.z
		var length := size.x if along_x else size.z
		var k := -length * 0.5 + 32.0
		while k < length * 0.5:
			var p := centre + (Vector3(k, 0, 0) if along_x else Vector3(0, 0, k))
			p.y = 0.0
			data.car_spawns.append(p)
			data.walk_spawns.append(p + (Vector3(0, 0, CityLayout.LAMP_SIDE - 1.5) if along_x else Vector3(CityLayout.LAMP_SIDE - 1.5, 0, 0)))
			k += 64.0
	data.content_hash = hash([buildings, roads, props, solids])

	var ok := BuildKit.save_scene(cell, WorldGrid.cell_scene_path(c)) == OK
	ok = ok and BuildKit.save(data, WorldGrid.cell_data_path(c)) == OK
	ok = ok and _save_hlod(c, buildings, roads, roofs, wide)
	ok = ok and _save_nav(c, buildings + solids)
	cell.free()
	if not ok:
		push_error("city: cell %s failed to save" % c)
	return {ok = ok, buildings = buildings.size(), props = props.size()}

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
	var trees: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for p: Array in _plan_paint(c):
		var q := _quarter(p[0])
		used[q] = true
		BuildKit.add_box(tools[q], p[0], p[1], p[2])
	for v in _places():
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
		if v is CityLots:
			for t in (v as CityLots).trees:
				if WorldGrid.cell_of(t.pos) != c:
					continue
				var at: Vector3 = t.pos - o
				var b := Basis(Vector3.UP, fposmod(at.x * 1.7 + at.z, TAU)).scaled(Vector3.ONE * t.h)
				trees[t.kind].append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])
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
func _save_hlod(c: Vector2i, buildings: Array[Dictionary], roads: Array, roofs: Array[Dictionary], wide: Array[Dictionary]) -> bool:
	var h := Node3D.new()
	h.name = "HLOD_" + WorldGrid.cell_name(c)
	h.position = WorldGrid.cell_origin(c)
	var bm := _building_mesh(c, buildings, roofs, false)
	if bm != null:
		var mi := BuildKit.child(h, MeshInstance3D.new(), "Buildings") as MeshInstance3D
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not roads.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_flat(st, c, roads, wide)
		st.index()
		var rm := st.commit()
		rm.surface_set_material(0, _mat_flat)
		var rmi := BuildKit.child(h, MeshInstance3D.new(), "Roads") as MeshInstance3D
		rmi.mesh = rm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ok := BuildKit.save_scene(h, WorldGrid.cell_hlod_path(c)) == OK
	h.free()
	return ok

## Navigation mesh for walking, baked from the flat ground minus building footprints. World space.
func _save_nav(c: Vector2i, buildings: Array[Dictionary]) -> bool:
	var o := WorldGrid.cell_origin(c)
	var s := WorldGrid.CELL_SIZE
	var nm := NavigationMesh.new()
	nm.cell_size = 0.5
	nm.cell_height = 0.125            # values below are whole voxels (Recast rounds otherwise)
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.375
	nm.agent_max_slope = 45.0
	nm.border_size = 1.0
	nm.filter_baking_aabb = AABB(Vector3(o.x, -2.0, o.z), Vector3(s, 80.0, s))
	var src := NavigationMeshSourceGeometryData3D.new()
	var m := 4.0   # ground overhang so the border is baked like the inside
	var a := Vector3(o.x - m, 0, o.z - m); var b := Vector3(o.x + s + m, 0, o.z - m)
	var d := Vector3(o.x + s + m, 0, o.z + s + m); var e := Vector3(o.x - m, 0, o.z + s + m)
	src.add_faces(PackedVector3Array([a, b, d, a, d, e]), Transform3D.IDENTITY)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bd in buildings:
		BuildKit.add_box(st, bd.centre + o, bd.size, Color.WHITE, true)
	if not buildings.is_empty():
		var arrays := st.commit_to_arrays()
		src.add_faces(arrays[Mesh.ARRAY_VERTEX], Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	return nm.get_polygon_count() > 0 and BuildKit.save(nm, WorldGrid.cell_nav_path(c)) == OK
