extends TestCase
## Terrain3D (pinned, see addons/terrain_3d/PINNED.md) loads on this Godot, stores heights,
## and its collision holds a Jolt rigid body. Same checks as docs/audit/scripts/t3d_test.gd.

func test_heightmap_and_collision() -> bool:
	assert_true(ClassDB.class_exists("Terrain3D"), "Terrain3D class registered")
	if not ClassDB.class_exists("Terrain3D"):
		return true
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.collision_mode = 1   # DYNAMIC_GAME
	t.free_editor_textures = false   # no saved Assets resource in a test
	var cam := Camera3D.new()
	cam.position = Vector3(128, 50, 128)
	tree.root.add_child(cam)
	tree.root.add_child(t)
	await tree.process_frame
	t.set_camera(cam)
	assert_true(t.data != null, "terrain data exists after entering the tree")
	if t.data == null:
		return true

	var img := Image.create_empty(512, 512, false, Image.FORMAT_RF)
	for y in 512:
		for x in 512:
			img.set_pixel(x, y, Color(x * 0.05, 0, 0, 1))   # ramp 0 m → 25.6 m along +x
	t.data.import_images([img, null, null], Vector3.ZERO, 0.0, 1.0)
	assert_near(t.data.get_height(Vector3(200, 0, 100)), 10.0, 0.1, "height at x=200")

	var ball := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	shape.shape = sphere
	ball.add_child(shape)
	ball.position = Vector3(100, 30, 100)
	tree.root.add_child(ball)
	t.collision_target = ball
	for i in 240:
		await tree.physics_frame
	var ground: float = t.data.get_height(Vector3(ball.position.x, 0, ball.position.z))
	assert_near(ball.position.y, ground + 0.5, 0.3, "ball rests on terrain")
	t.free()   # free terrain before its camera, so it never looks for a missing camera
	return true
