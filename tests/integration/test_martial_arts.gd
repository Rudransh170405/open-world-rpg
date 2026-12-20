extends TestCase
## Martial-arts moveset (M3 steps 2c and 2c-2, avatar body): the move strings, the rotating
## kick finishers, clinch and running moves, the rush in to a locked target, reach per move, head
## vs torso, fists only, the owner's mocap playing by moment, straight run/sprint, and a pose check of
## every keyframed clip.

const CHARACTER := preload("res://actors/character/character.tscn")
const STYLE := preload("res://combat/moves/brawler_style.tres")
const LIB := preload("res://actors/character/anims/melee_anims.res")
const MOCAP := preload("res://actors/character/anims/mocap_anims.res")
const LOCO := preload("res://actors/character/anims/loco_anims.res")
const MODEL := preload("res://assets/characters/avatar/avatar.fbx")
const AVATAR := preload("res://actors/character/anims/avatar_anims.res")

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
	assert_eq(moves.size(), 23, "23 moves in the style (15 made here, 8 from the owner's clips)")
	for m in moves:
		var lib: AnimationLibrary = LIB if LIB.has_animation(m.anim) else AVATAR
		assert_true(lib.has_animation(m.anim), "%s has clip %s" % [m.id, m.anim])
		if lib.has_animation(m.anim):
			var length := lib.get_animation(m.anim).length / m.speed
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
	assert_eq(_ids(range(8).map(func(turn: int) -> MeleeMove: return STYLE.pick(K, 3, false, false, turn))),
			[&"question_mark", &"spinning_back_kick", &"axe_kick", &"martelo", &"butterfly_twirl",
			&"inverted_double_kick", &"push_kick", &"question_mark"], "kick finishers take turns")
	assert_eq(_ids(range(4).map(func(turn: int) -> MeleeMove: return STYLE.pick(P, 3, false, false, turn))),
			[&"uppercut", &"boxing_combo", &"uppercut", &"boxing_combo"], "punch finishers take turns")
	assert_eq(_ids(range(3).map(func(turn: int) -> MeleeMove: return STYLE.pick(P, 2, true, false, turn))),
			[&"headbutt", &"grab_and_slam", &"flying_shoulder_throw"], "clinch finishers: headbutt, then the throws")
	assert_eq(_ids(range(2).map(func(turn: int) -> MeleeMove: return STYLE.pick(P, 0, false, true, turn))),
			[&"superman_punch", &"flying_knee_combo"], "sprint punches take turns")
	for id in [&"grab_and_slam", &"flying_shoulder_throw"]:
		var t := STYLE.all_moves().filter(func(m: MeleeMove) -> bool: return m.id == id)
		assert_true(t[0].throw, "%s is a throw" % id)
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
	# a new string starts: a jab, or the elbow when the rush ended in clinch range
	var first := &"elbow" if gap < w.melee.clinch_range else &"jab"
	assert_eq(played[played.size() - 1], first, "a new string starts after the finisher (%.2f m)" % gap)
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
	assert_eq(played.slice(0, 2), [&"knee", &"knee"], "close in: knee, then the clinch string")
	assert_true(played.size() >= 3 and played[2] in [&"headbutt", &"grab_and_slam", &"flying_shoulder_throw"],
			"the clinch string ends in a headbutt or a throw (%s)" % [played])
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
	for d in w.weapons:
		assert_true(d.is_melee(), "the player carries no guns (%s)" % d.id)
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

## The owner's mocap is all in, and the clips play where they make sense (FightState), not all
## on the taunt key.
func test_mocap_clips_play_by_moment() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	var fight: FightState = pawn.get_node("FightState")
	var clips := MOCAP.get_animation_list()
	assert_true(clips.size() >= 46, "all the owner's takes and segments (%d)" % clips.size())
	for take in [&"GetUp_WipeBloodfromMouth", &"MartialArtsKata", &"thaichitake_12", &"BattleTaunts_WithSword",
			&"Samurai_DrawSword", &"stabTwist_Knife_tk01", &"runJump_overObstacle_tk01", &"KnockedDown"]:
		assert_true(take in clips, "%s is in" % take)
	for list in [anim.OPENERS, anim.WIN_TAUNTS, anim.FIGHT_FLOURISHES, anim.CROWD_TALK, anim.CALM_SEQUENCE]:
		for c: StringName in list:
			assert_true(CharacterAnimator.has_clip(c), "context clip %s exists" % c)
	# out of a fight, T does nothing
	await _ticks(5)
	assert_true(not (fight.in_fight), "no fight alone")
	pawn.intent.taunt_pressed = true
	await _ticks(3)
	assert_eq(anim.emote, &"", "T out of a fight: nothing")
	# a target within 6 m starts a fight: an opener plays, a punch cancels it
	var d := _dummy(Vector3(0, 0, -4))
	await _ticks(30)
	assert_true(fight.in_fight, "a dummy at 4 m starts a fight")
	assert_true(anim.emote in anim.OPENERS, "an opener plays (%s)" % anim.emote)
	await _press(pawn)
	assert_eq(anim.emote, &"", "a punch cancels the opener")
	# T in a fight: a fight taunt
	await _ticks(30)
	anim.stop_emote()
	pawn.intent.taunt_pressed = true
	await _ticks(3)
	assert_true(anim.emote in anim.TAUNT_IN_FIGHT, "T in a fight: %s" % anim.emote)
	# standing still in a fight: a fighting flourish
	anim.stop_emote()
	await _ticks(int(anim.FIGHT_STILL * 60) + 10)
	assert_true(anim.emote in anim.FIGHT_FLOURISHES, "still in a fight: %s" % anim.emote)
	anim.stop_emote()
	# a heavy hit: knocked down, controls locked, the full get-up + blood wipe
	pawn.health.apply_damage(DamageEvent.make(30.0, DamageEvent.Type.MELEE))
	await _ticks(3)
	assert_eq(anim.emote, anim.KNOCKED, "a heavy hit knocks him down")
	assert_true(anim.knocked_down(), "controls locked while down")
	assert_true(anim.KNOCKED_LOCK < 4.5, "back up quickly (%.1f s)" % anim.KNOCKED_LOCK)
	var start := pawn.global_position
	pawn.intent.move = Vector3.FORWARD
	pawn.intent.fire_pressed = true
	await _ticks(60)
	assert_eq(anim.emote, anim.KNOCKED, "moving doesn't cancel the get-up")
	assert_true(pawn.global_position.distance_to(start) < 0.05, "no moving while down")
	assert_true(not (pawn.weapons.is_swinging()), "no punching while down")
	pawn.intent.move = Vector3.ZERO
	await _ticks(int(anim.KNOCKED_LOCK * 60) + 5)
	assert_true(not (anim.knocked_down()), "standing again after the get-up")
	pawn.health.reset()
	anim.stop_emote()
	# a win: the dummy dies and nobody else is near
	var won := [false]
	fight.fight_won.connect(func() -> void: won[0] = true)
	d.health.apply_damage(DamageEvent.make(500.0, DamageEvent.Type.MELEE, pawn))
	pawn.weapons.hit_landed.emit(d, 100.0, true, true, true)
	await _ticks(3)
	assert_true(won[0], "fight won")
	assert_true(anim.emote in anim.WIN_TAUNTS, "a win taunt plays (%s)" % anim.emote)
	anim.stop_emote()
	pawn.intent.taunt_pressed = true
	await _ticks(3)
	assert_true(anim.emote in anim.TAUNT_AFTER_WIN, "T just after a win: %s" % anim.emote)
	anim.stop_emote()
	d.queue_free()
	# calm: no fight for 30 s, standing still 12 s -> the tai chi, in order
	await _ticks(10)
	fight.calm_time = anim.CALM_AFTER + 1.0
	await _ticks(int(anim.CALM_STILL * 60) + 10)
	assert_eq(anim.emote, anim.CALM_SEQUENCE[0], "calm: tai chi opens")
	await _ticks(int(MOCAP.get_animation(anim.CALM_SEQUENCE[0]).length * 60) + 5)
	assert_eq(anim.emote, anim.CALM_SEQUENCE[1], "then the push")
	anim.stop_emote()
	# a crowd of 5 npcs within 10 m: he addresses it
	for i in 5:
		var n := Node3D.new()
		n.add_to_group(&"npc")
		scene.add_child(n)
		n.global_position = Vector3(3.0 + i, 0, 3.0)
	await _ticks(int(anim.CROWD_STILL * 60) + 30)
	assert_true(anim.emote in anim.CROWD_TALK, "crowd talk (%s)" % anim.emote)
	# F7 browser: every clip in order, with the caption flag
	anim.stop_emote()
	pawn.intent.browse_clip_pressed = true
	await _ticks(3)
	assert_eq(anim.emote, clips[0], "F7: the first clip")
	assert_true(anim.browsing, "browsing flag for the caption")
	pawn.intent.browse_clip_pressed = true
	await _ticks(3)
	assert_eq(anim.emote, clips[1], "F7 again: the next clip")
	await _ticks(30)
	assert_true(anim.get("parameters/emote/active"), "the clip plays on the body")
	pawn.intent.move = Vector3.FORWARD
	await _ticks(30)
	assert_eq(anim.emote, &"", "moving ends it")
	pawn.intent.move = Vector3.ZERO
	scene.free()
	return true

## Run and sprint face and move straight: the mean hips and chest turn over the loop is small.
func test_run_and_sprint_face_straight() -> bool:
	var dst := Retarget.Rig.new(MODEL)
	var sk := dst.sk
	for clip in [&"Run", &"Sprint", &"Walk", &"Idle"]:
		var a := LOCO.get_animation(clip)
		for bone in ["Hips", "Spine2"]:
			var b := sk.find_bone(bone)
			var mean := 0.0
			var n := 20
			for i in n:
				dst.pose(a, a.length * i / n)
				var f := ((dst.gp[b] as Transform3D).basis.orthonormalized() * sk.get_bone_global_rest(b).basis.inverse()) * Vector3(0, 0, 1)
				mean += atan2(f.x, f.z) / n
			assert_true(absf(rad_to_deg(mean)) < 8.0, "%s %s mean turn %.1f deg" % [clip, bone, rad_to_deg(mean)])
	dst.free_scene()
	return true

## Every clip, sampled every 0.05 s on the real model: feet never under the floor, hands and
## feet never fly off, no NaNs.
func test_clip_poses_sane() -> bool:
	var model: Node3D = MODEL.instantiate()
	tree.root.add_child(model)
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.root_node = ap.get_path_to(model)
	ap.add_animation_library(&"melee", LIB)
	var sk: Skeleton3D = model.get_node("AvatarRoot/Skeleton3D")
	var bones := ["LeftFoot", "RightFoot", "LeftHand", "RightHand", "Head"].map(func(n: String) -> int: return sk.find_bone(n))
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
