extends TestCase
## The Rift Eye (step 2e-6): V blinks ahead, B swaps places with the enemy (or prop) he faces,
## holding N slows time; each spends the rift meter, which refills.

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

func _end(p: CharacterPawn) -> void:
	p.rift.reset()
	Engine.time_scale = 1.0
	scene.free()

func test_blink_goes_ahead_and_stops_at_walls() -> bool:
	var p := await _setup()
	p.intent.rift_blink = true
	await _ticks(2)
	assert_near(p.global_position.z, -Rift.BLINK_RANGE, 0.6, "blinked 14 m ahead (z %.1f)" % p.global_position.z)
	assert_near(p.global_position.y, 0.0, 0.3, "on the ground")
	assert_near(p.rift.value, Rift.MAX - Rift.BLINK_COST, 1.0, "cost the meter (%.1f)" % p.rift.value)
	# a wall 6 m ahead: stops short of it
	p.rift.value = Rift.MAX
	p.teleport(Vector3(0, 0, 0), 0.0)
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 6, 1)
	cs.shape = box
	w.add_child(cs)
	w.position = Vector3(0, 3, -6)
	scene.add_child(w)
	await _ticks(3)
	p.intent.rift_blink = true
	await _ticks(2)
	assert_true(p.global_position.z > -6.0 and p.global_position.z < -4.0, "stopped short of the wall (z %.1f)" % p.global_position.z)
	_end(p)
	return true

func test_blink_follows_the_steering() -> bool:
	var p := await _setup()
	p.intent.move = Vector3(1, 0, 0)
	p.intent.rift_blink = true
	await _ticks(2)
	assert_near(p.global_position.x, Rift.BLINK_RANGE, 0.8, "blinked sideways (x %.1f)" % p.global_position.x)
	_end(p)
	return true

func test_swap_with_the_enemy_ahead() -> bool:
	var p := await _setup()
	var near := _shade(Vector3(1, 0, -10))
	var behind := _shade(Vector3(0, 0, 8))
	await _ticks(5)
	p.intent.rift_swap = true
	await _ticks(2)
	assert_true(p.global_position.distance_to(Vector3(1, 0, -10)) < 1.0, "he stands where the enemy stood (%s)" % p.global_position)
	assert_true(near.global_position.distance_to(Vector3(0, 0, 0)) < 1.0, "the enemy stands where he stood")
	assert_near(behind.global_position.z, 8.0, 0.2, "the one behind is untouched")
	assert_near(p.rift.value, Rift.MAX - Rift.SWAP_COST, 1.0, "cost the meter")
	_end(p)
	return true

func test_swap_with_a_prop_and_nothing_ahead() -> bool:
	var p := await _setup()
	p.intent.rift_swap = true
	await _ticks(3)
	assert_near(p.rift.value, Rift.MAX, 0.01, "nothing ahead: no swap, no cost")
	var crate := ThrowableProp.new()
	scene.add_child(crate)
	crate.global_position = Vector3(0, 0.5, -9)
	await _ticks(10)
	p.intent.rift_swap = true
	await _ticks(2)
	assert_true(p.global_position.z < -7.0, "he is where the crate was (z %.1f)" % p.global_position.z)
	assert_true(crate.global_position.z > -2.0, "the crate is where he stood (z %.1f)" % crate.global_position.z)
	_end(p)
	return true

func test_time_slow_drains_and_refills() -> bool:
	var p := await _setup()
	p.intent.rift_slow = true
	await _ticks(5)
	assert_true(p.rift.slowing, "slowing")
	assert_near(Engine.time_scale, Rift.SLOW_SCALE, 0.01, "time slowed")
	var v := p.rift.value
	await _ticks(30)
	assert_true(p.rift.value < v, "it drains")
	p.intent.rift_slow = false
	await _ticks(3)
	assert_true(not p.rift.slowing and absf(Engine.time_scale - 1.0) < 0.01, "back to normal")
	var low := p.rift.value
	await _ticks(180)
	assert_true(p.rift.value > low, "it refills")
	_end(p)
	return true

func test_no_meter_no_rift() -> bool:
	var p := await _setup()
	p.rift.value = 10.0
	p.intent.rift_blink = true
	await _ticks(3)
	assert_true(p.global_position.distance_to(Vector3.ZERO) < 1.0, "too little meter: no blink")
	p.intent.rift_slow = true
	await _ticks(3)
	assert_true(not p.rift.slowing, "below the slow's start: no slow")
	p.intent.rift_slow = false
	_end(p)
	return true

func test_rift_sounds_exist() -> bool:
	for s in ["rift_blink", "rift_swap", "rift_slow_on", "rift_slow_off"]:
		assert_true(Sfx.stream(s) != null, s + " sound")
	return true

## Hold Caps Lock (Rift mode): left click blinks, right click swaps; no attack or aim then.
func test_rift_mode_mouse_clicks() -> bool:
	var p := await _setup()
	var e := _shade(Vector3(0, 0, -10))
	await _ticks(5)
	var pc := PlayerController.new()
	scene.add_child(pc)
	pc.possess(p)
	var view := Node3D.new()
	scene.add_child(view)
	pc.view = view
	Input.action_press("rift_slow")
	await _ticks(2)
	var lmb := InputEventMouseButton.new()
	lmb.button_index = MOUSE_BUTTON_LEFT
	lmb.pressed = true
	Input.parse_input_event(lmb)
	Input.action_press("fire")
	await _ticks(3)
	Input.action_release("fire")
	lmb.pressed = false
	Input.parse_input_event(lmb)
	assert_true(p.global_position.z < -8.0, "left click in Rift mode blinks (z %.1f)" % p.global_position.z)
	assert_true(not p.weapons.is_swinging(), "and does not punch")
	p.teleport(Vector3.ZERO, 0.0)
	e.teleport(Vector3(0, 0, -10), 0.0)
	p.rift.value = Rift.MAX
	await _ticks(5)
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	Input.parse_input_event(rmb)
	Input.action_press("aim")
	await _ticks(3)
	Input.action_release("aim")
	rmb.pressed = false
	Input.parse_input_event(rmb)
	assert_true(p.global_position.z < -8.0, "right click in Rift mode swaps with the enemy ahead (z %.1f)" % p.global_position.z)
	Input.action_release("rift_slow")
	await _ticks(3)
	pc.free()
	_end(p)
	return true
