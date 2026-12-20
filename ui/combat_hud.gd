class_name CombatHud
extends CanvasLayer
## Minimal combat HUD (M3; styled in M6): hit marker, health bar, a finisher's name called out,
## and the clip name while browsing the mocap with the debug F7 key. The player fights
## with fists, weapons and powers (guns scrapped): no ammo or weapon strip; a crosshair while aiming.
## Reads state; never changes it (`game-ui-ux` skill: event-free polling is fine at this size).

var controller: PlayerController
var _marker_left := 0.0
var _marker_kill := false

const MARKER_TIME := 0.18
const CALLOUT_TIME := 0.7      ## s a finisher's name stays up
const EMOTE_TIME := 2.0        ## s an emote's name stays up

var callout := ""
var _last_weapon: WeaponDef   ## a switch flashes the new weapon's name
var callout_left := 0.0
var emote_text := ""
var emote_left := 0.0
var _last_move: MeleeMove
var _last_emote := &""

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
	callout_left = maxf(callout_left - real, 0.0)
	emote_left = maxf(emote_left - real, 0.0)
	var c := _character()
	if c != null and c.animator != null and c.animator.emote != _last_emote:
		_last_emote = c.animator.emote
		if _last_emote != &"" and c.animator.browsing:
			emote_text = String(_last_emote).replace("_", " ")
			emote_left = EMOTE_TIME
	if c != null and c.weapons != null:
		var w := c.weapons
		if w.current() != _last_weapon:
			if _last_weapon != null and w.current() != null:
				callout = w.current().display_name.to_upper()
				callout_left = CALLOUT_TIME
			_last_weapon = w.current()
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

func _draw_hud() -> void:
	var c := _character()
	if c == null:
		return
	var size := _canvas.size
	var font := ThemeDB.fallback_font
	var centre := size * 0.5
	# hit marker
	if _marker_left > 0.0:
		var col := Color(1.0, 0.25, 0.2) if _marker_kill else Color(1, 1, 1)
		col.a = _marker_left / MARKER_TIME
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_canvas.draw_line(centre + d * 7.0, centre + d * 15.0, col, 3.0)
	# crosshair while aiming (every ranged and supernatural attack); a ring fills with the charge,
	# red when the crosshair is on a body
	var w := c.weapons
	if w != null and w.aiming:
		var on := w.aim_hit != null
		var col2 := Color(1.0, 0.35, 0.3) if on else Color(1, 1, 1, 0.9)
		_canvas.draw_circle(centre, 2.5, col2)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_canvas.draw_line(centre + d * 8.0, centre + d * 16.0, col2, 2.0)
		if w.gather > 0.0:
			var full := w.gather >= 1.0
			_canvas.draw_arc(centre, 24.0, -PI * 0.5, -PI * 0.5 + TAU * w.gather, 48,
					Color(0.5, 0.85, 1.0) if not full else Color(0.85, 0.95, 1.0), 3.0 if not full else 5.0)
	# emote name, bottom centre
	if emote_left > 0.0:
		var a3 := clampf(emote_left / 0.4, 0.0, 1.0)
		var tw3 := font.get_string_size(emote_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var p3 := Vector2(centre.x - tw3 * 0.5, size.y - 60.0)
		_canvas.draw_string_outline(font, p3, emote_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, a3))
		_canvas.draw_string(font, p3, emote_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.9, 1.0, a3))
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
