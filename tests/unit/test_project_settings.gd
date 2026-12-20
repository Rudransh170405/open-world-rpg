extends TestCase
## Guards the M0 decisions recorded in docs/DECISIONS.md (D-13 renderer, Jolt, interpolation).

const LAYERS := ["world_static", "terrain", "world_dynamic", "player", "npc", "vehicle",
		"hitbox", "hurtbox", "interactable", "trigger", "projectile", "camera_block"]
const LOOK := ["look_left", "look_right", "look_up", "look_down"]   # arrow keys + right stick
const REQUIRED_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "sprint",
		"jump", "crouch", "interact", "enter_exit_vehicle", "aim", "fire", "pause",
		"accelerate", "brake_reverse", "steer_left", "steer_right", "handbrake", "horn",
		"camera_reset", "kick", "taunt", "dodge", "block"] + LOOK
## Actions allowed a single binding (none now: aim is R and LT).
const ONE_BINDING := []

func test_renderer_and_physics() -> bool:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile", "renderer (D-13)")
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics", "physics engine")
	assert_true(ClassDB.class_exists("JoltPhysicsServer3D"), "Jolt server active")
	assert_eq(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"), 60, "physics tick")
	assert_eq(ProjectSettings.get_setting("physics/common/physics_interpolation"), true, "interpolation")
	assert_eq(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling"), true, "occlusion culling")
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://main.tscn", "main scene")
	return true

func test_layer_names() -> bool:
	for i in LAYERS.size():
		assert_eq(ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % (i + 1), ""), LAYERS[i], "layer %d" % (i + 1))
	return true

func test_input_actions() -> bool:
	for a: String in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(a), "action exists: " + a)
		if not InputMap.has_action(a):
			continue
		var events := InputMap.action_get_events(a)
		var need := 1 if a in ONE_BINDING else 2
		assert_true(events.size() >= need, "%s has >= %d events" % [a, need])
		for e in events:
			if e is InputEventKey:
				assert_true(e.physical_keycode != 0 and e.keycode == 0, a + " uses a physical keycode")
	return true

## Standard mouse layout (owner, 2026-12-20): left click attack, right click aim, wheel switches,
## middle click next power, thumb buttons dodge and kick; block stays on the keyboard and pad.
func _has(action: String, ev: InputEvent) -> bool:
	for e in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and e is InputEventMouseButton \
				and (e as InputEventMouseButton).button_index == (ev as InputEventMouseButton).button_index:
			return true
		if ev is InputEventKey and e is InputEventKey \
				and (e as InputEventKey).physical_keycode == (ev as InputEventKey).physical_keycode:
			return true
	return false

func _mb(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e

func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	return e

## The Witcher 3 PC layout, with right click aiming (owner) and block on middle click.
func test_mouse_bindings() -> bool:
	var want := {
		"fire": _mb(MOUSE_BUTTON_LEFT), "block": _mb(MOUSE_BUTTON_MIDDLE), "aim": _mb(MOUSE_BUTTON_RIGHT),
		"weapon_next": _mb(MOUSE_BUTTON_WHEEL_DOWN), "weapon_prev": _mb(MOUSE_BUTTON_WHEEL_UP),
		"dodge": _mb(MOUSE_BUTTON_XBUTTON1), "kick": _mb(MOUSE_BUTTON_XBUTTON2),
	}
	for a: String in want:
		assert_true(_has(a, want[a]), "%s has mouse button %d" % [a, want[a].button_index])
	assert_true(_has("dodge", _key(KEY_ALT)), "Alt dodges")
	assert_true(_has("dodge", _key(KEY_SPACE)), "Space dodges and rolls (owner)")
	assert_true(not _has("jump", _key(KEY_SPACE)), "Space no longer jumps")
	assert_true(_has("jump", _key(KEY_C)), "C jumps")
	assert_true(_has("cast_power", _key(KEY_Q)), "Q casts the power")
	assert_true(_has("quick_menu", _key(KEY_TAB)), "Tab opens the radial menu")
	assert_true(not _has("block", _key(KEY_Q)), "Q no longer blocks")
	assert_true(not _has("weapon_next", _key(KEY_TAB)), "Tab no longer switches weapons")
	return true
