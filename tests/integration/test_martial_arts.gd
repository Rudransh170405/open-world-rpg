extends TestCase
## Martial-arts moveset (M3 steps 2c and 2c-2, mannequin body): the move strings, the rotating
## kick finishers, clinch and running moves, the rush in to a locked target, reach per move, head
## vs torso, fists only, the taunt button stepping through the owner's mocap, and a pose check of
## every keyframed clip.

const CHARACTER := preload("res://actors/character/character.tscn")
const STYLE := preload("res://combat/moves/brawler_style.tres")
const LIB := preload("res://actors/character/anims/melee_anims.res")
const MOCAP := preload("res://actors/character/anims/mocap_anims.res")
const LOCO := preload("res://actors/character/anims/loco_anims.res")
const MODEL := preload("res://assets/characters/mannequin/mannequin.fbx")

var scene: Node3D

func _setup() -> CharacterPawn:
	scene = Node3D.new()
	tree.root.add_child(scene)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD_STATIC
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	fs.shape = box
	fs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	scene.add_child(floor_body)
	var pawn: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(pawn)
	pawn.teleport(Vector3.ZERO, 0.0)
	await _ticks(20)   # past the start-up weapon raise time
	return pawn

func _dummy(at: Vector3) -> TargetDummy:
	var d := TargetDummy.new()
	d.reset_time = 100.0
	scene.add_child(d)
	d.global_position = at
	return d

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Presses and waits until the move (and any rush in) is over and the next can start.
func _press(pawn: CharacterPawn, kick := false) -> void:
	if kick:
		pawn.intent.kick_pressed = true
	else:
		pawn.intent.fire_pressed = true
	await _ticks(2)
	var w := pawn.weapons
	var guard := 0
	while (w.is_swinging() or w._cooldown > WeaponHolder.COOLDOWN_EPS) and guard < 120:
		await _ticks(1)
		guard += 1

func _ids(moves: Array) -> Array:
	return moves.map(func(m: MeleeMove) -> StringName: return m.id if m != null else &"none")

func test_moves_have_clips() -> bool:
	var moves := STYLE.all_moves()
	assert_eq(moves.size(), 15, "15 moves in the style")
	for m in moves:
		assert_true(LIB.has_animation(m.anim), "%s has clip %s" % [m.id, m.anim])
		if LIB.has_animation(m.anim):
			var length := LIB.get_animation(m.anim).length / m.speed
			assert_true(m.hit_start < m.hit_end and m.hit_end < length, "%s hit window inside its clip" % m.id)
			assert_true(m.recover >= m.hit_end, "%s recovers after its hit" % m.id)
		assert_true(m.contact <= m.reach, "%s steps in no further than it reaches" % m.id)
	return true

func test_strings() -> bool:
	var P := MeleeMove.Kind.PUNCH
	var K := MeleeMove.Kind.KICK
	assert_eq(_ids(range(5).map(func(i: int) -> MeleeMove: return STYLE.pick(P, i, false, false))),
			[&"jab", &"cross", &"hook", &"uppercut", &"uppercut"], "punch string ends in the uppercut")
	assert_eq(_ids(range(4).map(func(i: int) -> MeleeMove: return STYLE.pick(K, i, false, false))),
			[&"front_kick", &"side_kick", &"roundhouse", &"question_mark"], "kick string ends in a finisher")
	assert_eq(_ids(range(4).map(func(turn: int) -> MeleeMove: return STYLE.pick(K, 3, false, false, turn))),
			[&"question_mark", &"spinning_back_kick", &"axe_kick", &"question_mark"], "kick finishers take turns")
	assert_eq(STYLE.pick(K, 3, false, false).id, &"question_mark", "jab, cross, hook, kick: a kick finisher")
	assert_eq(_ids(range(3).map(func(i: int) -> MeleeMove: return STYLE.pick(P, i, true, false))),
			[&"elbow", &"knee", &"headbutt"], "clinch string: elbow, knee, headbutt")
	assert_eq(STYLE.pick(K, 0, true, false).id, &"knee", "kick in the clinch is a knee")
	assert_eq(STYLE.pick(P, 0, false, true).id, &"superman_punch", "running punch")
	assert_eq(STYLE.pick(K, 0, false, true).id, &"flying_knee", "running kick")
	assert_eq(STYLE.pick(P, 1, false, true).id, &"cross", "running only opens a string")
	for id in [&"uppercut", &"question_mark", &"headbutt", &"spinning_back_kick", &"axe_kick"]:
		var fin := STYLE.all_moves().filter(func(m: MeleeMove) -> bool: return m.id == id)
		assert_true(fin[0].finisher, "%s is a finisher" % id)
	return true

func test_rush_in_and_punch_combo() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	# a dummy 2 m away, 40° to the right of where the pawn faces: the first press locks on and
	# rushes in, then jab, cross, hook, uppercut
	var d := _dummy(Vector3(2.0 * sin(deg_to_rad(40.0)), 0, -2.0 * cos(deg_to_rad(40.0))))
	await _ticks(3)
	var played := []
	w.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	var dealt := []
	w.hit_landed.connect(func(t: Node, amount: float, melee: bool, fin: bool, _k: bool) -> void:
		if melee: dealt.append([snappedf(amount, 0.01), fin, (t as Hurtbox).part]))
	for i in 4:
		await _press(pawn)
	print("    played %s, hits %s, %.2f m apart" % [played, dealt, (d.global_position - pawn.global_position).length()])
	assert_eq(played, [&"jab", &"cross", &"hook", &"uppercut"], "the punch string")
	assert_eq(dealt.size(), 4, "every punch landed")
	if dealt.size() == 4:
		assert_near(dealt[0][0], 9.6, 0.01, "jab 12 × 0.8")
		assert_near(dealt[3][0], 38.4, 0.01, "uppercut 12 × 1.6 × head 2")
		assert_eq(dealt[3][2], Hurtbox.Part.HEAD, "the uppercut goes to the head")
		assert_true(dealt[3][1], "uppercut reported as finisher")
	var to := d.global_position - pawn.global_position
	var facing := -pawn.global_basis.z
	assert_true(Vector2(facing.x, facing.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.95, "turned to face the target")
	var gap := Vector2(to.x, to.z).length()
	assert_true(gap < 1.05 and gap > 0.55, "rushed in to contact range (%.2f m)" % gap)
	await _press(pawn)
	assert_eq(played[played.size() - 1], &"jab", "a new string starts after the finisher")
	scene.free()
	return true

func test_kick_string_and_reach() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	w.melee = STYLE.duplicate()
	w.melee.lock_range = 0.0   # no lock: test the reach alone
	var d := _dummy(Vector3(0, 0, -1.75))   # front face 1.53 m away
	await _ticks(3)
	d.global_position = pawn.global_position + Vector3(0, 0, -1.75)
	await _ticks(3)
	await _press(pawn)
	await _ticks(40)
	assert_eq(d.health.health, 100.0, "a jab doesn't reach 1.5 m")
	await _ticks(40)   # the string resets
	var played := []
	w.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	await _press(pawn, true)
	assert_near(d.health.health, 100.0 - 12.0 * 1.4, 0.01, "a front kick does")
	await _press(pawn, true)
	await _press(pawn, true)
	await _press(pawn, true)
	assert_eq(played, [&"front_kick", &"side_kick", &"roundhouse", &"question_mark"], "the kick string")
	scene.free()
	return true

func test_head_kick_and_clinch_knee() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	var parts := []
	w.hit_landed.connect(func(t: Node, _a: float, _m: bool, _f: bool, _k: bool) -> void: parts.append((t as Hurtbox).part))
	var d := _dummy(pawn.global_position + Vector3(0, 0, -1.2))
	await _ticks(3)
	var played := []
	w.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	for i in 4:
		await _press(pawn, true)
	assert_eq(played, [&"front_kick", &"side_kick", &"roundhouse", &"question_mark"], "kicks at range")
	assert_eq(parts, [Hurtbox.Part.TORSO, Hurtbox.Part.TORSO, Hurtbox.Part.TORSO, Hurtbox.Part.HEAD], "body kicks, then the head kick")
	await _ticks(60)
	d.queue_free()   # the kick string nearly emptied it: a fresh one for the clinch
	d = _dummy(pawn.global_position - pawn.global_basis.z * 0.62)
	await _ticks(3)
	played.clear()
	parts.clear()
	await _press(pawn, true)
	await _press(pawn)
	await _press(pawn)
	await _press(pawn)
	print("    clinch: %s %s" % [played, parts])
	assert_eq(played, [&"knee", &"knee", &"headbutt", &"elbow"], "close in: knee, the clinch string to the headbutt, then a new string")
	assert_eq(parts[0], Hurtbox.Part.TORSO, "the knee hits the body")
	scene.free()
	return true

func test_running_moves() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	var d := _dummy(pawn.global_position + Vector3(0, 0, -2.6))
	await _ticks(3)
	var played := []
	w.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	pawn.intent.move = Vector3.FORWARD
	pawn.intent.sprint = true
	pawn.intent.kick_pressed = true
	await _ticks(2)
	pawn.intent.move = Vector3.ZERO
	pawn.intent.sprint = false
	await _ticks(70)
	assert_eq(played, [&"flying_knee"], "sprint + kick = flying knee")
	assert_true(d.health.health < 100.0, "the flying knee landed (%.1f)" % d.health.health)
	scene.free()
	return true

func test_fists_only_and_kick_finishers_rotate() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	assert_eq(w.weapons.size(), 1, "the player carries no guns")
	assert_eq(w.current().id, &"fists", "fists")
	var played := []
	w.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	for string in 3:
		for i in 4:
			await _press(pawn, true)
		await _ticks(60)   # the string resets
	var fins := played.filter(func(id: StringName) -> bool: return id in [&"question_mark", &"spinning_back_kick", &"axe_kick"])
	assert_eq(fins, [&"question_mark", &"spinning_back_kick", &"axe_kick"], "each kick string ends in the next finisher")
	scene.free()
	return true

func test_taunt_steps_through_every_mocap_clip() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	var clips := MOCAP.get_animation_list()
	assert_true(clips.size() >= 45, "all the owner's takes and segments (%d)" % clips.size())
	for take in [&"GetUp_WipeBloodfromMouth", &"MartialArtsKata", &"thaichitake_12", &"BattleTaunts_WithSword",
			&"Samurai_DrawSword", &"stabTwist_Knife_tk01", &"runJump_overObstacle_tk01", &"WipeBlood"]:
		assert_true(take in clips, "%s is in" % take)
	for clip in [&"Idle", &"Walk", &"Run", &"Sprint", &"Jump"]:
		assert_true(LOCO.has_animation(clip), "loco/%s" % clip)
	pawn.intent.taunt_pressed = true
	await _ticks(3)
	assert_eq(anim.emote, clips[0], "first taunt: the first clip")
	pawn.intent.taunt_pressed = true
	await _ticks(3)
	assert_eq(anim.emote, clips[1], "next taunt: the next clip")
	await _ticks(30)
	assert_true(anim.get("parameters/emote/active"), "the emote plays on the body")
	pawn.intent.move = Vector3.FORWARD
	await _ticks(30)
	assert_eq(anim.emote, &"", "moving ends the emote")
	pawn.intent.move = Vector3.ZERO
	scene.free()
	return true

## Every clip, sampled every 0.05 s on the real model: feet never under the floor, hands and
## feet never fly off, no NaNs.
func test_clip_poses_sane() -> bool:
	var model: Node3D = MODEL.instantiate()
	tree.root.add_child(model)
	var ap: AnimationPlayer = model.get_node("AnimationPlayer")
	ap.add_animation_library(&"melee", LIB)
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var bones := ["LeftFoot", "RightFoot", "LeftHand", "RightHand", "Head"].map(func(n: String) -> int: return sk.find_bone("mixamorig_" + n))
	var worst := {}
	for clip in LIB.get_animation_list():
		var a := LIB.get_animation(clip)
		ap.play("melee/" + clip)
		var low := INF
		var far := 0.0
		var t := 0.0
		var ok := true
		while t <= a.length + 0.001:
			ap.seek(t, true)
			for b: int in bones:
				var p := sk.get_bone_global_pose(b).origin
				if not p.is_finite():
					ok = false
				if b == bones[0] or b == bones[1]:
					low = minf(low, p.y)
				far = maxf(far, Vector2(p.x, p.z).length())
			t += 0.05
		worst[clip] = [snappedf(low, 0.001), snappedf(far, 0.01)]
		assert_true(ok, "%s: finite pose" % clip)
		assert_true(low > -0.03, "%s: feet stay above the floor (%.3f)" % [clip, low])
		assert_true(far < 1.3, "%s: limbs stay attached (%.2f m out)" % [clip, far])
	print("    clips (lowest foot, furthest reach): %s" % worst)
	model.free()
	return true
