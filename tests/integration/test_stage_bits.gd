extends StoryCase
## What the narrator says is also seen (StageBits): the owner heard about the girl with the coin,
## and she just stood there.

func _scene(script: String, who: Array) -> void:
	var lines: Array = StoryBook.parse("=== t | T | park\n* %s\n%s\n" % [" ".join(who), script])[0].steps[0].lines
	var cast := {}
	for id: String in who:
		cast[StringName(id)] = st.runner.actor(StringName(id), player.global_position + Vector3(0, 0, -1.5))
	st.stage.play(lines, cast, Callable(), player.global_position, 0.0)

func _until_line(t: String) -> void:
	for i in 900:
		await ticks(1)
		if st.stage.ui.text.contains(t):
			return

func test_the_coin_hangs_in_the_air() -> bool:
	await setup()
	_scene("( NIA coin 1 4 )\n-- She let go of it.\n- Go on.\n  NIA: Yes.", ["NIA"])
	await _until_line("let go")
	var bits := st.stage.bits
	assert_eq(bits._coins.size(), 1, "she has a coin")
	var c: Dictionary = bits._coins[0]
	var nia: CharacterPawn = c.pawn
	while c.t < 2.6:
		await ticks(1)
	var y: float = c.node.global_position.y - nia.global_position.y
	assert_true(c.node.visible and y > 1.2 and y < 1.7, "it hangs before her (%.2f m)" % y)
	assert_true(c.node.global_position.y - (bits._reach(nia).at.Right as Vector3).y > 0.15, "and her hand has let it go")
	while bits._coins.size() > 0 and c.t < 8.0:
		await ticks(1)
	assert_true(bits._coins.is_empty(), "then she puts it away")
	st.stage.stop()
	await done()
	return true

func test_it_falls_and_she_goes() -> bool:
	await setup()
	_scene("( NIA coin 0.5 falls )\n-- It fell.\n( NIA away )\n-- She walked away.\n- Go on.\n  HIM: Yes.", ["NIA"])
	await _until_line("fell")
	var bits := st.stage.bits
	var c: Dictionary = bits._coins[0]
	while c.t < 2.0:
		await ticks(1)
	assert_true(c.node.global_position.y < player.global_position.y + 0.1, "it lies on the ground")
	st.stage.choose(0)
	await _until_line("walked")
	await ticks(300)
	assert_true((c.pawn as Node3D).global_position.distance_to(player.global_position) > 5.0, "and she's off down the street")
	st.stage.stop()
	await done()
	return true

func test_nothing_stays_behind() -> bool:
	await setup()
	_scene("( put jacket 0 -2 )\n( put coin 0 -2 )\n( put radio 1 -2 )\n( put umbrella 1 -2 )\n( put hand 0 -3 )\n( put box 1 1 )\n( lamp on )\n( door )\n( rope LENA NIA )\n( crowd 6 hands )\n( crowd 4 people )\n( LENA kneel )\n( NIA hold umbrella )\n( HIM lie )\n( SHADE becomes EMIL )\n( EMIL touch wrist )\n-- All of it.\n- Go on.\n  HIM: Yes.", ["NIA", "LENA", "SHADE"])
	await _until_line("All of it")
	await ticks(60)
	var bits := st.stage.bits
	assert_true(bits._things.size() > 10 and bits._extras.size() == 10, "it's all there: %d things, %d people" % [bits._things.size(), bits._extras.size()])
	assert_true(st.stage.actors.has(&"EMIL") and not st.stage.actors.has(&"SHADE"), "the Shade is Emil again")
	var body := player.get_node(^"Model") as Node3D
	assert_true(body.basis.y.normalized().y < 0.2, "he lies")
	st.stage.stop()
	await ticks(60)
	assert_eq(bits.get_child_count(), 0, "things left")
	assert_true(body.basis.y.normalized().y > 0.95, "he is on his feet")
	assert_true(tree.get_nodes_in_group(&"enemies").is_empty(), "no Shade stays in the street")
	await done()
	return true
