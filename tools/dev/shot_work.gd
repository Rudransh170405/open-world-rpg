extends Node
## The work of story_shots.gd. Each argument after OUT_DIR is one of:
##   play N KIND [WHO] at PLACE     a timing-ring step: pictures at three ring sizes and after a hit
##   scene MISSION STEP [LINES]     a scene of the story from its step on, one picture per line
##   look PLACE MOOD                the place as he sees it in that light (day dusk night crack other)
##   date WHO                       the bench in the park with her, at night

var main: Node
var out := ""
var _n := 0

func _ready() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _frames(10)
	var st: Story = main.story
	st.on_hold = true
	st.auto = false
	st.daylight.set_mood("day", 0.01)
	for a: String in args.slice(1):
		var w := a.split(" ")
		match w[0]:
			"play": await _play(st, a)
			"scene": await _scene(st, w)
			"look": await _look(st, w)
			"date": await _date(st, w)
		print("shots: ", a)
	get_tree().quit()

func _go_to(st: Story, at: StringName) -> void:
	st.stage.bring(Places.pos(at))
	main.player.teleport(st.stage.floor_at(Places.pos(at)) + Vector3.UP * 0.05, Places.yaw(at))
	if main.rig != null:
		main.rig.yaw = Places.yaw(at)
		main.rig.cut()

func _look(st: Story, w: PackedStringArray) -> void:
	st.daylight.set_mood(w[2], 0.01)
	_go_to(st, StringName(w[1]))
	await _frames(30)
	await _shot("look_%s_%s" % [w[1], w[2]])

func _scene(st: Story, w: PackedStringArray) -> void:
	var m: Dictionary = StoryBook.main().filter(func(x: Dictionary) -> bool: return x.id == w[1])[0]
	var from := int(w[2])
	st.profile.flags.erase("ordinary")
	_go_to(st, MissionRunner._place_before(m, from))
	st.runner.start(m, from)
	for i in (int(w[3]) if w.size() > 3 else 8):
		await _until(func() -> bool: return st.stage.playing and st.stage._wait < 0.0 and st.romance.ui.text != "")
		await _frames(14)
		await _shot("%s_%s_%02d" % [w[1], w[2], i])
		if not st.stage.playing:
			break
		st.stage.choose(0)
	st.runner.abort()

func _date(st: Story, w: PackedStringArray) -> void:
	var r := st.romance
	st.daylight.set_mood("night", 0.01)
	_go_to(st, &"park")
	var id := StringName(w[1])
	r.rel(id).love = 45.0
	r.rel(id).scene = 2
	var p := r.appear(id, {pos = main.player.global_position + Vector3(1.5, 0, 0), yaw = 0.0, clips = ["idle_neutral_01"], role = &"", hold = &""})
	r.start_talk(id)
	await _frames(25)
	await _shot("date_%s_talk" % w[1])
	r.stop_talk()
	r.start_date(id, &"park")
	main.player.teleport(r.date.seats[2] + Vector3.UP * 0.1, 0.0)
	p.teleport(r.date.seats[2] + Vector3(1, 0.1, 0), 0.0)
	await _until(func() -> bool: return r._seated)
	for i in 3:
		await _frames(25)
		await _shot("date_%s_bench%d" % [w[1], i])

func _play(st: Story, a: String) -> void:
	var m: Dictionary = StoryBook.parse("=== shot | Shot | home\n> %s | Shot" % a)[0]
	var s: Dictionary = m.steps[0]
	var r := st.runner
	var at := Places.pos(s.at)
	_go_to(st, s.at)
	for n: String in s.args:
		if Cast.has(StringName(n)):
			r.actor(StringName(n), at + Vector3.FORWARD.rotated(Vector3.UP, Places.yaw(s.at)) * 1.5)
	r.mission = m
	r.index = -1
	r._advance()
	_n += 1
	var id := "%d_%s" % [_n, "_".join(s.args.slice(1))]
	await _until(func() -> bool: return r._work != null)
	await _frames(4)   # let the fades and first clips pass
	for beat in 2:
		for want: float in [0.8, 0.5, 0.27]:
			await _until(func() -> bool: return r.hud.ring >= 0.0 and r.hud.ring <= want and r.hud.ring > want - 0.2)
			await _shot("%s_%d_%d" % [id, beat, 9 - int(want * 10)])
		r.press(0.25)
		for k in 2:
			var left: float = float(Handwork.RESTS[r._work.kind]) * (0.7 - 0.4 * k)
			await _until(func() -> bool: return r._work == null or r._work._rest <= left)
			await _shot("%s_%d_%d" % [id, beat, 10 + k])
	r.abort()

func _until(ok: Callable) -> void:
	var n := 0
	while not ok.call() and n < 500:
		n += 1
		await get_tree().process_frame
