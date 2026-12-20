extends TestCase
## Grab and throw (owner, 2026-12-20): E next to a prop lifts it over his head, attack throws it,
## at the crosshair while aiming; a thrown prop hurts and knocks back the enemies it hits.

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

func _prop(at: Vector3, kind := ThrowableProp.Kind.CRATE) -> ThrowableProp:
	var p := ThrowableProp.new()
	p.kind = kind
	p.position = at
	scene.add_child(p)
	return p

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _shade(at: Vector3) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.teleport(at, 0.0)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	return e

func test_pick_up_and_put_down() -> bool:
	var player := await _setup()
	var p := _prop(Vector3(0, 0.4, -1.0))
	await _ticks(30)
	player.intent.interact_pressed = true
	await _ticks(3)
	assert_true(player.carry.holding() and player.carry.held == p, "E picks up the crate in front")
	await _ticks(30)
	assert_true(p.global_position.y > 2.0, "lifted over his head (%.2f)" % p.global_position.y)
	assert_eq(player.animator.aim_pose(), Carry.POSE, "carry pose on the upper body")
	player.intent.move = Vector3(1, 0, 0)
	await _ticks(30)
	player.intent.move = Vector3.ZERO
	assert_true(p.global_position.distance_to(player.global_position + Vector3.UP * 2.4) < 0.6, "follows him")
	player.intent.interact_pressed = true
	await _ticks(60)
	assert_true(not player.carry.holding(), "E puts it down")
	assert_true(p.global_position.y < 0.6, "on the ground (%.2f)" % p.global_position.y)
	_prop(Vector3(0, 0.4, 4.0))   # behind him and too far: nothing to pick
	player.teleport(Vector3(20, 0, 0), 0.0)
	await _ticks(3)
	assert_true(player.carry.find_prop() == null, "nothing in reach")
	scene.free()
	return true

func test_throw_hits_an_enemy() -> bool:
	var player := await _setup()
	_prop(Vector3(0, 0.6, -1.0), ThrowableProp.Kind.BARREL)
	var e := _shade(Vector3(0, 0, -8))
	await _ticks(30)
	player.intent.interact_pressed = true
	await _ticks(20)
	assert_true(player.carry.holding(), "barrel picked")
	var weapon_swings := [0]
	player.weapons.swung.connect(func(_m: MeleeMove, _s: int) -> void: weapon_swings[0] += 1)
	player.intent.fire_pressed = true
	var health := e.health.health
	for i in 120:
		await tree.physics_frame
		if e.health.health < health:
			break
	assert_true(not player.carry.holding(), "thrown")
	assert_true(e.health.health < health, "the barrel hurt the Shade (%.1f)" % e.health.health)
	assert_eq(weapon_swings[0], 0, "no punch with the throw")
	scene.free()
	return true

func test_aimed_throw_goes_to_the_crosshair() -> bool:
	var player := await _setup()
	var p := _prop(Vector3(0, 0.4, -1.0))
	var e := _shade(Vector3(6, 0, -10))   # off to the side: only an aimed throw reaches it
	await _ticks(30)
	player.intent.interact_pressed = true
	await _ticks(20)
	var health := e.health.health
	var eye := player.eye_position()
	player.intent.aim = true
	player.intent.aim_origin = eye
	player.intent.aim_direction = ((e.global_position + Vector3.UP * 1.1) - eye).normalized()
	await _ticks(2)
	player.intent.fire_pressed = true
	for i in 120:
		await tree.physics_frame
		if e.health.health < health:
			break
	player.intent.aim = false
	assert_true(e.health.health < health, "aimed throw hit (%.1f), prop at %s" % [e.health.health, p.global_position])
	scene.free()
	return true

func test_allies_and_self_not_hit() -> bool:
	var player := await _setup()
	var p := _prop(Vector3(0, 0.4, -1.0))
	await _ticks(30)
	player.intent.interact_pressed = true
	await _ticks(20)
	var h := player.health.health
	player.intent.fire_pressed = true
	await _ticks(90)
	assert_near(player.health.health, h, 0.01, "his own throw doesn't hurt him")
	assert_true(p.global_position.distance_to(player.global_position) > 3.0, "it flew away (%.1f m)" % p.global_position.distance_to(player.global_position))
	scene.free()
	return true
