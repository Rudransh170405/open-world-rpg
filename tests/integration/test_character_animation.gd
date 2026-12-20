extends TestCase
## Locomotion AnimationTree follows the motor: idle -> run -> jump (Air) -> land (Locomotion),
## the blend position tracks speed, and the skeleton is really being posed.

const CHARACTER := "res://actors/character/character.tscn"

func test_state_flow() -> bool:
	var p := M1Layout.PLAYER_SPAWN
	var f := await M1Fixture.create(tree, p)
	var pawn: CharacterPawn = f.spawn(CHARACTER, p)
	var anim: CharacterAnimator = pawn.get_node("AnimationTree")
	assert_true(anim.active, "AnimationTree active")
	assert_true(anim.get_node_or_null(anim.anim_player) is AnimationPlayer, "anim_player path resolves")
	await f.frames(30)
	assert_eq(anim.current_state(), &"Locomotion", "idle: Locomotion state")
	assert_near(anim.get("parameters/base/Locomotion/speed/blend_position"), 0.0, 0.05, "idle blend ~0")

	var sk: Skeleton3D = pawn.find_children("*", "Skeleton3D", true, false)[0]
	var leg := sk.find_bone("mixamorig_LeftUpLeg")
	var poses := []
	for i in 90:
		pawn.intent.move = Vector3(0, 0, 1)
		await tree.physics_frame
		if i % 10 == 0:
			poses.append(sk.get_bone_pose_rotation(leg))
	assert_near(anim.get("parameters/base/Locomotion/speed/blend_position"), 5.0, 0.1, "running blend ~5")
	var moving := false
	for i in range(1, poses.size()):
		if not (poses[i] as Quaternion).is_equal_approx(poses[0]):
			moving = true
	assert_true(moving, "leg bone animates while running")

	pawn.intent.jump_pressed = true
	var saw_air := false
	for i in 60:
		pawn.intent.jump_held = true
		pawn.intent.move = Vector3.ZERO
		await tree.process_frame
		if anim.current_state() == &"Air":
			saw_air = true
	assert_true(saw_air, "jump enters Air")
	await f.frames(60)
	assert_eq(anim.current_state(), &"Locomotion", "landing returns to Locomotion")
	f.free_all()
	return true
