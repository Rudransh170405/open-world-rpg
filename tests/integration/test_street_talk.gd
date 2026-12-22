extends StoryCase
## Talking to people in the street: both speak, everything said is on the voice list, and two
## who stand talking can be overheard.

func _known() -> Dictionary:
	var k := {}
	for l: Array in VoiceLines.all():
		k["%s|%s" % l] = true
	return k

func test_both_speak() -> bool:
	await setup()
	var known := _known()
	Voice.missing.clear()
	var said := {}
	for i in 14:
		var p := pop.spawn_at(player.global_position + Vector3(0, 0, -1.4))
		await ticks(3)
		for turn in 2:
			st.talk.start(p)
			assert_true(st.stage.playing, "a talk")
			var n := 0
			while st.stage.playing and n < 40:
				n += 1
				said[st.stage.ui.speaker] = true
				if st.stage._options.is_empty():
					st.stage._next()
				else:
					st.stage.choose((i + n) % st.stage._options.size())
				await ticks(1)
			assert_true(not st.stage.playing, "it ends")
		p.free()
	assert_true(said.has("Cole") and said.size() > 5, "both of them speak: %s" % [said.keys()])
	for m: String in Voice.missing:
		assert_true(known.has(m) or m.get_slice("|", 1) == "...", "on the voice list: %s" % m)
	await done()
	return true

func test_overheard() -> bool:
	await setup()
	var c := PedChat.new(player.global_position + Vector3(0, 0, -4), 60.0)
	var two: Array = []
	for i in 2:
		var p := pop.spawn_at(c.centre + Vector3(-0.7 + 1.4 * i, 0, 0))
		(p.get_node(^"Brain") as PedController).start_chat(c)
		two.append(p)
	await ticks(5)
	st.talk._bark = 0.0
	st.talk._say_in_passing(0.1)
	assert_true(st.talk._two.size() == 2, "he hears them")
	var lines: PackedStringArray = st.talk._lines
	for i in 1000:
		await ticks(1)
		if st.talk._two.is_empty():
			break
	assert_eq(st.talk._i, lines.size(), "to the end")
	two[1].free()   # one of them goes in the middle of a word
	st.talk._two = [two[0].get_node(^"Brain")]
	await ticks(10)
	await done()
	return true
