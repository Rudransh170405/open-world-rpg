extends SceneTree
## Builds actors/character/locomotion_tree.tres: the on-foot AnimationTree root (Architecture §3.4).
## Run: godot --headless --path . -s tools/anim/build_locomotion_tree.gd
## Ground states (one at a time, chosen by the conditions plain / guard / crouch):
##   Locomotion: BlendSpace1D on speed (Idle, Walk, Run, Sprint from the "loco" library) + TimeScale.
##   Guard (block held): BlendSpace2D on the body-local velocity (x = left, y = forward, m/s) over
##     the owner's sword-and-shield guard clips: block idle, walk and run forward and back, strafes.
##   Crouch: BlendSpace1D on speed: crouch idle, crouch walk.
## Air: the owner's Falling loop (take-offs and landings play on top, in the character tree).
## Driven by CharacterAnimator from motor state and speed, never from input.

const OUT := "res://actors/character/locomotion_tree.tres"
const AVATAR := "res://actors/character/anims/avatar_anims.res"
## guard clip -> its point (x = left, y = forward). Each clip's own speed (travel / length): the
## blend space plays the clip whose stride matches how fast he is moving that way.
const GUARD := ["Sword And Shield Block Idle", "Sword And Shield Walk", "Sword And Shield Walk 2",
	"Sword And Shield Run", "Sword And Shield Run 2", "Sword And Shield Strafe", "Sword And Shield Strafe 2",
	"Sword And Shield Strafe 3", "Sword And Shield Strafe 4"]
const FLY_CRUISE_AT := 9.0   ## m/s flying: fully in the superman pose
const CROUCH := ["Sword And Shield Crouch Idle", "Sword And Shield Crouching"]

func _clip(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = name
	return a

static func clip_velocity(a: Animation) -> Vector2:
	var t: Vector3 = a.get_meta("travel", Vector3.ZERO)
	return Vector2(t.x, t.z) / maxf(a.length, 0.001)

func _cond(sm: AnimationNodeStateMachine, from: String, to: String, cond: StringName, fade: float) -> void:
	var t := AnimationNodeStateMachineTransition.new()
	t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t.advance_condition = cond
	t.xfade_time = fade
	sm.add_transition(from, to, t)

func _with_rate(node: AnimationNode) -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("speed", node, Vector2(0, 0))
	bt.add_node("rate", AnimationNodeTimeScale.new(), Vector2(250, 0))
	bt.connect_node("rate", 0, "speed")
	bt.connect_node("output", 0, "rate")
	return bt

func _init() -> void:
	var own: AnimationLibrary = load(AVATAR)
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 8.0
	bs.sync = true   # run and sprint stay in step while blending
	bs.add_blend_point(_clip("loco/Idle"), 0.0, -1, &"idle")
	bs.add_blend_point(_clip("loco/Walk"), 1.8, -1, &"walk")
	bs.add_blend_point(_clip("loco/Run"), 5.0, -1, &"run")
	bs.add_blend_point(_clip("loco/Sprint"), 7.5, -1, &"sprint")

	var guard := AnimationNodeBlendSpace2D.new()
	guard.min_space = Vector2(-4, -4.5)
	guard.max_space = Vector2(4, 4.5)
	guard.sync = true
	for c: String in GUARD:
		var v := clip_velocity(own.get_animation(c)) if c != GUARD[0] else Vector2.ZERO
		guard.add_blend_point(_clip("avatar/" + c), v, -1, StringName(c.to_snake_case()))
		print("guard %-30s at (%.2f, %.2f)" % [c, v.x, v.y])

	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = 2.0
	crouch.sync = true
	crouch.add_blend_point(_clip("avatar/" + CROUCH[0]), 0.0, -1, &"crouch_idle")
	var cv := clip_velocity(own.get_animation(CROUCH[1])).length()
	crouch.add_blend_point(_clip("avatar/" + CROUCH[1]), cv, -1, &"crouch_walk")
	print("crouch walk at %.2f m/s" % cv)

	var sm := AnimationNodeStateMachine.new()
	sm.add_node("Locomotion", _with_rate(bs), Vector2(200, 100))
	sm.add_node("Guard", _with_rate(guard), Vector2(200, 300))
	sm.add_node("Crouch", _with_rate(crouch), Vector2(450, 300))
	sm.add_node("Air", _clip("avatar/Falling"), Vector2(450, 100))
	# Fly: hovering upright, blending into the superman pose with speed (step 2e-3)
	var fly := AnimationNodeBlendSpace1D.new()
	fly.min_space = 0.0
	fly.max_space = FLY_CRUISE_AT
	fly.add_blend_point(_clip("mocap/FlyHover"), 0.0, -1, &"hover")
	fly.add_blend_point(_clip("mocap/FlyCruise"), FLY_CRUISE_AT, -1, &"cruise")
	sm.add_node("Fly", _with_rate(fly), Vector2(700, 100))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Locomotion", start)
	var ground := {"Locomotion": &"plain", "Guard": &"guard", "Crouch": &"crouch"}
	for a: String in ground:
		for b: String in ground:
			if a != b:
				_cond(sm, a, b, ground[b], 0.18)
		_cond(sm, a, "Air", &"airborne", 0.15)
		_cond(sm, a, "Fly", &"flying", 0.25)
	_cond(sm, "Air", "Locomotion", &"grounded", 0.12)
	_cond(sm, "Air", "Fly", &"flying", 0.25)
	_cond(sm, "Fly", "Air", &"airborne", 0.3)
	_cond(sm, "Fly", "Locomotion", &"grounded", 0.2)

	var err := ResourceSaver.save(sm, OUT)
	print("locomotion tree: ", error_string(err))
	quit(0 if err == OK else 1)
