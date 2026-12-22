extends Node
## InputContexts (autoload): the only place gameplay reads devices (Architecture §3.1).
## Holds the context stack (OnFoot / Vehicle / Menu) and turns raw input into clean values:
## radial deadzone + response curve on sticks, mouse look in code, action edges per context.

signal context_changed(context: Context)

enum Context { ON_FOOT, VEHICLE, MENU, PASTIME }   ## PASTIME: he is busy (Pastimes), the camera is free

const STICK_DEADZONE := 0.2
const STICK_CURVE := 1.5          # response exponent: fine aim near centre, full speed at the edge
const LOOK_STICK_SPEED := 3.0     # rad/s at full right-stick deflection

## Mouse look sensitivity in radians per pixel. A setting later (M5 options menu).
var mouse_sensitivity := 0.0025
var invert_y := false

var _stack: Array[Context] = [Context.ON_FOOT]
var _mouse_delta := Vector2.ZERO

func current() -> Context:
	return _stack.back()

func push(ctx: Context) -> void:
	_stack.push_back(ctx)
	context_changed.emit(ctx)

func pop() -> void:
	if _stack.size() > 1:
		_stack.pop_back()
		context_changed.emit(current())

## Replace the top context (on foot <-> vehicle swap, same depth).
func switch_to(ctx: Context) -> void:
	_stack[-1] = ctx
	context_changed.emit(ctx)

func is_active(ctx: Context) -> bool:
	return current() == ctx

## Stick or WASD as a vector, length 0..1, deadzone + response curve applied radially.
func move_vector() -> Vector2:
	var raw := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.0)
	return shape_stick(raw)

static func shape_stick(raw: Vector2) -> Vector2:
	var length := raw.length()
	if length <= STICK_DEADZONE:
		return Vector2.ZERO
	var t := clampf((length - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
	return raw / length * pow(t, STICK_CURVE)

## Look delta in radians for this frame (x = yaw, y = pitch). Mouse is consumed once.
func take_look(delta: float) -> Vector2:
	var stick := shape_stick(Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0))
	var look := -_mouse_delta * mouse_sensitivity * float(Settings.get_value("mouse")) + Vector2(-stick.x, -stick.y) * LOOK_STICK_SPEED * delta
	_mouse_delta = Vector2.ZERO
	if invert_y:
		look.y = -look.y
	return look

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += (event as InputEventMouseMotion).screen_relative
	elif event.is_action_pressed("pause"):   # GameMenu, where there is one, takes it first
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and current() != Context.MENU:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
