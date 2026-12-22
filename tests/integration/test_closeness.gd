extends StoryCase
## The lips meet, the arms go round, the hands hold.

func _hand(c: Closeness, side: String) -> Vector3:
	var sk := c.get_skeleton()
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin

func _lips(c: Closeness) -> Vector3:
	var sk := c.get_skeleton()
	var h := sk.find_bone("Head")
	return sk.global_transform * (sk.get_bone_global_pose(h) * (sk.get_bone_global_rest(h).basis.inverse() * c.lips))

func test_lips_meet() -> bool:
	await setup()
	for id: StringName in Lovers.IDS:
		var her := ro.appear(id, {pos = player.global_position + Vector3(0, 0, -Closeness.GAP[Closeness.Kind.KISS]), yaw = PI, clips = ["idle_neutral_01"], role = &"", hold = &""})
		player.rotation.y = 0.0
		var a := PedAnimator.borrow(player)
		player.pinned = true
		her.pinned = true
		a.play("idle_neutral_01")
		var two := Closeness.pair(player, her)
		var seen := {}
		for c in two:
			c.modification_processed.connect(func() -> void: seen[c] = [_lips(c), _hand(c, "Left"), _hand(c, "Right")])
			c.kind = Closeness.Kind.KISS
		for i in 70:
			await tree.process_frame
			for c in two:
				c._process(0.02)
		var d: float = (seen[two[0]][0] as Vector3).distance_to(seen[two[1]][0])
		assert_true(d < 0.02, "%s: lips %.1f cm apart" % [id, d * 100.0])
		for i in 2:
			var o := two[1 - i].get_skeleton().global_position
			for h in 2:
				assert_true(Vector2(seen[two[i]][h + 1].x - o.x, seen[two[i]][h + 1].z - o.z).length() < 0.34, "%s: arms round each other" % id)
		for c in two:
			c.kind = Closeness.Kind.NONE
		a.wake()
		a.free()
		her.free()
		ro.women.erase(id)
	await done()
	return true
