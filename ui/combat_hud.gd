class_name CombatHud
extends CanvasLayer
## Minimal combat HUD (M3; styled in M6): crosshair whose gap follows the weapon's spread,
## weapon + ammo, health bar, and three wanted stars (filled by the wanted system in step 8).
## Switching weapons flashes the slot strip (1 Fists  2 Pistol  3 Rifle) in the centre; a melee
## finisher calls out its name.
## Reads state; never changes it (`game-ui-ux` skill: event-free polling is fine at this size).

var controller: PlayerController
var wanted_level := 0   ## 0..3, set by the wanted system
var _marker_left := 0.0
var _marker_kill := false

const MARKER_TIME := 0.18
const SWITCH_FLASH := 1.2      ## s the weapon strip stays up after a switch
const CALLOUT_TIME := 0.7      ## s a finisher's name stays up

var switch_left := 0.0
var callout := ""
var callout_left := 0.0
var _last_weapon := -2
var _last_move: MeleeMove

## Flash the hit marker (white X; red for a kill).
func hit_marker(kill: bool) -> void:
	_marker_left = MARKER_TIME
	_marker_kill = kill

var _canvas: Control

func _ready() -> void:
	layer = 10
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_marker_left = maxf(_marker_left - real, 0.0)
	switch_left = maxf(switch_left - real, 0.0)
	callout_left = maxf(callout_left - real, 0.0)
	var c := _character()
	if c != null and c.weapons != null:
		var w := c.weapons
		if w.index != _last_weapon:
			if _last_weapon != -2:
				switch_left = SWITCH_FLASH
			_last_weapon = w.index
		var m := w.swing_move if w.is_swinging() else null
		if m != _last_move and m != null and m.finisher:
			callout = m.display_name.to_upper() + "!"
			callout_left = CALLOUT_TIME
		_last_move = m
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
	# crosshair: only while aiming a gun (otherwise the screen centre is just the view)
	var centre := size * 0.5
	if on_foot() and w != null and w.current() != null and w.aiming and not w.current().is_melee():
		var white := Color(1, 1, 1, 0.9)
		var fov := 70.0
		if controller.rig != null:
			fov = controller.rig.camera.fov
		var g := gap_px(w.spread_deg(), fov, size.y)
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			_canvas.draw_line(centre + d * g, centre + d * (g + 8.0), Color.BLACK, 4.0)
			_canvas.draw_line(centre + d * g, centre + d * (g + 8.0), white, 2.0)
		_canvas.draw_circle(centre, 1.5, white)
	# hit marker
	if _marker_left > 0.0:
		var col := Color(1.0, 0.25, 0.2) if _marker_kill else Color(1, 1, 1)
		col.a = _marker_left / MARKER_TIME
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_canvas.draw_line(centre + d * 7.0, centre + d * 15.0, col, 3.0)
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
	# weapon strip after a switch, centre
	if w != null and switch_left > 0.0:
		var a := clampf(switch_left / 0.3, 0.0, 1.0)
		var x := centre.x - 0.5 * w.weapons.size() * 150.0
		for i in w.weapons.size():
			var label := "%d  %s" % [i + 1, w.weapons[i].display_name]
			var on := i == w.index
			var fs := 30 if on else 20
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := Vector2(x + i * 150.0 + 75.0 - tw * 0.5, centre.y + 140.0)
			_canvas.draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, a))
			_canvas.draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.3, a) if on else Color(1, 1, 1, 0.7 * a))
	# finisher callout, above centre
	if callout_left > 0.0:
		var a2 := clampf(callout_left / 0.25, 0.0, 1.0)
		var tw2 := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var p2 := Vector2(centre.x - tw2 * 0.5, centre.y - 150.0)
		_canvas.draw_string_outline(font, p2, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(0, 0, 0, a2))
		_canvas.draw_string(font, p2, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.55, 0.2, a2))
	# health, bottom left
	if c.health != null:
		var r := Rect2(24, size.y - 44, 220, 14)
		_canvas.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * c.health.fraction(), r.size.y)), Color(0.35, 0.85, 0.35))
		if c.health.armour > 0.0:
			_canvas.draw_rect(Rect2(r.position + Vector2(0, -8), Vector2(r.size.x * minf(c.health.armour / 100.0, 1.0), 4)), Color(0.4, 0.6, 1.0))
	# wanted stars, top right
	for i in 3:
		var star_c := Vector2(size.x - 40.0 - i * 34.0, 120.0)   # below the three hint lines
		var pts := _star(star_c, 13.0, 5.5)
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
