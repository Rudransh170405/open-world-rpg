extends TestCase
## M3 parkour on the jump key: climb a wall (two heights), vault a fence, jump down a ledge.
## Cover on the crouch key: low and tall walls, sliding along them, protection, leaving.
## The body ends where the move should leave it, and the model offset settles back to zero.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D

func _box(size: Vector3, centre: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = centre   # placed before it enters the world: no push on the pawn
	scene.add_child(b)

func _setup(at := Vector3.ZERO) -> CharacterPawn:
	await _ticks(1)
	scene = Node3D.new()
	tree.root.add_child(scene)
	_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0))
	var pawn: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(pawn)
	pawn.teleport(at, 0.0)
	await _ticks(20)
	return pawn

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Presses jump facing -Z and waits for the move to end. Returns the move kind (or &"").
func _jump(pawn: CharacterPawn) -> StringName:
	var kinds := []
	pawn.parkour.started.connect(func(k: StringName, _c: StringName) -> void: kinds.append(k), CONNECT_ONE_SHOT)
	pawn.intent.jump_pressed = true
	pawn.intent.jump_held = true
	await _ticks(2)
	pawn.intent.jump_held = false
	var guard := 0
	while pawn.parkour.active and guard < 600:
		await tree.physics_frame
		guard += 1
	await _ticks(30)
	return kinds[0] if not kinds.is_empty() else &""

func test_climb_wall() -> bool:
	var pawn := await _setup()
	_box(Vector3(4, 1.9, 3), Vector3(0, 0.95, -2.1))   # front face 0.6 m ahead, 1.9 m high
	await _ticks(3)
	assert_eq(pawn.parkour.probe(Vector3.FORWARD).get("clip"), &"Climbing To Top", "a 1.9 m wall: climb to top")
	assert_eq(await _jump(pawn), &"climb", "jump at the wall climbs it")
	assert_near(pawn.global_position.y, 1.9, 0.12, "he stands on top")
	assert_true(pawn.global_position.z < -0.8, "past the edge (z %.2f)" % pawn.global_position.z)
	assert_near(pawn.get_node("Model").position.y, 0.0, 0.01, "the model offset settles")
	assert_true(pawn.is_on_floor(), "on the floor up there")
	scene.free()
	return true

func test_climb_high_wall() -> bool:
	var pawn := await _setup()
	_box(Vector3(4, 2.8, 3), Vector3(0, 1.4, -2.1))
	await _ticks(3)
	assert_eq(pawn.parkour.probe(Vector3.FORWARD).get("clip"), &"Climbing", "a 2.8 m wall: the long climb")
	assert_eq(await _jump(pawn), &"climb", "climbs")
	assert_near(pawn.global_position.y, 2.8, 0.12, "on top")
	scene.free()
	return true

func test_vault_fence() -> bool:
	var pawn := await _setup()
	_box(Vector3(4, 1.0, 0.2), Vector3(0, 0.5, -0.8))   # a fence 1 m high, 0.2 m thick
	await _ticks(3)
	assert_eq(pawn.parkour.probe(Vector3.FORWARD).get("kind"), &"vault", "a thin fence: vault")
	assert_eq(await _jump(pawn), &"vault", "jump vaults it")
	assert_true(pawn.global_position.z < -1.1, "landed beyond the fence (z %.2f)" % pawn.global_position.z)
	assert_near(pawn.global_position.y, 0.0, 0.1, "on the ground")
	scene.free()
	return true

func test_jump_down() -> bool:
	var pawn := await _setup(Vector3(0, 1.5, 0))
	_box(Vector3(4, 1.5, 1.0), Vector3(0, 0.75, 0.1))   # a ledge 1.5 m high, edge 0.4 m ahead
	pawn.teleport(Vector3(0, 1.5, 0), 0.0)
	await _ticks(10)
	assert_eq(pawn.parkour.probe(Vector3.FORWARD).get("kind"), &"drop", "at the edge: jump down")
	assert_eq(await _jump(pawn), &"drop", "jumps down")
	assert_near(pawn.global_position.y, 0.0, 0.1, "on the ground below")
	scene.free()
	return true

func test_plain_jump_in_the_open() -> bool:
	var pawn := await _setup()
	assert_true(pawn.parkour.probe(Vector3.FORWARD).is_empty(), "nothing to climb")
	pawn.intent.jump_pressed = true
	pawn.intent.jump_held = true
	await _ticks(6)
	assert_true(pawn.global_position.y > 0.1, "a normal jump")
	scene.free()
	return true

func _hold(pawn: CharacterPawn, n: int, move := Vector3.ZERO) -> void:
	for i in n:
		pawn.intent.move = move
		await tree.physics_frame

func test_low_cover() -> bool:
	var pawn := await _setup()
	_box(Vector3(6, 1.1, 0.4), Vector3(0, 0.55, -1.0))   # a low wall, face 0.8 m ahead
	await _ticks(3)
	pawn.intent.crouch_pressed = true
	await _ticks(3)
	assert_true(pawn.cover.active and pawn.cover.low, "Z at a low wall: low cover")
	assert_true(pawn.motor.crouched, "crouched behind it")
	assert_near(pawn.global_position.z, -0.8 + Cover.GAP, 0.08, "up against the wall")
	# moving forward into the wall slides nowhere; sideways slides along it, still facing it
	var z := pawn.global_position.z
	await _hold(pawn, 40, Vector3(1, 0, -0.5).normalized())
	assert_true(pawn.global_position.x > 0.5, "slides along the wall (x %.2f)" % pawn.global_position.x)
	assert_near(pawn.global_position.z, z, 0.08, "stays on the wall")
	assert_near(pawn.rotation.y, 0.0, 0.15, "keeps facing the wall")
	# a hit from over the wall is mostly stopped, one from behind is not
	var src := Node3D.new()
	scene.add_child(src)
	src.global_position = pawn.global_position + Vector3(0, 1, -4)
	var e := DamageEvent.make(40.0, DamageEvent.Type.MELEE, src, pawn.global_position + Vector3.UP)
	assert_near(pawn.health.apply_damage(e), 40.0 * Cover.COVER_FACTOR, 0.01, "the wall takes most of a hit from its side")
	src.global_position = pawn.global_position + Vector3(0, 1, 4)
	e = DamageEvent.make(10.0, DamageEvent.Type.MELEE, src, pawn.global_position + Vector3.UP)
	assert_near(pawn.health.apply_damage(e), 10.0, 0.01, "not from behind")
	# Z again: he stands up out of cover
	var started := []
	pawn.animator.action_started.connect(func(c: StringName) -> void: started.append(c))
	pawn.intent.crouch_pressed = true
	await _ticks(3)
	assert_true(not pawn.cover.active and not pawn.motor.crouched, "Z leaves cover standing")
	assert_true(Cover.STAND_UP in started, "with Cover To Stand")
	scene.free()
	return true

func test_tall_cover_and_pull_away() -> bool:
	var pawn := await _setup()
	_box(Vector3(6, 3.0, 0.4), Vector3(0, 1.5, -1.0))
	await _ticks(3)
	pawn.intent.crouch_pressed = true
	await _ticks(3)
	assert_true(pawn.cover.active and not pawn.cover.low, "a tall wall: standing cover")
	assert_true(not pawn.motor.crouched, "standing")
	await _hold(pawn, 5, Vector3(0, 0, 1))
	assert_true(not pawn.cover.active, "pulling away leaves cover")
	scene.free()
	return true

func test_crouch_in_the_open() -> bool:
	var pawn := await _setup()
	pawn.intent.crouch_pressed = true
	await _ticks(3)
	assert_true(pawn.motor.crouched and not pawn.cover.active, "no wall: a plain crouch")
	scene.free()
	return true
