extends StoryCase
## The main story, act by act: every mission can be played to its end, whatever he answers.

var king := false

func _act(first: int, last: int, pick: int) -> void:
	await setup()
	var all := StoryBook.main()
	for i in range(0, first):
		st.profile.done[all[i].id] = true
	if first >= 7:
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
	await _act(0, 8, 0)
	return true

func test_act_two_first_answers() -> bool:
	await _act(8, 16, 0)
	return true

func test_act_three_first_answers() -> bool:
	await _act(16, 23, 0)
	return true

func test_act_one_other_answers() -> bool:
	await _act(0, 8, 1)
	return true

func test_act_two_other_answers() -> bool:
	await _act(8, 16, 2)
	return true

func test_act_three_other_answers() -> bool:
	await _act(16, 23, 3)
	assert_true(king, "the fourth answer ends in the hollow crown")
	return true
