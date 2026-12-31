extends TestCase
## His hands look alive in every gait (owner, 2026-12-31: "why his hands look u shaped").

func _bend(sk: Skeleton3D, finger: String) -> float:
	var at := func(j: int) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(finger + str(j))).origin
	return rad_to_deg(((at.call(2) - at.call(1)) as Vector3).angle_to(at.call(4) - at.call(3)))

func test_hands_hang_run_and_strike() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var w := Node3D.new()
	tree.root.add_child(w)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(300, 1, 300)
	shape.position.y = -0.5
	ground.add_child(shape)
	w.add_child(ground)
	var p := (load("res://actors/character/character.tscn") as PackedScene).instantiate()
	w.add_child(p)
	p.teleport(Vector3.ZERO, 0.0)
	var sk := p.get_node("Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	assert_true(sk.has_node("HandRelax"), "the hands are looked after")
	var seen := {}
	(sk.get_node("HandRelax") as HandRelax).modification_processed.connect(func() -> void:
		for side: String in ["Left", "Right"]:
			seen[side] = [_bend(sk, side + "HandIndex"), _bend(sk, side + "HandRing")])
	for gait: Array in [["standing", 0.0, false, 12.0], ["walking", 0.4, false, 20.0], ["running", 1.0, true, 45.0]]:
		for i in 90:
			p.intent.move = Vector3(0, 0, -1) * float(gait[1])
			p.intent.sprint = gait[2]
			await tree.physics_frame
		await tree.process_frame
		for side: String in seen:
			for bend: float in seen[side]:
				assert_true(bend > gait[3], "%s: the %s fingers are bent (%.0f degrees)" % [gait[0], side.to_lower(), bend])
	p.intent.move = Vector3.ZERO
	p.intent.sprint = false
	for i in 60:
		await tree.physics_frame
	p.weapons.equip(0)
	p.intent.fire_pressed = true
	for i in 14:
		await tree.physics_frame
	await tree.process_frame
	for side: String in seen:
		assert_true(seen[side][0] > 110.0, "a blow is struck with a fist (%s: %.0f degrees)" % [side, seen[side][0]])
	w.queue_free()
	await tree.process_frame
	return true
