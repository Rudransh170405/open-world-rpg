class_name DialogueUi
extends CanvasLayer
## The conversation screen: film bars, her name with a heart that fills, her words appearing, and
## his answers (1-5, mouse, or arrows + E). Also the small things outside a conversation: a line
## somebody says in passing, the "E talk" prompt, and the note after something that mattered.

signal answered(index: int)
signal skipped            ## Backspace: on to the next choice, or the end

const TYPE_SPEED := 55.0   ## letters per s
const PINK := Color(1.0, 0.5, 0.62)

var open := false
var speaker := ""
var stage := ""
var love := -1.0             ## 0..1, below 0 = no heart
var text := ""
var options: Array[String] = []
var pick := 0
var prompt := ""
var title := ""              ## a chapter card over everything
var can_skip := false
var journal: Array = []      ## rows from Romance.journal(), shown while not empty
var target_at := Vector3.INF ## a heart over the place
var target_text := ""        ## where to go on a date
var _shown := 0.0
var _bubbles: Array = []     ## [who (Node3D), name, text, s left]
var _held: Array = []        ## [who, name, text, s, voice, s it may wait]: spoken once it is quiet
var _note := ""
var _caption: Array = []     ## [name, text, s left]: said while he plays on
var _note_left := 0.0
var _bars := 0.0
var _fade := 0.0
var _fade_to := 0.0
var _rects: Array[Rect2] = []
var _canvas: Control
var _guard := 0.0            ## s before input counts (the key that opened it is still down)

func _ready() -> void:
	layer = 30
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)

## Her words and his possible answers; the answer comes with `answered` (0 for just "go on").
func ask(who: String, line: String, answers: Array[String]) -> void:
	speaker = who
	text = line
	options = answers
	pick = 0
	_shown = 0.0
	_guard = 0.15

func choose(i: int) -> void:
	if open and i >= 0 and i < maxi(options.size(), 1):
		answered.emit(i)

func begin() -> void:
	open = true
	_caption = []   # its voice is cut off by the talk: nothing is left standing there unspoken
	_bubbles = []
	_held = []
	prompt = ""
	text = ""
	options = []

func end() -> void:
	open = false
	options = []
	text = ""

## `voice` = whose recording says it, from that person's mouth. True when it is spoken, now or as
## soon as nobody else is speaking: words that have a recording never appear without it.
func bubble(who: Node3D, name: String, line: String, secs := 4.5, voice := "") -> bool:
	_bubbles = _bubbles.filter(func(b: Array) -> bool: return b[0] != who)
	_held = _held.filter(func(b: Array) -> bool: return b[0] != who or voice == "HIM")
	if voice != "" and Voice.enabled and Voice.has(StringName(voice), line):
		if open:
			return true
		if Voice.speaking() or not _held.is_empty():
			_held.append([who, name, line, secs, voice, 15.0 if voice == "HIM" else 6.0])
			return true
		return _speak(who, name, line, secs, voice)
	_bubbles.append([who, name, line, secs])
	return voice != "" and Voice.play(StringName(voice), line, who)   # (notes that it is missing)

func _speak(who: Node3D, name: String, line: String, secs: float, voice: String) -> bool:
	if not Voice.play(StringName(voice), line, null if voice == "HIM" else who):
		return false
	_bubbles.append([who, name, line, maxf(secs, Voice.length + 0.5)])
	return true

## Somebody is speaking, or about to.
func talking() -> bool:
	return Voice.speaking() or not _held.is_empty()

func note(t: String) -> void:
	_note = t
	_note_left = 4.0

## Said while the game goes on: the narrator, or somebody who walks or drives with him.
func caption(name: String, line: String, secs: float) -> void:
	_caption = [name, line, secs]

func fade(to: float) -> void:
	_fade_to = to

func _process(delta: float) -> void:
	_guard = maxf(0.0, _guard - delta)
	_shown += delta * TYPE_SPEED
	_note_left = maxf(0.0, _note_left - delta)
	_bars = move_toward(_bars, 1.0 if open else 0.0, delta * 4.0)
	_fade = move_toward(_fade, _fade_to, delta * 2.5)
	if not _caption.is_empty():
		_caption[2] -= delta
		if _caption[2] <= 0.0:
			_caption = []
	for b: Array in _held:
		b[5] -= delta
	_held = _held.filter(func(b: Array) -> bool: return b[5] > 0.0 and is_instance_valid(b[0]))
	if not _held.is_empty() and not open and not Voice.speaking():
		var h: Array = _held.pop_front()
		_speak(h[0], h[1], h[2], h[3], h[4])
	for b: Array in _bubbles:
		b[3] -= delta
	_bubbles = _bubbles.filter(func(b: Array) -> bool: return b[3] > 0.0 and is_instance_valid(b[0]))
	if open and DisplayServer.get_name() != "headless":   # a pointer only where there is something to point at
		var want := Input.MOUSE_MODE_HIDDEN if options.is_empty() else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode != want:
			Input.mouse_mode = want
	_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if not open or text.is_empty() or _guard > 0.0:
		return
	var go := -1
	if event is InputEventMouseMotion:
		for i in _rects.size():
			if _rects[i].has_point((event as InputEventMouseMotion).position):
				pick = i
		return
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		go = pick
		if not options.is_empty() and _typed():
			go = -1
			for i in _rects.size():
				if _rects[i].has_point((event as InputEventMouseButton).position):
					go = i
			if go < 0:
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k < KEY_1 + maxi(1, options.size()):
			go = k - KEY_1
		elif k in [KEY_DOWN, KEY_S]:
			pick = (pick + 1) % maxi(1, options.size())
		elif k in [KEY_UP, KEY_W]:
			pick = posmod(pick - 1, maxi(1, options.size()))
		elif k in [KEY_E, KEY_ENTER, KEY_SPACE]:
			go = pick
		elif k == KEY_BACKSPACE and can_skip:
			skipped.emit()
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_DOWN: pick = (pick + 1) % maxi(1, options.size())
			JOY_BUTTON_DPAD_UP: pick = posmod(pick - 1, maxi(1, options.size()))
			JOY_BUTTON_A, JOY_BUTTON_X: go = pick
	get_viewport().set_input_as_handled()
	if go >= 0:
		if not _typed():
			_shown = 1e6   # first press: the whole line at once
		else:
			choose(go)

func _typed() -> bool:
	return _shown >= text.length()

func _text(at: Vector2, t: String, size: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.8 * col.a))
	_canvas.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _heart(at: Vector2, r: float, fill: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(at + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * r / 16.0)
	_canvas.draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	var top := at.y - r + 2.0 * r * (1.0 - clampf(fill, 0.0, 1.0))
	var cut := Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(at.x - 2 * r, top), Vector2(at.x + 2 * r, top), Vector2(at.x + 2 * r, at.y + 2 * r), Vector2(at.x - 2 * r, at.y + 2 * r)]))
	for p in cut:
		if p.size() > 2:
			_canvas.draw_colored_polygon(p, PINK)
	_canvas.draw_polyline(pts, Color(1, 0.85, 0.9), 1.5, true)

func _draw() -> void:
	var s := _canvas.size
	var font := ThemeDB.fallback_font
	_rects.clear()
	if _bars > 0.0:
		var h := s.y * 0.09 * _bars
		_canvas.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
		_canvas.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	if _fade > 0.0:   # under the words: a voice may speak over a black screen
		_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _fade))
	if open and not text.is_empty():
		var w := minf(s.x - 80.0, 860.0)
		var x := (s.x - w) * 0.5
		var lines := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 40.0, 21).y
		var height := 52.0 + lines + 30.0 * options.size() + 14.0
		var y := s.y * 0.89 - height
		_canvas.draw_rect(Rect2(x, y, w, height), Color(0.05, 0.03, 0.06, 0.78))
		_canvas.draw_rect(Rect2(x, y, 4, height), PINK)
		if love >= 0.0:
			_heart(Vector2(x + 28, y + 21), 11.0, love)
		_text(Vector2(x + (48 if love >= 0.0 else 20), y + 28), speaker, 19, Color(1, 0.86, 0.75))
		var nw := font.get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		if not stage.is_empty():
			_text(Vector2(x + 62 + nw, y + 28), stage, 14, Color(1, 0.7, 0.78, 0.9))
		var shown := text.substr(0, int(minf(_shown, text.length())))
		_canvas.draw_multiline_string(font, Vector2(x + 20, y + 60), shown, HORIZONTAL_ALIGNMENT_LEFT, w - 40.0, 21, -1, Color(0.97, 0.96, 0.95))
		var oy := y + 48.0 + lines
		if _typed():
			for i in options.size():
				var r := Rect2(x + 14, oy + i * 30.0, w - 28.0, 28.0)
				_rects.append(r)
				if i == pick:
					_canvas.draw_rect(r, Color(1, 0.5, 0.62, 0.22))
				_canvas.draw_string(font, r.position + Vector2(10, 20), "%d   %s" % [i + 1, options[i]], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 17,
						Color(1, 1, 1) if i == pick else Color(0.8, 0.78, 0.82))
			if options.is_empty():
				_text(Vector2(x + w - (230 if can_skip else 90), y + height - 10), ("Backspace  skip       " if can_skip else "") + "E  go on", 13, Color(1, 1, 1, 0.6))
	var cam := _canvas.get_viewport().get_camera_3d()
	if not open:
		var taken: Array[Rect2] = []
		for b: Array in _bubbles:
			var head := (b[0] as Node3D).global_position + Vector3.UP * 2.0
			if cam == null or cam.is_position_behind(head):
				continue
			var at := cam.unproject_position(head)
			var t: String = b[2]
			var size := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, 320, 16)
			var box := Rect2(at - Vector2(size.x * 0.5 + 10, size.y + 30), size + Vector2(20, 28))
			box.position.x = clampf(box.position.x, 8.0, maxf(8.0, s.x - box.size.x - 8.0))
			for other in taken:   # two heads close together: one box above the other
				if other.intersects(box):
					box.position.y = other.position.y - box.size.y - 4.0
			taken.append(box)
			var a := clampf(b[3] / 0.5, 0.0, 1.0)
			_canvas.draw_rect(box, Color(0.05, 0.03, 0.06, 0.72 * a))
			_canvas.draw_string(font, box.position + Vector2(10, 16), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.7, 0.78, a))
			_canvas.draw_multiline_string(font, box.position + Vector2(10, 34), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, -1, Color(1, 1, 1, a))
		if not prompt.is_empty():
			var pw := font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_text(Vector2((s.x - pw) * 0.5, s.y * 0.72), prompt, 20, Color(1, 0.9, 0.93))
		if not target_text.is_empty():
			var tw := font.get_string_size(target_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_text(Vector2((s.x - tw) * 0.5, 64), target_text, 20, Color(1, 0.8, 0.86))
		if target_at != Vector3.INF and cam != null and not cam.is_position_behind(target_at):
			_heart(cam.unproject_position(target_at), 14.0, 1.0)
		if not journal.is_empty():
			_draw_journal(s)
	if not _caption.is_empty() and not open:
		var line: String = (_caption[0] + ":  " if _caption[0] != "" else "") + _caption[1]
		var wide := minf(s.x - 120.0, 760.0)
		var size := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, wide, 19)
		var a := clampf(_caption[2] / 0.4, 0.0, 1.0)
		var box := Rect2((s.x - size.x) * 0.5 - 14, s.y * 0.8 - size.y, size.x + 28, size.y + 14)
		_canvas.draw_rect(box, Color(0.03, 0.02, 0.04, 0.6 * a))
		_canvas.draw_multiline_string(font, Vector2((s.x - wide) * 0.5, box.position.y + 23), line, HORIZONTAL_ALIGNMENT_CENTER, wide, 19, -1,
				Color(1.0, 0.95, 0.82, a) if _caption[0] == "" else Color(1, 1, 1, a))
	if _note_left > 0.0:
		var nw2 := font.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_text(Vector2((s.x - nw2) * 0.5, s.y * 0.16), _note, 18, Color(1, 0.75, 0.82, clampf(_note_left, 0.0, 1.0)))
	if not title.is_empty():
		var fw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
		_canvas.draw_rect(Rect2(0, s.y * 0.5 - 70, s.x, 120), Color(0, 0, 0, 0.75))
		_text(Vector2((s.x - fw) * 0.5, s.y * 0.5 + 8), title, 44, Color(0.96, 0.92, 0.88))

func _draw_journal(s: Vector2) -> void:
	var w := minf(620.0, s.x - 40.0)
	var h := 60.0 + journal.size() * 74.0
	var at := (s - Vector2(w, h)) * 0.5
	_canvas.draw_rect(Rect2(at, Vector2(w, h)), Color(0.05, 0.03, 0.06, 0.97))
	_text(at + Vector2(20, 34), "PEOPLE", 20, PINK)
	_text(at + Vector2(w - 90, 34), "L  close", 13, Color(1, 1, 1, 0.6))
	for i in journal.size():
		var r: Dictionary = journal[i]
		var p := at + Vector2(20, 62 + i * 74.0)
		_heart(p + Vector2(16, 20), 15.0, r.love)
		_text(p + Vector2(46, 14), r.name, 18, Color(1, 0.88, 0.78))
		var nw := ThemeDB.fallback_font.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_text(p + Vector2(58 + nw, 14), "%s   (%s)" % [r.stage, r.here], 14, Color(1, 0.7, 0.78))
		_text(p + Vector2(46, 33), r.about, 14, Color(0.8, 0.78, 0.82))
		_text(p + Vector2(46, 52), r.hint, 14, Color(1, 1, 1, 0.9))
