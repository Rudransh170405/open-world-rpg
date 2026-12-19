extends SceneTree
# Terrain3D: import a generated heightmap, read heights back, and land a Jolt RigidBody on its collision.
func _initialize() -> void:
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	print("Terrain3D version: ", t.get_version())
	t.region_size = 256
	t.collision_mode = 1   # DYNAMIC_GAME
	root.add_child(t)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(128, 50, 128)
	t.set_camera(cam)
	await process_frame
	if t.data == null:
		print("FAIL: terrain.data is null after entering tree"); quit(1); return
	var img := Image.create_empty(512, 512, false, Image.FORMAT_RF)
	for y in 512:
		for x in 512:
			img.set_pixel(x, y, Color(x * 0.05, 0, 0, 1))   # ramp: 0 m at x=0 to ~25.6 m at x=512
	var t0 := Time.get_ticks_usec()
	t.data.import_images([img, null, null], Vector3(0, 0, 0), 0.0, 1.0)
	print("import 512x512: %.1f ms, regions: %d" % [(Time.get_ticks_usec() - t0) / 1000.0, t.data.get_region_count()])
	var h: float = t.data.get_height(Vector3(200, 0, 100))
	print("height at x=200: %.2f (expected 10.00)" % h)
	var ball := RigidBody3D.new(); var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.5
	cs.shape = sp; ball.add_child(cs); ball.position = Vector3(100, 30, 100); root.add_child(ball)
	t.collision_target = ball
	for i in 240: await physics_frame
	var expect: float = t.data.get_height(Vector3(ball.position.x, 0, ball.position.z)) + 0.5
	print("ball y %.2f, terrain+radius %.2f, x drift %.2f (rolls downhill toward -x)" % [ball.position.y, expect, ball.position.x - 100])
	var ok := absf(h - 10.0) < 0.1 and absf(ball.position.y - expect) < 0.3 and ball.position.y < 25
	quit(0 if ok else 1)
