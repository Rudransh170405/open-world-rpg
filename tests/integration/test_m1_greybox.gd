extends TestCase
## The M1 greybox scene (built by tools/greybox/build_m1_greybox.gd) loads, its terrain is
## flat under the road loop and hilly outside, and terrain collision holds along the road.

const SCENE := "res://world/m1/m1_greybox.tscn"

func test_greybox_layout() -> bool:
	var cam := Camera3D.new()
	cam.position = Vector3(-400, 20, -150)
	tree.root.add_child(cam)
	var world: Node3D = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(world)
	await tree.process_frame
	var t: Node3D = world.get_node("Terrain3D")
	t.set_camera(cam)
	t.collision_target = cam   # dynamic collision is built around this node

	assert_eq(t.collision_layer, 2, "terrain on physics layer 2 (terrain)")
	assert_eq(t.get_child_count(false) > 0 and world.get_node("Terrain3D").scene_file_path == "", true, "terrain node present")
	assert_eq(t.data.get_region_count(), 4, "4 regions (2 × 2, 512 m each)")
	assert_near(t.vertex_spacing, 2.0, 0.001, "2 m vertex spacing (D-04)")
	var max_road := 0.0
	for p in M1Layout.road_points(25.0):
		max_road = maxf(max_road, absf(t.data.get_height(p)))
	assert_near(max_road, 0.0, 0.01, "road loop is flat (max |height| on centreline)")
	assert_true(t.data.get_height(Vector3(480, 0, 480)) > 5.0, "hills outside the flat zone")
	assert_near(t.data.get_height(M1Layout.PLAYER_SPAWN), 0.0, 0.01, "spawn on flat ground")

	assert_true(world.get_node("Static/Buildings").get_child_count() >= 50, "town has buildings")
	assert_eq(world.get_node("Static/TestCourse").get_child_count(), 9, "3 steps + 3 ramps + 3 ramp platforms")
	assert_true(world.has_node("Markers/PlayerSpawn") and world.has_node("Markers/CarSpawn"), "spawn markers")
	assert_true(world.has_node("Actors"), "Actors node")
	var sun: DirectionalLight3D = world.get_node("Environment/Sun")
	assert_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "sun: 2 cascades")
	assert_near(sun.directional_shadow_max_distance, 80.0, 0.01, "sun: shadows to 80 m")

	# Terrain collision along the west straight: move the collision target, ray down.
	var space := world.get_world_3d().direct_space_state
	var hits := 0
	for z in [-140.0, -60.0, 0.0, 60.0, 140.0]:
		cam.position = Vector3(-400, 20, z)
		for i in 5:   # Terrain3D rebuilds dynamic collision in its process step
			await tree.process_frame
		var q := PhysicsRayQueryParameters3D.create(Vector3(-400, 10, z), Vector3(-400, -10, z), 2)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(hit.position.y) < 0.05:
			hits += 1
	assert_eq(hits, 5, "terrain collision under the road (5 samples)")

	world.get_node("Terrain3D").free()
	world.free()
	cam.free()
	return true
