extends TestCase
## The baked M2 city core (tools/world/build_city_core.gd): every core cell has its four files,
## loads, adds to the tree inside the streaming budget, collides, and its props change state.

const ADD_BUDGET_MS := 2.0   # M2 plan: add_child of one full cell

func test_every_core_cell_has_its_files() -> bool:
	for c in CityLayout.core_cells():
		for p in [WorldGrid.cell_scene_path(c), WorldGrid.cell_hlod_path(c), WorldGrid.cell_nav_path(c), WorldGrid.cell_data_path(c)]:
			assert_true(ResourceLoader.exists(p), "exists: " + p)
	var country := 0
	for x in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
		for z in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
			var c := Vector2i(x, z)
			if not CityLayout.in_core(c) and ResourceLoader.exists(WorldGrid.cell_scene_path(c)):
				country += 1
				assert_true(ResourceLoader.exists(WorldGrid.cell_hlod_path(c)), "%s has a far version" % c)
	assert_true(country > 350, "the country has its cells too (%d)" % country)
	return true

func test_cell_contents_and_add_time() -> bool:
	var times: Array[float] = []
	var worst := ""
	var mem_deltas: Array[float] = []
	for c in CityLayout.core_cells():
		var ps := load(WorldGrid.cell_scene_path(c)) as PackedScene
		var data := load(WorldGrid.cell_data_path(c)) as CellData
		var nav := load(WorldGrid.cell_nav_path(c)) as NavigationMesh
		var hlod := load(WorldGrid.cell_hlod_path(c)) as PackedScene
		assert_true(ps != null and data != null and nav != null and hlod != null, "cell %s loads" % c)
		if ps == null or data == null or nav == null or hlod == null:
			continue
		var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
		var cell := ps.instantiate() as Cell
		cell.prepare()   # the streamer does this on the worker thread
		var t0 := Time.get_ticks_usec()
		tree.root.add_child(cell)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		times.append(ms)
		if ms >= times.max():
			worst = str(c)
		mem_deltas.append((Performance.get_monitor(Performance.MEMORY_STATIC) - mem0) / 1048576.0)
		assert_eq(cell.cell, c, "cell %s knows its coords" % c)
		assert_eq(cell.position, WorldGrid.cell_origin(c), "cell %s at its origin" % c)
		assert_eq(cell.prop_count(), data.prop_ids.size(), "cell %s props match its data" % c)
		# Each loaded copy builds its own props MultiMesh from its Prop nodes (the saved one is empty).
		var mm := (cell.get_node("Props/Visual") as MultiMeshInstance3D).multimesh
		var lamps := (cell.get_node("Props/Lamps") as MultiMeshInstance3D).multimesh
		assert_eq(mm.instance_count + lamps.instance_count, cell.prop_count(), "cell %s draws one instance per prop" % c)
		var twin := ps.instantiate() as Cell
		tree.root.add_child(twin)
		var twin_mm := (twin.get_node("Props/Visual") as MultiMeshInstance3D).multimesh
		assert_true(twin_mm != mm, "cell %s: a second copy gets its own MultiMesh" % c)
		twin.free()
		assert_true(data.car_spawns.size() > 0, "cell %s has car spawns" % c)
		assert_true(nav.get_polygon_count() > 0, "cell %s nav baked" % c)
		var h := hlod.instantiate()
		assert_true(h.get_child_count() > 0, "cell %s hlod has meshes" % c)
		h.free()
		cell.free()
	times.sort()
	var med := times[times.size() / 2]
	var mx: float = times.max()
	print("    cell add_child: median %.2f ms, max %.2f ms (%s); static mem per cell ~%.2f MiB" % [med, mx, worst,
			mem_deltas.reduce(func(a, b): return a + b, 0.0) / mem_deltas.size()])
	assert_true(med < ADD_BUDGET_MS, "median cell add < %.0f ms (%.2f)" % [ADD_BUDGET_MS, med])
	return true

func test_buildings_collide_and_props_break() -> bool:
	var c := Vector2i(0, 0)
	var cell := (load(WorldGrid.cell_scene_path(c)) as PackedScene).instantiate() as Cell
	tree.root.add_child(cell)
	await tree.physics_frame
	await tree.physics_frame
	var space := cell.get_world_3d().direct_space_state
	# A ray straight down through the middle of the first building hits its roof.
	var shape := cell.get_node("Buildings").get_child(1) as CollisionShape3D   # child 0 is the mesh
	var top := cell.position + shape.position + Vector3(0, (shape.shape as BoxShape3D).size.y * 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(top + Vector3(0, 20, 0), top - Vector3(0, 5, 0), Layers.WORLD_STATIC)
	var hit := space.intersect_ray(q)
	assert_true(not hit.is_empty(), "ray hits a building roof")
	if not hit.is_empty():
		assert_near(hit.position.y, top.y, 0.05, "roof height")
	# Props: destroy one -> its collision goes and its MultiMesh instance collapses.
	var p := cell.prop(3)
	assert_true(p != null, "prop 3 exists")
	if p != null:
		p.destroy()
		assert_true(p.destroyed and p.collision_layer == 0, "destroyed prop stops colliding")
		# The headless (dummy) renderer keeps no MultiMesh data, so the visual check needs a GPU.
		var mm := (cell.get_node("Props/Lamps" if p.lamp else "Props/Visual") as MultiMeshInstance3D).multimesh
		if DisplayServer.get_name() != "headless":
			assert_near(mm.get_instance_transform(p.mm_index).basis.get_scale().length(), 0.0, 0.001, "instance hidden")
	cell.free()
	WorldState.clear()   # destroy() recorded a delta; don't leak it into later tests
	return true
