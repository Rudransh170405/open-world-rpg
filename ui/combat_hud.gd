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
var _car_near := false        ## a car within reach: "F  drive"
var _car_look := 0.0
const BUSY := 7.0             ## s the fighting bars stay after something happened
var _busy := 0.0
var _was_bars := PackedFloat32Array()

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
		if m != _last_move and m != null and (m.finisher or m.power != &"") and called(m) != "":
			callout = called(m).to_upper() + "!"
			callout_left = CALLOUT_TIME
		_last_move = m
	_car_look -= real
	if _car_look <= 0.0:
		_car_look = 0.25
		_car_near = on_foot() and controller.find_vehicle() != null
	if c != null and not c.ordinary:
		_watch_bars(c, real)
	_canvas.queue_redraw()

## The bars of his powers show while he fights or uses them, and fade when the street is quiet.
func _watch_bars(c: CharacterPawn, delta: float) -> void:
	var now := PackedFloat32Array([c.health.fraction(), c.rage.fraction(), c.rift.fraction(), c.powers.fraction(), float(c.powers.moves.keys().find(c.powers.current())), float(c.weapons.index)])
	var used := c.weapons.is_swinging() or c.weapons.aiming or c.rift.mode or c.fight != null and c.fight._target_near
	if _was_bars.size() == now.size():
		for i in now.size():
			used = used or (now[i] < _was_bars[i] - 0.001 or i > 3 and now[i] != _was_bars[i])
	_was_bars = now
	_busy = BUSY if used else maxf(0.0, _busy - delta)

## A move's name for the player. The weapons' moves are still named after their animation files
## ("Sword And Shield Slash 2"): those are not called out.
static func called(m: MeleeMove) -> String:
	var n := m.display_name
	for raw: String in ["_", "Sword And Shield", "Great Sword", "Standing ", "Dual Weapon"]:
		if n.contains(raw):
			return ""
	return n

func _character() -> CharacterPawn:
	return controller.character if controller != null else null

func on_foot() -> bool:
	return controller != null and controller.pawn is CharacterPawn

## Rift mode: a crosshair, thin brackets on what a right click would select, and a bright diamond
## on the selection (left click swaps with it).
func _draw_rift(c: CharacterPawn, centre: Vector2, font: Font) -> void:
	var purple := Color(0.8, 0.5, 1.0)
	_canvas.draw_circle(centre, 2.5, purple)
	_canvas.draw_arc(centre, 12.0, 0.0, TAU, 32, purple, 1.5)
	var cam := _canvas.get_viewport().get_camera_3d()
	if cam == null:
		return
	for t: Node3D in [c.rift.hover, c.rift.marked]:
		if t == null or not is_instance_valid(t) or cam.is_position_behind(Rift.centre_of(t)):
			continue
		var at := cam.unproject_position(Rift.centre_of(t))
		var half := 1.0 if t is CharacterPawn else 0.6
		var r := clampf(at.distance_to(cam.unproject_position(Rift.centre_of(t) + cam.global_basis.y * half)), 14.0, 220.0)
		if t == c.rift.marked:
			var pts := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.7, 0), at + Vector2(0, r), at + Vector2(-r * 0.7, 0), at + Vector2(0, -r)])
			_canvas.draw_polyline(pts, Color(0.9, 0.45, 1.0), 4.0)
			var txt := "left click: swap"
			_canvas.draw_string_outline(font, at + Vector2(-48, -r - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.8))
			_canvas.draw_string(font, at + Vector2(-48, -r - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.8, 1.0))
		else:
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var k := at + d * Vector2(r * 0.6, r)
				_canvas.draw_line(k, k - Vector2(d.x * r * 0.25, 0), purple, 2.0)
				_canvas.draw_line(k, k - Vector2(0, d.y * r * 0.25), purple, 2.0)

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
	var carry_aim := c.carry != null and c.carry.holding() and c.intent.aim
	if w != null and (w.aiming or carry_aim):
		var on := w.aim_hit != null and not carry_aim
		var col2 := Color(1.0, 0.35, 0.3) if on else Color(1, 1, 1, 0.9)
		_canvas.draw_circle(centre, 2.5, col2)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_canvas.draw_line(centre + d * 8.0, centre + d * 16.0, col2, 2.0)
		if w.gather > 0.0:
			var full := w.gather >= 1.0
			_canvas.draw_arc(centre, 24.0, -PI * 0.5, -PI * 0.5 + TAU * w.gather, 48,
					Color(0.5, 0.85, 1.0) if not full else Color(0.85, 0.95, 1.0), 3.0 if not full else 5.0)
	if not InputContexts.is_active(InputContexts.Context.PASTIME) and _car_near:
		var way := "F  drive"
		var pos := Vector2(centre.x - 30, size.y * 0.76)
		_canvas.draw_string_outline(font, pos, way, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, pos, way, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.8))
	if c.rift != null and c.rift.mode:
		_draw_rift(c, centre, font)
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
		_canvas.draw_string_outline(font, r.position + Vector2(r.size.x + 10, 12), "HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, r.position + Vector2(r.size.x + 10, 12), "HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 1, 0.8))
		if c.health.dead:
			var t := "YOU ARE DOWN"
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
			var pd := Vector2(centre.x - tw * 0.5, centre.y - 60.0)
			_canvas.draw_string_outline(font, pd, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 10, Color(0, 0, 0, 0.9))
			_canvas.draw_string(font, pd, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(0.9, 0.15, 0.12))
	var ordinary := c.ordinary or _busy <= 0.0   # nothing going on: only his health
	# rage, under health (fills from hits dealt and taken; glows when full)
	if c.rage != null and not ordinary:
		var rr := Rect2(24, size.y - 22, 220, 10)
		var f := c.rage.fraction()
		var full := f >= 1.0
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012) if full else 1.0
		_canvas.draw_rect(rr.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(rr.position, Vector2(rr.size.x * f, rr.size.y)), Color(0.95, 0.3, 0.1) * pulse)
		var rt := "ONE PUNCH  (U)" if full else "RAGE"
		_canvas.draw_string_outline(font, rr.position + Vector2(rr.size.x + 10, 10), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, rr.position + Vector2(rr.size.x + 10, 10), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.6, 0.35) if not full else Color(1, 0.85, 0.5))
	# rift (the Rift Eye): blink V; hold Caps Lock, right click selects, left click swaps
	if c.rift != null and not ordinary:
		var rr2 := Rect2(24, size.y - 110, 220, 10)
		var rf := c.rift.fraction()
		_canvas.draw_rect(rr2.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(rr2.position, Vector2(rr2.size.x * rf, rr2.size.y)), Color(0.7, 0.3, 1.0) if not c.rift.slowing else Color(0.9, 0.55, 1.0))
		var rtxt := "RIFT   right click: select   left click: swap" if c.rift.mode else "RIFT  (V, Caps Lock)"
		_canvas.draw_string_outline(font, rr2.position + Vector2(rr2.size.x + 10, 10), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, rr2.position + Vector2(rr2.size.x + 10, 10), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.65, 1.0))
		if c.rift.slowing:
			_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.2, 0.9, 0.07))
	# focus, above the rift: fills from hits and last-moment dodges; Y when full
	if c.focus != null and not ordinary:
		var fr := Rect2(24, size.y - 132, 220, 10)
		var ff := c.focus.fraction()
		var on := c.focus.active or c.focus.cinematic
		var ready := ff >= 1.0 and not on
		var fp := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.014) if (ready or on) else 1.0
		_canvas.draw_rect(fr.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(fr.position, Vector2(fr.size.x * ff, fr.size.y)), Color(0.82, 0.9, 1.0) * fp if (ready or on) else Color(0.55, 0.65, 0.85))
		var ft := "ULTRA INSTINCT" if on else ("FOCUS  (Y)" if ready else "FOCUS")
		_canvas.draw_string_outline(font, fr.position + Vector2(fr.size.x + 10, 10), ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, fr.position + Vector2(fr.size.x + 10, 10), ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.92, 1.0))
		if on:   # a faint silver wash over the whole screen
			_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.9, 1.0, 0.05 + 0.03 * sin(Time.get_ticks_msec() * 0.009)))
	# energy (the powers) and the selected power, while the powers are what aiming fires
	if c.powers != null and not ordinary:
		var er := Rect2(24, size.y - 66, 220, 10)
		var cur := c.powers.moves.get(c.powers.current()) as MeleeMove
		var low := cur != null and c.powers.energy < cur.energy
		_canvas.draw_rect(er.grow(2), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(er.position, Vector2(er.size.x * c.powers.fraction(), er.size.y)),
				Color(0.3, 0.6, 1.0) if not low else Color(0.3, 0.4, 0.6))
		_canvas.draw_string_outline(font, er.position + Vector2(er.size.x + 10, 10), "ENERGY", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, er.position + Vector2(er.size.x + 10, 10), "ENERGY", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.8, 1.0))
		var powered := c.powers.bare_hands()
		if powered:
			var label := "%s  (Q)     Tab: change" % c.powers.display_name().to_upper()
			if c.powers.stolen.has(c.powers.current()):
				label = "TAKEN FROM YOU: %s  (%d s)" % [c.powers.display_name(), ceili(c.powers.stolen[c.powers.current()])]
				low = true
			var lp := er.position + Vector2(0, -12)
			_canvas.draw_string_outline(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.85))
			_canvas.draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.75, 0.88, 1.0) if not low else Color(0.6, 0.6, 0.7))
	_draw_lock(c, font)
	_draw_enemy_bars(c)

## The ring round the enemy he is locked on to (its open part is the health he has lost).
func _draw_lock(c: CharacterPawn, font: Font) -> void:
	var cam := _canvas.get_viewport().get_camera_3d()
	if controller == null or controller.lock == null or cam == null:
		return
	var l := controller.lock
	if not l.on():
		if c.fight != null and c.fight._target_near and not c.health.dead and not InputContexts.is_active(InputContexts.Context.PASTIME):
			var t := "Tab  lock on"
			var at := Vector2(_canvas.size.x * 0.5 - 45, _canvas.size.y * 0.78)
			_canvas.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0, 0, 0.7))
			_canvas.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.9, 0.75, 0.85))
		return
	if cam.is_position_behind(l.point()):
		return
	var p := cam.unproject_position(l.point())
	var h := l.target.get_node_or_null(^"Health") as HealthComponent
	var left := h.fraction() if h != null else 1.0
	var r := clampf(110.0 / maxf(cam.global_position.distance_to(l.point()), 1.0), 13.0, 34.0)
	_canvas.draw_arc(p, r, 0.0, TAU, 40, Color(0, 0, 0, 0.35), 5.0)
	_canvas.draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color(1.0, 0.36, 0.28, 0.95), 2.5)
	_canvas.draw_circle(p, 3.0, Color(1.0, 0.36, 0.28))

const ENEMY_BAR_RANGE := 40.0   ## m: enemy health bars show this close

## A small health bar over each living enemy in view.
func _draw_enemy_bars(c: CharacterPawn) -> void:
	var cam := _canvas.get_viewport().get_camera_3d()
	if cam == null:
		return
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as CharacterPawn
		if e == null or e.health == null or e.health.dead:
			continue
		var head := e.global_position + Vector3.UP * 2.15
		if cam.is_position_behind(head) or head.distance_to(c.global_position) > ENEMY_BAR_RANGE:
			continue
		var p := cam.unproject_position(head)
		var w := 60.0
		var r := Rect2(p - Vector2(w * 0.5, 0), Vector2(w, 6))
		_canvas.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.65))
		_canvas.draw_rect(Rect2(r.position, Vector2(w * e.health.fraction(), r.size.y)), Color(0.9, 0.15, 0.2))
