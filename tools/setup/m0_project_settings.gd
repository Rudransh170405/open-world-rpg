extends SceneTree
## M0 one-off setup: writes renderer, physics, layer names and the input map into
## project.godot through ProjectSettings.save(). Safe to re-run (it overwrites the same keys).
## Run: godot --headless --path . --script res://tools/setup/m0_project_settings.gd

const DEADZONE := 0.2

# Architecture §3.6 collision layers (bit -> name).
const LAYERS := {
	1: "world_static", 2: "terrain", 3: "world_dynamic", 4: "player", 5: "npc",
	6: "vehicle", 7: "hitbox", 8: "hurtbox", 9: "interactable", 10: "trigger",
	11: "projectile", 12: "camera_block",
}

func _initialize() -> void:
	ProjectSettings.set_setting("application/config/features", PackedStringArray(["4.8", "Mobile"]))
	ProjectSettings.set_setting("application/run/main_scene", "res://main.tscn")
	ProjectSettings.set_setting("rendering/renderer/rendering_method", "mobile")
	ProjectSettings.set_setting("rendering/occlusion_culling/use_occlusion_culling", true)
	ProjectSettings.set_setting("physics/3d/physics_engine", "Jolt Physics")
	ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 60)
	ProjectSettings.set_setting("physics/common/physics_interpolation", true)
	for bit: int in LAYERS:
		ProjectSettings.set_setting("layer_names/3d_physics/layer_%d" % bit, LAYERS[bit])

	# --- OnFoot context ---
	_action("move_forward", [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])
	# Gamepad only: mouse look is handled in code (M1).
	_action("look_left", [_key(KEY_LEFT), _axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("look_right", [_key(KEY_RIGHT), _axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("look_up", [_key(KEY_UP), _axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("look_down", [_key(KEY_DOWN), _axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_action("sprint", [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_STICK)])
	_action("jump", [_key(KEY_C), _button(JOY_BUTTON_A)])   # Space is dodge and roll (owner, 2026-12-20)
	_action("crouch", [_key(KEY_Z), _button(JOY_BUTTON_RIGHT_STICK)])
	_action("interact", [_key(KEY_E), _button(JOY_BUTTON_X)])
	_action("enter_exit_vehicle", [_key(KEY_F), _button(JOY_BUTTON_Y)])
	# mouse and keys: The Witcher 3 layout (owner, 2026-12-20): left click fast attack, Shift + left
	# click strong attack (in code), Alt dodge, Q cast the power, Tab hold for the quick menu
	# (radial), wheel switches weapons; right click holds aim and middle click blocks (owner)
	_action("aim", [_key(KEY_R), _mouse(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])   # hold: aim every ranged and supernatural attack
	_action("fire", [_key(KEY_CTRL), _mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	for i in 5:   # the arsenal: fists, sword and shield, thunder hammer, bow, bombs
		_action("weapon_%d" % (i + 1), [_key(KEY_1 + i)])
	_action("weapon_next", [_mouse(MOUSE_BUTTON_WHEEL_DOWN), _button(JOY_BUTTON_DPAD_RIGHT)])
	_action("weapon_prev", [_mouse(MOUSE_BUTTON_WHEEL_UP), _button(JOY_BUTTON_DPAD_LEFT)])
	_action("kick", [_key(KEY_X), _mouse(MOUSE_BUTTON_XBUTTON2), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("block", [_mouse(MOUSE_BUTTON_MIDDLE), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("walk", [_key(KEY_N)])
	_action("phone", [_key(KEY_P)])
	_action("dodge", [_key(KEY_SPACE), _key(KEY_ALT), _mouse(MOUSE_BUTTON_XBUTTON1), _button(JOY_BUTTON_B)])
	_action("cast_power", [_key(KEY_Q)])
	_action("quick_menu", [_key(KEY_TAB)])
	_action("taunt", [_key(KEY_T), _button(JOY_BUTTON_DPAD_UP)])
	_action("rift_blink", [_key(KEY_V)])   # Rift Eye: blink
	_action("rift_swap", [_key(KEY_B)])    # Rift Eye: swap places with the enemy or prop ahead
	_action("rift_slow", [_key(KEY_CAPSLOCK)])    # Rift Eye: hold to slow time (left-hand reach)
	_action("ultimate", [_key(KEY_U)])   # the one-punch ultimate, when rage is full
	_action("focus", [_key(KEY_Y)])   # Ultra Instinct, when the focus meter is full
	_action("fly", [_key(KEY_H)])   # take off / drop (jump again in the air also takes off)
	# --- Vehicle context ---
	_action("accelerate", [_key(KEY_W), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("brake_reverse", [_key(KEY_S), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_action("steer_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("steer_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("handbrake", [_key(KEY_SPACE), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("horn", [_key(KEY_H), _button(JOY_BUTTON_LEFT_STICK)])
	_action("camera_reset", [_key(KEY_V), _button(JOY_BUTTON_RIGHT_STICK)])
	_action("relationships", [_key(KEY_L)])   # who he knows and how close they are
	_action("journal", [_key(KEY_M)])   # the story, the jobs, money and training
	_action("spawn_enemies", [_key(KEY_J), _button(JOY_BUTTON_BACK)])
	_action("power_next", [_key(KEY_G), _button(JOY_BUTTON_DPAD_DOWN)])

	var err := ProjectSettings.save()
	print("ProjectSettings.save(): ", error_string(err))
	quit(0 if err == OK else 1)

func _action(name: String, events: Array) -> void:
	ProjectSettings.set_setting("input/" + name, {"deadzone": DEADZONE, "events": events})

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = code   # physical position: WASD stays put on AZERTY/QWERTZ
	return e

func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = button
	return e

func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e

func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e
