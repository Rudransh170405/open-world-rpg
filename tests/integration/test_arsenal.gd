extends TestCase
## M3 arsenal: fists, sword and shield, great sword and lightning magic. Each weapon's style comes
## from the owner's clips, its models sit in the hands, blocks use its guard, and lightning casts
## strike a target far away (and the area cast everyone near the strike).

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
	assert_eq(ws.size(), 4, "fists, sword and shield, great sword, lightning")
	assert_eq([ws[1].id, ws[2].id, ws[3].id], [&"sword_shield", &"great_sword", &"lightning"], "slots 2-4")
	for w in ws.slice(1):
		assert_true(w.moves != null and w.moves.all_moves().size() >= 3, "%s has its style" % w.id)
		for m in w.moves.all_moves():
			assert_true(AVATAR.has_animation(m.anim), "%s plays %s" % [m.id, m.anim])
			var a := AVATAR.get_animation(m.anim)
			assert_true(m.hit_start < a.length / m.speed, "%s hits inside its clip" % m.id)
			assert_true(m.full_body, "%s plays on the whole body" % m.id)
		for c: StringName in w.block_reactions + w.deaths:
			assert_true(AVATAR.has_animation(c), "%s: clip %s" % [w.id, c])
		assert_true(w.draw_clip == &"" or AVATAR.has_animation(w.draw_clip), "%s: draw clip" % w.id)
		assert_true(w.swing_sound != null and w.hit_sound != null, "%s has its sounds" % w.id)
	for m in ws[3].moves.all_moves():
		assert_true(m.ranged >= 20.0, "%s is a lightning cast" % m.id)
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
	assert_eq(w.held_models().size(), 1, "the great sword alone")
	await _equip(pawn, 3)
	assert_eq(w.held_models().size(), 0, "no model for lightning")
	assert_true(hand.get_node_or_null("Glow") != null, "the casting hand glows")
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

func test_great_sword_spin_finisher() -> bool:
	var pawn := await _setup()
	pawn.weapons.effects = false
	await _equip(pawn, 2)
	var played := []
	pawn.weapons.swung.connect(func(m: MeleeMove, _s: int) -> void: played.append(m.id))
	var a := _dummy(Vector3(0, 0, -1.4))
	await _press(pawn)
	await _press(pawn)
	await _press(pawn)
	assert_eq(played, [&"gs_slash", &"gs_slash_2", &"gs_high_spin"], "slash, slash, the spin")
	assert_true(a.health.health < 100.0 - 18.0 * 2.6 * 2.0, "the great sword hits hard")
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

func test_lightning_cast_far_and_area() -> bool:
	var pawn := await _setup()
	await _equip(pawn, 3)
	var far := _dummy(Vector3(0, 0, -15))
	await _ticks(3)
	var casts := []
	pawn.weapons.cast.connect(func(f: Vector3, t: Vector3, area: float) -> void: casts.append([t, area]))
	await _press(pawn)
	assert_eq(casts.size(), 1, "one bolt")
	assert_true(far.health.health < 100.0, "a target 15 m away is struck (%.1f)" % far.health.health)
	assert_true(pawn.global_position.distance_to(Vector3.ZERO) < 0.5, "he casts on the spot, no rush in")
	assert_true(scene.find_children("*", "LightningFx", true, false).size() >= 1, "the bolt shows")
	# the heavy string ends in the sky strike, hitting the target and one beside it
	var near := _dummy(Vector3(2.0, 0, -15))
	await _ticks(3)
	var h0 := far.health.health
	var h1 := near.health.health
	for i in 3:
		await _press(pawn, true)
	var sky := casts.filter(func(c: Array) -> bool: return (c[1] as float) > 0.0)
	assert_true(not sky.is_empty(), "the area cast strikes from the sky")
	assert_true(far.health.health < h0 and near.health.health < h1, "both targets near the strike are hit")
	scene.free()
	return true

func test_switch_draws_and_names() -> bool:
	var pawn := await _setup()
	var started := []
	pawn.animator.action_started.connect(func(c: StringName) -> void: started.append(c))
	pawn.intent.select_weapon = 2
	await _ticks(3)
	assert_true(&"Draw A Great Sword 1" in started, "drawing the great sword plays its draw")
	pawn.intent.select_weapon = 1
	await _ticks(3)
	assert_eq(pawn.weapons.current().display_name, "Sword and Shield", "slot 2")
	scene.free()
	return true
