extends SceneTree
## Builds the on-foot AnimationTree root and the combat animation library (Architecture §3.4):
##   actors/character/anims/combat_anims.tres  AnimationLibrary "combat": AimOneHand (one-frame
##       hold pose = frame 0 of Shoot_OneHanded, arm straight out)
##   actors/character/character_tree.tres      BlendTree: base (locomotion state machine)
##       -> aim (Blend2, upper body) -> melee_up -> melee_full -> output
##       (OneShots over a Transition of every melee clip; melee_up is filtered to the upper body)
## Run after build_locomotion_tree.gd and build_melee_anims.gd:  godot --headless --path . -s tools/anim/build_character_tree.gd

const MODEL := "res://assets/characters/quaternius/casual_male.gltf"
const LOCOMOTION := "res://actors/character/locomotion_tree.tres"
const LIB_OUT := "res://actors/character/anims/combat_anims.tres"
const TREE_OUT := "res://actors/character/character_tree.tres"
const MELEE_LIB := "res://actors/character/anims/melee_anims.tres"
const SKELETON := "CharacterArmature/Skeleton3D"
const UPPER := ["Abdomen", "Torso", "Neck", "Head", "Shoulder.L", "UpperArm.L", "LowerArm.L", "Fist.L",
		"Shoulder.R", "UpperArm.R", "LowerArm.R", "Fist.R"]

## A looping one-key animation holding `src` as it is at time `t`.
static func hold_pose(src: Animation, t: float) -> Animation:
	var out := Animation.new()
	out.length = 0.1
	out.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var j := out.add_track(type)
		out.track_set_path(j, src.track_get_path(i))
		match type:
			Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(j, 0.0, src.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				out.rotation_track_insert_key(j, 0.0, src.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				out.scale_track_insert_key(j, 0.0, src.scale_track_interpolate(i, t))
			_:
				out.remove_track(j)
	return out

static func upper_filter(node: AnimationNode) -> void:
	node.filter_enabled = true
	for b: String in UPPER:
		node.set_filter_path(NodePath("%s:%s" % [SKELETON, b]), true)

func _clip(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = name
	return a

func _init() -> void:
	var model: Node = (load(MODEL) as PackedScene).instantiate()
	var ap := model.get_node("AnimationPlayer") as AnimationPlayer
	var lib := AnimationLibrary.new()
	lib.add_animation(&"AimOneHand", hold_pose(ap.get_animation("Shoot_OneHanded"), 0.0))
	model.free()
	var err := ResourceSaver.save(lib, LIB_OUT)
	print("combat anims: ", error_string(err))

	var bt := AnimationNodeBlendTree.new()
	bt.add_node("base", load(LOCOMOTION), Vector2(0, 0))
	bt.add_node("aim_pose", _clip("combat/AimOneHand"), Vector2(0, 200))
	var aim := AnimationNodeBlend2.new()
	upper_filter(aim)
	bt.add_node("aim", aim, Vector2(300, 0))
	bt.connect_node("aim", 0, "base")
	bt.connect_node("aim", 1, "aim_pose")
	# Melee: two one-shots, each fed by a Transition holding every clip of the "melee" library
	# (tools/anim/build_melee_anims.gd) and a TimeScale. melee_up is filtered to the upper body
	# (punching on the move); melee_full plays on the whole body (standing, kicks, knees).
	var moves: AnimationLibrary = load(MELEE_LIB)
	var prev := "aim"
	var x := 550
	for spec: Array in [["melee_up", true], ["melee_full", false]]:
		var n: String = spec[0]
		var shot := AnimationNodeOneShot.new()
		if spec[1]:
			upper_filter(shot)
		shot.fadein_time = 0.05
		shot.fadeout_time = 0.12
		var pick := AnimationNodeTransition.new()
		pick.xfade_time = 0.0
		var k := 0
		for clip: StringName in moves.get_animation_list():
			pick.add_input(String(clip))
			bt.add_node("%s_%s" % [n, clip], _clip("melee/" + clip), Vector2(x - 500, 250 + 60 * k))
			k += 1
		bt.add_node(n + "_pick", pick, Vector2(x - 250, 250))
		k = 0
		for clip: StringName in moves.get_animation_list():
			bt.connect_node(n + "_pick", k, "%s_%s" % [n, clip])
			k += 1
		bt.add_node(n + "_speed", AnimationNodeTimeScale.new(), Vector2(x - 100, 250))
		bt.connect_node(n + "_speed", 0, n + "_pick")
		bt.add_node(n, shot, Vector2(x, 0))
		bt.connect_node(n, 0, prev)
		bt.connect_node(n, 1, n + "_speed")
		prev = n
		x += 700
	bt.connect_node("output", 0, prev)
	var err2 := ResourceSaver.save(bt, TREE_OUT)
	print("character tree: ", error_string(err2))
	quit(0 if err == OK and err2 == OK else 1)
