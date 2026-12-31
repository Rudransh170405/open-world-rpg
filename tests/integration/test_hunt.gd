extends StoryCase
## Meridian's collectors: who sees a power rings them up, they come, look, lose him, get in a car.

const GAME := preload("res://main.tscn")

func after_all() -> void:
	Settings.values.hunters = true

func _person(at: Vector3) -> CharacterPawn:
	var p := pop.spawn_at(at)
	(p.get_node(^"Brain") as PedController).waypoints = PackedVector3Array([at, at + Vector3(3, 0, 0)])
	return p

func test_somebody_rings_them() -> bool:
	await setup()
	var h := st.hunt
	h.shown()
	assert_eq(h.callers.size(), 0, "nobody about: nobody rings")
	var p := _person(Vector3(2, 0, -10))
	await ticks(20)
	h.shown()
	assert_eq(h.callers.size(), 1, "who sees it rings Meridian")
	var b := p.get_node(^"Brain") as PedController
	assert_true(b.calling and b._hold == &"phone", "with a phone at the ear")
	h.ask(h.callers[0])
	await ticks(5)
	assert_true(h.callers.is_empty() and not b.calling and h.level == 0, "talked out of it")
	b._go(PedController.State.WALK)
	h.shown()
	assert_eq(h.callers.size(), 1, "again")
	b.scare(player.global_position)
	await ticks(5)
	assert_true(h.callers.is_empty(), "who runs doesn't ring")
	b._flee_t = 0.0
	b._go(PedController.State.IDLE)
	h.shown()
	await ticks(int(Hunt.CALL * 60.0) + 20)
	assert_eq(h.level, 1, "told: they come")
	st.profile.set_flag("ordinary")
	await ticks(5)
	assert_eq(h.level, 0, "nobody hunts an ordinary man")
	await done()
	return true

func test_they_come_look_and_lose_him() -> bool:
	await setup()
	player.health.invulnerable = true
	var h := st.hunt
	h.last = player.global_position
	h.raise()
	var closest := INF
	for i in 60 * 40:
		await tree.physics_frame
		for m in h.men:
			closest = minf(closest, m.global_position.distance_to(player.global_position))
		if closest < 2.5:
			break
	assert_eq(h.men.size(), 2, "two on foot")
	assert_true(closest < 2.5, "they find him where he stands (%.1f m)" % closest)
	assert_true(h.seen(), "and see him")
	# gone: they look where he was
	player.teleport(Vector3(330, 0, 330))
	var n := 0
	while h.level > 0 and n < 60 * 50:
		n += 1
		await tree.physics_frame
	print("    METRIC lost them after %.0f s" % (n / 60.0))
	assert_true(h.level == 0 and n > 60 * 8 and n < 60 * 32, "out of sight long enough, he has lost them")
	assert_true(h.peace > 0.0, "and it is quiet for a while")
	await done()
	return true

func test_they_need_eyes() -> bool:
	await setup()
	var h := st.hunt
	var eye := player.global_position + Vector3(0, 1.7, 30)
	assert_true(h.can_see(eye, Vector3.FORWARD), "in the open")
	assert_true(not h.can_see(eye, Vector3.BACK), "not behind their backs")
	player.motor.crouched = true
	assert_true(not h.can_see(eye, Vector3.FORWARD), "ducked, not from so far")
	player.motor.crouched = false
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(8, 6, 0.4)
	wall.add_child(cs)
	scene.add_child(wall)
	wall.global_position = player.global_position + Vector3(0, 0, 5)
	await ticks(2)
	assert_true(not h.can_see(eye, Vector3.FORWARD), "not through a wall")
	await done()
	return true

func test_beaten_level_by_level() -> bool:
	await setup()
	player.health.invulnerable = true
	var h := st.hunt
	var won := [false]
	h.beaten.connect(func() -> void: won[0] = true)
	h.last = player.global_position
	h.raise()
	var top := 0
	var most := 0
	var powers := false
	for i in 60 * 170:
		await tree.physics_frame
		top = maxi(top, h.level)
		most = maxi(most, h.men.size())
		h.last = player.global_position
		h.lost = 0.0
		if i % 30 == 0:
			for m: CharacterPawn in h.men.duplicate():
				powers = powers or m.get_meta(&"hunter") == "x"
				m.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, player))
			for c: Pursuit in h.cars.duplicate():
				if c.car.global_position.distance_to(player.global_position) < 30.0:
					c._all_out()
		if won[0]:
			break
	assert_eq(top, 3, "each time they send more")
	assert_true(powers, "the last ones bring the one with powers")
	assert_true(most <= Hunt.MAX_MEN, "never more than %d (%d)" % [Hunt.MAX_MEN, most])
	assert_true(won[0] and h.level == 0 and h.peace > 60.0, "until there is nobody left to send")
	await done()
	return true

func test_a_mission_calls_it_off_and_death_costs() -> bool:
	await setup()
	var h := st.hunt
	h.last = player.global_position
	h.raise()
	h.collector("b", Vector3(10, 0, 0))
	st.begin(st.next_mission())
	await ticks(5)
	assert_true(h.level == 0 and h.men.is_empty(), "the story comes first")
	st.runner.abort()
	st.stage.skip()
	await ticks(5)
	st.profile.money = 200
	h.last = player.global_position
	h.raise()
	player.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, null))
	assert_true(h.took and st.profile.money == 140 and h.level == 0, "they empty his pockets ($%d)" % st.profile.money)
	await done()
	return true

func test_the_car() -> bool:
	var g := GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await ticks(5)
	g.player.teleport(Vector3(64, 0.1, 52))
	g.player.health.invulnerable = true
	await ticks(60)
	var h: Hunt = g.story.hunt
	h.level = 2
	h.last = g.player.global_position
	var ok := false
	for i in 200:
		if h.send_car(["b", "b"]):
			ok = true
			break
		await tree.physics_frame
	assert_true(ok, "a car on some street out of sight")
	var p: Pursuit = h.cars[0]
	var from := p.car.global_position
	var off := 0.0
	var n := 0
	while is_instance_valid(p) and h.men.is_empty() and n < 60 * 60:
		n += 1
		h.lost = 0.0
		await tree.physics_frame
		if is_instance_valid(p) and is_instance_valid(p.car):
			off = maxf(off, absf(p.car.global_position.y - CarModel.GROUND))
	print("    METRIC the car came %.0f m in %.0f s, off the ground %.2f m" % [from.distance_to(g.player.global_position), n / 60.0, off])
	assert_eq(h.men.size(), 2, "it finds him, and they get out")
	assert_true(h.men.is_empty() or h.men[0].global_position.distance_to(g.player.global_position) < 26.0, "beside him")
	assert_true(off < 1.0, "it stays on the road")
	g.queue_free()
	await ticks(5)
	return true

func test_out_of_the_car() -> bool:
	var g := GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await ticks(5)
	g.player.teleport(Vector3(-40, 0.1, 58))
	g.player.health.invulnerable = true
	await ticks(60)
	var c := CarModel.make(&"sedan")
	c.position = Vector3(-37, 0.8, 58)
	c.rotation.y = PI / 2
	g.player.get_parent().add_child(c)
	await ticks(30)
	assert_true(g.controller.try_enter_vehicle(), "he sits in a car")
	var h: Hunt = g.story.hunt
	h.level = 1
	h.last = g.player.global_position
	h._known_car = g.controller.vehicle.get_instance_id()
	h.collector("b", Vector3(-22, 0.1, 58))
	var n := 0
	while g.controller.vehicle != null and n < 60 * 15:
		n += 1
		await tree.physics_frame
	assert_true(g.controller.vehicle == null, "standing about in it, he is pulled out (%.0f s)" % (n / 60.0))
	assert_true(g.player.visible, "and stands in the street")
	# what it costs: the thinking of six men and two cars, timed itself (the engine's own number
	# is a once-a-second peak of everything)
	for m in h.men.duplicate():
		m.free()
	h.men.clear()
	h.level = 3
	for i in 6:
		h.collector("x" if i == 0 else "b", Vector3(-60 + i * 8.0, 0.1, 57))
	for i in 40:
		if h.cars.size() < 2:
			h.send_car(["b"])
	assert_eq(h.cars.size(), 2, "two cars")
	var all: Array = []
	for i in 300:
		h.lost = 0.0
		await tree.physics_frame
		var t := 0
		for b: Node in h.men.map(func(m: Node) -> Node: return m.get_node(^"Brain")) + h.cars:
			b.set_physics_process(false)
			var t0 := Time.get_ticks_usec()
			b._physics_process(1.0 / 60.0)
			t += Time.get_ticks_usec() - t0
		h.set_process(false)
		var t1 := Time.get_ticks_usec()
		h._process(1.0 / 60.0)
		all.append((t + Time.get_ticks_usec() - t1) / 1000.0)
	all.sort()
	print("    METRIC six hunters and two cars think %.2f ms a step (median), %.2f (p95)" % [all[150], all[285]])
	assert_true(all[150] < 1.5, "they are affordable")
	g.queue_free()
	await ticks(5)
	return true
