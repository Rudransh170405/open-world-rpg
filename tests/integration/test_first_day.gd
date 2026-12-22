extends StoryCase
## Around the story: old saves, the phone, walks, side things, the flat, the menu, spoken lines.

func test_old_saves_skip_the_day() -> bool:
	await setup()
	st.profile.from_dict(Profile.new().to_dict())
	st.profile.done["m01"] = true
	st._catch_up()
	st.apply_body()
	assert_eq(st.next_mission().id, "m02", "goes on where it was")
	assert_true(not player.ordinary and st.profile.has("rift"), "with his powers")
	st.start_new(true)
	assert_eq(st.next_mission().id, "m01", "skipping the day")
	assert_true(not player.ordinary, "powers after skipping")
	await done()
	return true

func test_phone() -> bool:
	await setup()
	for f: String in ["ordinary", "", "jonas_lost"]:
		st.profile.flags.clear()
		if f != "":
			st.profile.set_flag(f)
		for who in 2:
			st.call_somebody()
			assert_true(st.stage.playing, "on the phone")
			var n := 0
			while st.stage.playing and n < 400:
				n += 1
				st.stage.skip()
				if st.stage.playing and not st.stage._options.is_empty():
					st.stage.choose(who if n < 3 else 0)
				await ticks(1)
			assert_true(not st.stage.playing and not st.stage.on_phone, "hangs up")
			assert_true(not player.pinned, "and walks on")
	await done()
	return true

func test_walks_together() -> bool:
	await setup()
	for m: Dictionary in StoryBook.talk("strolls"):
		var id := StringName(m.id.get_slice("_", 0))
		var p := ro.her_pawn(id)
		if p == null:
			p = ro.appear(id, {pos = player.global_position + Vector3(0, 0, 3), yaw = 0.0, clips = ["idle_neutral_01"], role = &"", hold = &""})
		st.profile.flags["walked_%s_1" % id] = m.id.ends_with("_2")
		ro.rel(id).scene = 3
		ro.rel(id).love = 20.0
		var before := ro.rel(id).love
		ro.walk(id)
		assert_true(st.stage.playing, "%s begins" % m.id)
		await ticks(3)
		var from := player.global_position
		var n := 0
		while st.stage.playing and n < 600:
			n += 1
			if n == 5:
				await ticks(50)
				assert_true(player.global_position.distance_to(from) > 0.4, "%s: they really walk" % m.id)
				assert_true(player.global_position.distance_to(p.global_position) < 1.5, "%s: side by side" % m.id)
			if not st.stage._options.is_empty():
				st.stage.choose(0)
			else:
				st.stage._next()
			await ticks(1)
		assert_true(not st.stage.playing and not player.pinned, "%s ends" % m.id)
		assert_true(ro.rel(id).love > before, "%s brings them closer" % m.id)
	await done()
	return true

func test_side_things() -> bool:
	await setup()
	for m: Dictionary in StoryBook.talk("side"):
		st.begin(m, &"side")
		assert_true(await play_through(0), "%s ends (at step %d, %s)" % [m.id, st.runner.index, st.runner.phase])
		assert_true(not st.profile.done.has(m.id), "%s can be done again" % m.id)
	await done()
	return true

func test_flat() -> bool:
	await setup()
	player.teleport(Places.pos(&"flat") + Vector3.UP * 0.05)
	await ticks(60)
	assert_true(Flat.inside(player.global_position) and player.is_on_floor(), "stands in his flat at %s" % player.global_position)
	await done()
	return true

func test_menu_pages() -> bool:
	await setup()
	var menu := GameMenu.new()
	menu.story = st
	scene.add_child(menu)
	menu.open_pause()
	assert_true(tree.paused and menu.visible, "the game waits")
	for p: String in ["settings", "keys", "new", "main"]:
		menu.show_page(p)
		await tree.process_frame
		assert_true(menu._box.get_child_count() > 2, "page %s" % p)
	menu.close()
	assert_true(not tree.paused and not menu.visible, "and goes on")
	await done()
	return true

## Whoever comes back after a week can read what has happened, as it happened to him.
func test_the_story_so_far() -> bool:
	await setup()
	var menu := GameMenu.new()
	menu.story = st
	scene.add_child(menu)
	assert_true(GameMenu.recaps(st.profile).is_empty(), "nothing has happened yet")
	for m: Dictionary in StoryBook.main():
		st.profile.done[m.id] = true
		if m.id == "m14":
			break
	st.profile.set_flag("mirror_whole")
	st.profile.set_flag("took_truck")
	var told := GameMenu.recaps(st.profile)
	assert_true(told.size() > 15 and told.all(func(r: Array) -> bool: return r[1] != ""), "every part has its words")
	assert_true(told[-1][1].contains("whole again") and not told[-1][1].contains("killed"), "and only what he did: %s" % told[-1][1])
	menu.open_pause()
	menu.show_page("story")
	for i in 5:
		await tree.process_frame
	assert_true(menu._told.get_child(0).get_child_count() >= told.size() * 3, "the page shows it")
	menu.show_page("main")
	await tree.process_frame
	assert_true(not is_instance_valid(menu._told), "and goes away")
	menu.close()
	await done()
	return true

func test_he_says_what_he_picks() -> bool:
	assert_eq(Stage.aloud("(take her hand) Come."), "Come.", "words")
	assert_eq(Stage.aloud("(push her away)"), "", "deeds are not said")
	return true

## The owner's freeze: the body he was hitting is cleared away in the middle of a swing (after a
## prize fight, while the bookmaker talks). Nothing may still point at it.
func test_target_vanishes_in_a_swing() -> bool:
	await setup()
	var foe := Shades.boss(scene, player.global_position + Vector3(0, 0, -1.2), PI, 50.0)
	await ticks(30)
	player.rotation.y = 0.0
	player.intent.fire_pressed = true
	await ticks(2)
	assert_true(player.weapons.swing_target == foe, "he swings at him")
	foe.free()
	await ticks(30)
	assert_true(player.weapons.swing_target == null, "gone is gone")
	var again := Shades.boss(scene, player.global_position + Vector3(0, 0, -1.2), PI, 50.0)
	await ticks(30)
	player.intent.fire_pressed = true
	await ticks(2)
	st.stage.play([{kind = &"say", who = &"HIM", text = "Enough.", when = ""}], {})
	assert_true(not player.weapons.is_swinging(), "a talk ends the punch")
	again.free()
	st.stage.skip()
	await ticks(10)
	await done()
	return true
