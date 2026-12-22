extends SceneTree
## Builds the M2 city core from CityLayout. Seeded per cell, so a rebuild is byte-identical.
## Run:  godot --headless --path . --import   (once, for the class cache)
##       godot --headless --path . -s tools/world/build_city_core.gd
## Writes: world/city/terrain/*.res, world/city/city_core.tscn and, per core cell,
##         world/cells/x_z/{cell.scn, cell_hlod.scn, cell_nav.res, cell_data.tres}.

const TERRAIN_DIR := "res://world/city/terrain"
const SCENE_PATH := "res://world/city/city_core.tscn"
## Building colours (sRGB): brick, sand, stone, slate, terracotta, pale blue, olive, teal grey.
const PALETTE := [Color(0.62, 0.32, 0.26), Color(0.80, 0.72, 0.56), Color(0.76, 0.74, 0.69),
		Color(0.38, 0.42, 0.48), Color(0.75, 0.45, 0.32), Color(0.62, 0.72, 0.82),
		Color(0.55, 0.58, 0.42), Color(0.45, 0.58, 0.62)]
const LAMP_TINT := Color(0.22, 0.22, 0.24)
const BIN_TINT := Color(0.15, 0.45, 0.22)
const ASPHALT := Color(0.18, 0.18, 0.2)
const LAMP_SIZE := Vector3(0.25, 5.0, 0.25)
const BIN_SIZE := Vector3(0.8, 1.0, 0.8)

var _mat_shadow: StandardMaterial3D
var _mat_flat: StandardMaterial3D
var _mat_building: ShaderMaterial
var _lamp_shape := BoxShape3D.new()
var _bin_shape := BoxShape3D.new()

func _init() -> void:
	_build.call_deferred()

func _build() -> void:
	_mat_shadow = BuildKit.vertex_color_material()
	_mat_flat = BuildKit.vertex_color_material(false)
	_mat_building = ShaderMaterial.new()
	_mat_building.shader = load("res://world/city/materials/building.gdshader")
	_lamp_shape.size = LAMP_SIZE
	_bin_shape.size = BIN_SIZE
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

## Buildings: one per lot whose centre lies in this cell. Returns [{centre, size, color}] in cell-local space.
func _plan_buildings(c: Vector2i, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := WorldGrid.cell_origin(c)
	var lots: Array[Vector2] = []
	for bx in range(-5, 6):
		for bz in range(-5, 6):
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var p := Vector2(bx * CityLayout.ROAD_PITCH + sx * CityLayout.LOT_OFFSET,
							bz * CityLayout.ROAD_PITCH + sz * CityLayout.LOT_OFFSET)
					if WorldGrid.cell_of(Vector3(p.x, 0, p.y)) == c:
						lots.append(p)
	for p in lots:
		if rng.randf() > 0.85:
			continue   # empty lot (plaza)
		var downtown := 1.0 - clampf(p.length() / 800.0, 0.0, 1.0)
		var size := Vector3(rng.randf_range(20.0, CityLayout.LOT_MAX), 0.0, rng.randf_range(20.0, CityLayout.LOT_MAX))
		size.y = snappedf(rng.randf_range(8.0, 24.0) + downtown * downtown * rng.randf_range(0.0, 70.0), 0.5)
		size.x = snappedf(size.x, 0.5)
		size.z = snappedf(size.z, 0.5)
		var centre := Vector3(p.x - o.x, size.y * 0.5, p.y - o.z)
		var tint: Color = PALETTE[rng.randi() % PALETTE.size()]
		if Venues.covers(p.x, p.y):
			continue   # a venue stands here (the draws above stay, so the other lots don't change)
		out.append({centre = centre, size = size, color = tint})
	for v in Venues.all():
		for b in v.buildings:
			if WorldGrid.cell_of(b.centre) == c:
				out.append({centre = b.centre - o, size = b.size, color = b.color})
	return out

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
					out.append(["lamp", Vector3(v - o.x + side * CityLayout.LAMP_SIDE, LAMP_SIZE.y * 0.5, t)])
				if v > o.z and v < o.z + s and absf(along_world_x) < CityLayout.ROAD_EXTENT and not near_cross_x:
					out.append(["lamp", Vector3(t, LAMP_SIZE.y * 0.5, v - o.z + side * CityLayout.LAMP_SIDE)])
				t += p
	for i in 24:
		var bp := Vector3(rng.randf_range(4.0, s - 4.0), BIN_SIZE.y * 0.5, rng.randf_range(4.0, s - 4.0))
		if not CityLayout.on_road(o.x + bp.x, o.z + bp.z) and not Venues.covers(o.x + bp.x, o.z + bp.z):
			out.append(["bin", bp])
	return out

func _build_cell(c: Vector2i) -> Dictionary:
	var rng := _rng_for(c)
	var buildings := _plan_buildings(c, rng)
	var roads := _plan_roads(c)
	var props := _plan_props(c, rng)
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
	var bmesh := _building_mesh(buildings, true)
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
	for r in roads:
		BuildKit.add_box(st, r[0], r[1], ASPHALT)
	if not roads.is_empty():
		var rmi := BuildKit.child(cell, MeshInstance3D.new(), "Roads") as MeshInstance3D
		var rm := st.commit()
		rm.surface_set_material(0, _mat_flat)
		rmi.mesh = rm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var solids := _add_venue_details(cell, c)

	# Props: one MultiMesh for every visual, one StaticBody3D (Prop) per prop for collision + state.
	var props_node := BuildKit.child(cell, Node3D.new(), "Props")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var unit := BoxMesh.new()
	unit.material = _mat_shadow
	mm.mesh = unit
	mm.instance_count = 0   # Cell._ready fills it from the Prop nodes (each loaded copy gets its own)
	var mmi := BuildKit.child(props_node, MultiMeshInstance3D.new(), "Visual") as MultiMeshInstance3D
	mmi.multimesh = mm
	var data := CellData.new()
	data.cell = c
	data.building_count = buildings.size()
	for i in props.size():
		var kind: String = props[i][0]
		var pos: Vector3 = props[i][1]
		var size := LAMP_SIZE if kind == "lamp" else BIN_SIZE
		var pb := BuildKit.child(props_node, StaticBody3D.new(), "P%03d" % i) as StaticBody3D
		pb.set_script(Prop)
		pb.set("prop_id", i)
		pb.set("mm_index", i)
		pb.set("tint", LAMP_TINT if kind == "lamp" else BIN_TINT)
		pb.position = pos
		pb.collision_layer = Layers.WORLD_DYNAMIC
		pb.collision_mask = 0
		(BuildKit.child(pb, CollisionShape3D.new(), "Shape") as CollisionShape3D).shape = _lamp_shape if kind == "lamp" else _bin_shape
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
	ok = ok and _save_hlod(c, buildings, roads)
	ok = ok and _save_nav(c, buildings + solids)
	cell.free()
	if not ok:
		push_error("city: cell %s failed to save" % c)
	return {ok = ok, buildings = buildings.size(), props = props.size()}

## The venues' furniture, trees, signs and open halls in this cell: one mesh, one static body, a
## Label3D per sign. Returns the solid shapes (cell-local {centre, size}) for the nav bake.
func _add_venue_details(cell: Node3D, c: Vector2i) -> Array[Dictionary]:
	var solids: Array[Dictionary] = []
	var o := WorldGrid.cell_origin(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var body: StaticBody3D = null
	var n := 0
	for v in Venues.all():
		for sh in v.shapes:
			if WorldGrid.cell_of(sh.centre) != c:
				continue
			if body == null:
				body = BuildKit.child(cell, StaticBody3D.new(), "Venues") as StaticBody3D
				body.collision_layer = Layers.WORLD_STATIC
				body.collision_mask = 0
			any = true
			var at: Vector3 = sh.centre - o
			var box: Vector3 = sh.size
			match sh.type:
				&"box":
					BuildKit.add_box(st, at, sh.size, sh.color, at.y > 0.6)
				&"rod":
					var r: float = sh.size.x
					var len: float = sh.size.y
					box = Vector3(r * 2, len, r * 2)
					var turn := Basis()
					if sh.get("lie", &"") == &"x":
						turn = Basis(Vector3.BACK, PI * 0.5)
						box = Vector3(len, r * 2, r * 2)
					elif sh.get("lie", &"") == &"z":
						turn = Basis(Vector3.RIGHT, PI * 0.5)
						box = Vector3(r * 2, r * 2, len)
					var cyl := CylinderMesh.new()
					cyl.top_radius = r; cyl.bottom_radius = r; cyl.height = len
					cyl.radial_segments = 24 if r > 1.0 else (12 if r > 0.1 else 8)
					cyl.rings = 0
					_add_mesh(st, cyl, Transform3D(turn, at), sh.color)
				&"ball":
					var ball := SphereMesh.new()
					ball.radius = 0.5; ball.height = 1.0
					ball.radial_segments = 14 if sh.size.x > 1.0 else 8
					ball.rings = 7 if sh.size.x > 1.0 else 4
					_add_mesh(st, ball, Transform3D(Basis.from_scale(sh.size), at), sh.color)
			if sh.solid:
				var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%03d" % n) as CollisionShape3D
				n += 1
				var shape := BoxShape3D.new()
				shape.size = box
				cs.shape = shape
				cs.position = at
				if at.y - box.y * 0.5 < 1.8:
					solids.append({centre = at, size = box})
		for sg in v.signs:
			if WorldGrid.cell_of(sg.pos) != c:
				continue
			var l := BuildKit.child(cell, Label3D.new(), "Sign_%s_%d" % [v.kind, cell.get_child_count()]) as Label3D
			l.text = sg.text
			l.position = sg.pos - o
			l.rotation.y = sg.yaw
			l.font_size = 96
			l.pixel_size = sg.size / 96.0
			l.modulate = sg.color
			l.outline_size = 0
			l.double_sided = false
			l.visibility_range_end = 140.0
	if any:
		st.index()
		var m := st.commit()
		m.surface_set_material(0, _mat_shadow)
		(BuildKit.child(body, MeshInstance3D.new(), "Mesh") as MeshInstance3D).mesh = m
	return solids

func _add_mesh(st: SurfaceTool, m: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var nb := xf.basis.inverse().transposed()
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(color)
		st.set_normal((nb * nr[i]).normalized())
		st.add_vertex(xf * v[i])

func _building_mesh(buildings: Array[Dictionary], with_bottom: bool) -> ArrayMesh:
	if buildings.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in buildings:
		BuildKit.add_box(st, b.centre, b.size, b.color, with_bottom, (b.color as Color).darkened(0.35))
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _mat_building)
	return m

## HLOD: the cell's buildings and roads as two meshes, no collision, no shadows, no props.
func _save_hlod(c: Vector2i, buildings: Array[Dictionary], roads: Array) -> bool:
	var h := Node3D.new()
	h.name = "HLOD_" + WorldGrid.cell_name(c)
	h.position = WorldGrid.cell_origin(c)
	var bm := _building_mesh(buildings, false)
	if bm != null:
		bm.surface_set_material(0, _mat_flat)
		var mi := BuildKit.child(h, MeshInstance3D.new(), "Buildings") as MeshInstance3D
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not roads.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in roads:
			BuildKit.add_box(st, r[0], r[1], ASPHALT)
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
