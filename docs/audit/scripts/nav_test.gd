extends SceneTree
# Bake a navmesh from a floor + a wall at runtime, then query a path around the wall.
func _initialize() -> void:
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = nm
	root.add_child(region)
	var floor := StaticBody3D.new(); var fc := CollisionShape3D.new(); var fb := BoxShape3D.new()
	fb.size = Vector3(40, 1, 40); fc.shape = fb; floor.add_child(fc); region.add_child(floor)
	var wall := StaticBody3D.new(); var wc := CollisionShape3D.new(); var wb := BoxShape3D.new()
	wb.size = Vector3(1, 4, 30); wc.shape = wb; wall.add_child(wc); wall.position = Vector3(0, 2, -5); region.add_child(wall)
	await physics_frame
	var t0 := Time.get_ticks_usec()
	region.bake_navigation_mesh(false)
	var bake_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("polygons baked: ", nm.get_polygon_count(), " in %.1f ms" % bake_ms)
	for i in 3: await physics_frame
	var map := region.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	var path := NavigationServer3D.map_get_path(map, Vector3(-8, 0.5, -10), Vector3(8, 0.5, -10), true)
	var length := 0.0
	for i in range(1, path.size()): length += path[i].distance_to(path[i - 1])
	print("path points: ", path.size(), " length: %.1f m (straight line 16 m; must detour round wall)" % length)
	quit(0 if path.size() > 2 and length > 20.0 else 1)
