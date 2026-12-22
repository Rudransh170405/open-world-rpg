extends Node
## A player who presses everything: runs the real game with random input and strange situations
## to find script errors, stuck screens and frozen controls. Run (time runs as fast as it can):
##   godot --headless --fixed-fps 60 --path . -- --monkey=600 --seed=1
## Prints one line for every screen that stays dark or every talk that stays stuck, then MONKEY.

const KEYS := ["jump", "crouch", "interact", "interact", "interact", "enter_exit_vehicle", "fire", "fire", "fire", "dodge", "kick", "taunt",
	"spawn_enemies", "weapon_1", "weapon_2", "weapon_3", "weapon_4", "weapon_5", "power_next", "cast_power", "cast_power", "quick_menu",
	"fly", "focus", "ultimate", "rift_blink", "rift_swap", "relationships", "journal", "phone", "horn"]
const HELD := ["move_forward", "move_forward", "move_forward", "move_left", "move_right", "move_back", "sprint", "aim", "block", "accelerate", "steer_left", "rift_slow", "fly_down"]

var secs := 600.0
var rng := RandomNumberGenerator.new()
var game: Node
var t := 0.0
var _next := 0.0
var _held := {}
var _dark := 0.0
var _talk := 0.0
var _seen := {}
var _pressed: Array = []
var _hurt := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--monkey="):
			secs = a.substr(9).to_float()
		elif a.begins_with("--seed="):
			rng.seed = a.substr(7).to_int()
	seed(rng.seed)
	game = get_parent()
	_count_steps.call_deferred()
	_busy = "--monkey-story" in OS.get_cmdline_user_args()

var _steps := {}
var _busy := false     ## --monkey-story: skips the first day and goes from mission to mission

func _count_steps() -> void:
	if _busy:
		game.story.start_new(true)
	game.story.runner.step_started.connect(func(_a: Variant = null, _b: Variant = null) -> void: _steps[game.story.runner.mission.id] = _steps.get(game.story.runner.mission.id, 0) + 1)

func _process(delta: float) -> void:
	t += delta / maxf(Engine.time_scale, 0.05)
	for a: String in _pressed:
		Input.action_release(a)
	_pressed.clear()
	var st: Node = game.get("story")
	if st == null:
		return
	var ui: Object = st.romance.ui
	# a screen that stays black, a talk that never moves on
	_dark = _dark + delta if ui._fade > 0.9 else 0.0
	if _dark > 14.0:
		_say("DARK stage=%s phase=%s romance=%s mission=%s step=%s dead=%s" % [st.stage.playing, st.runner.phase, st.romance.phase, st.runner.mission.get("id", ""), st.runner.index, game.player.health.dead])
		_dark = 0.0
	var talking: bool = st.stage.playing or st.romance.talking != &""
	_talk = _talk + delta if talking else 0.0
	if _talk > 240.0:
		_say("STUCK TALK stage=%s phase=%s talking=%s" % [st.stage.playing, st.romance.phase, st.romance.talking])
		_talk = 0.0
	_hurt += delta
	if _hurt >= 60.0:
		_hurt = 0.0
		print("MONKEY %.0f s, real %.0f s, nodes %d, memory %d MB" % [t, Time.get_ticks_msec() / 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), OS.get_static_memory_usage() / 1048576])
	if t >= _next:
		_next = t + rng.randf_range(0.05, 0.6)
		_act(st, ui, talking)
	if t >= secs:
		print("MONKEY %.0f s done, player at %s, steps played %s" % [t, game.player.global_position, _steps])
		var known := {}
		for l: Array in VoiceLines.all():
			known["%s|%s" % l] = true
		for k: String in Voice.missing:
			if not known.has(k) and k.get_slice("|", 1).to_lower() != k.get_slice("|", 1).to_upper():
				_say("NOT ON THE VOICE LIST: " + k)
		set_process(false)
		game.quit_clean()

func _say(s: String) -> void:
	if not _seen.has(s):
		_seen[s] = true
		print("MONKEY %.0f: %s" % [t, s])

func _press(a: String) -> void:
	if InputMap.has_action(a):
		Input.action_press(a)
		_pressed.append(a)

func _act(st: Node, ui: Object, talking: bool) -> void:
	if talking:
		if st.stage.playing:
			if not st.stage._options.is_empty():
				st.stage.choose(rng.randi() % st.stage._options.size())
			elif rng.randf() < 0.7:
				st.stage._next()
			elif rng.randf() < 0.1:
				st.stage.skip()
		elif rng.randf() < 0.7:
			st.romance.choose(rng.randi() % maxi(1, ui.options.size()))
		return
	for a: String in HELD:
		if rng.randf() < 0.25 and InputMap.has_action(a):
			_held[a] = not _held.get(a, false)
			if _held[a]:
				Input.action_press(a)
			else:
				Input.action_release(a)
	_press(KEYS[rng.randi() % KEYS.size()])
	if st.on_hold:
		return
	var p: CharacterPawn = game.player
	if _busy and rng.randf() < 0.12:
		if not st.runner.active():
			if rng.randf() < 0.5:
				var c: StringName = Careers.ALL.keys()[rng.randi() % Careers.ALL.size()]
				st.begin(Careers.next_job(c, rng.randi() % 5), c)
			elif not st.next_mission().is_empty():
				st.begin(st.next_mission())
		elif game.controller.vehicle == null:
			if rng.randf() < 0.5:
				p.teleport(st.runner.here() + Vector3(rng.randf_range(-1.5, 1.5), 0.1, rng.randf_range(-1.5, 1.5)))
			else:
				for e in get_tree().get_nodes_in_group(&"enemies"):
					(e as CharacterPawn).health.apply_damage(DamageEvent.make(120.0, DamageEvent.Type.MELEE, p))
		p.health.reset()
	match rng.randi() % 60:
		0:   # somewhere else in the city
			if game.controller.vehicle == null:
				p.teleport(Vector3(rng.randf_range(-600, 600), 1.0, rng.randf_range(-600, 600)).snappedf(128.0) + Vector3(0, 0.5, 0))
		9:   # a job
			if not st.runner.active():
				var c: StringName = Careers.ALL.keys()[rng.randi() % Careers.ALL.size()]
				st.begin(Careers.next_job(c, rng.randi() % 5), c)
		10:   # hand in hand
			for id: StringName in st.romance.women:
				st.romance.invite(id)
				break
		11:
			game.controller.toggle_lock()
		1, 2:   # a mission, or its goal
			if not st.runner.active() and not st.next_mission().is_empty():
				st.begin(st.next_mission())
			elif st.runner.active() and st.runner.phase == &"travel" and game.controller.vehicle == null:
				p.teleport(st.runner.here() + Vector3.UP * 0.1)
		3:
			var id: StringName = [&"rosa", &"maya", &"kira", &"elena", &"zara"][rng.randi() % 5]
			var w: CharacterPawn = st.romance.her_pawn(id)
			if w != null and game.controller.vehicle == null:
				p.teleport(w.global_position + Vector3(0, 0.1, 1.2))
		4:
			st.romance.part()
		5:
			for e in get_tree().get_nodes_in_group(&"enemies"):
				(e as CharacterPawn).health.apply_damage(DamageEvent.make(500.0, DamageEvent.Type.EXPLOSION, p))
		6:
			p.health.reset()
		7:
			if st.runner.active() and rng.randf() < 0.3:
				st.runner.abort()
		8:
			for r in st.romance.relations.values():
				r.love = 60.0
				r.scene = maxi(r.scene, 2)
