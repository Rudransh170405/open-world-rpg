class_name StoryHud
extends CanvasLayer
## What the story shows while he plays: the task and how far it is, the marker over the place,
## money and humanity, a boss's strength, a countdown, the timing ring of the jobs, and the journal.

const GOLD := Color(1.0, 0.82, 0.45)
const RED := Color(1.0, 0.25, 0.2)
const VIOLET := Color(0.78, 0.5, 1.0)

var profile: Profile
var player: Node3D
var hidden := false
var title := ""
var clock := ""                  ## "14:20, rain"
var task := ""
var detail := ""
var target := Vector3.INF
var waypoint := Vector3.INF         ## his own mark, set on the map
var points: Array[Vector3] = []     ## smaller marks (clues, cracks)
var boss: CharacterPawn
var boss_name := ""
var fighter: BossFighter
var card: Array = []                ## [name, what he is, s]: a boss steps up
const CARD := 3.6
var left := -1.0                    ## s on the clock
var ring := -1.0                    ## 1 -> 0, the moment is at 0.25
var ring_flash := 0.0
var progress := -1.0
var offers: Array = []              ## [pos, text, color]
var hunt: Array = []                ## [level, seen, 0..1 how nearly he has lost them, text]
var hunters: Array[Vector3] = []
var journal: Array = []             ## [heading or text, small text, color, id]
var pick := 0
var _canvas: Control
var _labels: Array[Rect2] = []

func _ready() -> void:
	layer = 20
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)

func _process(delta: float) -> void:
	ring_flash = move_toward(ring_flash, 0.0, delta * 3.0)
	if not card.is_empty():
		card[2] += delta
		if card[2] > CARD:
			card = []
	_canvas.queue_redraw()

func clear() -> void:
	task = ""
	detail = ""
	target = Vector3.INF
	points = []
	boss = null
	fighter = null
	card = []
	left = -1.0
	ring = -1.0
	progress = -1.0

func _text(at: Vector2, t: String, size: int, col: Color) -> void:
	var f := ThemeDB.fallback_font
	_canvas.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.8))
	_canvas.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _width(t: String, size: int) -> float:
	return ThemeDB.fallback_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _diamond(at: Vector2, r: float, col: Color) -> void:
	_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.7, 0), at + Vector2(0, r), at + Vector2(-r * 0.7, 0)]), col)

## A mark over `p`; behind him or off the screen it sits on the edge.
func _mark(p: Vector3, text: String, col: Color, edge: bool, r := 10.0) -> void:
	var cam := _canvas.get_viewport().get_camera_3d()
	if cam == null:
		return
	var s := _canvas.size
	var at := cam.unproject_position(p)
	if cam.is_position_behind(p):
		if not edge:
			return
		at = Vector2(s.x - at.x, s.y)
	var in_view := Rect2(Vector2(60, 60), (s - Vector2(120, 235)).max(Vector2.ONE))   # clear of his bars, below
	if not in_view.has_point(at):
		if not edge:
			return
		at = at.clamp(in_view.position, in_view.end)
	_diamond(at, r + 2, Color(0, 0, 0, 0.7))
	_diamond(at, r, col)
	if text != "":
		var w := _width(text, 14)
		var box := Rect2(Vector2(clampf(at.x - w * 0.5, 8.0, maxf(8.0, s.x - w - 8.0)), at.y + 14), Vector2(w, 18))
		for other in _labels:   # two marks close together: one label under the other
			if other.intersects(box):
				box.position.y = other.end.y + 2.0
		_labels.append(box)
		_text(box.position + Vector2(0, 14), text, 14, col)

func _draw() -> void:
	if hidden or profile == null:
		return
	_labels.clear()
	var s := _canvas.size
	if not journal.is_empty():
		_draw_journal(s)
		return
	var money := "$%d" % profile.money
	_text(Vector2(s.x - _width(money, 20) - 24, 36), money, 20, GOLD)
	_canvas.draw_rect(Rect2(s.x - 144, 48, 120, 6), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(s.x - 144, 48, 1.2 * profile.humanity, 6), VIOLET.lerp(Color(1, 0.9, 0.75), profile.humanity / 100.0))
	var m := "human: %s" % profile.mood()
	_text(Vector2(s.x - _width(m, 13) - 24, 71), m, 13, Color(0.9, 0.86, 0.9))
	if clock != "":
		_text(Vector2(s.x - _width(clock, 13) - 24, 88), clock, 13, Color(0.82, 0.86, 0.92))
	if not hunt.is_empty():
		_draw_hunt(s)
	if task != "":
		var y := 114.0
		if title != "":
			_text(Vector2(s.x - _width(title, 15) - 24, y), title, 15, GOLD)
			y += 22
		_text(Vector2(s.x - _width(task, 17) - 24, y), task, 17, Color.WHITE)
		if detail != "":
			_text(Vector2(s.x - _width(detail, 14) - 24, y + 21), detail, 14, Color(0.85, 0.82, 0.88))
	if player != null:
		for o: Array in offers:
			var d: float = player.global_position.distance_to(o[0])
			_mark(o[0] + Vector3.UP * 2.6, "%s  %d m" % [o[1], int(d)] if o.size() > 3 or d < 14.0 else "", o[2], o.size() > 3, 10.0 if o.size() > 3 else 7.0)
		for p in hunters:
			_mark(p + Vector3.UP * 2.3, "", RED, true, 6.0)
		for p in points:
			_mark(p, "", VIOLET, true, 7.0)
		if waypoint != Vector3.INF:
			_mark(waypoint + Vector3.UP * 2.6, "%d m" % int(player.global_position.distance_to(waypoint)), Color(0.4, 0.8, 1.0), true)
		if target != Vector3.INF:
			_mark(target + Vector3.UP * 2.6, "%d m" % int(player.global_position.distance_to(target)), GOLD, true)
	if is_instance_valid(boss) and boss.health != null and not boss.health.dead:
		var w := 420.0
		var at := Vector2((s.x - w) * 0.5, s.y * 0.1)
		_text(at + Vector2((w - _width(boss_name, 18)) * 0.5, -8), boss_name, 18, Color(1, 0.8, 0.8))
		_canvas.draw_rect(Rect2(at, Vector2(w, 9)), Color(0, 0, 0, 0.7))
		_canvas.draw_rect(Rect2(at, Vector2(w * boss.health.fraction(), 9)), Color(0.8, 0.12, 0.2))
		if is_instance_valid(fighter):
			for st: Dictionary in fighter.book.stages.slice(1):   # where the next stage begins
				_canvas.draw_rect(Rect2(at + Vector2(w * float(st.below) - 1.0, 0), Vector2(2, 9)), Color(0, 0, 0, 0.8))
			var k: float = clampf(fighter.poise / float(fighter.book.poise), 0.0, 1.0)
			var knees := fighter.kneeling()
			_canvas.draw_rect(Rect2(at + Vector2(60, 13), Vector2(w - 120, 5)), Color(0, 0, 0, 0.6))
			_canvas.draw_rect(Rect2(at + Vector2(60 + (w - 120) * 0.5 * (1.0 - (1.0 if knees else k)), 13), Vector2((w - 120) * (1.0 if knees else k), 5)), Color(1.0, 0.95, 0.7) if knees else GOLD)
	if not card.is_empty():
		_draw_card(s)
	if left >= 0.0:
		var t := "%d:%02d" % [int(left) / 60, int(left) % 60]
		_text(Vector2((s.x - _width(t, 30)) * 0.5, s.y * 0.17), t, 30, Color.WHITE if left > 10.0 else Color(1, 0.35, 0.3))
	if ring >= 0.0:
		var c := Vector2(s.x * 0.5, s.y * 0.6)
		_canvas.draw_arc(c, 28, 0, TAU, 40, Color.WHITE.lerp(Color(0.5, 1, 0.6), ring_flash), 5.0, true)
		_canvas.draw_arc(c, 28 + 90.0 * (ring - 0.25), 0, TAU, 48, GOLD, 3.0, true) if ring > 0.02 else null
		_text(c + Vector2(-6, 8), "E", 20, Color.WHITE)
	if progress >= 0.0:
		_canvas.draw_rect(Rect2(s.x * 0.5 - 90, s.y * 0.66, 180, 8), Color(0, 0, 0, 0.7))
		_canvas.draw_rect(Rect2(s.x * 0.5 - 90, s.y * 0.66, 180 * clampf(progress, 0, 1), 8), VIOLET)

## His name, large, as the fight begins.
func _draw_card(s: Vector2) -> void:
	var a := smoothstep(0.0, 0.5, card[2]) * (1.0 - smoothstep(CARD - 0.7, CARD, card[2]))
	var f := ThemeDB.fallback_font
	var size := 46
	while _width(card[0], size) > s.x - 80.0:
		size -= 2
	var y := s.y * 0.36
	var x := (s.x - _width(card[0], size)) * 0.5
	var half: float = _width(card[0], size) * 0.5 * smoothstep(0.1, 1.0, card[2]) + 40.0
	_canvas.draw_rect(Rect2(s.x * 0.5 - half, y + 14, half * 2.0, 2), Color(GOLD, a))
	_canvas.draw_string_outline(f, Vector2(x, y), card[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, 0.8 * a))
	_canvas.draw_string(f, Vector2(x, y), card[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.96, 0.9, a))
	var sx := (s.x - _width(card[1], 19)) * 0.5
	_canvas.draw_string_outline(f, Vector2(sx, y + 40), card[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0, 0, 0, 0.8 * a))
	_canvas.draw_string(f, Vector2(sx, y + 40), card[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1.0, 0.82, 0.6, a))

## Three eyes under the clock: open while they see him, and closing while they search.
func _draw_hunt(s: Vector2) -> void:
	var lit := RED if hunt[1] else Color(1.0, 0.75, 0.4, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006))
	for i in 3:
		var c := Vector2(s.x - 112 + i * 38, 112)
		var col: Color = lit if i < int(hunt[0]) else Color(1, 1, 1, 0.22)
		var open := 9.0 if hunt[1] else lerpf(8.0, 2.0, hunt[2])
		var lid := PackedVector2Array()
		for k in 17:
			var a := k / 16.0 * TAU
			lid.append(c + Vector2(cos(a) * 14.0, sin(a) * open * absf(sin(a))))
		_canvas.draw_polyline(lid, Color(0, 0, 0, 0.8), 5.0, true)
		_canvas.draw_polyline(lid, col, 2.0, true)
		_canvas.draw_circle(c, minf(4.5, open), col, true, -1.0, true)
	_text(Vector2(s.x - _width(hunt[3], 14) - 24, 143), hunt[3], 14, lit)
	if not hunt[1]:
		_canvas.draw_rect(Rect2(s.x - 144, 150, 120, 4), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(s.x - 144, 150, 120.0 * (1.0 - float(hunt[2])), 4), lit)

func _draw_journal(s: Vector2) -> void:
	var w := minf(760.0, s.x - 40)
	var h := minf(56.0 + journal.size() * 44.0, s.y - 30)
	var at := (s - Vector2(w, h)) * 0.5
	_canvas.draw_rect(Rect2(at, Vector2(w, h)), Color(0.04, 0.03, 0.06, 0.96))
	_text(at + Vector2(20, 32), "JOURNAL", 20, GOLD)
	var help := "arrows + E  choose      M  close"
	_text(at + Vector2(w - _width(help, 13) - 18, 30), help, 13, Color(1, 1, 1, 0.65))
	var step := (h - 56.0) / journal.size()
	for i in journal.size():
		var r: Array = journal[i]
		var p := at + Vector2(20, 48 + i * step)
		if i == pick:
			_canvas.draw_rect(Rect2(p - Vector2(8, 0), Vector2(w - 24, step - 2)), Color(0.78, 0.5, 1, 0.2))
		_canvas.draw_string(ThemeDB.fallback_font, p + Vector2(0, 16), r[0], HORIZONTAL_ALIGNMENT_LEFT, w - 40, 16, r[2])
		_canvas.draw_string(ThemeDB.fallback_font, p + Vector2(0, 33), r[1], HORIZONTAL_ALIGNMENT_LEFT, w - 40, 13, Color(0.85, 0.83, 0.88))
