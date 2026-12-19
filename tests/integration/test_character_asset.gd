extends TestCase
## The M1 player model (Quaternius CC0, see assets/characters/quaternius/SOURCE.md)
## imports with the clips locomotion needs, loops where it should, and is human-sized.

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
