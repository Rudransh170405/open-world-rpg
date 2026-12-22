extends StoryCase
## The city is there to be used: every place's pastime begins, works and lets him go again; and the
## way from his flat to the street can really be walked.

func _until(what: Callable, n := 900) -> bool:
	for i in n:
		if what.call():
			return true
		await tree.physics_frame
	return false

func test_what_the_city_offers() -> bool:
	var kinds := {}
	for e in PastimePlaces.all():
		kinds[e.text] = int(kinds.get(e.text, 0)) + 1
		if e.do == &"order":
			assert_true(PastimePlaces.menus().has(e.menu), "a menu for %s" % e.menu)
	for t: String in ["do pull-ups", "order something", "dance", "join the dancers", "sit down", "wait for the bus", "throw a few hoops", "order a drink", "buy an ice cream",
			"light a candle", "borrow a book and read", "hit the bag", "lift the barbell", "Bakery: look inside"]:
		assert_true(int(kinds.get(t, 0)) >= 1, "somewhere he can: %s" % t)
	assert_true(kinds.size() >= 45, "%d different things to do" % kinds.size())
	for m: Dictionary in PastimePlaces.menus().values():
		assert_true(m.things.size() >= 1 and m.told != "", "a menu has something")
	return true

func test_each_one_works() -> bool:
	await setup()
	var done_ := {}
	for e in PastimePlaces.all():
		var what := "%s %s" % [e.do, e.text]
		if done_.has(what) or e.do in [&"order", &"ride", &"cinema", &"hotel"]:
			continue
		done_[what] = true
		player.teleport(e.pos + Vector3.UP * 0.05, 0.0)
		st.profile.money = 50
		await ticks(2)
		st.pastimes.begin(e)
		assert_true(st.pastimes.active() and st.busy(), "%s begins" % what)
		assert_true(await _until(func() -> bool: return st.pastimes.phase == &"do"), "%s: he gets there" % what)
		for i in 3:
			await ticks(8)
			st.pastimes.hit()
		await ticks(20)
		st.pastimes.leave()
		assert_true(await _until(func() -> bool: return not st.pastimes.active()), "%s: he can stop" % what)
		assert_true(not player.pinned and InputContexts.current() == InputContexts.Context.ON_FOOT, "%s: and is free again" % what)
	await done()
	return true

func test_pull_ups_make_him_stronger() -> bool:
	await setup()
	var e: Dictionary = PastimePlaces.all().filter(func(x: Dictionary) -> bool: return x.text == "do pull-ups")[0]
	player.teleport(e.pos + Vector3.UP * 0.05)
	st.profile.sweat = {"body": 48.0}
	await ticks(2)
	st.pastimes.begin(e)
	await _until(func() -> bool: return st.pastimes.phase == &"do")
	await ticks(40)
	var hands := (Reach.hand(player, "Left") + Reach.hand(player, "Right")) * 0.5
	assert_true(absf(hands.y - e.bar.y) < 0.2, "he hangs on the bar: hands at %.2f, bar at %.2f" % [hands.y, e.bar.y])
	for i in 2:
		st.pastimes.hit()
		await _until(func() -> bool: return st.pastimes.count == i + 1)
	assert_true(st.pastimes.count == 2 and int(st.profile.stats[&"body"]) == 1, "two more, and the body grows")
	var p := Profile.new()
	st.profile.sweat = {"fury": 12.0}
	p.from_dict(JSON.parse_string(JSON.stringify(st.profile.to_dict())))
	assert_true(p.sweat.get("fury", 0.0) == 12.0, "his work is saved")
	await done()
	return true

func test_a_meal() -> bool:
	await setup()
	var e: Dictionary = PastimePlaces.all().filter(func(x: Dictionary) -> bool: return x.text == "order something")[0]
	player.teleport(e.pos + Vector3.UP * 0.05)
	await ticks(2)
	player.health.health = 20.0
	var money := st.profile.money
	st.pastimes.begin(e)
	assert_true(await _until(func() -> bool:
		if st.stage._options.is_empty():
			st.stage.skip()
		return not st.stage._options.is_empty()), "he is asked what he wants")
	st.stage.choose(1)
	assert_true(await _until(func() -> bool: return st.pastimes.phase == &"do", 1500), "he sits down with it")
	assert_true(st.profile.money == money - 8, "and has paid")
	assert_true(await _until(func() -> bool: return not st.pastimes.active(), 3000), "eats it up and gets up")
	assert_true(player.health.health > 45.0, "and feels better")
	await done()
	return true

func test_anywhere_and_interrupted() -> bool:
	await setup()
	st.pastimes.ideas()
	await _until(func() -> bool:
		if st.stage._options.is_empty():
			st.stage.skip()
		return not st.stage._options.is_empty())
	st.stage.choose(0)
	await ticks(3)
	await _until(func() -> bool: return not st.stage._options.is_empty() and st.stage._wait < 0.0)
	st.stage.choose(1)
	assert_true(await _until(func() -> bool: return st.pastimes.phase == &"do"), "he dances where he stands")
	player.health.apply_damage(DamageEvent.make(5.0, DamageEvent.Type.EXPLOSION, null))
	assert_true(not st.pastimes.active() and not player.pinned, "a blow ends it at once")
	st.pastimes.begin({do = &"flow", clips = Pastimes.DANCES, here = true, pos = player.global_position, yaw = 0.0, text = "", near = 1.0})
	st.stage.play([{kind = &"tell", text = "x", when = ""}], {})
	assert_true(not st.pastimes.active() and st.stage.playing, "a scene takes over")
	while st.stage.playing:
		st.stage.skip()
		await tree.physics_frame
	assert_true(InputContexts.current() == InputContexts.Context.ON_FOOT, "and everything is as before")
	await done()
	return true

func test_down_the_stairs() -> bool:
	await setup()
	for b: Array in [[-18.67, Stairwell.LEFT, -17.0, 9.0], [Stairwell.RIGHT, 18.67, -17.0, 9.0], [Stairwell.LEFT, Stairwell.RIGHT, -17.0, Stairwell.BACK]]:
		var house := StaticBody3D.new()   # the walls that the city's cell has round the stairs
		house.collision_layer = Layers.WORLD_STATIC
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(b[1] - b[0], Flat.ROOF, b[3] - b[2])
		cs.shape = box
		house.add_child(cs)
		house.position = Vector3(Flat.LOT.x + (b[0] + b[1]) * 0.5, Flat.ROOF * 0.5, Flat.LOT.y + (b[2] + b[3]) * 0.5)
		scene.add_child(house)
	player.teleport(Flat.ORIGIN + Vector3(3.0, 0.05, -2.4), 0.0)
	await ticks(20)
	for p in Stairwell.way_down():
		var ok := await _until(func() -> bool:
			var to := p - player.global_position
			to.y = 0.0
			player.intent.move = to.normalized() * 0.6
			return to.length() < 0.3 and absf(player.global_position.y - p.y) < 0.7, 1200)
		assert_true(ok, "he gets to %s (is at %s)" % [p, player.global_position])
		if not ok:
			break
	player.intent.move = Vector3.ZERO
	assert_true(player.global_position.y < 0.3, "in the street")
	await done()
	return true

func test_no_black_screens() -> bool:
	for f: String in ["res://story/stage.gd", "res://story/story.gd", "res://story/mission_runner.gd", "res://social/romance.gd", "res://ui/dialogue_ui.gd", "res://game/game.gd"]:
		assert_true(not FileAccess.get_file_as_string(f).contains(".fade("), "%s cuts to nothing" % f)
	return true
