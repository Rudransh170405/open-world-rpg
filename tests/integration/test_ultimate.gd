extends TestCase
## The one-punch ultimate (step 2e-5): the rage meter full, U spends it all, a short wind-up, then
## one punch that hits everything around him for far more than any other move.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D

func _setup() -> CharacterPawn:
	await _ticks(1)
	Engine.time_scale = 1.0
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
	var p: CharacterPawn = CHARACTER.instantiate()
	p.add_to_group(&"player")
	scene.add_child(p)
	p.faction = &"player"
	p.teleport(Vector3.ZERO, 0.0)
	await _ticks(10)
	return p

func _shade(at: Vector3) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.teleport(at, 0.0)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	return e

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func test_needs_full_rage() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -5))
	await _ticks(5)
	p.rage.value = 70.0
	p.intent.ultimate_pressed = true
	await _ticks(90)
	assert_near(e.health.health, e.health.max_health, 0.01, "not full: nothing happens")
	assert_near(p.rage.value, 70.0, 5.0, "rage kept (%.1f)" % p.rage.value)
	scene.free()
	return true

func test_one_punch_hits_everything_around() -> bool:
	var p := await _setup()
	var near := _shade(Vector3(0, 0, -4))
	var side := _shade(Vector3(9, 0, 3))
	var far := _shade(Vector3(18, 0, -10))
	var out := _shade(Vector3(60, 0, 0))
	await _ticks(5)
	p.rage.value = RageMeter.MAX
	var struck := [false]
	p.ultimate.struck.connect(func() -> void: struck[0] = true)
	p.intent.ultimate_pressed = true
	await _ticks(3)
	assert_true(p.ultimate.winding, "the wind-up")
	assert_near(p.rage.value, 0.0, 1.0, "rage spent")
	var h := p.health.health
	for i in 2:
		_hit_me(p, near)
		await _ticks(5)
	assert_near(p.health.health, h, 0.01, "untouchable while winding")
	await _ticks(80)
	assert_true(struck[0], "the punch lands")
	for e in [near, side, far]:
		assert_true(e.health.dead, "an enemy in range is down (%.1f)" % e.health.health)
	assert_near(out.health.health, out.health.max_health, 0.01, "out of range: untouched")
	assert_true(not p.ultimate.winding, "done")
	assert_true(p.health.health >= h - 0.01, "it never hurts him")
	scene.free()
	return true

func _hit_me(p: CharacterPawn, from: CharacterPawn) -> void:
	p.health.apply_damage(DamageEvent.make(20.0, DamageEvent.Type.MELEE, from, p.global_position + Vector3.UP, Vector3.ZERO))

func test_throws_enemies_away_and_props() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -3))
	e.health.max_health = 5000.0
	e.health.health = 5000.0
	await _ticks(5)
	p.rage.value = RageMeter.MAX
	p.intent.ultimate_pressed = true
	await _ticks(95)
	assert_true(e.global_position.distance_to(p.global_position) > 6.0, "thrown back (%.1f m)" % e.global_position.distance_to(p.global_position))
	scene.free()
	return true

func test_dead_cannot_punch_and_sounds_exist() -> bool:
	var p := await _setup()
	p.rage.value = RageMeter.MAX
	p.health.dead = true
	p.intent.ultimate_pressed = true
	await _ticks(5)
	assert_true(not p.ultimate.winding, "dead: no punch")
	p.health.dead = false
	for s in ["ultimate_charge", "ultimate_punch"]:
		assert_true(Sfx.stream(s) != null, s + " sound")
	scene.free()
	return true
