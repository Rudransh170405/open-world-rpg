extends StoryCase
## Lock-on, presses that wait for the running blow, walking slowly.

var c: PlayerController

func _ready_player() -> void:
	await setup()
	c = PlayerController.new()
	scene.add_child(c)
	c.possess(player)
	await ticks(2)

func _foe(at: Vector3) -> CharacterPawn:
	var f := Shades.body(scene, at, PI)
	f.faction = &"shade"
	f.add_to_group(&"enemies")
	return f

func test_locks_and_stays() -> bool:
	await _ready_player()
	player.rotation.y = 0.0
	var a := _foe(player.global_position + Vector3(0, 0, -4))
	var b := _foe(player.global_position + Vector3(2.5, 0, -2))
	var dummy := Shades.body(scene, player.global_position + Vector3(0.4, 0, -1.5), PI)   # like the ones in the gym
	dummy.remove_from_group(&"enemies")
	dummy.set_physics_process(false)
	await ticks(10)
	c.toggle_lock()
	assert_true(c.lock.target == a, "takes the one straight ahead")
	dummy.free()
	Input.action_press("move_left")
	await ticks(40)
	assert_true(player.motor.strafing, "steps round him")
	assert_true((-player.global_basis.z).dot(c.lock.dir()) > 0.97, "and faces him")
	Input.action_release("move_left")
	player.intent.fire_pressed = true
	await ticks(2)
	assert_true(player.weapons.swing_target == a, "the blow goes to him, though the other is nearer")
	await ticks(60)
	assert_true(a.health.health < a.health.max_health, "and lands")
	c.lock._pause = 0.0
	c.lock.look(-0.3, 0.01)
	assert_true(c.lock.target == b, "a flick to the right takes the one on the right")
	b.health.apply_damage(DamageEvent.make(999.0, DamageEvent.Type.EXPLOSION))
	await ticks(2)
	assert_true(c.lock.target == a, "when he falls, the next one")
	a.free()
	await ticks(3)
	assert_true(not c.lock.on(), "nobody left")
	await done()
	return true

func test_presses_wait_and_bystanders_are_left_alone() -> bool:
	await _ready_player()
	player.rotation.y = 0.0
	var passer := pop.spawn_at(player.global_position + Vector3(0, 0, -1.0))
	(passer.get_node(^"Brain") as Node).set_physics_process(false)
	passer.pinned = true
	var foe := _foe(player.global_position + Vector3(0.5, 0, -1.7))
	await ticks(10)
	var blows := [0]
	player.weapons.swung.connect(func(_m: MeleeMove, _i: int) -> void: blows[0] += 1)
	player.intent.fire_pressed = true
	await ticks(2)
	assert_true(player.weapons.swing_target == foe, "the enemy, not the passer-by")
	while player.weapons._cooldown > 0.15 or player.weapons.is_swinging():
		await ticks(1)
	player.intent.fire_pressed = true   # a little too early
	await ticks(25)
	assert_eq(blows[0], 2, "an early press is not lost")
	await done()
	return true

func test_walks_slowly() -> bool:
	await _ready_player()
	Input.action_press("move_forward")
	Input.action_press("walk")
	await ticks(60)
	Input.action_release("walk")
	assert_true(absf(player.motor.horizontal_speed() - PlayerController.WALK_PACE) < 0.1, "walks at %.1f" % player.motor.horizontal_speed())
	c.walking = false
	await ticks(60)
	assert_true(player.motor.horizontal_speed() > 4.0, "jogs again")
	Input.action_release("move_forward")
	await done()
	return true
