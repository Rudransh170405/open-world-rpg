extends CellBuilder
## Builds the M2 city core from CityLayout. Seeded per cell, so a rebuild is byte-identical.
## Run:  godot --headless --path . --import   (once, for the class cache)
##       godot --headless --path . -s tools/world/build_city_core.gd
## Needs the terrain (tools/world/build_land.gd). Writes: world/city/city_core.tscn and, per core cell,
##         world/cells/x_z/{cell.scn, cell_hlod.scn, cell_nav.res, cell_data.tres}.

const TERRAIN_DIR := "res://world/land/terrain"   # baked by build_land.gd
const SCENE_PATH := "res://world/city/city_core.tscn"
const MESH_DIR := "res://world/city/meshes"
const PAINT := Color(0.82, 0.82, 0.8)
const YELLOW := Color(0.78, 0.6, 0.18)
## Small street props that break: size, tint, weight.
const SMALL := {
	"bin": [Vector3(0.55, 1.0, 0.55), Color(0.15, 0.45, 0.22), 4.0],
	"hydrant": [Vector3(0.3, 0.8, 0.3), Color(0.75, 0.12, 0.1), 2.0],
	"mailbox": [Vector3(0.55, 1.25, 0.45), Color(0.12, 0.25, 0.6), 1.5],
	"news": [Vector3(0.45, 1.05, 0.4), Color(0.85, 0.6, 0.1), 1.0],
}
const LAMP_SIZE := Vector3(0.25, 5.0, 0.25)

var _lamp_shape := BoxShape3D.new()
var _small_shapes := {}
var _lamp_mesh: ArrayMesh

func _init() -> void:
	_build.call_deferred()

func _build() -> void:
	_materials()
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
	for c in CityLayout.core_cells():   # the others belong to build_land.gd
		if DirAccess.dir_exists_absolute(cells_dir.path_join(WorldGrid.cell_name(c))):
			_remove_tree(cells_dir.path_join(WorldGrid.cell_name(c)))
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

# --- City scene: environment, resident terrain, markers --------------------------------------

func _build_city_scene() -> bool:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	BuildKit.add_environment(world)
	var terrain := await LandKit.add_ground(self, world, TERRAIN_DIR)
	LandKit.add_water(world)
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
	var err := BuildKit.save_scene(world, SCENE_PATH)
	print("city scene: regions=%d save=%s" % [terrain.data.get_region_count(), error_string(err)])
	world.free()
	return err == OK

# --- One cell ---------------------------------------------------------------------------------

func _rng_for(c: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([CityLayout.SEED, c.x, c.y])
	return rng

# --- Shared meshes ------------------------------------------------------------------------------

## The street lamp (a unit box in size, scaled by
## the prop: 0.25 × 5 × 0.25 m).
func _build_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.16, 0.17, 0.18)
	BuildKit.add_box(lamp, Vector3(0, 0, 0), Vector3(0.45, 1.0, 0.45), dark, false)
	BuildKit.add_box(lamp, Vector3(0, -0.45, 0), Vector3(1.0, 0.1, 1.0), dark, false)
	BuildKit.add_box(lamp, Vector3(0, 0.49, 3.0), Vector3(0.36, 0.018, 6.0), dark, true)
	BuildKit.add_box(lamp, Vector3(0, 0.478, 6.0), Vector3(1.1, 0.022, 2.6), Color(0.95, 0.93, 0.82), true)
	_lamp_mesh = _keep(lamp, MESH_DIR + "/lamp.res")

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

	_add_land_roads(cell, c, false)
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
