extends TestCase
## The city crowd: pedestrians walk between sidewalk points, run from trouble, look different,
## become enemies when the player hurts them, and fight back.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D
var player: CharacterPawn
var pop: PopulationManager

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _setup() -> void:
	await _ticks(1)
	scene = Node3D.new()
	tree.root.add_child(scene)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD_STATIC
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	fs.shape = box
	fs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	scene.add_child(floor_body)
	player = CHARACTER.instantiate()
	player.add_to_group(&"player")
	scene.add_child(player)
	player.faction = &"player"
	player.teleport(Vector3(0, 0, 30), 0.0)
	pop = PopulationManager.new()
	pop.player = player
	pop.actors = scene
	scene.add_child(pop)
	await _ticks(10)

func _hit(ped: CharacterPawn, amount := 5.0) -> void:
	ped.health.apply_damage(DamageEvent.make(amount, DamageEvent.Type.MELEE, player, ped.global_position + Vector3.UP, Vector3.ZERO))

func test_ped_walks_and_varies() -> bool:
	await _setup()
	var a := pop.spawn_at(Vector3(0, 0, 0))
	var b := pop.spawn_at(Vector3(5, 0, 0))
	var pts := PackedVector3Array([Vector3(30, 0, 0), Vector3(-30, 0, 0), Vector3(0, 0, -30)])
	for p in [a, b]:
		(p.get_node("Brain") as PedController).points = func() -> PackedVector3Array: return pts
	await _ticks(60)
	var start := a.global_position
	for i in 12:
		await _ticks(30)
		if a.global_position.distance_to(start) > 4.0:
			break
	assert_true(a.global_position.distance_to(start) > 4.0, "the pedestrian walks (%.1f m)" % a.global_position.distance_to(start))
	var ca := _shirt(a)
	var cb := _shirt(b)
	assert_true(a.scale != b.scale or ca != cb, "pedestrians don't look identical")
	scene.queue_free()
	return true

func _shirt(p: Node) -> Color:
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).to_lower().contains("top"):
			var m := mi.get_surface_override_material(0) as BaseMaterial3D
			return m.albedo_color if m != null else Color.BLACK
	return Color.BLACK

func test_hit_ped_becomes_enemy() -> bool:
	await _setup()
	var ped := pop.spawn_at(Vector3(0, 0, 24))
	var bystander := pop.spawn_at(Vector3(6, 0, 24))
	await _ticks(20)
	assert_true(not ped.is_in_group(&"enemies"), "starts as a bystander")
	_hit(ped)
	await _ticks(5)
	assert_true(ped.is_in_group(&"enemies"), "hit by the player: now an enemy")
	assert_true(ped.get_node("Brain") is EnemyController, "with an enemy brain")
	assert_eq(pop.hostile, 1, "counted")
	var bb := bystander.get_node("Brain") as PedController
	assert_eq(bb.state, PedController.State.FLEE, "the bystander runs")
	assert_true(not bystander.is_in_group(&"enemies"), "bystander stays civilian")
	var start := player.health.health
	await _ticks(300)
	assert_true(ped.global_position.distance_to(player.global_position) < 6.0, "the new enemy comes for the player")
	scene.queue_free()
	return true

func test_not_hostile_from_a_non_player_hit() -> bool:
	await _setup()
	var ped := pop.spawn_at(Vector3(0, 0, 10))
	await _ticks(5)
	ped.health.apply_damage(DamageEvent.make(5.0, DamageEvent.Type.FALL, null))
	await _ticks(3)
	assert_true(not ped.is_in_group(&"enemies"), "a fall doesn't turn it hostile")
	scene.queue_free()
	return true

func test_city_fills_with_pedestrians() -> bool:
	var main = load("res://main.tscn").instantiate()
	main.world_name = "city"
	tree.root.add_child(main)
	var pm: PopulationManager = main.population as PopulationManager
	assert_true(pm != null, "the city has a population")
	var worst := 0.0
	for i in 900:
		await tree.physics_frame
	for q in pm.peds:
		if is_instance_valid(q):
			worst = minf(worst, q.global_position.y)
	var pts := pm.points()
	var ring := 0
	for q in pts:
		var dd := Vector2(q.x - pm.player.global_position.x, q.z - pm.player.global_position.z).length()
		if dd > PopulationManager.SPAWN_MIN and dd < PopulationManager.SPAWN_MAX:
			ring += 1
	print("METRIC points=%d ring=%d cells=%d player=%s" % [pts.size(), ring, pm.streamer.loaded_cells().size(), pm.player.global_position])
	var alive: int = pm.peds.filter(func(p): return is_instance_valid(p)).size()
	print("METRIC peds after 15 s: %d (max %d)" % [alive, pm.max_peds])
	assert_true(alive >= 25 and alive <= pm.max_peds, "the crowd fills to the cap (%d)" % alive)
	var moving := 0
	for p in pm.peds:
		if is_instance_valid(p) and (p.get_node("Brain") as PedController).state == PedController.State.WALK:
			moving += 1
	assert_true(worst > -4.0, "none left in the void (lowest y %.1f)" % worst)
	assert_true(moving >= 5, "many are walking (%d)" % moving)
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()
	return true
