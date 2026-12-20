extends TestCase
## BGM: both tracks exist and loop; the music turns tense only when a living enemy is near.

func test_tracks_loop() -> bool:
	for n in ["city_calm", "city_tense"]:
		var s := MusicPlayer.loop_of(n)
		assert_true(s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, n + " loops")
		assert_true((s as AudioStreamWAV).get_length() > 20.0, n + " is long enough")
	return true

func test_tense_near_enemy() -> bool:
	var m := MusicPlayer.new()
	tree.root.add_child.call_deferred(m)
	await tree.process_frame
	var me := Node3D.new()
	tree.root.add_child(me)
	assert_true(m.is_inside_tree(), "music in tree")
	m.target = me
	assert_true(not m.enemies_near(), "calm with nobody around")
	var e := Node3D.new()
	e.add_to_group(&"enemies")
	tree.root.add_child(e)
	e.global_position = Vector3(10, 0, 0)
	assert_true(m.enemies_near(), "tense with an enemy at 10 m")
	e.global_position = Vector3(100, 0, 0)
	assert_true(not m.enemies_near(), "calm again when far")
	for n in [m, me, e]:
		n.queue_free()
	return true
