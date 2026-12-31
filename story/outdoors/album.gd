class_name Album
extends CanvasLayer
## The photographs: each one is really taken (a second camera where the telephone was, one
## picture), shown for a moment like a print, and kept in user://album. `I` shows the whole page.

const SIZE := Vector2i(480, 320)
const DIR := "user://album/"
const PAPER := Color(0.96, 0.95, 0.91)
const INK := Color(0.16, 0.15, 0.17)

var outdoors: Outdoors
var open := false
var _view: SubViewport
var _cam: Camera3D
var _canvas: Control
var _shown: Texture2D
var _text := ""
var _stars := 0
var _t := 0.0
var _prints := {}                 ## kind -> Texture2D
var _opened := 0

func _ready() -> void:
	layer = 24
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)
	_canvas.visible = false

func _file(kind: String) -> String:
	return DIR + kind + ".jpg"

func book() -> Dictionary:
	return outdoors.story.profile.country.get_or_add("album", {})

## How good it is: 1 to 3 stars, by how near he was.
static func stars(kind: StringName, metres: float) -> int:
	var a: Array = Outdoors.ALBUM[kind]
	return 3 if metres <= a[1] else (2 if metres <= a[2] else 1)

func take(a: Animal, from: Vector3) -> void:
	var s := outdoors.story
	var d := a.global_position.distance_to(s.player.global_position)
	var n := stars(a.kind, d)
	var had := int(book().get(String(a.kind), 0))
	_stars = n
	_text = "%s, %d m" % [Outdoors.ALBUM[a.kind][0], roundi(d)]
	if n > had:
		book()[String(a.kind)] = n
		var pay := (n - had) * Outdoors.STAR_PAY
		s.profile.pay(pay)
		s.romance.ui.note("The paper in Saltmere buys it   +$%d" % pay)
	elif n < 3:
		s.romance.ui.note("He has a better one. Nearer! It helps to duck (Z)")
	if not a.spec.tame:
		s.pastimes.tell(&"photo")
	if had == 0 and book().size() == Outdoors.ALBUM.size():
		s.profile.pay(100)
		s.romance.ui.note("All seven animals of the island   +$100")
		s.pastimes.tell.call_deferred(&"album")
	s.save()
	if DisplayServer.get_name() == "headless":
		return
	var pic := await _expose(a, from)
	if pic == null:
		return
	_shown = ImageTexture.create_from_image(pic)
	_t = 4.5
	if n >= had:
		_prints[String(a.kind)] = _shown
		DirAccess.make_dir_recursive_absolute(DIR)
		pic.save_jpg(_file(String(a.kind)), 0.85)

func _expose(a: Animal, from: Vector3) -> Image:
	if _view == null:
		_view = SubViewport.new()
		_view.size = SIZE
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.msaa_3d = Viewport.MSAA_2X
		add_child(_view)
		_cam = Camera3D.new()
		_view.add_child(_cam)
	_view.world_3d = outdoors.get_viewport().find_world_3d()
	var mid := a.global_position + Vector3.UP * float(a.spec.tall) * 0.62
	var far := from.distance_to(mid)
	_cam.global_position = from
	_cam.look_at(mid)
	_cam.fov = clampf(rad_to_deg(2.0 * atan(float(a.spec.long) * 1.9 / maxf(far, 1.0))), 9.0, 58.0)   # he zooms
	_cam.current = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return null
	return _view.get_texture().get_image()

func toggle() -> void:
	open = not open
	if open:
		_opened = Time.get_ticks_msec()
		for k: StringName in Outdoors.ALBUM:
			var f := _file(String(k))
			if not _prints.has(String(k)) and book().has(String(k)) and FileAccess.file_exists(f):
				var i := Image.load_from_file(f)
				if i != null:
					_prints[String(k)] = ImageTexture.create_from_image(i)
		InputContexts.push(InputContexts.Context.MENU)
	else:
		InputContexts.pop()

func _process(delta: float) -> void:
	_t -= delta
	_canvas.visible = open or _t > 0.0
	if _canvas.visible:
		_canvas.queue_redraw()
	if open and Time.get_ticks_msec() - _opened > 400 and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ideas") or Input.is_action_just_pressed("jump")):
		toggle()

func _write(at: Vector2, text: String, size: int, c: Color) -> void:
	_canvas.draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func _star(c: Vector2, r: float, on: bool) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.42))
	_canvas.draw_colored_polygon(p, Color(0.85, 0.62, 0.15) if on else Color(0, 0, 0, 0.12))

func _print(at: Vector2, w: float, pic: Texture2D, text: String, n: int) -> void:
	var h := w * SIZE.y / SIZE.x
	_canvas.draw_rect(Rect2(at + Vector2(4, 6), Vector2(w + 20, h + 52)), Color(0, 0, 0, 0.35))
	_canvas.draw_rect(Rect2(at, Vector2(w + 20, h + 52)), PAPER)
	if pic != null:
		_canvas.draw_texture_rect(pic, Rect2(at + Vector2(10, 10), Vector2(w, h)), false)
	else:
		_canvas.draw_rect(Rect2(at + Vector2(10, 10), Vector2(w, h)), Color(0.8, 0.79, 0.76))
		_write(at + Vector2(w * 0.5 + 2, h * 0.5 + 20), "?", 30, Color(0, 0, 0, 0.25))
	_write(at + Vector2(12, h + 36), text, 16, INK)
	for i in 3:
		_star(at + Vector2(w - 34 + i * 18, h + 30), 8.0, i < n)

func _draw() -> void:
	var s := _canvas.size
	if not open:
		var slide := smoothstep(0.0, 0.35, _t) * smoothstep(4.5, 4.1, _t) if _t < 4.5 else 0.0
		_print(Vector2(24.0 - 420.0 * (1.0 - slide), s.y * 0.2), 330.0, _shown, _text, _stars)
		return
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.05, 0.07, 0.72))
	_write(Vector2(40, 48), "ANIMALS OF THE ISLAND", 24, PAPER)
	_write(Vector2(s.x - 130, 46), "E   close", 15, Color(1, 1, 1, 0.7))
	var w := minf((s.x - 80.0) / 4.0 - 34.0, (s.y - 100.0) * 0.5 * 1.5 - 90.0)
	var i := 0
	for k: StringName in Outdoors.ALBUM:
		var n := int(book().get(String(k), 0))
		_print(Vector2(40 + (i % 4) * (w + 34), 70 + (i / 4) * (w / 1.5 + 66)), w, _prints.get(String(k)), Outdoors.ALBUM[k][0] if n > 0 else "...", n)
		i += 1
