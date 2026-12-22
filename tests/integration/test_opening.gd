extends StoryCase
## What the owner saw in the first minutes: a scene must never begin where its people aren't, words
## that have a recording never appear without it, and the work under the timing ring is seen.

func _finish_scene() -> void:
	var n := 0
	while st.stage.playing and n < 400:
		n += 1
		st.stage.skip()
		if st.stage.playing and not st.stage._options.is_empty():
			st.stage.choose(0)
		await ticks(1)

## Out of the front door he is free to walk; the market scene waits at the market.
func test_no_scene_on_the_doorstep() -> bool:
	await setup()
	st.auto = true
	st.start_new(false)
	var r := st.runner
	var n := 0
	while not st.profile.done.has("p01") and n < 3000:
		n += 1
		Voice.hush()
		st.stage.ui._held.clear()
		if st.stage.playing:
			await _finish_scene()
		elif r.phase == &"play" and r._step.kind == &"find" and not r._clues.is_empty():
			r.look_closer(r._clues[0])
		elif r.phase == &"travel":
			if player.global_position.distance_to(r.here()) > 0.5:   # (and then let him land)
				player.teleport(r.here() + Vector3.UP * 0.05)
		await ticks(1)
	assert_true(st.profile.done.has("p01"), "out of the house")
	player.teleport(Places.pos(&"home") + Vector3.UP * 0.05)
	await ticks(90)
	assert_eq(r.mission.id, "p02", "the next part has begun")
	assert_true(not st.stage.playing and not player.pinned, "but he can walk about, no scene at his door")
	assert_true(r.hud.target.distance_to(Places.pos(&"market")) < 1.0, "and is shown the way to the market")
	assert_true(not is_instance_valid(r.actors.get(&"VASSIL")), "Vassil isn't in front of his house")
	player.teleport(Places.pos(&"market") + Vector3.UP * 0.05)
	for i in 600:
		Voice.hush()
		await ticks(1)
		if st.stage.playing:
			break
	assert_true(st.stage.playing, "there the scene begins")
	st.runner.abort()
	await done()
	return true

## Every part of the first day that follows another begins with a way he goes himself.
func test_every_part_begins_with_a_way() -> bool:
	for m: Dictionary in StoryBook.main():
		if m.id in ["p02", "p03", "p04", "p05", "p06"]:
			assert_eq(m.steps[0].kind, &"go", "%s begins with a way" % m.id)
			assert_eq(m.steps[0].at, m.place, "%s: to its own place" % m.id)
	return true

## Loaded in the middle of a mission, a scene waits where it belongs.
func test_a_scene_after_loading_waits_at_its_place() -> bool:
	await setup()
	var m: Dictionary = StoryBook.main()[1]
	var i := 0
	while m.steps[i].kind != &"play":
		i += 1
	st.runner.start(m, i + 1)
	await ticks(5)
	assert_true(not st.stage.playing, "not here")
	assert_eq(st.runner.here(), Places.pos(&"market"), "but at the market")
	player.teleport(Places.pos(&"market") + Vector3.UP * 0.05)
	await ticks(20)
	assert_true(st.stage.playing, "there it is")
	st.runner.abort()
	await done()
	return true

## Two people speak at once: the second one waits, and is then heard, not only read.
func test_no_silent_words() -> bool:
	await setup()
	var ui := ro.ui
	var a := pop.spawn_person("female_adult_05", player.global_position + Vector3(2, 0, 0))
	var b := pop.spawn_person("female_adult_07", player.global_position + Vector3(-2, 0, 0))
	assert_true(ui.bubble(a, "", "It's you.", 4.0, "f_nobody") == false, "without a recording it is only read")
	Voice.missing.clear()
	var t: Array = Trouble.CRIES
	assert_true(ui.bubble(a, "", t[0], 4.0, "f_scared"), "the first speaks")
	assert_true(ui.bubble(b, "", t[1], 4.0, "f_scared"), "the second will")
	await ticks(2)
	assert_eq(ui._bubbles.filter(func(x: Array) -> bool: return x[0] == b).size(), 0, "nothing to read before it is said")
	Voice.hush()
	await ticks(4)
	assert_eq(ui._bubbles.filter(func(x: Array) -> bool: return x[0] == b).size(), 1, "then it is")
	assert_true(Voice.speaking(), "aloud")
	st.stage.play([{kind = &"say", who = &"HIM", text = "Hey.", when = ""}], {})
	assert_true(ui._bubbles.is_empty() and ui._caption.is_empty(), "a scene leaves no cut-off words behind")
	st.stage.stop()
	Voice.missing.clear()
	await done()
	return true

## Each kind of work puts things into the world, moves them with the ring, and takes them away.
func test_the_work_is_seen() -> bool:
	await setup()
	player.teleport(Places.pos(&"home") + Vector3.UP * 0.05)
	for k: String in Handwork.KINDS:
		var m: Dictionary = StoryBook.parse("=== w | Work | home\n> play 3 %s | Do it" % k)[0]
		var before := scene.get_child_count()
		st.runner.start(m)
		await ticks(12)
		var w := st.runner._work
		assert_true(w != null and player.pinned, "%s: he is at it" % k)
		if w == null:
			continue
		if k != "pull" and k != "dance":
			assert_true(w._thing != null or not w._parts.is_empty(), "%s: with something in his hands" % k)
		for i in 3:
			var n := 0
			while w.resting() and n < 200:
				n += 1
				await ticks(1)
			st.runner.press(0.25)
			assert_true(w.resting() and w.count == i + 1, "%s: the %d. counts" % [k, i + 1])
			st.runner.press(0.25)
			assert_eq(w.count, i + 1, "%s: not twice" % k)
		for i in 200:
			if not st.runner.active():
				break
			await ticks(1)
		assert_true(not st.runner.active() and not player.pinned, "%s: done, and he is free" % k)
		await ticks(3)
		assert_true(not is_instance_valid(w), "%s: tidied up" % k)
		assert_true(scene.get_child_count() <= before + 4, "%s: nothing left lying about" % k)
	await done()
	return true

func test_misses_fail_it() -> bool:
	await setup()
	player.teleport(Places.pos(&"home") + Vector3.UP * 0.05)
	st.runner.start(StoryBook.parse("=== w | Work | home\n> play 3 catch | Do it")[0])
	await ticks(5)
	for i in 4:
		st.runner.press(0.9)
	assert_eq(st.runner.phase, &"failed", "four times wrong")
	assert_true(not player.pinned, "he isn't stuck")
	st.runner.abort()
	await done()
	return true

## Whispering, and a night: the talk, the door, one kiss, and then the morning. Never stuck.
func test_whisper_and_night_play_through() -> bool:
	await setup()
	var her := ro.appear(&"rosa", {pos = player.global_position + Vector3(0, 0, -1.2), yaw = PI, clips = ["idle_neutral_01"], hold = &"", role = &""})
	ro.rel(&"rosa").scene = 5
	ro.rel(&"rosa").love = 90.0
	for act: StringName in [&"whisper", &"night"]:
		ro.start_talk(&"rosa")
		assert_true(act in ro._acts, "%s can be chosen" % act)
		ro.phase = &"menu"
		ro._chosen(ro._acts.find(act))
		assert_eq(ro.phase, &"ask", "%s begins" % act)
		var day := st.profile.day
		var kissed := false
		var near := INF
		for i in 1500:
			await ticks(1)
			near = minf(near, player.global_position.distance_to(her.global_position))
			kissed = kissed or ro._two.any(func(c: Closeness) -> bool: return is_instance_valid(c) and c.kind == Closeness.Kind.KISS)
			if ro.phase in [&"ask", &"reply"]:
				if i % 25 == 0:
					ro.choose(0)
			elif ro.phase == &"menu" and i > 5:
				break
		assert_eq(ro.phase, &"menu", "%s comes back to the talk" % act)
		assert_true(near < 0.9, "%s: close to each other (%.2f)" % [act, near])
		assert_eq(st.profile.day - day, 1 if act == &"night" else 0, "%s: the day after" % act)
		assert_eq(kissed, act == &"night", "%s: a kiss at the door" % act)
		ro.stop_talk()
		await ticks(3)
	await done()
	return true

## A new game, with nobody carrying him about: the dream begins by itself, then his flat.
func test_a_new_game_begins_by_itself() -> bool:
	await setup()
	st.start_new(false)
	for step: Array in [[&"harbour_stop", "the dream at the tram stop"], [&"flat", "waking up"]]:
		for i in 600:
			if st.stage.playing:
				break
			await tree.physics_frame
		assert_true(st.stage.playing, "%s begins without a step from him (phase %s)" % [step[1], st.runner.phase])
		assert_true(player.global_position.distance_to(Places.pos(step[0])) < 8.0, "%s: in the right place" % step[1])
		var at := st.runner.index
		for i in 200:
			if not st.stage.playing or st.runner.index != at:
				break
			st.stage.skip()
			if not st.stage._options.is_empty():
				st.stage.choose(0)
			await tree.physics_frame
	await done()
	return true
