extends SceneTree
## Builds the on-foot AnimationTree root and the combat animation library (Architecture §3.4):
##   actors/character/anims/combat_anims.tres  AnimationLibrary "combat": AimOneHand (one-frame
##       hold pose = frame 0 of Shoot_OneHanded, arm straight out)
##   actors/character/character_tree.tres      BlendTree: base (locomotion state machine)
##       -> aim (Blend2, upper body) -> punch (OneShot, upper body) -> output
## Run after build_locomotion_tree.gd:  godot --headless --path . -s tools/anim/build_character_tree.gd

const MODEL := "res://assets/characters/quaternius/casual_male.gltf"
const LOCOMOTION := "res://actors/character/locomotion_tree.tres"
const LIB_OUT := "res://actors/character/anims/combat_anims.tres"
const TREE_OUT := "res://actors/character/character_tree.tres"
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
	var punch := AnimationNodeOneShot.new()
	upper_filter(punch)
	punch.fadein_time = 0.08
	punch.fadeout_time = 0.15
	bt.add_node("punch_clip", _clip("Punch"), Vector2(300, 200))
	bt.add_node("punch", punch, Vector2(550, 0))
	bt.connect_node("punch", 0, "aim")
	bt.connect_node("punch", 1, "punch_clip")
	bt.connect_node("output", 0, "punch")
	var err2 := ResourceSaver.save(bt, TREE_OUT)
	print("character tree: ", error_string(err2))
	quit(0 if err == OK and err2 == OK else 1)
