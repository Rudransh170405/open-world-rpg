extends TestCase
## M3 parkour on the jump key: climb a wall (two heights), vault a fence, jump down a ledge.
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
