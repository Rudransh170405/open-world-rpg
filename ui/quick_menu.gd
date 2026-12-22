class_name QuickMenu
extends CanvasLayer
## The Witcher 3's radial menu: hold Tab, time slows, point the
## mouse (or the right stick / arrow keys) at a slice, let go to pick it. Slices: the six powers, then the weapons.

const SLOW := 0.25
const RADIUS := 190.0
const INNER := 70.0
const HOLD := 0.17
const DEAD := 30.0               ## px of mouse travel before a slice is pointed at

var controller: PlayerController
var target: CharacterPawn        ## the pawn it acts on when there's no controller (tests)
var open := false
var slices: Array = []           ## [{kind: "power"/"weapon", id, label}]
var hover := -1
var _held := -1.0                ## s Tab has been down: a tap locks on, holding opens the menu

var _drag := Vector2.ZERO
var _canvas: Control

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_menu)
	_canvas.visible = false
	add_child(_canvas)

func pawn() -> CharacterPawn:
	if controller != null and controller.character != null:
		return controller.character
	return target

func _process(delta: float) -> void:
	if not open and Input.is_action_just_pressed("quick_menu") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
		_held = 0.0
	elif not open and _held >= 0.0:
		_held += delta / maxf(Engine.time_scale, 0.05)
		if not Input.is_action_pressed("quick_menu"):
			_held = -1.0
			if controller != null:
				controller.toggle_lock()
		elif _held >= HOLD:
			_held = -1.0
			if pawn() != null and not pawn().ordinary:
				show_menu()
	elif open and not Input.is_action_pressed("quick_menu"):
		close_menu(true)
	if open:
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down") if InputMap.has_action("look_left") else Vector2.ZERO
		if stick.length() > 0.5:
			_drag = stick * 100.0
		point(_drag)

func _input(event: InputEvent) -> void:
	if open and event is InputEventMouseMotion:
		_drag = (_drag + (event as InputEventMouseMotion).relative).limit_length(RADIUS)
		get_viewport().set_input_as_handled()   # the camera doesn't turn while the menu is up

func show_menu() -> void:
	var p := pawn()
	if p == null:
		return
	slices.clear()
	if p.powers != null:
		for id in Powers.ORDER:
			slices.append({kind = "power", id = id, label = p.powers.display_name(id)})
	if p.weapons != null:
		for i in p.weapons.weapons.size():
			slices.append({kind = "weapon", id = i, label = p.weapons.weapons[i].display_name})
	open = true
	_drag = Vector2.ZERO
	hover = -1
	InputContexts.push(InputContexts.Context.MENU)
	Engine.time_scale = SLOW
	_canvas.visible = true
	_canvas.queue_redraw()

## Points at the slice in direction d (screen space, from the centre).
func point(d: Vector2) -> void:
	var h := hover
	if d.length() >= DEAD and not slices.is_empty():
		var a := fposmod(d.angle() + PI * 0.5, TAU)    # 0 = up, clockwise
		h = int(floor(a / TAU * slices.size() + 0.5)) % slices.size()
	if h != hover:
		hover = h
		_canvas.queue_redraw()

## Selects slice i (powers: the selected power, and fists go in hand; weapons: drawn).
func pick(i: int) -> void:
	var p := pawn()
	if p == null or i < 0 or i >= slices.size():
		return
	var s: Dictionary = slices[i]
	if s.kind == "power":
		p.powers.select(s.id)
		for j in p.weapons.weapons.size():
			if p.weapons.weapons[j].id == &"fists":
				p.weapons.equip(j)
	else:
		p.weapons.equip(s.id)

func close_menu(apply: bool) -> void:
	if not open:
		return
	if apply:
		pick(hover)
	open = false
	Engine.time_scale = 1.0
	InputContexts.pop()
	_canvas.visible = false

func _draw_menu() -> void:
	var c := _canvas.size * 0.5
	var n := slices.size()
	if n == 0:
		return
	_canvas.draw_circle(c, RADIUS + 8.0, Color(0, 0, 0, 0.45))
	var font := ThemeDB.fallback_font
	for i in n:
		var mid := -PI * 0.5 + TAU * i / n
		var half := PI / n
		var col := Color(0.25, 0.6, 1.0, 0.55) if slices[i].kind == "power" else Color(0.85, 0.7, 0.35, 0.5)
		if i == hover:
			col = Color(1, 1, 1, 0.8)
		var pts := PackedVector2Array()
		for k in 9:
			var a := mid - half + 0.04 + (half * 2.0 - 0.08) * k / 8.0
			pts.append(c + Vector2.from_angle(a) * RADIUS)
		for k in 9:
			var a := mid + half - 0.04 - (half * 2.0 - 0.08) * k / 8.0
			pts.append(c + Vector2.from_angle(a) * INNER)
		_canvas.draw_colored_polygon(pts, col)
		var at := c + Vector2.from_angle(mid) * (INNER + RADIUS) * 0.5
		var txt: String = slices[i].label
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_canvas.draw_string(font, at + Vector2(-w * 0.5, 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
				Color.BLACK if i == hover else Color.WHITE)
	var title: String = slices[hover].label if hover >= 0 else "Point to pick"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_canvas.draw_string(font, c + Vector2(-tw * 0.5, 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
