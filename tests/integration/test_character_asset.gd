extends TestCase
## The Quaternius model (CC0, see assets/characters/quaternius/SOURCE.md) imports with the clips the
## placeholder locomotion is retargeted from; the mannequin body (the owner's mocap, see
## assets/anims/user_mocap/SOURCE.md) has the Mixamo skeleton and is human-sized.

const MODEL := "res://assets/characters/quaternius/casual_male.gltf"

func test_clips_loops_and_size() -> bool:
	var ps: PackedScene = load(MODEL)
	assert_true(ps != null, "model loads")
	if ps == null:
		return true
	var n: Node3D = ps.instantiate()
	tree.root.add_child(n)
	await tree.process_frame

	var players := n.find_children("*", "AnimationPlayer", true, false)
	assert_eq(players.size(), 1, "one AnimationPlayer")
	var ap: AnimationPlayer = players[0]
	for clip in ["Idle", "Walk", "Run", "Jump"]:
		assert_true(ap.has_animation(clip), "clip %s exists" % clip)
	for clip in ["Idle", "Walk", "Run"]:
		assert_eq(ap.get_animation(clip).loop_mode, Animation.LOOP_LINEAR, "%s loops" % clip)
	assert_eq(ap.get_animation("Jump").loop_mode, Animation.LOOP_NONE, "Jump does not loop")

	var skeletons := n.find_children("*", "Skeleton3D", true, false)
	assert_eq(skeletons.size(), 1, "one Skeleton3D")
	var sk: Skeleton3D = skeletons[0]
	for bone in ["Hips", "Head", "UpperLeg.L", "UpperLeg.R", "Foot.L", "Foot.R"]:
		assert_true(sk.find_bone(bone) >= 0, "bone %s exists" % bone)

	var height := 0.0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		height = maxf(height, box.end.y)
	assert_near(height, 1.83, 0.05, "model height in metres (import root_scale 0.55)")
	n.free()
	return true

const BODY := "res://assets/characters/mannequin/mannequin.fbx"

func test_mannequin_body() -> bool:
	var n: Node3D = (load(BODY) as PackedScene).instantiate()
	tree.root.add_child(n)
	await tree.process_frame
	var sk: Skeleton3D = n.get_node("Skeleton3D")
	for bone in ["Hips", "Spine2", "Head", "LeftUpLeg", "RightFoot", "LeftHand", "RightHand"]:
		assert_true(sk.find_bone("mixamorig_" + bone) >= 0, "bone %s exists" % bone)
	var leg := sk.get_bone_global_rest(sk.find_bone("mixamorig_LeftUpLeg")).origin.y - sk.get_bone_global_rest(sk.find_bone("mixamorig_LeftFoot")).origin.y
	assert_true(leg > 0.75, "long legs for kicks (%.2f m hip to ankle)" % leg)
	# top of the head: the HeadTop_End bone (skinned mesh AABBs are bind-space, not reliable)
	var top := sk.find_bone("mixamorig_HeadTop_End")
	var height := sk.get_bone_global_rest(top).origin.y if top >= 0 else sk.get_bone_global_rest(sk.find_bone("mixamorig_Head")).origin.y + 0.18
	assert_true(height > 1.6 and height < 1.9, "human height (%.2f m)" % height)
	n.free()
	return true
