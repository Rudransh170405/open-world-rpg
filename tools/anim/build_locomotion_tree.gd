extends SceneTree
## Builds actors/character/locomotion_tree.tres: the on-foot AnimationTree root (Architecture §3.4).
## Run: godot --headless --path . -s tools/anim/build_locomotion_tree.gd
## States: Locomotion (BlendSpace1D on speed + TimeScale) <-> Air (Jump clip).
## Clips come from the "loco" library (tools/anim/build_mocap_anims.gd): Idle, Walk (retargeted
## placeholders), Run and Sprint (the owner's Eric Jacobus mocap, retimed to the game speeds).
## Driven by CharacterAnimator from motor state and speed, never from input.

const OUT := "res://actors/character/locomotion_tree.tres"

func _clip(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = name
	return a

func _init() -> void:
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 8.0
	bs.sync = true   # run and sprint stay in step while blending
	bs.add_blend_point(_clip("loco/Idle"), 0.0, -1, &"idle")
	bs.add_blend_point(_clip("loco/Walk"), 1.8, -1, &"walk")
	bs.add_blend_point(_clip("loco/Run"), 5.0, -1, &"run")
	bs.add_blend_point(_clip("loco/Sprint"), 7.5, -1, &"sprint")

	var loco := AnimationNodeBlendTree.new()
	loco.add_node("speed", bs, Vector2(0, 0))
	loco.add_node("rate", AnimationNodeTimeScale.new(), Vector2(250, 0))
	loco.connect_node("rate", 0, "speed")
	loco.connect_node("output", 0, "rate")

	var sm := AnimationNodeStateMachine.new()
	sm.add_node("Locomotion", loco, Vector2(200, 100))
	sm.add_node("Air", _clip("loco/Jump"), Vector2(450, 100))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Locomotion", start)
	var up := AnimationNodeStateMachineTransition.new()
	up.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	up.advance_condition = &"airborne"
	up.xfade_time = 0.1
	sm.add_transition("Locomotion", "Air", up)
	var down := AnimationNodeStateMachineTransition.new()
	down.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	down.advance_condition = &"grounded"
	down.xfade_time = 0.12
	sm.add_transition("Air", "Locomotion", down)

	var err := ResourceSaver.save(sm, OUT)
	print("locomotion tree: ", error_string(err))
	quit(0 if err == OK else 1)
