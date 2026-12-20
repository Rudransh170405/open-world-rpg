extends TestCase
## M3 arsenal: fists, sword and shield, thunder hammer, bow and bombs (owner: no great sword,
## katana or knife).
## Each weapon's style comes from the owner's clips, its models sit in the hands, blocks use its
## guard. Lightning lives on the hammer only: its slam calls a strike from the sky on everyone
## near, its heavy cast strikes a target far away.

const CHARACTER := preload("res://actors/character/character.tscn")
const AVATAR := preload("res://actors/character/anims/avatar_anims.res")

var scene: Node3D

func _setup() -> CharacterPawn:
	await _ticks(1)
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
	await _ticks(20)
	return pawn

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _dummy(at: Vector3) -> TargetDummy:
	var d := TargetDummy.new()
	d.reset_time = 100.0
	scene.add_child(d)
	d.global_position = at
	return d

func _equip(pawn: CharacterPawn, slot: int) -> void:
	pawn.intent.select_weapon = slot
	await _ticks(2)
	pawn.animator.stop_action()
	await _ticks(20)   # past the switch time

## Presses attack (or heavy) and waits until the move is over.
func _press(pawn: CharacterPawn, heavy := false) -> void:
	if heavy:
		pawn.intent.kick_pressed = true
	else:
		pawn.intent.fire_pressed = true
	await _ticks(2)
	var guard := 0
	while (pawn.weapons.is_swinging() or pawn.weapons._cooldown > 0.0) and guard < 600:
		await tree.physics_frame
		guard += 1

func test_defs_and_clips() -> bool:
	var pawn := await _setup()
	var ws := pawn.weapons.weapons
	assert_eq(ws.size(), 5, "fists, sword and shield, hammer, bow, bombs")
	assert_eq(ws.map(func(w: WeaponDef) -> StringName: return w.id),
			[&"fists", &"sword_shield", &"hammer", &"bow", &"bombs"], "slots 1-5")
	for w in ws.slice(1):
		assert_true(w.moves != null and w.moves.all_moves().size() >= 3, "%s has its style" % w.id)
		for m in w.moves.all_moves():
			assert_true(CharacterAnimator.has_clip(m.anim), "%s plays %s" % [m.id, m.anim])
			var a := CharacterAnimator.clip(m.anim)
			assert_true(m.hit_start < a.length / m.speed, "%s hits inside its clip" % m.id)
			assert_true(m.full_body, "%s plays on the whole body" % m.id)
		for c: StringName in w.block_reactions + w.deaths:
			assert_true(AVATAR.has_animation(c), "%s: clip %s" % [w.id, c])
		assert_true(w.draw_clip == &"" or CharacterAnimator.has_clip(w.draw_clip), "%s: draw clip" % w.id)
		assert_true(w.hit_sound != null, "%s has its hit sound" % w.id)
	for w in ws:
		var bolt := w.moves != null and w.moves.all_moves().any(func(m: MeleeMove) -> bool:
				return m.element == &"lightning" or (m.ranged > 0.0 and m.projectile == &""))
		assert_eq(bolt, w.id == &"hammer", "%s: lightning only on the hammer" % w.id)
	scene.free()
	return true

func test_models_in_hands() -> bool:
	var pawn := await _setup()
	var w := pawn.weapons
	await _equip(pawn, 1)
	var held := w.held_models()
	assert_eq(held.size(), 2, "sword in the right hand, shield on the left arm")
	var hand := (held[0].get_parent() as BoneAttachment3D)
	var arm := (held[1].get_parent() as BoneAttachment3D)
	assert_eq(hand.bone_name, "RightHand", "the sword is in the right hand")
	assert_eq(arm.bone_name, "LeftForeArm", "the shield is on the left forearm")
	assert_near(held[0].global_basis.get_scale().x, 1.0, 0.02, "the sword is real size")
	assert_true(held[0].global_position.distance_to(hand.global_position) < 0.15, "the grip is in the fist")
	await _equip(pawn, 2)
	assert_eq(w.held_models().size(), 1, "the hammer")
	assert_true(hand.find_child("Glow", true, false) != null, "the hammer glows")
	assert_true(w.weapon_tip().distance_to(hand.global_position) > 0.4, "at its head, away from the fist")
	await _equip(pawn, 0)
	assert_eq(w.held_models().size(), 0, "bare fists")
	scene.free()
	return true

func test_sword_string_hits() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 1)
	var d := _dummy(Vector3(0, 0, -1.3))
	await _ticks(3)
	var played := []
	pawn.weapons.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	await _press(pawn)
	assert_true(d.health.health < 100.0, "the first slash lands (%.1f)" % d.health.health)
	assert_true(d.health.health <= 100.0 - 14.0 * 1.2 + 0.01, "with the sword's damage")
	await _press(pawn)
	await _press(pawn)
	await _press(pawn)
	assert_eq(played, [&"sns_slash_5", &"sns_attack_4", &"sns_slash_3", &"sns_attack_1"], "the sword string and its finisher")
	assert_true(pawn.animator.get("parameters/melee_full/active"), "on the whole body")
	scene.free()
	return true

func test_shield_block() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 1)
	for i in 6:
		pawn.intent.block = true
		await tree.physics_frame
	assert_eq(pawn.animator.guard_arms(), &"Sword And Shield Block Idle", "the shield guard")
	var src := Node3D.new()
	scene.add_child(src)
	src.global_position = pawn.global_position - pawn.global_basis.z * 2.0
	var e := DamageEvent.make(40.0, DamageEvent.Type.MELEE, src, pawn.global_position + Vector3.UP)
	pawn.intent.block = true
	var dealt := pawn.health.apply_damage(e)
	assert_near(dealt, 40.0 * 0.05, 0.01, "the shield stops nearly all of a frontal hit")
	scene.free()
	return true

func test_thunder_hammer_slam_and_cast() -> bool:
	var pawn := await _setup()
	await _equip(pawn, 2)
	var a := _dummy(Vector3(0, 0, -1.6))
	var b := _dummy(Vector3(2.0, 0, -2.0))
	await _ticks(3)
	var casts := []
	var played := []
	pawn.weapons.cast.connect(func(_f: Vector3, t: Vector3, area: float) -> void: casts.append([t, area]))
	pawn.weapons.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	await _press(pawn, true)
	assert_eq(played, [&"hammer_slam"], "heavy opens with the slam")
	assert_true(casts.size() == 1 and (casts[0][1] as float) > 0.0, "the slam calls lightning from the sky")
	assert_true(a.health.health < 100.0 and b.health.health < 100.0,
			"the hammer target and the one beside it are hit (%.0f, %.0f)" % [a.health.health, b.health.health])
	a.free()
	b.free()
	var far := _dummy(pawn.global_position - pawn.global_basis.z * 15.0)
	await _ticks(3)
	var p0 := pawn.global_position
	await _press(pawn, true)
	assert_eq(played.back(), &"hammer_call", "then he throws lightning")
	assert_true(far.health.health < 100.0, "a target 15 m away is struck (%.1f)" % far.health.health)
	assert_true(pawn.global_position.distance_to(p0) < 0.5, "he casts on the spot, no rush in")
	far.free()
	# the finisher: hammer up to the sky, lightning into it, smashed into the ground
	var c := _dummy(pawn.global_position - pawn.global_basis.z * 1.5)
	var d := _dummy(pawn.global_position - pawn.global_basis.z * 1.5 + pawn.global_basis.x * 3.0)
	await _ticks(3)
	var tips := []
	pawn.weapons.charged.connect(func(t: Vector3) -> void: tips.append(t))
	await _press(pawn, true)
	assert_eq(played.back(), &"hammer_thunder", "then the thunder smash")
	assert_eq(tips.size(), 1, "lightning comes down into the hammer")
	assert_true(tips.size() == 1 and (tips[0] as Vector3).y > pawn.global_position.y + 1.8, "held up high")
	assert_true(c.health.health < 100.0 and d.health.health < 100.0, "the smash hits everyone near (%.0f, %.0f)" % [c.health.health, d.health.health])
	scene.free()
	return true

func test_switch_draws_and_names() -> bool:
	var pawn := await _setup()
	var started := []
	pawn.animator.action_started.connect(func(c: StringName) -> void: started.append(c))
	pawn.intent.select_weapon = 2
	await _ticks(3)
	assert_true(&"Draw A Great Sword 1" in started, "drawing the hammer plays its draw")
	pawn.intent.select_weapon = 1
	await _ticks(3)
	assert_eq(pawn.weapons.current().display_name, "Sword and Shield", "slot 2")
	scene.free()
	return true

func test_hammer_string_and_swing_sounds() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	var played := []
	pawn.weapons.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	await _equip(pawn, 2)
	var d := _dummy(pawn.global_position - pawn.global_basis.z * 1.5)
	await _ticks(3)
	await _press(pawn)
	assert_eq(played, [&"hammer_smash"], "the hammer opens with a smash")
	assert_true(d.health.health < 100.0, "it lands (%.1f)" % d.health.health)
	var ws := pawn.weapons.weapons
	assert_true(ws[1].swing_sound != null and ws[2].swing_sound != null, "sword and hammer have swing sounds")
	assert_true(ws[1].swing_sound != ws[2].swing_sound, "the hammer sounds different from the sword")
	scene.free()
	return true

func test_bow_arrow_flies_and_hits() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 3)
	assert_eq(pawn.weapons.held_models().size(), 1, "the bow in the left hand")
	var d := _dummy(Vector3(0, 0, -20))
	await _ticks(3)
	pawn.intent.fire_pressed = true
	await _ticks(2)
	var guard := 0
	while d.health.health >= 100.0 and guard < 300:
		await tree.physics_frame
		guard += 1
	assert_true(d.health.health < 100.0, "an arrow hits a target 20 m away")
	assert_true(scene.find_children("*", "Projectile", true, false).size() >= 1, "the arrow stays stuck in it")
	scene.free()
	return true

func test_bomb_blast_hits_a_group() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 4)
	var a := _dummy(Vector3(0, 0, -9))
	var b := _dummy(Vector3(1.5, 0, -9.5))
	await _ticks(3)
	pawn.intent.fire_pressed = true
	await _ticks(2)
	var guard := 0
	while (a.health.health >= 100.0 or b.health.health >= 100.0) and guard < 300:
		await tree.physics_frame
		guard += 1
	assert_true(a.health.health < 100.0 and b.health.health < 100.0, "the blast hits both (%.0f, %.0f)" % [a.health.health, b.health.health])
	scene.free()
	return true

## Holds aim at `at` (as the camera would: from above the shoulder through the point).
func _aim_at(pawn: CharacterPawn, at: Vector3) -> void:
	var from := pawn.global_position + Vector3(0.4, 1.9, 0.6)
	pawn.intent.aim = true
	pawn.intent.aim_origin = from
	pawn.intent.aim_direction = (at - from).normalized()

func test_aim_hammer_gathers_and_redirects() -> bool:
	var pawn := await _setup()
	await _equip(pawn, 2)
	var a := _dummy(Vector3(9, 0, -18))   # off to the side: only the aim reaches it
	var b := _dummy(Vector3(10.5, 0, -18.5))
	await _ticks(3)
	var tips := []
	pawn.weapons.charged.connect(func(t: Vector3) -> void: tips.append(t))
	for i in 90:
		_aim_at(pawn, a.global_position + Vector3.UP * 1.2)
		await tree.physics_frame
	assert_true(pawn.weapons.aiming, "aiming with the hammer")
	assert_true(pawn.weapons.aim_hit != null, "the crosshair is on the target")
	assert_near(pawn.weapons.gather, 1.0, 0.001, "the hammer gathered a full charge")
	assert_eq(tips.size(), 1, "lightning came down into the hammer")
	assert_eq(pawn.animator.aim_pose(), &"Sword And Shield Casting", "hammer raised while aiming")
	var casts := []
	pawn.weapons.cast.connect(func(_f: Vector3, t: Vector3, area: float) -> void: casts.append([t, area]))
	pawn.intent.fire_pressed = true
	for i in 60:
		_aim_at(pawn, a.global_position + Vector3.UP * 1.2)
		await tree.physics_frame
	assert_eq(casts.size(), 1, "one bolt")
	assert_true(casts.size() == 1 and (casts[0][0] as Vector3).distance_to(a.global_position) < 2.0, "sent where he aimed")
	assert_true(a.health.health < 100.0 - 20.0 * 2.4, "a full charge hits hard (%.0f)" % a.health.health)
	assert_true(b.health.health < 100.0, "and strikes around it")
	scene.free()
	return true

func test_aim_bow_and_bombs() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 3)
	var d := _dummy(Vector3(-12, 0, -16))
	await _ticks(3)
	for i in 30:
		_aim_at(pawn, d.global_position + Vector3.UP * 1.2)
		await tree.physics_frame
	assert_eq(pawn.animator.aim_pose(), &"Bow_Shot", "bow drawn while aiming")
	pawn.intent.fire_pressed = true
	var guard := 0
	while d.health.health >= 100.0 and guard < 200:
		_aim_at(pawn, d.global_position + Vector3.UP * 1.2)
		await tree.physics_frame
		guard += 1
	assert_true(d.health.health < 100.0, "the arrow goes where he aimed")
	d.free()
	await _equip(pawn, 4)
	var e := _dummy(Vector3(7, 0, -10))
	await _ticks(3)
	for i in 20:
		_aim_at(pawn, e.global_position + Vector3.UP * 0.2)
		await tree.physics_frame
	pawn.intent.fire_pressed = true
	guard = 0
	while e.health.health >= 100.0 and guard < 200:
		_aim_at(pawn, e.global_position + Vector3.UP * 0.2)
		await tree.physics_frame
		guard += 1
	assert_true(e.health.health < 100.0, "the bomb lands where he aimed")
	scene.free()
	return true

func test_no_aim_for_melee() -> bool:
	var pawn := await _setup()
	await _equip(pawn, 1)
	_aim_at(pawn, Vector3(0, 1, -10))
	await _ticks(3)
	assert_true(not pawn.weapons.aiming, "the sword and shield has no aimed attack")
	scene.free()
	return true
