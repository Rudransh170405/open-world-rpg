extends SceneTree
## Builds the on-foot AnimationTree root (Architecture §3.4):
##   actors/character/character_tree.tres  BlendTree: base (locomotion state machine)
##       -> guard_up -> melee_up -> melee_full -> emote -> action -> output
## guard_up: the block arms (upper body, held while blocking). melee_up / melee_full: OneShots over
## a Transition of the strike clips ("melee", plus the owner's avatar clips on melee_full; melee_up
## is filtered to the upper body, for punching on the move). emote: full body, the owner's takes
## ("mocap") and avatar clips (taunts, kata, dances, ...). action: full body, quick fades: dodges,
## hit reactions, deaths, take-offs, landings, turns.
## Run after build_locomotion_tree.gd, build_mocap_anims.gd and build_melee_anims.gd:
##   godot --headless --path . -s tools/anim/build_character_tree.gd

const LOCOMOTION := "res://actors/character/locomotion_tree.tres"
const TREE_OUT := "res://actors/character/character_tree.tres"
const MELEE_LIB := "res://actors/character/anims/melee_anims.res"
const MOCAP_LIB := "res://actors/character/anims/mocap_anims.res"
const AVATAR_LIB := "res://actors/character/anims/avatar_anims.res"
const GUARD_ARMS := ["Standing Block Idle", "Sword And Shield Crouch Block Idle", "Sword And Shield Block Idle",
		"Great Sword Blocking",
		# aim poses (upper body while aiming): hammer raised to gather, a hand reaching out
		"Sword And Shield Casting", "Standing 1H Magic Attack 02",
		# carrying a prop over his head (Carry)
		"Standing 2H Magic Attack 03"]
## Aim poses from the owner's takes: the bow drawn, a bomb ready to throw.
## Powers cast while he walks or runs (upper body only).
const CAST_MOVING := ["Standing 1H Magic Attack 02", "Spell Cast"]
const AIM_TAKES := ["Bow_Shot", "Grenade_Throw"]
const SKELETON := "AvatarRoot/Skeleton3D"
## The owner's take segments that are weapon moves (melee_full plays them too).
const WEAPON_TAKES := ["Samurai_Slash", "Samurai_Draw", "Kata_Strikes", "Knife_Stab", "Knife_Stab2", "Knife_Stab3",
		"Knife_Twist", "Knife_Slash", "Grenade_Throw", "Grenade_Throw2", "Bow_Shot", "Bow_Shot2", "Bow_Rapid"]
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

## A OneShot fed by a Transition (one input per clip of `libs`: [[name, AnimationLibrary or clip
## list], ...]; an input is named after its clip) and a TimeScale, chained after `prev`.
func _shot(bt: AnimationNodeBlendTree, n: String, libs: Array, upper: bool,
		prev: String, x: int, fade_in: float, fade_out: float, seek := false) -> void:
	var shot := AnimationNodeOneShot.new()
	if upper:
		upper_filter(shot)
	shot.fadein_time = fade_in
	shot.fadeout_time = fade_out
	var pick := AnimationNodeTransition.new()
	pick.xfade_time = 0.0
	var k := 0
	var names: Array[String] = []
	for pair: Array in libs:
		var clips: Array = (pair[1] as AnimationLibrary).get_animation_list() if pair[1] is AnimationLibrary else pair[1]
		for clip: Variant in clips:
			if String(clip) in names:
				push_error("%s: clip name %s in two libraries" % [n, clip])
				continue
			names.append(String(clip))
			pick.add_input(String(clip))
			bt.add_node("%s_%s" % [n, clip], _clip("%s/%s" % [pair[0], clip]), Vector2(x - 500, 250 + 60 * k))
			k += 1
	bt.add_node(n + "_pick", pick, Vector2(x - 250, 250))
	for i in names.size():
		bt.connect_node(n + "_pick", i, "%s_%s" % [n, names[i]])
	bt.add_node(n + "_speed", AnimationNodeTimeScale.new(), Vector2(x - 100, 250))
	if seek:   # n_seek/seek_request: start the clip part-way (a landing from its touchdown)
		bt.add_node(n + "_seek", AnimationNodeTimeSeek.new(), Vector2(x - 175, 250))
		bt.connect_node(n + "_seek", 0, n + "_pick")
		bt.connect_node(n + "_speed", 0, n + "_seek")
	else:
		bt.connect_node(n + "_speed", 0, n + "_pick")
	bt.add_node(n, shot, Vector2(x, 0))
	bt.connect_node(n, 0, prev)
	bt.connect_node(n, 1, n + "_speed")

func _init() -> void:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("base", load(LOCOMOTION), Vector2(0, 0))
	var melee: AnimationLibrary = load(MELEE_LIB)
	var mocap: AnimationLibrary = load(MOCAP_LIB)
	var own: AnimationLibrary = load(AVATAR_LIB)
	_shot(bt, "guard_up", [["avatar", GUARD_ARMS], ["mocap", AIM_TAKES]], true, "base", 550, 0.15, 0.2)
	_shot(bt, "melee_up", [["melee", melee], ["avatar", CAST_MOVING]], true, "guard_up", 1250, 0.05, 0.12)
	_shot(bt, "melee_full", [["melee", melee], ["avatar", own], ["mocap", WEAPON_TAKES]], false, "melee_up", 1950, 0.05, 0.15)
	_shot(bt, "emote", [["mocap", mocap], ["avatar", own]], false, "melee_full", 2650, 0.25, 0.35)
	_shot(bt, "action", [["mocap", mocap], ["avatar", own], ["loco", ["Run Turn", "Walk Turn"]]], false, "emote", 3350, 0.08, 0.2, true)
	bt.connect_node("output", 0, "action")
	var err := ResourceSaver.save(bt, TREE_OUT)
	print("character tree: ", error_string(err))
	quit(0 if err == OK else 1)
