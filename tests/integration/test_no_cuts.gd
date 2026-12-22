extends StoryCase
## The whole story with the camera in it: from one place to the next, and from a scene back to the
## game, it always travels. It never jumps, and nothing opaque ever covers the picture.

const JUMP := 9.0          ## m between two pictures, standing still; cuts inside a scene are shorter
var _bad := {}
var _pictures := 0

## Looks after everything else in the frame has moved: what is drawn.
class Eye extends Node:
	var look: Callable

	func _process(_delta: float) -> void:
		look.call()

func _watch_camera(rig: CameraRig) -> void:
	var eye := Eye.new()
	eye.process_priority = 10000
	var was := [Vector3.INF]
	eye.look = func() -> void:
		var last: Vector3 = was[0]
		_pictures += 1
		var now := rig.camera.global_position
		var far := now.distance_to(last) if last != Vector3.INF else 0.0
		var limit := JUMP
		if rig.gliding() > 0.0:   # on its way: as fast as the way is long
			limit = maxf(JUMP, 0.12 * maxf(rig._was.origin.distance_to(rig.arm.global_position), 20.0))
		var where := "%s step %d (%s)" % [st.runner.mission.get("id", "-"), st.runner.index, st.runner.phase]
		if far > limit and excuse <= 0:
			_bad["%s: the camera jumps" % where] = "%.0f m from %s to %s, %s" % [far, last, now, "gliding from %s for %.2f s" % [rig._was.origin, rig._long - rig._left] if rig.gliding() > 0.0 else "no glide"]
		for c: Control in tree.root.find_children("*", "ColorRect", true, false) if _pictures % 10 == 0 else []:
			if c.is_visible_in_tree() and c.color.a > 0.85 and c.size.x >= c.get_viewport_rect().size.x * 0.95 and c.size.y >= c.get_viewport_rect().size.y * 0.95:
				_bad["%s: covered by %s" % [where, c.name]] = "opaque"
		if rig.gliding() <= 0.0 or st.stage.flying():   # the camera may still be on its way after the robot
			excuse -= 1
		was[0] = now
	rig.add_child(eye)

func _missions(first: int, last: int, pick: int) -> void:
	var rig := (load("res://camera/camera_rig.tscn") as PackedScene).instantiate() as CameraRig
	await setup(rig)
	var all := StoryBook.main()
	for i in first:
		st.profile.done[all[i].id] = true
	if first < 7:
		st.profile.set_flag("ordinary")
	await ticks(10)
	_watch_camera(rig)
	for i in range(first, last):
		if not st.runner.active():
			st.begin(st.next_mission())
		assert_eq(st.runner.mission.id, all[i].id, "the story goes on")
		assert_true(await play_through(pick), "%s ends (at step %d, %s)" % [all[i].id, st.runner.index, st.runner.phase])
		await ticks(5)
		if st.runner.active() and st.runner.mission.id == all[i].id:
			break
	for k: String in _bad:
		assert_true(false, "%s (%s)" % [k, _bad[k]])
	assert_true(_pictures > 300, "it was watched")
	print("METRIC watched %d pictures" % _pictures)
	_bad.clear()
	_pictures = 0
	await done()

## The watch itself: a jump and a black cover don't get past it.
func test_the_watch_sees_a_cut() -> bool:
	var rig := (load("res://camera/camera_rig.tscn") as PackedScene).instantiate() as CameraRig
	await setup(rig)
	await ticks(10)
	_watch_camera(rig)
	await ticks(20)
	assert_true(_bad.is_empty(), "all is quiet: %s" % _bad)
	player.teleport(player.global_position + Vector3(60, 0, 0))
	await ticks(5)
	assert_eq(_bad.size(), 1, "it sees the jump")
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(4000, 4000)
	scene.add_child(black)
	await ticks(25)
	assert_eq(_bad.size(), 2, "and the cover")
	_bad.clear()
	_pictures = 0
	await done()
	return true

func test_the_first_day() -> bool:
	await _missions(0, 7, 0)
	return true

func test_act_one() -> bool:
	await _missions(7, 15, 0)
	return true

func test_act_two() -> bool:
	await _missions(15, 23, 0)
	return true

func test_act_three() -> bool:
	await _missions(23, 30, 0)
	return true

func test_act_one_other_answers() -> bool:
	await _missions(7, 15, 1)
	return true

func test_act_two_other_answers() -> bool:
	await _missions(15, 23, 2)
	return true

func test_act_three_other_answers() -> bool:
	await _missions(23, 30, 3)
	return true
