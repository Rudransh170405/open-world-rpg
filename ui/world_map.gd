class_name WorldMap
extends CanvasLayer
## The map (K): the whole island, where he is and which way he looks, the places, where the story
## goes on. The wheel zooms, dragging or the arrows move it, a click puts his own mark down (or
## takes it away); the game shows a blue diamond there and the way along the roads (RouteGuide).

const PICTURE := "res://assets/ui/map.webp"
const WIDE := 6144.0
const CITY_PICTURE := "res://assets/ui/map_city.webp"
const NAMES := {
	&"village": "Saltmere", &"harbour": "Old Harbour", &"beach": "The Beach", &"lighthouse": "Lighthouse", &"viewpoint": "Kestrel Point",
	&"camp": "Camp Site", &"farm_a": "Miller's Farm", &"farm_b": "Hollow Farm", &"farm_c": "Hill Farm", &"station": "Filling Station", &"turbines": "Wind Farm",
}
const CITY := [&"park", &"hospital", &"station", &"school", &"market", &"club", &"home"]
const BLUE := Color(0.25, 0.65, 1.0)
const THERE := 14.0           ## m: the mark is reached

var game: Node
var open := false
var _page: Control
var _pic: Texture2D
var _city: Texture2D
var guide: RouteGuide
var _zoom := 1.0
var _mid := Vector2.ZERO      ## the point of the world in the middle
var _press := Vector2.INF
var _dragged := false
var _mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	layer = 40
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.clip_contents = true
	_page.draw.connect(_draw_page)
	_page.gui_input.connect(_on_input)
	add_child(_page)
	visible = false

func toggle() -> void:
	if open:
		close()
	elif InputContexts.current() in [InputContexts.Context.ON_FOOT, InputContexts.Context.VEHICLE] and game.story.hud.journal.is_empty():
		open = true
		visible = true
		_pic = load(PICTURE)
		_city = load(CITY_PICTURE)
		_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		InputContexts.push(InputContexts.Context.MENU)
		_zoom = 1.0
		_mid = Vector2.ZERO

func close() -> void:
	open = false
	visible = false
	_pic = null
	_city = null
	InputContexts.pop()
	Input.mouse_mode = _mouse

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("map"):
		toggle()
		get_viewport().set_input_as_handled()
	elif open and e.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var hud: StoryHud = game.story.hud
	if hud.waypoint != Vector3.INF:
		var p := hud.waypoint - (game.controller.pawn as Node3D).global_position
		if Vector2(p.x, p.z).length() < THERE:
			hud.waypoint = Vector3.INF
	if open:
		_mid += Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") * delta * 2600.0 / _zoom
		_hold()
		_page.queue_redraw()

## Pixels on the screen for one metre.
func _scale() -> float:
	return minf(_page.size.x, _page.size.y - 20.0) / WIDE * _zoom

func to_page(p: Vector2) -> Vector2:
	return (p - _mid) * _scale() + _page.size * 0.5

func to_world(at: Vector2) -> Vector2:
	return (at - _page.size * 0.5) / _scale() + _mid

func _hold() -> void:
	var room := WIDE * 0.5 * (1.0 - 1.0 / _zoom)
	_mid = _mid.clamp(Vector2(-room, -room), Vector2(room, room))

func zoom(by: float, at: Vector2) -> void:
	var under := to_world(at)
	_zoom = clampf(_zoom * by, 1.0, 9.0)
	_mid += under - to_world(at)
	_hold()

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(1.25, b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(0.8, b.position)
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_press = b.position
				_dragged = false
			else:
				if not _dragged and _press != Vector2.INF:
					mark(to_world(b.position))
				_press = Vector2.INF
	elif e is InputEventMouseMotion and _press != Vector2.INF:
		var m := e as InputEventMouseMotion
		if _dragged or m.position.distance_to(_press) > 6.0:
			_dragged = true
			_mid -= m.relative / _scale()
			_hold()

## Puts his mark there, or takes it away when it is there already.
func mark(p: Vector2) -> void:
	var hud: StoryHud = game.story.hud
	if hud.waypoint != Vector3.INF and Vector2(hud.waypoint.x, hud.waypoint.z).distance_to(p) * _scale() < 12.0:
		hud.waypoint = Vector3.INF
		return
	p = p.clamp(Vector2(-3000, -3000), Vector2(3000, 3000))
	hud.waypoint = Vector3(p.x, maxf(game.country.ground(Vector3(p.x, 0, p.y)), Land.WATER), p.y)
	if guide != null:
		guide.look()

func _name(p: Vector2, text: String, size: int, col := Color.WHITE) -> void:
	var f := ThemeDB.fallback_font
	var at := to_page(p) - Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 7)
	_page.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.75))
	_page.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _dot(p: Vector2, r: float, col: Color) -> void:
	_page.draw_circle(to_page(p), r + 1.5, Color(0, 0, 0, 0.8), true, -1.0, true)
	_page.draw_circle(to_page(p), r, col, true, -1.0, true)

func _draw_page() -> void:
	_page.draw_rect(Rect2(Vector2.ZERO, _page.size), Color(0.10, 0.17, 0.23))
	var a := to_page(Vector2(-3072, -3072))
	_page.draw_texture_rect(_pic, Rect2(a, Vector2.ONE * WIDE * _scale()), false)
	_page.draw_texture_rect(_city, Rect2(to_page(Vector2(CityLayout.MAP_AT, CityLayout.MAP_AT)), Vector2.ONE * -2.0 * CityLayout.MAP_AT * _scale()), false)
	for k: StringName in NAMES:
		_dot(Land.place(k), 3.0, Color.WHITE)
		_name(Land.place(k), NAMES[k], 15)
	if _zoom > 2.6:
		for k: StringName in CITY:
			var p := Places.pos(k)
			_dot(Vector2(p.x, p.z), 3.0, Color(1.0, 0.9, 0.7))
			if _zoom > 5.0:   # (they stand close together)
				_name(Vector2(p.x, p.z), Places.shown(k), 14, Color(1.0, 0.93, 0.8))
	else:
		_name(Vector2.ZERO, "THE CITY", 18)
	var hud: StoryHud = game.story.hud
	for o: Array in hud.offers:
		if o.size() > 3:   # what can be begun, however far
			_dot(Vector2(o[0].x, o[0].z), 5.0, o[2])
			if _zoom > 1.8:
				_name(Vector2(o[0].x, o[0].z), o[1], 14, o[2])
	var garage: Garage = game.story.own_life.garage
	for v: Venues in Garage.stations():
		_dot(Vector2(v.origin.x, v.origin.z), 2.5, Garage.MARK)
		if _zoom > 1.8:
			_name(Vector2(v.origin.x, v.origin.z), "cars for sale", 13, Garage.MARK.lightened(0.3))
	if garage.car() != null and garage.car().driver == null:
		var c := garage.car().global_position
		_dot(Vector2(c.x, c.z), 5.0, Garage.MARK)
		_name(Vector2(c.x, c.z), "your car", 15, Garage.MARK.lightened(0.3))
	if hud.target != Vector3.INF:
		_dot(Vector2(hud.target.x, hud.target.z), 7.0, StoryHud.GOLD)
	var h: Hunt = game.story.hunt
	if h.level > 0:   # where they look for him, and those he knows of
		_page.draw_circle(to_page(Vector2(h.last.x, h.last.z)), maxf(45.0 * _scale(), 9.0), Color(StoryHud.RED, 0.28), true, -1.0, true)
		for p in hud.hunters:
			_dot(Vector2(p.x, p.z), 4.0, StoryHud.RED)
	var me := game.controller.pawn as Node3D
	var here := Vector2(me.global_position.x, me.global_position.z)
	if guide != null and guide.line.size() > 1:   # the way there, along the roads
		var way := PackedVector2Array([to_page(here)])
		for p in guide.line.slice(1):
			way.append(to_page(p))
		_page.draw_polyline(way, Color(0, 0, 0, 0.6), 7.0, true)
		_page.draw_polyline(way, BLUE if guide.mine else StoryHud.GOLD, 4.0, true)
	if hud.waypoint != Vector3.INF:
		var w := Vector2(hud.waypoint.x, hud.waypoint.z)
		_dot(w, 6.0, BLUE)
		_name(w, Minimap.far(guide.left if guide != null and guide.mine and not guide.line.is_empty() else here.distance_to(w)), 15, BLUE.lightened(0.4))
	var f := -me.global_basis.z if me is CharacterPawn else me.global_basis.z
	var d := Vector2(f.x, f.z).normalized()
	var c := to_page(here)
	for r: Array in [[15.0, Color(0, 0, 0, 0.85)], [11.5, Color(1.0, 0.35, 0.25)]]:
		var s: float = r[0]
		_page.draw_colored_polygon(PackedVector2Array([c + d * s, c - d * s * 0.7 + d.orthogonal() * s * 0.7, c - d * s * 0.25, c - d * s * 0.7 - d.orthogonal() * s * 0.7]), r[1])
	var help := "click  put a mark, or take it away      wheel  closer      drag or arrows  move      K  close"
	_page.draw_rect(Rect2(0, _page.size.y - 34, _page.size.x, 34), Color(0, 0, 0, 0.55))
	_page.draw_string(ThemeDB.fallback_font, Vector2(20, _page.size.y - 12), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.85))
