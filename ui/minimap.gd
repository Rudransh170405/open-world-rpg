class_name Minimap
extends Control
## The small map in the corner: turned the way he looks, closer on foot than in a car, with the way
## to go, enemies, hunters and what can be begun near by. The land is drawn once, in metres, and
## only moved and turned; just the marks are drawn every frame.

const WIDE := Vector2(224, 158)
const ROOM := 22.0
const FOOT := 1.05             ## pixels a metre
const CAR := 0.62
const FAST := 0.34             ## at 25 m/s
const LOW := 0.64              ## he sits below the middle: more is seen of what lies ahead
const BLUE := Color(0.25, 0.65, 1.0)
const INK := Color(0.32, 0.28, 0.24)
const PAINT := [Color(0.98, 0.80, 0.42), Color(0.97, 0.95, 0.88), Color(0.80, 0.70, 0.55)]

var game: Node
var guide: RouteGuide
var scale_now := FOOT
var _land: Node2D
var _way: Node2D
var _marks: Control
var _window: Control
var _island: Texture2D
var _city: Texture2D
var _see := Transform2D.IDENTITY

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -WIDE.x - ROOM
	offset_top = -WIDE.y - ROOM
	offset_right = -ROOM
	offset_bottom = -ROOM
	_island = load(WorldMap.PICTURE)
	_city = load(WorldMap.CITY_PICTURE)
	_window = Control.new()
	_window.set_anchors_preset(PRESET_FULL_RECT)
	_window.clip_contents = true
	_window.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_window)
	_land = Node2D.new()
	_land.draw.connect(_draw_land)
	_window.add_child(_land)
	_way = Node2D.new()
	_way.draw.connect(_draw_way)
	_window.add_child(_way)
	for n: Node2D in [_land, _way]:   # moved every frame, not every physics step
		n.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	_marks = Control.new()
	_marks.set_anchors_preset(PRESET_FULL_RECT)
	_marks.mouse_filter = MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	if guide != null:
		guide.changed.connect(_way.queue_redraw)

func _process(delta: float) -> void:
	var me := game.controller.pawn as Node3D
	visible = me != null and bool(Settings.get_value("minimap")) and game.story.hud.journal.is_empty() and not game.map.open
	if not visible:
		return
	var car := me as VehiclePawn
	var want := FOOT
	if car != null:
		want = lerpf(CAR, FAST, clampf(car.linear_velocity.length() / 25.0, 0.0, 1.0))
	scale_now = lerpf(scale_now, want, 1.0 - exp(-2.0 * delta))
	var at := me.get_global_transform_interpolated().origin
	var cam := get_viewport().get_camera_3d()
	var ahead := -cam.global_basis.z if cam != null else -me.global_basis.z
	var up := Vector2(ahead.x, ahead.z)
	if up.length() < 0.05:   # looking straight down
		up = Vector2(cam.global_basis.y.x, cam.global_basis.y.z)
	var turned := -PI * 0.5 - up.angle()
	_see = Transform2D(turned, Vector2.ONE * scale_now, 0.0, Vector2(WIDE.x * 0.5, WIDE.y * LOW))
	_see = _see * Transform2D(0.0, -Vector2(at.x, at.z))
	_land.transform = _see
	_way.transform = _see
	_marks.queue_redraw()

func _draw_land() -> void:
	var half := WorldMap.WIDE * 0.5
	_land.draw_rect(Rect2(-half * 2.0, -half * 2.0, half * 4.0, half * 4.0), Color(0.24, 0.45, 0.60))
	_land.draw_texture_rect(_island, Rect2(-half, -half, half * 2.0, half * 2.0), false)
	for wide: float in [4.0, 0.0]:   # the dark edges first, then the roads
		for kind: int in [Land.TRACK, Land.LANE, Land.HIGHWAY]:
			for id: StringName in Land.ROADS:
				if Land.ROADS[id][0] != kind:
					continue
				var l := Land.line(id)
				if Land.ROADS[id][1]:
					l = l.duplicate()
					l.append(l[0])
				for i in range(0, l.size() - 1, 40):   # in pieces: those out of sight cost nothing
					_land.draw_polyline(l.slice(i, i + 41), INK if wide > 0.0 else PAINT[kind], Land.WIDTH[kind] + 2.0 + wide)
	_land.draw_texture_rect(_city, Rect2(CityLayout.MAP_AT, CityLayout.MAP_AT, -CityLayout.MAP_AT * 2.0, -CityLayout.MAP_AT * 2.0), false)

func _draw_way() -> void:
	if guide == null or guide.line.size() < 2:
		return
	var col := BLUE if guide.mine else StoryHud.GOLD
	var l := guide.line
	for r: Array in [[11.0, Color(0, 0, 0, 0.55)], [7.0, col]]:
		_way.draw_polyline(l, r[1], r[0])
		for i in range(1, l.size() - 1):
			if absf((l[i] - l[i - 1]).angle_to(l[i + 1] - l[i])) > 0.3:
				_way.draw_circle(l[i], float(r[0]) * 0.5, r[1])

## Where a point of the world is in the window.
func spot(p: Vector3) -> Vector2:
	return _see * Vector2(p.x, p.z)

func _dot(p: Vector3, r: float, col: Color, stay := false) -> void:
	var at := spot(p)
	var box := Rect2(Vector2.ZERO, WIDE).grow(-r - 3.0)
	if not box.has_point(at):
		if not stay:
			return
		var mid := Vector2(WIDE.x * 0.5, WIDE.y * LOW)   # on the edge, the way it lies
		var d := at - mid
		var k := 1.0
		for i in 2:
			if d[i] > 0.0:
				k = minf(k, (box.end[i] - mid[i]) / d[i])
			elif d[i] < 0.0:
				k = minf(k, (box.position[i] - mid[i]) / d[i])
		at = mid + d * k
	_marks.draw_circle(at, r + 1.5, Color(0, 0, 0, 0.8), true, -1.0, true)
	_marks.draw_circle(at, r, col, true, -1.0, true)

func _draw_marks() -> void:
	var hud: StoryHud = game.story.hud
	var h: Hunt = game.story.hunt
	var me := game.controller.pawn as Node3D
	if h.level > 0:
		var c := spot(h.last)
		var r := maxf(45.0 * scale_now, 9.0)
		if Rect2(Vector2.ZERO, WIDE).grow(-r).has_point(c):
			_marks.draw_circle(c, r, Color(StoryHud.RED, 0.25), true, -1.0, true)
	for o: Array in hud.offers:
		_dot(o[0], 4.0 if o.size() > 3 else 2.5, o[2])
	var his: VehiclePawn = game.story.own_life.garage.car()
	if his != null and his.driver == null:
		_dot(his.global_position, 3.5, Garage.MARK)
	for p in hud.points:
		_dot(p, 3.5, StoryHud.VIOLET)
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as CharacterPawn
		if e != null and e.health != null and not e.health.dead and e.visible:
			_dot(e.global_position, 3.5, StoryHud.RED)
	for p in hud.hunters:
		_dot(p, 4.0, StoryHud.RED, true)
	if hud.target != Vector3.INF:
		_dot(hud.target, 5.0, StoryHud.GOLD, true)
	if hud.waypoint != Vector3.INF:
		_dot(hud.waypoint, 5.0, BLUE, true)
	# he himself
	var f := -me.global_basis.z if me is CharacterPawn else me.global_basis.z
	var d := _see.basis_xform(Vector2(f.x, f.z)).normalized()
	var at := Vector2(WIDE.x * 0.5, WIDE.y * LOW)
	for r: Array in [[11.0, Color(0, 0, 0, 0.85)], [8.0, Color.WHITE]]:
		var s: float = r[0]
		_marks.draw_colored_polygon(PackedVector2Array([at + d * s, at - d * s * 0.7 + d.orthogonal() * s * 0.7, at - d * s * 0.25, at - d * s * 0.7 - d.orthogonal() * s * 0.7]), r[1])
	_marks.draw_rect(Rect2(Vector2.ZERO, WIDE), Color(0, 0, 0, 0.75), false, 3.0)
	# north
	var north := _see.basis_xform(Vector2(0, -1)).normalized()
	var mid := WIDE * 0.5
	var n_at := mid + north * minf((mid.x - 9.0) / maxf(absf(north.x), 0.001), (mid.y - 9.0) / maxf(absf(north.y), 0.001))
	_marks.draw_circle(n_at, 8.0, Color(0, 0, 0, 0.65), true, -1.0, true)
	_marks.draw_string(ThemeDB.fallback_font, n_at + Vector2(-4.5, 4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if guide != null and not guide.line.is_empty():
		var col := BLUE.lightened(0.45) if guide.mine else StoryHud.GOLD
		var t := far(guide.left)
		if guide.turn != "" and me is VehiclePawn:
			t = "%s in %s     %s" % [guide.turn, far(guide.turn_in), t] if guide.turn_in > 25.0 else "%s now     %s" % [guide.turn, t]
		var w := ThemeDB.fallback_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_marks.draw_string_outline(ThemeDB.fallback_font, Vector2(WIDE.x - w - 2, -8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
		_marks.draw_string(ThemeDB.fallback_font, Vector2(WIDE.x - w - 2, -8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

static func far(m: float) -> String:
	return "%.1f km" % (m / 1000.0) if m >= 950.0 else "%d m" % (roundi(m / 10.0) * 10)
