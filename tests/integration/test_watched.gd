extends StoryCase
## What the owner's gameplay video showed besides the words: people without a pose, somebody unseen
## in his own scene, a hammer in a talk, passers-by on the other side, goals said too early.

func _say(who: StringName, text := "Hm.") -> Dictionary:
	return {kind = &"say", who = who, text = text, when = ""}

func test_nobody_stands_stiff_in_a_scene() -> bool:
	await setup()
	var p := st.runner.actor(&"JONAS", player.global_position + Vector3(0, 0, -2))
	st.stage.play([{kind = &"tell", text = "...", when = ""}, _say(&"JONAS")], {&"JONAS": p})
	assert_true((p.get_node(^"PedAnimator") as PedAnimator).clip != "", "he has a pose before it is his turn")
	st.stage.stop()
	await done()
	return true

func test_hands_are_empty_in_a_talk() -> bool:
	await setup()
	var thing := Node3D.new()
	player.add_child(thing)
	player.weapons._model = thing
	var a := PedAnimator.borrow(player)
	assert_true(not thing.visible, "the weapon is out of sight")
	a.wake()
	a.queue_free()
	assert_true(thing.visible, "and back afterwards")
	player.weapons._model = null
	await done()
	return true

func test_the_other_side_is_empty() -> bool:
	await setup()
	var p := pop.spawn_person("female_adult_05", player.global_position + Vector3(20, 0, 0))
	st.daylight.set_mood("other", 0.01)
	await ticks(5)
	assert_true(pop.empty and not is_instance_valid(p), "nobody is about there")
	st.daylight.set_mood("day", 0.01)
	await ticks(3)
	assert_true(not pop.empty, "in the city there is")
	await done()
	return true

func test_goal_says_the_way_first() -> bool:
	await setup()
	player.teleport(Places.pos(&"home") + Vector3.UP * 0.05)
	st.runner.start(StoryBook.parse("=== w | Work | home\n> play 3 dance at club | Dance with her")[0])
	await ticks(3)
	assert_eq(st.hud.task, "Go to %s" % Places.shown(&"club"), "first the way")
	player.teleport(Places.pos(&"club") + Vector3.UP * 0.05)
	await ticks(6)
	assert_eq(st.hud.task, "Dance with her", "there, what to do")
	st.runner.abort()
	await done()
	return true

## The work of his hands has the camera, whatever the controller would like.
func test_work_keeps_the_camera() -> bool:
	await setup()
	var rig := (load("res://camera/camera_rig.tscn") as PackedScene).instantiate() as CameraRig
	scene.add_child(rig)
	rig.target = player
	var pc := PlayerController.new()
	pc.character = player
	pc.rig = rig
	scene.add_child(pc)
	var shot := TalkShot.new()
	rig.add_child(shot)
	rig.set_behaviour(shot)
	pc.update_aim(PawnIntent.new())
	assert_true(rig.behaviour == shot, "it stays")
	rig.set_behaviour(rig.behaviour_named("OrbitFollow"))
	pc.update_aim(PawnIntent.new())
	assert_true(rig.behaviour == rig.behaviour_named("OrbitFollow"), "and goes back")
	await done()
	return true

func test_file_names_are_not_called_out() -> bool:
	var m := MeleeMove.new()
	m.display_name = "Sword And Shield Slash 2"
	assert_eq(CombatHud.called(m), "", "a file's name")
	m.display_name = "Flying Knee"
	assert_eq(CombatHud.called(m), "Flying Knee", "a move's name")
	return true

func test_dark_stays_readable() -> bool:
	for k: String in ["dusk", "night", "crack", "other"]:
		var d: Dictionary = Daylight.MOODS[k]
		var c: Color = d.tint
		assert_true(c.get_luminance() * d.ambient >= 0.4, "%s: enough light from everywhere" % k)
	return true
