extends TestCase
## main.tscn boots the chosen world: the city streams around whatever the player controls,
## the M1 greybox still boots without a streamer. (game.gd, M2 step 6)

const MAIN := preload("res://main.tscn")

func _boot(world_name: String) -> Node:
	var main := MAIN.instantiate()
	main.world_name = world_name
	tree.root.add_child(main)
	return main

func _done(main: Node) -> void:
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()

func test_world_from_args() -> bool:
	var g := load("res://game/game.gd")
	assert_eq(g.world_from_args(PackedStringArray()), "city", "default world is the city")
	assert_eq(g.world_from_args(PackedStringArray(["--world=m1"])), "m1", "--world=m1")
	assert_eq(g.world_from_args(PackedStringArray(["--perf-route"])), "m1", "M1 route implies m1")
	assert_eq(g.world_from_args(PackedStringArray(["--world=city", "--perf-route"])), "city", "explicit world wins")
	return true

func test_city_boot_streams_around_the_pawn() -> bool:
	var main := _boot("city")
	var s: WorldStreamer = main.streamer
	assert_true(s != null, "city has a WorldStreamer")
	if s == null:
		_done(main)
		return true
	var spawn_cell := WorldGrid.cell_of(CityLayout.PLAYER_SPAWN)
	assert_true(s.is_loaded(spawn_cell), "spawn cell loaded before the first frame (prime)")
	for i in 90:
		await tree.physics_frame
	assert_true(s.focus == main.player, "streamer follows the player")
	assert_eq(s.loaded_cells().size(), 15, "15 cells around the west-edge spawn (5 × 3 inside the core)")
	assert_near(main.player.global_position.y, 0.0, 0.1, "player standing on the city ground")
	var label := main.get_node("UI/Label") as Label
	assert_eq(label.text, main.HINT_SHORT, "a short hint")
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	f1.pressed = true
	main._unhandled_key_input(f1)
	assert_true(label.text.begins_with("City:"), "F1 shows all city controls")
	assert_true(DebugOverlay.streaming_line(s).contains("cells 15"), "overlay streaming line")

	# Get in the car: the streamer's focus moves to it.
	var car: VehiclePawn = main.car
	main.player.teleport(car.global_position + car.global_basis.x * 1.6 + Vector3(0, -0.5, 0), 0.0)
	await tree.physics_frame
	await tree.physics_frame
	assert_true(main.controller.try_enter_vehicle(), "player gets in the car")
	assert_true(s.focus == car, "streamer follows the car")
	# Move the car 1000 m east to cell (1,0), 4 cells from the spawn: the ring follows, the spawn cell goes.
	car.global_position += Vector3(1000, 0, 0)
	car.reset_physics_interpolation()
	var n := 0
	while not s.is_settled() and n < 2000:
		await tree.process_frame
		n += 1
	var fc := WorldGrid.cell_of(car.global_position)
	assert_true(s.is_loaded(fc) and not s.is_loaded(spawn_cell), "ring moved with the car (%s)" % fc)
	_done(main)
	return true

func test_m1_boot_still_works() -> bool:
	var main := _boot("m1")
	for i in 30:
		await tree.physics_frame
	assert_true(main.streamer == null, "M1 world has no streamer")
	assert_true(main.terrain != null and main.world.has_node("Static/Buildings"), "M1 greybox loaded")
	assert_near(main.player.global_position.y, 0.0, 0.1, "player on the M1 ground")
	_done(main)
	return true

func test_city_enemy_wave_and_respawn() -> bool:
	var main := _boot("city")
	for i in 30:
		await tree.physics_frame
	var wave: Array[CharacterPawn] = main.spawn_enemies()
	assert_eq(wave.size(), 3, "J spawns two brawlers and an archer")
	for e in wave:
		var d: float = e.global_position.distance_to(main.player.global_position)
		assert_true(d > 4.0 and d < 17.0, "%s spawned %.1f m away" % [e.name, d])
		assert_true(e.is_in_group(&"enemies"), "%s is an enemy" % e.name)
	main.spawn_enemies()
	main.spawn_enemies()
	var alive := (main.enemies as Array).filter(func(e: Node) -> bool: return is_instance_valid(e)).size()
	assert_true(alive <= 6, "at most 6 alive (%d)" % alive)
	var p: CharacterPawn = main.player
	p.global_position += Vector3(5, 0, 0)
	p.health.apply_damage(DamageEvent.make(1000.0, DamageEvent.Type.MELEE, wave[0], p.global_position, Vector3.ZERO))
	assert_true(p.health.dead, "player down")
	for i in int((main.RESPAWN_DELAY + 0.5) * 60.0):
		await tree.physics_frame
	assert_true(not p.health.dead and p.health.fraction() > 0.99, "back up with full health")
	for i in 1200:   # the camera flies there with him
		if not main.story.stage.flying():
			break
		await tree.physics_frame
	assert_true(not main.story.stage.flying(), "the flight ends")
	assert_true(p.global_position.distance_to(main._spawn.global_position) < 1.0, "at the spawn")
	_done(main)
	return true
