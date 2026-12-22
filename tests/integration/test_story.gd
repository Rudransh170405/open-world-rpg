extends StoryCase
## The main story, act by act: every mission can be played to its end, whatever he answers.

var king := false

func _act(first: int, last: int, pick: int) -> void:
	await setup()
	var all := StoryBook.main()
	for i in range(0, first):
		st.profile.done[all[i].id] = true
	if first >= 14:
		st.profile.set_flag("act2")
	if pick == 0:
		st.profile.set_flag("emil_free")
	for i in range(first, last):
		var m := st.next_mission()
		assert_eq(m.id, all[i].id, "the story goes on with %s" % all[i].id)
		st.begin(m)
		assert_true(await play_through(pick), "%s ends (at step %d, %s)" % [m.id, st.runner.index, st.runner.phase])
		if st.runner.active():
			break
		assert_true(st.profile.done.has(m.id), "%s counts" % m.id)
		assert_true(player.health.invulnerable == false and not player.pinned, "he is free again after %s" % m.id)
	king = st.profile.has("end_king")
	await done()

func test_act_one_first_answers() -> bool:
	await _act(7, 15, 0)
	return true

func test_act_two_first_answers() -> bool:
	await _act(15, 23, 0)
	return true

func test_act_three_first_answers() -> bool:
	await _act(23, 30, 0)
	return true

func test_act_one_other_answers() -> bool:
	await _act(7, 15, 1)
	return true

func test_act_two_other_answers() -> bool:
	await _act(15, 23, 2)
	return true

func test_act_three_other_answers() -> bool:
	await _act(23, 30, 3)
	assert_true(king, "the fourth answer ends in the hollow crown")
	return true

## The ordinary day: no powers until the rift, then all of them, whatever he answers.
func _first_day(pick: int) -> void:
	await setup()
	st.start_new(false)
	assert_true(player.ordinary, "an ordinary man in the morning")
	player.intent.cast_pressed = true
	player.intent.fly_pressed = true
	await ticks(2)
	assert_true(not player.motor.flying() and player.powers.energy >= player.powers.max_energy - 0.01, "no powers yet")
	for i in 7:
		var m := st.next_mission() if not st.runner.active() else st.runner.mission
		assert_eq(m.id, StoryBook.main()[i].id, "the day goes on")
		if not st.runner.active():
			st.begin(m)
		assert_true(await play_through(pick), "%s ends (at step %d, %s)" % [m.id, st.runner.index, st.runner.phase])
		if st.runner.active():
			break
		assert_true(not player.pinned, "free after %s" % m.id)
		assert_eq(player.ordinary, i < 6, "powers after %s" % m.id)
	assert_true(st.tram_stop.broken, "the stop is a memorial now")
	assert_eq(st.next_mission().id, "m01", "then he comes back")
	await done()

func test_first_day_first_answers() -> bool:
	await _first_day(0)
	return true

func test_first_day_other_answers() -> bool:
	await _first_day(1)
	return true
