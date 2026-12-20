extends TestCase
## Guards the M0 decisions recorded in docs/DECISIONS.md (D-13 renderer, Jolt, interpolation).

const LAYERS := ["world_static", "terrain", "world_dynamic", "player", "npc", "vehicle",
		"hitbox", "hurtbox", "interactable", "trigger", "projectile", "camera_block"]
const LOOK := ["look_left", "look_right", "look_up", "look_down"]   # arrow keys + right stick
const REQUIRED_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "sprint",
		"jump", "crouch", "interact", "enter_exit_vehicle", "aim", "fire", "reload", "pause",
		"accelerate", "brake_reverse", "steer_left", "steer_right", "handbrake", "horn",
		"camera_reset", "kick", "taunt", "dodge", "block"] + LOOK
## Kept for the hitscan code (guns scrapped for the player, 2026-12-20): one binding each.
const ONE_BINDING := ["aim", "reload"]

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
