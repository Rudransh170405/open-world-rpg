extends TestCase
## The six powers (step 2e-2): with bare hands, hold aim and attack fires the selected power at
## the crosshair; G selects the next; each costs energy, which refills after a moment.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D

func _setup() -> CharacterPawn:
	await _ticks(1)
	scene = Node3D.new()
	tree.root.add_child(scene)
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	cs.shape = box
	b.add_child(cs)
	b.position = Vector3(0, -0.5, 0)
	scene.add_child(b)
	var player: CharacterPawn = CHARACTER.instantiate()
	player.add_to_group(&"player")
	scene.add_child(player)
	player.faction = &"player"
	player.teleport(Vector3.ZERO, 0.0)
	await _ticks(10)
	return player

func _shade(at: Vector3) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.teleport(at, PI)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	return e

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Aims at `at` for `hold` ticks, fires, and waits `after` ticks.
func _fire_at(p: CharacterPawn, at: Vector3, hold := 20, after := 60) -> void:
	for i in hold:
		var eye := p.eye_position()
		p.intent.aim = true
		p.intent.aim_origin = eye
		p.intent.aim_direction = (at - eye).normalized()
		await tree.physics_frame
	p.intent.fire_pressed = true
	for i in after:
		var eye := p.eye_position()
		p.intent.aim_origin = eye
		p.intent.aim_direction = (at - eye).normalized()
		await tree.physics_frame
	p.intent.aim = false

func _chest(c: CharacterPawn) -> Vector3:
	return c.global_position + Vector3.UP * 1.2

func test_select_and_energy() -> bool:
	var p := await _setup()
	assert_eq(p.powers.current(), &"fireball", "fireball first")
	p.intent.power_next = true
	await _ticks(2)
	assert_eq(p.powers.current(), &"laser_eyes", "G selects the next power")
	for i in Powers.ORDER.size() - 1:
		p.powers.select_next()
	assert_eq(p.powers.current(), &"fireball", "wraps around")
	for id: StringName in Powers.ORDER:
		var m: MeleeMove = p.powers.moves[id]
		assert_true(CharacterAnimator.has_clip(m.anim), "%s clip %s exists" % [id, m.anim])
	var e := _shade(Vector3(0, 0, -10))
	await _ticks(5)
	p.powers.energy = 5.0
	var h := e.health.health
	await _fire_at(p, _chest(e), 10, 60)
	assert_near(e.health.health, h, 0.01, "no energy, no fireball")
	assert_true(not p.weapons.is_swinging(), "and no punch instead")
	p.powers.energy = Powers.MAX_ENERGY
	scene.free()
	return true

func test_fireball_hits_and_costs_energy() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(2, 0, -14))
	await _ticks(5)
	var h := e.health.health
	await _fire_at(p, _chest(e), 20, 90)
	assert_true(e.health.health < h, "fireball hit (%.1f)" % e.health.health)
	assert_true(p.powers.energy < Powers.MAX_ENERGY, "cost energy (%.1f)" % p.powers.energy)
	for i in 120:
		await tree.physics_frame
	assert_near(p.powers.energy, Powers.MAX_ENERGY, 0.5, "energy refills")
	scene.free()
	return true

func test_laser_eyes() -> bool:
	var p := await _setup()
	p.powers.select(&"laser_eyes")
	var e := _shade(Vector3(-3, 0, -12))
	await _ticks(5)
	var h := e.health.health
	await _fire_at(p, _chest(e), 15, 40)
	assert_true(e.health.health < h, "laser hit (%.1f)" % e.health.health)
	scene.free()
	return true

func test_energy_blast_charges_and_pierces() -> bool:
	var p := await _setup()
	p.powers.select(&"energy_blast")
	var a := _shade(Vector3(0, 0, -6))
	var b := _shade(Vector3(0.3, 0, -11))
	await _ticks(5)
	var ha := a.health.health
	var hb := b.health.health
	var ra := a.global_position
	await _fire_at(p, _chest(b), 90, 60)   # 1.5 s: a full charge
	assert_true(a.health.health < ha and b.health.health < hb, "beam went through both (%.1f, %.1f)" % [a.health.health, b.health.health])
	assert_true(ha - a.health.health > Powers.BLAST_DAMAGE + 10.0, "charged damage (%.1f)" % (ha - a.health.health))
	assert_true(a.global_position.distance_to(ra) > 1.0, "knocked back (%.2f m)" % a.global_position.distance_to(ra))
	scene.free()
	return true

func test_telekinesis_lifts_and_hurls() -> bool:
	var p := await _setup()
	p.powers.select(&"telekinesis")
	var e := _shade(Vector3(0, 0, -8))
	await _ticks(5)
	var h := e.health.health
	var start := e.global_position
	var top := [0.0]
	var watch := func() -> void: top[0] = maxf(top[0], e.global_position.y)
	tree.physics_frame.connect(watch)
	await _fire_at(p, _chest(e), 15, 120)
	tree.physics_frame.disconnect(watch)
	assert_true(top[0] > 1.5, "lifted into the air (%.2f m)" % top[0])
	assert_true(e.health.health < h, "hurled and hurt (%.1f)" % e.health.health)
	assert_true(not e.suspended, "let go")
	var flat := Vector2(e.global_position.x - start.x, e.global_position.z - start.z).length()
	assert_true(flat > 2.0, "thrown away (%.1f m)" % flat)
	scene.free()
	return true

func test_telekinesis_throws_a_crate() -> bool:
	var p := await _setup()
	p.powers.select(&"telekinesis")
	var crate := ThrowableProp.new()
	crate.position = Vector3(0, 0.4, -6)
	scene.add_child(crate)
	var e := _shade(Vector3(0, 0, -14))
	await _ticks(30)
	var h := e.health.health
	await _fire_at(p, crate.global_position, 15, 150)
	assert_true(e.health.health < h, "the crate flew into the Shade (%.1f)" % e.health.health)
	scene.free()
	return true

func test_shockwave_knocks_everyone_back() -> bool:
	var p := await _setup()
	p.powers.select(&"shockwave")
	var a := _shade(Vector3(2.5, 0, 0))
	var b := _shade(Vector3(-2, 0, 3))
	var far := _shade(Vector3(0, 0, -20))
	await _ticks(5)
	var pa := a.global_position
	var hf := far.health.health
	await _fire_at(p, _chest(far), 5, 90)
	assert_true(a.health.health < a.health.max_health and b.health.health < b.health.max_health, "both near ones hurt")
	assert_true(a.global_position.distance_to(Vector3.ZERO) > pa.distance_to(Vector3.ZERO) + 1.0, "pushed away (%.1f m)" % a.global_position.length())
	assert_near(far.health.health, hf, 0.01, "too far to be hit")
	scene.free()
	return true

func test_shield_stops_damage() -> bool:
	var p := await _setup()
	p.powers.select(&"shield")
	var e := _shade(Vector3(0, 0, -3))
	await _ticks(5)
	await _fire_at(p, _chest(e), 5, 60)
	assert_true(p.powers.shielded(), "shield up")
	var h := p.health.health
	p.health.apply_damage(DamageEvent.make(40.0, DamageEvent.Type.MELEE, e, p.global_position + Vector3.UP, Vector3.ZERO))
	assert_near(p.health.health, h, 0.01, "no damage through the shield")
	for i in int(Powers.SHIELD_TIME * 60) + 10:
		await tree.physics_frame
	assert_true(not p.powers.shielded(), "it fades")
	p.health.apply_damage(DamageEvent.make(10.0, DamageEvent.Type.MELEE, e, p.global_position + Vector3.UP, Vector3.ZERO))
	assert_true(p.health.health < h, "hits land again")
	scene.free()
	return true

func test_weapons_keep_their_own_aim() -> bool:
	var p := await _setup()
	p.intent.select_weapon = 2   # the hammer: its lightning, not a power
	await _ticks(30)
	assert_true(p.weapons.aim_move() != null and p.weapons.aim_move().power == &"", "hammer aims its own bolt")
	p.intent.select_weapon = 0
	await _ticks(30)
	assert_eq(p.weapons.aim_move().power, &"fireball", "bare hands aim the selected power")
	scene.free()
	return true
