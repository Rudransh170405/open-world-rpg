extends TestCase
## Flight (step 2e-3): H (or jumping again in the air) takes off, the move flies (up and down
## included), Space rises, Z sinks, sprint boosts; H again drops him into a hero landing, and
## flying into the ground touches down the same way.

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
	box.size = Vector3(400, 1, 400)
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

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _base_state(p: CharacterPawn) -> StringName:
	var pb := p.animator.get("parameters/base/playback") as AnimationNodeStateMachinePlayback
	return pb.get_current_node() if pb != null else &""

func _take_off(p: CharacterPawn) -> void:
	p.intent.fly_pressed = true
	await _ticks(60)

func test_take_off_and_hover() -> bool:
	var p := await _setup()
	assert_true(CharacterAnimator.has_clip(&"FlyHover") and CharacterAnimator.has_clip(&"FlyCruise"), "flight clips")
	await _take_off(p)
	assert_true(p.motor.flying(), "H takes off")
	var y := p.global_position.y
	assert_true(y > 3.0, "up in the air (%.1f m)" % y)
	await _ticks(60)
	assert_near(p.global_position.y, y, 1.0, "hovers, no falling (%.1f -> %.1f)" % [y, p.global_position.y])
	assert_eq(_base_state(p), &"Fly", "fly animation state")
	scene.free()
	return true

func test_fly_climb_sink_and_boost() -> bool:
	var p := await _setup()
	await _take_off(p)
	var y := p.global_position.y
	p.intent.jump_held = true
	await _ticks(60)
	p.intent.jump_held = false
	assert_true(p.global_position.y > y + 5.0, "Space rises (%.1f -> %.1f)" % [y, p.global_position.y])
	y = p.global_position.y
	p.intent.fly_down = true
	await _ticks(60)
	p.intent.fly_down = false
	assert_true(p.global_position.y < y - 3.0, "Z sinks")
	p.intent.move = Vector3(0, 0, -1)
	await _ticks(90)
	var v := p.velocity.length()
	assert_near(v, CharacterMotor.FLY_SPEED, 1.5, "cruise speed (%.1f)" % v)
	p.intent.sprint = true
	await _ticks(90)
	v = p.velocity.length()
	assert_true(v > CharacterMotor.FLY_BOOST - 3.0, "boost (%.1f)" % v)
	p.intent.move = Vector3(0, 0.6, -0.8)   # the camera looking up: he climbs along it
	y = p.global_position.y
	await _ticks(30)
	assert_true(p.global_position.y > y + 5.0, "flies where the camera looks, up included")
	p.intent.sprint = false
	p.intent.move = Vector3.ZERO
	scene.free()
	return true

func test_drop_and_hero_landing() -> bool:
	var p := await _setup()
	await _take_off(p)
	p.intent.jump_held = true
	await _ticks(90)
	p.intent.jump_held = false
	var h := p.health.health
	p.intent.fly_pressed = true
	await _ticks(2)
	assert_true(not p.motor.flying(), "H again drops")
	var landed_clip := &""
	for i in 300:
		await tree.physics_frame
		if p.animator.action == CharacterAnimator.FLY_LAND:
			landed_clip = p.animator.action
			break
	assert_eq(landed_clip, CharacterAnimator.FLY_LAND, "hero landing")
	assert_eq(p.motor.state, CharacterMotor.State.GROUNDED, "on the ground")
	assert_near(p.health.health, h, 0.01, "no damage from the drop")
	scene.free()
	return true

func test_fly_into_the_ground_touches_down() -> bool:
	var p := await _setup()
	await _take_off(p)
	p.intent.fly_down = true
	var down := false
	for i in 240:
		await tree.physics_frame
		if not p.motor.flying():
			down = true
			break
	p.intent.fly_down = false
	assert_true(down, "touched down")
	assert_eq(p.animator.action, CharacterAnimator.FLY_LAND, "lands on one knee")
	scene.free()
	return true

func test_jump_again_in_the_air_takes_off() -> bool:
	var p := await _setup()
	p.intent.jump_pressed = true
	p.intent.jump_held = true
	await _ticks(15)
	assert_true(not p.motor.flying(), "a jump is a jump")
	p.intent.jump_pressed = true
	await _ticks(3)
	p.intent.jump_held = false
	assert_true(p.motor.flying(), "jump again in the air: flying")
	scene.free()
	return true

func test_hero_landing_knocks_enemies_back() -> bool:
	var p := await _setup()
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	e.teleport(Vector3(2.5, 0, 0), 0.0)
	await _take_off(p)
	p.intent.jump_held = true
	await _ticks(120)
	p.intent.jump_held = false
	var h := e.health.health
	p.intent.fly_pressed = true
	for i in 300:
		await tree.physics_frame
		if p.motor.state == CharacterMotor.State.GROUNDED:
			break
	await _ticks(5)
	assert_true(e.health.health < h, "slammed down next to him (%.1f)" % e.health.health)
	scene.free()
	return true

func test_powers_work_in_the_air() -> bool:
	var p := await _setup()
	await _take_off(p)
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	e.teleport(Vector3(0, 0, -12), PI)
	await _ticks(5)
	var h := e.health.health
	p.intent.cast_pressed = true
	await _ticks(90)
	assert_true(p.motor.flying(), "still flying")
	assert_true(e.health.health < h, "Q fireball from the air hit (%.1f)" % e.health.health)
	scene.free()
	return true
