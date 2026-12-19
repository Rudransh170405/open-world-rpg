class_name CombatHud
extends CanvasLayer
## Minimal combat HUD (M3; styled in M6): crosshair whose gap follows the weapon's spread,
## weapon + ammo, health bar, and three wanted stars (filled by the wanted system in step 8).
## Reads state; never changes it (`game-ui-ux` skill: event-free polling is fine at this size).

var controller: PlayerController
var wanted_level := 0   ## 0..3, set by the wanted system

var _canvas: Control

func _ready() -> void:
	layer = 10
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)

func _process(_delta: float) -> void:
	_canvas.queue_redraw()

func _character() -> CharacterPawn:
	return controller.character if controller != null else null

func on_foot() -> bool:
	return controller != null and controller.pawn is CharacterPawn

## Crosshair gap in pixels for a spread cone, at the camera's FOV.
static func gap_px(spread_deg: float, fov_deg: float, screen_h: float) -> float:
	return 4.0 + screen_h * 0.5 * tan(deg_to_rad(spread_deg)) / tan(deg_to_rad(fov_deg) * 0.5)

func _draw_hud() -> void:
	var c := _character()
	if c == null:
		return
	var size := _canvas.size
	var font := ThemeDB.fallback_font
	var w := c.weapons
	# crosshair
	if on_foot() and w != null and w.current() != null:
		var centre := size * 0.5
		var white := Color(1, 1, 1, 0.9)
		if w.current().is_melee():
			_canvas.draw_circle(centre, 2.5, white)
		else:
			var fov := 70.0
			if controller.rig != null:
				fov = controller.rig.camera.fov
			var g := gap_px(w.spread_deg(), fov, size.y)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				_canvas.draw_line(centre + d * g, centre + d * (g + 8.0), Color.BLACK, 4.0)
				_canvas.draw_line(centre + d * g, centre + d * (g + 8.0), white, 2.0)
			_canvas.draw_circle(centre, 1.5, white)
	# weapon + ammo, bottom right
	if w != null and w.current() != null:
		var text := w.current().display_name
		if w.current().uses_ammo():
			text += "   %d / %d" % [w.ammo(), w.reserve_ammo()]
			if w.is_reloading():
				text += "   reloading"
		var pos := Vector2(size.x - 24.0 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, size.y - 28.0)
		_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color.BLACK)
		_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	# health, bottom left
	if c.health != null:
		var r := Rect2(24, size.y - 44, 220, 14)
		_canvas.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * c.health.fraction(), r.size.y)), Color(0.35, 0.85, 0.35))
		if c.health.armour > 0.0:
			_canvas.draw_rect(Rect2(r.position + Vector2(0, -8), Vector2(r.size.x * minf(c.health.armour / 100.0, 1.0), 4)), Color(0.4, 0.6, 1.0))
	# wanted stars, top right
	for i in 3:
		var centre := Vector2(size.x - 40.0 - i * 34.0, 120.0)   # below the three hint lines
		var pts := _star(centre, 13.0, 5.5)
		if i < wanted_level:
			_canvas.draw_colored_polygon(pts, Color(1.0, 0.85, 0.2))
		var outline := pts.duplicate()
		outline.append(pts[0])
		_canvas.draw_polyline(outline, Color(1, 1, 1, 0.6), 1.5)

static func _star(centre: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var r := outer if k % 2 == 0 else inner
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(centre + Vector2(cos(a), sin(a)) * r)
	return pts
