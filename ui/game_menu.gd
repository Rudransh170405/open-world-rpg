class_name GameMenu
extends CanvasLayer
## The title screen (over the living city, Cole's lit window in the middle of it) and the pause
## menu on Esc. Mouse, arrows and Enter, or the pad.

const TITLE := "ELEVEN BEATS"
const UNDER := "a story about a door that somebody left open"
const GOLD := Color(1.0, 0.82, 0.45)
const KEYS := [["W A S D", "walk"], ["Shift", "run"], ["N", "walk slowly, or jog again"], ["Mouse", "look"], ["C", "jump, climb"], ["Space", "dodge"], ["Z", "crouch"],
	["E", "talk, begin, pick up"], ["F", "get in or out of any car"], ["I", "do something you feel like: dance, work out, go shopping"], ["O", "greet somebody (Shift + O: be rude)"], ["P", "phone: call somebody, answer, have your car brought"], ["M", "journal: story, jobs, money"], ["K", "map; click sets a marker"], ["6", "whistle for your horse"], ["On a horse", "Shift gallop, Space jump, F get off"], ["L", "people you know"],
	["Left click", "fast attack"], ["Shift + left click", "strong attack"], ["Middle click", "block (at the last moment: throws it back)"], ["1 to 5, wheel", "weapons"],
	["Tab (tap)", "lock on to an enemy; flick the mouse for the next"], ["Q", "cast a power (hold Tab to choose)"], ["Right click", "aim; with telekinesis: keep it held to hold him up, click to throw"], ["H", "fly (C up, Z down, Shift fast)"], ["Caps Lock", "Rift Eye: right click picks, left swaps"], ["V", "blink"],
	["Y", "Focus, when the bar is full"], ["U", "one punch, when rage is full"], ["Backspace", "skip talk"], ["Esc", "this menu"]]

var game: Node
var story: Story
var at_title := false
var page := ""
var _box: VBoxContainer
var _shade: ColorRect
var _head: Label
var _sub: Label
var _side: Control
var _told: ScrollContainer        ## the page "The story so far"
var _shot: MenuShot
var _was_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var left := MarginContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.add_theme_constant_override("margin_left", 70)
	left.add_theme_constant_override("margin_top", 60)
	left.add_theme_constant_override("margin_bottom", 40)
	add_child(left)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 7)
	_box.custom_minimum_size.x = 360
	left.add_child(_box)
	_side = Control.new()
	_side.set_anchors_preset(Control.PRESET_FULL_RECT)
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.draw.connect(_draw_keys)
	add_child(_side)
	visible = false

# --- opening and closing ------------------------------------------------------------------------

## The title screen: the game behind it goes on, but not for him.
func title() -> void:
	at_title = true
	_was_mouse = Input.MOUSE_MODE_CAPTURED
	InputContexts.push(InputContexts.Context.MENU)
	game.player.teleport(Flat.ORIGIN + Vector3(0, 0.05, -0.4), PI)
	game.player.visible = false
	game.streamer.prime()
	game.show_hud_parts(false)
	if story.daylight != null:
		story.daylight.set_mood("dusk", 0.01)
	_shot = MenuShot.new()
	game.rig.add_child(_shot)
	game.rig.set_behaviour(_shot)
	show_page("main")

func open_pause() -> void:
	if visible:
		return
	_was_mouse = Input.mouse_mode
	get_tree().paused = true
	show_page("main")

func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _was_mouse
	if at_title:
		at_title = false
		InputContexts.pop()
		game.player.visible = true
		game.show_hud_parts(true)
		game.rig.set_behaviour(game.rig.behaviour_named("OrbitFollow"))
		game.rig.glide(3.0)
		_shot.queue_free()

## Arrows (or the stick) scroll the story, whatever has the focus.
func _process(delta: float) -> void:
	if visible and page == "story" and is_instance_valid(_told):
		_told.scroll_vertical += int(Input.get_axis("ui_up", "ui_down") * 900.0 * delta)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if not visible:
		open_pause()
	elif page != "main":
		show_page("main")
	elif not at_title:
		close()
	get_viewport().set_input_as_handled()

# --- pages --------------------------------------------------------------------------------------

func show_page(p: String) -> void:
	page = p
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shade.color = Color(0.03, 0.02, 0.05, 0.3 if at_title and p == "main" else 0.72)
	for c in _box.get_children():
		c.queue_free()
	if is_instance_valid(_told):
		_told.queue_free()
	_head = _label(TITLE if p == "main" else {"settings": "SETTINGS", "keys": "CONTROLS", "new": "START AGAIN?", "story": "THE STORY SO FAR"}[p], 50 if p == "main" else 34, Color(0.97, 0.93, 0.88))
	if p == "main":
		_label(UNDER if at_title else "paused", 16, Color(1, 0.75, 0.82))
	_gap(18)
	match p:
		"main": _main()
		"settings": _settings()
		"new":
			_label("Your story so far is put aside (one copy is kept).", 16, Color.WHITE)
			_button("Yes, from the first morning", _begin.bind(false))
			_button("Yes, but skip to the day he comes back", _begin.bind(true))
			_button("No, go back", show_page.bind("main"))
		"keys":
			_button("Back", show_page.bind("main"))
		"story":
			_button("Back", show_page.bind("main"))
			_recap()
	_side.queue_redraw()
	for c in _box.get_children():
		if c is Button and not c.is_queued_for_deletion():
			(c as Button).grab_focus.call_deferred()
			break

func _main() -> void:
	var played := story != null and story.started()
	if at_title:
		if played:
			_button("Continue", _continue)
		_button("New story", show_page.bind("new") if played else _begin.bind(false))
		if not played:
			_button("Skip the ordinary day", _begin.bind(true))
	else:
		_button("Go on", close)
	if story != null and not recaps(story.profile).is_empty():
		_button("The story so far", show_page.bind("story"))
	_button("Settings", show_page.bind("settings"))
	_button("Controls", show_page.bind("keys"))
	_button("Quit" if at_title else "Save and quit", _quit)
	if at_title and played:
		_gap(10)
		var m := story.next_mission()
		_label("Next: %s" % m.title if not m.is_empty() else "The story is told. The city is still there.", 15, GOLD)

## What has happened, for somebody who comes back after a week: [title, what happened], the newest last.
static func recaps(p: Profile) -> Array:
	var out: Array = []
	for m: Dictionary in StoryBook.main():
		if p.done.has(m.id):
			var t := PackedStringArray()
			for r: Dictionary in m.recap:
				if r.when == "" or p.allows(r.when):
					t.append(r.text)
			out.append([m.title, " ".join(t)])
	return out

func _recap() -> void:
	_told = ScrollContainer.new()
	_told.set_anchors_preset(Control.PRESET_FULL_RECT)
	_told.offset_left = 470
	_told.offset_top = 50
	_told.offset_right = -50
	_told.offset_bottom = -40
	_told.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_told.follow_focus = true
	add_child(_told)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	_told.add_child(list)
	var next := story.next_mission()
	for r: Array in recaps(story.profile) + ([] if next.is_empty() else [["Next: " + next.title, next.about]]):
		for i in 2:
			var l := Label.new()
			l.text = r[i]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_font_size_override("font_size", 20 if i == 0 else 17)
			l.add_theme_color_override("font_color", GOLD if i == 0 else Color.WHITE)
			list.add_child(l)
		var g := Control.new()
		g.custom_minimum_size.y = 10
		list.add_child(g)
	await get_tree().process_frame   # the newest is what he wants to read
	await get_tree().process_frame
	if is_instance_valid(_told):
		_told.scroll_vertical = 1000000

func _settings() -> void:
	_slider("Sound", "volume", 0.0, 1.0, 0.05, "%d%%", 100.0)
	_slider("Music", "music", 0.0, 1.0, 0.05, "%d%%", 100.0)
	_slider("Mouse speed", "mouse", 0.3, 2.5, 0.1, "%.1f", 1.0)
	_slider("People in the streets", "people", 10, 60, 5, "%d", 1.0)
	_slider("Cars driving", "cars", 0, 20, 2, "%d", 1.0)
	_slider("Grass", "grass", 0.0, 1.5, 0.25, "%d%%", 100.0)
	_picture()
	_weather()
	_fights()
	if story != null:
		_check("Spoken lines", story.profile.voices, func(on: bool) -> void:
			story.profile.voices = on
			Voice.enabled = on
			if not on:
				Voice.hush())
	_check("Hunters", bool(Settings.get_value("hunters")), func(on: bool) -> void:
		_set_value("hunters", on)
		if story != null:
			story.hunt.on = on)
	_check("Small map", bool(Settings.get_value("minimap")), func(on: bool) -> void: _set_value("minimap", on))
	_check("Full screen", bool(Settings.get_value("full")), func(on: bool) -> void: _set_value("full", on))
	_gap(8)
	_button("Back", show_page.bind("main"))

func _weather() -> void:
	var now := clampi(int(Settings.get_value("weather")), 0, Weather.CHOICE.size() - 1)
	_button("Weather:  " + Weather.CHOICE[now], func() -> void:
		_set_value("weather", (now + 1) % Weather.CHOICE.size())
		show_page("settings"))

func _fights() -> void:
	var now := clampi(int(Settings.get_value("fights")), 0, 2)
	_button("Boss fights:  " + BossFighter.LEVEL_NAMES[now], func() -> void:
		_set_value("fights", (now + 1) % 3)
		show_page("settings"))

func _picture() -> void:
	var now := Graphics.level()
	_button("Picture:  " + Graphics.NAMES[now], func() -> void:
		_set_value("picture", (now + 1) % Graphics.NAMES.size())
		show_page("settings"))
	if Graphics.needs_restart():
		_button("Start again with this picture", func() -> void:
			Graphics.start_again()
			_quit())

func _set_value(k: String, v: Variant) -> void:
	Settings.put(k, v)
	Settings.apply()
	game.apply_settings()

func _continue() -> void:
	game.player.teleport(game._spawn.global_position, game._spawn.global_rotation.y)
	game.rig.yaw = game._spawn.global_rotation.y
	game.streamer.prime()
	story.daylight.go_to(story.profile.hour, 0.01)
	close()
	story.go_on()

func _begin(skip_day: bool) -> void:
	if at_title:
		game.player.teleport(game._spawn.global_position, game._spawn.global_rotation.y)
		game.rig.yaw = game._spawn.global_rotation.y
	close()
	story.start_new(skip_day)

func _quit() -> void:
	get_tree().paused = false
	if story != null:
		story.save()
		story.romance.save_game()
	game.quit_clean()

# --- pieces ---------------------------------------------------------------------------------------

func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 8)
	_box.add_child(l)
	return l

func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	_box.add_child(c)

func _button(t: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = "  " + t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340, 42)
	b.add_theme_font_size_override("font_size", 21)
	for s: String in ["normal", "hover", "focus", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.35) if s == "normal" else (Color(1, 0.5, 0.62, 0.0) if s == "focus" else Color(1, 0.5, 0.62, 0.38))
		sb.border_width_left = 4
		sb.border_color = Color(1, 0.5, 0.62) if s != "normal" else Color(1, 1, 1, 0.25)
		b.add_theme_stylebox_override(s, sb)
	b.pressed.connect(func() -> void:
		Sfx.play(game.player, "clue", game.rig.camera.global_position, -10.0, 0.0)
		what.call())
	b.mouse_entered.connect(b.grab_focus)
	_box.add_child(b)
	return b

func _slider(t: String, k: String, lo: float, hi: float, step: float, form: String, times: float) -> void:
	var l := _label("", 17, Color.WHITE)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.get_value(k))
	s.custom_minimum_size = Vector2(330, 22)
	var show_it := func(v: float) -> void: l.text = t + ":  " + form % (v * times)
	show_it.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		show_it.call(v)
		_set_value(k, v))
	_box.add_child(s)

func _check(t: String, on: bool, what: Callable) -> void:
	var c := CheckButton.new()
	c.text = t
	c.button_pressed = on
	c.add_theme_font_size_override("font_size", 17)
	c.custom_minimum_size.x = 330
	c.toggled.connect(what)
	_box.add_child(c)

func _draw_keys() -> void:
	if page != "keys":
		return
	var f := ThemeDB.fallback_font
	var s := _side.size
	var x := 460.0
	var rows := ceili(KEYS.size() / 2.0) if s.x > 1150.0 else KEYS.size()
	var step := minf(34.0, (s.y - 90.0) / rows)
	for i in KEYS.size():
		var at := Vector2(x + (i / rows) * (s.x - x) * 0.5, 70.0 + (i % rows) * step)
		_side.draw_string(f, at, KEYS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
		_side.draw_string(f, at + Vector2(155, 0), KEYS[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

## The picture behind the title: the city over Cole's roof, swaying slowly.
class MenuShot extends CameraBehaviour:
	var _t := 0.0

	func update_rig(rig: CameraRig, delta: float, _look: Vector2) -> void:
		if _t == 0.0:
			rig.cut()
		_t += delta
		rig.yaw = deg_to_rad(-62.0) + sin(_t * 0.07) * 0.3
		rig.pitch = deg_to_rad(-7.0) + sin(_t * 0.05) * 0.03
		var right := Vector3.RIGHT.rotated(Vector3.UP, rig.yaw)
		var at := Flat.ORIGIN + Vector3.UP * 5.5 - right * 5.0
		rig.move_pivot(at, 4.0, delta, at)
		rig.set_arm(19.0, 55.0, delta)
