extends StoryCase
## The jobs, the trouble in the street, talking to anybody, training, the night together, the save.

func test_every_job_can_be_done() -> bool:
	await setup()
	for id: StringName in Careers.ALL:
		for i in StoryBook.jobs(id).size():
			var j := Careers.next_job(id, st.profile.rank(id))
			st.begin(j, id)
			assert_true(await play_through(i % 2), "%s ends (%s)" % [j.id, st.runner.phase])
			if st.runner.active():
				st.runner.abort()
		assert_eq(st.profile.rank(id), 5, "%s: rank goes up with each job" % id)
	assert_true(st.profile.money > 1000, "work pays")
	await done()
	return true

func test_dying_starts_the_step_again() -> bool:
	await setup()
	st.begin(StoryBook.jobs(&"hunter")[2], &"hunter")
	st.runner.start(StoryBook.jobs(&"hunter")[2], 2)   # straight to the boss, past what the two say to each other
	player.teleport(st.runner.here())
	await ticks(20)
	assert_eq(st.runner.foes.size(), 1, "the boss is there")
	player.health.apply_damage(DamageEvent.make(9999.0, DamageEvent.Type.EXPLOSION))
	await ticks(5)
	assert_eq(st.runner.phase, &"failed", "he lost")
	player.health.reset()
	st.on_respawn()
	await ticks(3)
	assert_true(st.runner.active() and st.runner.phase != &"failed", "and may try again")
	st.runner.abort()
	await ticks(5)
	assert_eq(tree.get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return not (e as CharacterPawn).health.dead).size(), 0, "nothing stays behind")
	await done()
	return true

func test_magic_is_a_foul_in_the_ring() -> bool:
	await setup()
	st.runner.start(StoryBook.jobs(&"boxer")[4])
	player.teleport(st.runner.here())
	await ticks(10)
	player.powers.used.emit(&"fireball")
	assert_eq(st.runner.phase, &"failed", "the bell rings")
	await done()
	return true

func test_anybody_can_be_talked_to() -> bool:
	await setup()
	for role: StringName in PedCast.ROLES:
		var p := pop.spawn_at(player.global_position + Vector3(0, 0, -1.6), role)
		await ticks(2)
		st.talk.start(p)
		assert_true(st.stage.playing, "%s talks" % role)
		var seen := 0
		for i in 12:
			if not st.stage.playing:
				break
			assert_true(ro.ui.text != "" and ro.ui.text != "...", "%s has something to say" % role)
			st.stage.choose(1 if seen == 0 and st.stage._options.size() > 1 else 0)
			seen += 1
		while st.stage.playing:
			st.stage.skip()
			st.stage.choose(st.stage._options.size() - 1)
		p.queue_free()
		await ticks(2)
	await done()
	return true

func test_trouble_in_the_street() -> bool:
	await setup()
	for kind: StringName in [&"crack", &"hurt", &"thief"]:
		var p := pop.spawn_at(Vector3(2, 0, -16))
		var b := p.get_node(^"Brain") as PedController
		b.waypoints = PackedVector3Array([Vector3(30, 0, -16), Vector3(-30, 0, -16)])
		b.goal = b.waypoints[0]
		b._go(PedController.State.WALK)
		player.teleport(Vector3(2, 0, 2))
		assert_true(st.trouble.start(kind), "%s happens" % kind)
		var money := st.profile.money
		await ticks(5)
		if kind == &"hurt":
			player.teleport(p.global_position + Vector3(0, 0, 1.5))
			Input.action_press("interact")
			await ticks(230)
			Input.action_release("interact")
		else:
			for f in st.trouble.foes:
				f.health.apply_damage(DamageEvent.make(999.0, DamageEvent.Type.EXPLOSION, player))
			if kind == &"thief":
				p.health.apply_damage(DamageEvent.make(20.0, DamageEvent.Type.EXPLOSION, player))
			await ticks(20)
			assert_true(st.profile.money > money, "%s: thanked" % kind)
		assert_eq(st.trouble.kind, &"", "%s is over" % kind)
		if is_instance_valid(p):
			p.queue_free()
		await ticks(3)
	await done()
	return true

func test_training_costs_and_shows() -> bool:
	await setup()
	st.profile.money = 150
	assert_true(st.profile.train(&"body"), "he can pay the first one")
	assert_eq(st.profile.money, 50, "it costs")
	assert_eq(player.health.max_health, 115.0, "he can take more")
	assert_true(not st.profile.train(&"body"), "the second is too dear")
	await done()
	return true

func test_a_night_together() -> bool:
	await setup()
	var r := ro.rel(&"maya")
	r.scene = 4
	r.love = 70.0
	ro.appear(&"maya", {pos = player.global_position + Vector3(0, 0, -2), yaw = PI, clips = ["idle_neutral_01"], hold = &"", role = &""})
	await ticks(3)
	ro.start_talk(&"maya")
	var i := ro._acts.find(&"night")
	assert_true(i >= 0, "a couple may stay the night")
	ro.choose(i)
	var day := st.profile.day
	for k in 1500:   # the evening, the door, one kiss; what they say there is their own affair
		if ro.phase == &"wait":
			break
		if k % 25 == 0 and ro.phase in [&"ask", &"reply"]:
			ro.choose(0)
		await ticks(1)
	assert_eq(ro.phase, &"wait", "the door closes")
	for k in 700:   # the camera goes up over the roofs while the night passes
		if ro.phase == &"ask":
			break
		await ticks(1)
	assert_true(player.visible and ro.her.visible, "both are there again")
	assert_eq(st.profile.day, day + 1, "and it is the next morning")
	assert_eq(ro.phase, &"ask", "she has something to say")
	ro.stop_talk()
	await done()
	return true

func test_journal_and_save() -> bool:
	await setup()
	st.toggle_journal()
	assert_true(st.hud.journal.size() >= 10, "story, jobs, himself")
	st.pick_entry(&"courier")
	assert_eq(st.pinned_job, &"courier", "a job can be marked")
	st.toggle_journal()
	st.profile.set_flag("emil_free")
	st.profile.jobs["boxer"] = 2
	st.profile.done["m01"] = true
	st.profile.pay(100)
	var path := "user://test_story.json"
	assert_true(st.profile.write(path) and st.profile.write(path), "written, twice")
	var q := Profile.new()
	assert_true(q.read(path), "and read")
	assert_eq(q.to_dict(), st.profile.to_dict(), "the same man")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	assert_true(Profile.new().read(path), "a broken file falls back to the one before")
	assert_true(not Profile.new().from_dict({"version": 99}), "a save from the future is refused")
	for p: String in [path, path + ".bak"]:
		DirAccess.remove_absolute(p)
	await done()
	return true
