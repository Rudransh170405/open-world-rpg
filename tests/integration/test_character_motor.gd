extends TestCase
## CharacterMotor on the M1 greybox: lands, walks on terrain, step and slope limits, jump height.
## The measured numbers are printed as METRIC lines for docs/M1_METRICS.md.

const CHARACTER := "res://actors/character/character.tscn"

func _drive(pawn: CharacterPawn, f: M1Fixture, dir: Vector3, seconds: float, sprint := false) -> void:
	for i in int(seconds * 60.0):
		pawn.intent.move = dir
		pawn.intent.sprint = sprint
		await tree.physics_frame

func test_lands_and_walks_on_terrain() -> bool:
	var start := M1Layout.PLAYER_SPAWN + Vector3(0, 2, 0)
	var f := await M1Fixture.create(tree, start)
	var pawn: CharacterPawn = f.spawn(CHARACTER, start)
	var landed := [false]
	pawn.motor.landed.connect(func(_v: float) -> void: landed[0] = true)
	await f.frames(60)
	assert_true(landed[0], "landed signal fired")
	assert_true(pawn.is_on_floor(), "on floor after 1 s")
	assert_near(pawn.global_position.y, 0.0, 0.05, "standing on flat terrain")

	var x0 := pawn.global_position
	await _drive(pawn, f, Vector3(0, 0, -1), 2.0)
	var run := pawn.motor.horizontal_speed()
	assert_near(run, pawn.motor.def.run_speed, 0.1, "reaches run speed")
	assert_true(pawn.global_position.distance_to(x0) > 8.0, "moved > 8 m in 2 s")
	await _drive(pawn, f, Vector3(0, 0, -1), 1.5, true)
	var sprint := pawn.motor.horizontal_speed()
	assert_near(sprint, pawn.motor.def.sprint_speed, 0.1, "reaches sprint speed")
	await _drive(pawn, f, Vector3(0, 0, -0.3), 1.0)
	var walk := pawn.motor.horizontal_speed()
	assert_near(walk, pawn.motor.def.walk_speed, 0.1, "half-stick walks")
	assert_true(pawn.is_on_floor(), "still grounded")
	print("METRIC walk_speed=%.2f run_speed=%.2f sprint_speed=%.2f" % [walk, run, sprint])
	f.free_all()
	return true

func test_steps() -> bool:
	var o := M1Layout.COURSE_ORIGIN
	var f := await M1Fixture.create(tree, o)
	var results := []
	for k in M1Layout.STEP_HEIGHTS.size():
		var h: float = M1Layout.STEP_HEIGHTS[k]
		var start := o + Vector3(-6, 0.05, k * 12.0)
		var pawn: CharacterPawn = f.spawn(CHARACTER, start)
		await f.frames(10)
		await _drive(pawn, f, Vector3(1, 0, 0), 1.5)
		var on_top := pawn.global_position.y > h - 0.05 and pawn.is_on_floor()
		results.append(on_top)
		print("METRIC step %.2f m -> climbed=%s" % [h, on_top])
		pawn.free()
	assert_true(results[0], "climbs 0.20 m step")
	assert_true(results[1], "climbs 0.35 m step (step_height)")
	assert_true(not results[2], "blocked by 0.50 m step")
	f.free_all()
	return true

func test_slopes() -> bool:
	var o := M1Layout.COURSE_ORIGIN
	var f := await M1Fixture.create(tree, o)
	var tops := {}
	for k in M1Layout.RAMP_ANGLES.size():
		var a: float = M1Layout.RAMP_ANGLES[k]
		var start := o + Vector3(20, 0.05, k * 14.0 - 3.0)
		var pawn: CharacterPawn = f.spawn(CHARACTER, start)
		await f.frames(10)
		var peak := 0.0
		for i in 180:
			pawn.intent.move = Vector3(0, 0, 1)
			await tree.physics_frame
			peak = maxf(peak, pawn.global_position.y)
		tops[a] = peak
		print("METRIC ramp %d deg -> highest point %.2f m" % [int(a), peak])
		pawn.free()
	assert_near(tops[30.0], M1Layout.RAMP_HEIGHT, 0.05, "walks up 30° ramp to the platform")
	assert_true(tops[50.0] < 0.5, "can't walk up 50° ramp")
	f.free_all()
	return true

func test_jump_height() -> bool:
	var start := M1Layout.PLAYER_SPAWN
	var f := await M1Fixture.create(tree, start)
	var pawn: CharacterPawn = f.spawn(CHARACTER, start)
	await f.frames(30)
	var y0 := pawn.global_position.y
	pawn.intent.jump_pressed = true
	var peak := y0
	var airtime := 0
	for i in 120:
		pawn.intent.jump_held = true
		await tree.physics_frame
		peak = maxf(peak, pawn.global_position.y)
		if not pawn.is_on_floor():
			airtime += 1
	assert_near(peak - y0, pawn.motor.def.jump_height, 0.08, "full jump height")
	assert_true(pawn.is_on_floor(), "lands again")
	# Short hop: release right away.
	await f.frames(10)
	var y1 := pawn.global_position.y
	pawn.intent.jump_pressed = true
	var short_peak := y1
	for i in 90:
		pawn.intent.jump_held = i < 3
		await tree.physics_frame
		short_peak = maxf(short_peak, pawn.global_position.y)
	assert_true(short_peak - y1 < (peak - y0) * 0.6, "short tap gives a lower jump")
	print("METRIC jump_full=%.2f m airtime=%.2f s jump_tap=%.2f m" % [peak - y0, airtime / 60.0, short_peak - y1])
	f.free_all()
	return true
