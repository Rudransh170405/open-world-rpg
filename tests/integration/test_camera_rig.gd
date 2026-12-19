extends TestCase
## CameraRig: the camera never ends up inside a wall on a scripted path (roadmap M1 test),
## and a teleport is a hard cut, not a swoop across the map.

const CHARACTER := "res://actors/character/character.tscn"
const RIG := "res://camera/camera_rig.tscn"

func test_no_clip_and_teleport_cut() -> bool:
	var p := M1Layout.PLAYER_SPAWN
	var f := await M1Fixture.create(tree, p)
	var pawn: CharacterPawn = f.spawn(CHARACTER, p)
	# A wall 2 m behind the player: the default orbit (4 m back) would put the camera inside it.
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD_STATIC
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 10, 1)
	shape.shape = box
	wall.add_child(shape)
	f.world.add_child(wall)
	wall.global_position = p + Vector3(0, 5, 2.5)          # near face at z + 2.0
	var near_face := p.z + 2.0

	var rig: CameraRig = (load(RIG) as PackedScene).instantiate()
	f.world.add_child(rig)
	rig.set_target(pawn)
	rig.yaw = 0.0                                          # camera behind = +z
	await f.frames(10)

	var space := f.world.get_world_3d().direct_space_state
	var worst_z := -INF
	var inside := 0
	var min_arm := INF
	for i in 150:   # walk 2.5 s sideways along the wall, then swing the camera
		pawn.intent.move = Vector3(1, 0, 0) if i < 90 else Vector3.ZERO
		if i >= 90:
			rig.yaw += 0.03
		await tree.process_frame
		var cam := rig.camera.global_position
		worst_z = maxf(worst_z, cam.z)
		if i < 90:
			min_arm = minf(min_arm, rig.arm.get_hit_length())
		var q := PhysicsPointQueryParameters3D.new()
		q.position = cam
		q.collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN
		if not space.intersect_point(q).is_empty():
			inside += 1
	assert_eq(inside, 0, "camera never inside geometry")
	assert_true(worst_z < near_face, "camera stays on the player's side of the wall (max z %.2f < %.2f)" % [worst_z, near_face])
	assert_true(min_arm < 2.0, "spring arm shortened by the wall (%.2f m)" % min_arm)

	# Pitch clamp.
	rig.pitch = deg_to_rad(-170.0)
	rig.behaviour.update_rig(rig, 0.016, Vector2.ZERO)
	assert_near(rad_to_deg(rig.pitch), -80.0, 0.01, "pitch clamped at -80°")

	# Teleport: the camera must be near the player one frame later.
	wall.free()
	pawn.teleport(p + Vector3(150, 0.1, 0))
	await tree.process_frame
	await tree.process_frame
	var orbit := rig.behaviour_named("OrbitFollow") as OrbitFollow
	var want := pawn.global_position + Vector3.UP * orbit.pivot_height + Basis(Vector3.UP, rig.yaw) * Vector3.RIGHT * orbit.shoulder_offset
	var d := rig.pivot.global_position.distance_to(want)
	assert_true(d < 0.2, "teleport cuts: pivot on the player next frame (%.2f m off)" % d)
	print("METRIC camera worst_z=%.2f near_face=%.2f min_arm=%.2f teleport_pivot_error=%.2f" % [worst_z, near_face, min_arm, d])
	rig.free()
	f.free_all()
	return true
