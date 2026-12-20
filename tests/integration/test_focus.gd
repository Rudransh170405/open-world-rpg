extends TestCase
## Focus (step 2e-4): the meter fills from hits and last-moment dodges; Y at full starts Ultra
## Instinct (a scene, then ~20 s); in it every incoming attack is dodged on its own and an attack
## right after counters the attacker.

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

func _hit(p: CharacterPawn, from: CharacterPawn, amount := 20.0) -> float:
	var e := DamageEvent.make(amount, DamageEvent.Type.MELEE, from, p.global_position + Vector3.UP, Vector3.ZERO)
	return p.health.apply_damage(e)

func _end(p: CharacterPawn) -> void:
	p.focus.reset()
	Engine.time_scale = 1.0
	scene.free()

func test_meter_fills_from_hits_and_perfect_dodges() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -1.2))
	await _ticks(5)
	assert_near(p.focus.value, 0.0, 0.001, "starts empty")
	p.focus.add(10.0)
	assert_near(p.focus.value, 10.0, 0.001, "add")
	p.animator.grant_iframes(0.5)
	await _ticks(2)
	var dealt := _hit(p, e)
	assert_near(dealt, 0.0, 0.001, "i-frames: no damage")
	assert_near(p.focus.value, 10.0 + Focus.PERFECT_DODGE, 0.5, "a hit on his dodge frames fills the meter (%.1f)" % p.focus.value)
	p.focus.value = 0.0
	p.weapons.hit_landed.emit(null, 40.0, true, false, false)
	assert_near(p.focus.value, 40.0 * Focus.PER_DAMAGE_DEALT, 0.01, "landing a hit fills it")
	_end(p)
	return true

func test_y_needs_a_full_meter() -> bool:
	var p := await _setup()
	p.focus.value = 60.0
	p.intent.focus_pressed = true
	await _ticks(3)
	assert_true(not p.focus.active and not p.focus.cinematic, "not full: nothing")
	p.focus.value = Focus.MAX
	p.intent.focus_pressed = true
	await _ticks(3)
	assert_true(p.focus.cinematic, "full: the opening scene plays")
	assert_near(Engine.time_scale, Focus.CINEMATIC_SCALE, 0.01, "time slows for the scene")
	for i in 400:
		await tree.physics_frame
		if p.focus.active:
			break
	assert_true(p.focus.active, "then Ultra Instinct")
	assert_near(Engine.time_scale, 1.0, 0.01, "time back to normal")
	_end(p)
	return true

func test_ultra_instinct_dodges_everything_and_drains() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -1.5))
	p.focus.value = Focus.MAX
	p.focus.start()
	for i in 400:
		await tree.physics_frame
		if p.focus.active:
			break
	await _ticks(40)
	var h := p.health.health
	for i in 4:
		_hit(p, e, 25.0)
		await _ticks(5)
	assert_near(p.health.health, h, 0.01, "four hits, no damage (%.1f)" % p.health.health)
	assert_true(p.focus.counter_left > 0.0, "a counter window is open")
	var v := p.focus.value
	await _ticks(60)
	assert_true(p.focus.value < v, "the meter drains while it lasts")
	p.focus.left = 0.05
	await _ticks(10)
	assert_true(not p.focus.active, "it ends")
	await _ticks(60)
	_hit(p, e, 25.0)
	assert_true(p.health.health < h, "and then hits land again")
	_end(p)
	return true

func test_counter_flashes_to_the_attacker_and_hits_hard() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -6.0))
	p.focus.value = Focus.MAX
	p.focus.start()
	for i in 400:
		await tree.physics_frame
		if p.focus.active:
			break
	await _ticks(40)   # the scene's own invulnerable frames run out
	var h := e.health.health
	_hit(p, e, 25.0)
	await _ticks(3)
	p.intent.fire_pressed = true
	await _ticks(4)
	assert_true(p.global_position.distance_to(e.global_position) < 2.0, "he flashed next to the attacker (%.1f m)" % p.global_position.distance_to(e.global_position))
	assert_true(e.health.health < h - Focus.COUNTER_DAMAGE * 0.5, "the counter hit hard (%.1f)" % e.health.health)
	assert_near(p.focus.counter_left, 0.0, 0.001, "the window is used up")
	_end(p)
	return true

func test_counter_window_closes() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -6.0))
	p.focus.value = Focus.MAX
	p.focus.start()
	for i in 400:
		await tree.physics_frame
		if p.focus.active:
			break
	await _ticks(40)
	_hit(p, e, 25.0)
	await _ticks(130)
	assert_near(p.focus.counter_left, 0.0, 0.001, "window closed")
	var h := e.health.health
	p.intent.fire_pressed = true
	await _ticks(10)
	assert_true(p.global_position.distance_to(e.global_position) > 3.0, "no flash after the window")
	assert_near(e.health.health, h, 0.5, "no counter")
	_end(p)
	return true

func test_dying_ends_it() -> bool:
	var p := await _setup()
	p.focus.value = Focus.MAX
	p.focus.start()
	for i in 400:
		await tree.physics_frame
		if p.focus.active:
			break
	p.health.dead = true
	await _ticks(5)
	assert_true(not p.focus.active, "dead: Ultra Instinct over")
	p.health.dead = false
	_end(p)
	return true

func test_focus_sounds_exist() -> bool:
	for s in ["focus_on", "focus_ready", "focus_evade", "focus_counter", "focus_off"]:
		assert_true(Sfx.stream(s) != null, s + " sound")
	return true
