extends SceneTree
## Builds the on-foot AnimationTree root (Architecture §3.4):
##   actors/character/character_tree.tres  BlendTree: base (locomotion state machine)
##       -> melee_up -> melee_full -> emote -> output
## melee_up / melee_full: OneShots over a Transition of every "melee" clip (melee_up is filtered
## to the upper body, for punching on the move); emote: a full-body OneShot over every "mocap"
## clip (the owner's takes: taunts, kata, get-up, ...).
## Run after build_locomotion_tree.gd, build_mocap_anims.gd and build_melee_anims.gd:
##   godot --headless --path . -s tools/anim/build_character_tree.gd

const LOCOMOTION := "res://actors/character/locomotion_tree.tres"
const TREE_OUT := "res://actors/character/character_tree.tres"
const MELEE_LIB := "res://actors/character/anims/melee_anims.res"
const MOCAP_LIB := "res://actors/character/anims/mocap_anims.res"
const SKELETON := "AvatarRoot/Skeleton3D"
const UPPER := ["Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm",
		"LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]

static func upper_filter(node: AnimationNode) -> void:
	node.filter_enabled = true
	for b: String in UPPER:
		node.set_filter_path(NodePath("%s:%s" % [SKELETON, b]), true)

func _clip(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = name
	return a

## A OneShot fed by a Transition (one input per clip of `lib`) and a TimeScale, chained after `prev`.
func _shot(bt: AnimationNodeBlendTree, n: String, lib_name: String, lib: AnimationLibrary, upper: bool,
		prev: String, x: int, fade_in: float, fade_out: float) -> void:
	var shot := AnimationNodeOneShot.new()
	if upper:
		upper_filter(shot)
	shot.fadein_time = fade_in
	shot.fadeout_time = fade_out
	var pick := AnimationNodeTransition.new()
	pick.xfade_time = 0.0
	var k := 0
	for clip: StringName in lib.get_animation_list():
		pick.add_input(String(clip))
		bt.add_node("%s_%s" % [n, clip], _clip("%s/%s" % [lib_name, clip]), Vector2(x - 500, 250 + 60 * k))
		k += 1
	bt.add_node(n + "_pick", pick, Vector2(x - 250, 250))
	k = 0
	for clip: StringName in lib.get_animation_list():
		bt.connect_node(n + "_pick", k, "%s_%s" % [n, clip])
		k += 1
	bt.add_node(n + "_speed", AnimationNodeTimeScale.new(), Vector2(x - 100, 250))
	bt.connect_node(n + "_speed", 0, n + "_pick")
	bt.add_node(n, shot, Vector2(x, 0))
	bt.connect_node(n, 0, prev)
	bt.connect_node(n, 1, n + "_speed")

func _init() -> void:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("base", load(LOCOMOTION), Vector2(0, 0))
	var melee: AnimationLibrary = load(MELEE_LIB)
	var mocap: AnimationLibrary = load(MOCAP_LIB)
	_shot(bt, "melee_up", "melee", melee, true, "base", 550, 0.05, 0.12)
	_shot(bt, "melee_full", "melee", melee, false, "melee_up", 1250, 0.05, 0.12)
	_shot(bt, "emote", "mocap", mocap, false, "melee_full", 1950, 0.25, 0.35)
	bt.connect_node("output", 0, "emote")
	var err := ResourceSaver.save(bt, TREE_OUT)
	print("character tree: ", error_string(err))
	quit(0 if err == OK else 1)
