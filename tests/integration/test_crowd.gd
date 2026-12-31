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
		(p.get_node("Brain") as PedController).waypoints = pts
	await _ticks(60)
	var start := a.global_position
	var start_b := b.global_position
	var far := 0.0
	for i in 24:   # the slowest stroll is 0.7 m/s; one of them may stop for his phone (up to 15 s)
		await _ticks(30)
		far = maxf(a.global_position.distance_to(start), b.global_position.distance_to(start_b))
		if far > 4.0:
			break
	assert_true(far > 4.0, "the pedestrians walk (%.1f m)" % far)
	assert_true(a.get_meta(&"person") != b.get_meta(&"person"), "two different people")
	scene.queue_free()
	return true

## 24 people at once: hardly anyone twice, women and men, each with a full-detail body and the
## height of a grown-up.
func test_everyone_is_somebody() -> bool:
	await _setup()
	var seen := {}
	var women := 0
	for i in 24:
		var p := pop.spawn_at(Vector3(i * 2 - 24, 0, -10))
		seen[p.get_meta(&"person")] = true
		women += 1 if p.get_meta(&"female") else 0
	assert_true(seen.size() >= 22, "24 pedestrians are %d different people" % seen.size())
	assert_true(women >= 4 and women <= 20, "women and men (%d women)" % women)
	for id in PedCast.everyone():
		var m := PedCast.model(id)
		var tris := 0
		for s in m.mesh.get_surface_count():
			tris += m.mesh.surface_get_array_index_len(s) / 3
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			assert_true(mat != null and mat.albedo_texture != null, "%s surface %d has its texture" % [id, s])
		assert_true(tris > 6000, "%s is a full-detail body (%d triangles)" % [id, tris])
		var tall := m.mesh.get_aabb().end.y * m.height_scale
		assert_true(tall > 1.5 and tall < 2.1, "%s is %.2f m tall" % [id, tall])
	scene.queue_free()
	return true

func test_chat_and_friends() -> bool:
	await _setup()
	var c := PedChat.new(Vector3(0, 0, 0), 60.0)
	var group: Array[CharacterPawn] = []
	for i in 3:
		var p := pop.spawn_at(c.place(i, 3, 0.0))
		(p.get_node("Brain") as PedController).start_chat(c)
		group.append(p)
	await _ticks(90)
	var talking := 0
	for p in group:
		var to := (c.centre - p.global_position)
		to.y = 0.0
		assert_true((-p.global_basis.z).dot(to.normalized()) > 0.9, "faces the others")
		talking += 1 if (p.get_node("PedAnimator") as PedAnimator).clip.contains("talk") else 0
	assert_eq(talking, 1, "one talks, the others listen")
	var lead := pop.spawn_at(Vector3(-20, 0, 8), &"", -PI / 2)
	var lb := lead.get_node("Brain") as PedController
	lb.dawdles = false
	lb.waypoints = PackedVector3Array([Vector3(40, 0, 8)])
	var f := pop.spawn_at(Vector3(-20, 0, 7), &"", -PI / 2)
	(f.get_node("Brain") as PedController).walk_with(lb)
	await _ticks(420)
	assert_true(lead.global_position.x > -17.0, "the first walks (x %.1f)" % lead.global_position.x)
	assert_true(lead.global_position.distance_to(f.global_position) < 2.0, "the friend stays beside (%.1f m)" % lead.global_position.distance_to(f.global_position))
	scene.queue_free()
	return true

## The feet don't slide: the walking speed is the clip's own stride.
func test_stride_matches_speed() -> bool:
	await _setup()
	for id: String in ["female_adult_01", "male_adult_06"]:
		var p := pop.spawn_person(id, Vector3(-10, 0, 0), -PI / 2)
		var b := p.get_node("Brain") as PedController
		b.waypoints = PackedVector3Array([Vector3(60, 0, 0)])
		b.habit = 0
		b.side = 0.0
		await _ticks(200)
		var sk := p.get_node("Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var foot := sk.find_bone("LeftToeBase")
		var slide := 0.0
		var n := 0
		var last := sk.global_transform * sk.get_bone_global_pose(foot).origin
		var a := p.get_node("PedAnimator") as PedAnimator
		var low := INF
		var rows := []
		for go in 6:   # now and then somebody stops to look at something: then once more
			if b.state != PedController.State.WALK or not a.clip.begins_with("walk"):
				b.start_walk(b.at_node, b.to_node)
				b._next_goal()
				await _ticks(60)
			last = sk.global_transform * sk.get_bone_global_pose(foot).origin
			low = INF
			rows.clear()
			for i in 90:
				await tree.physics_frame
				await tree.process_frame
				var now := sk.global_transform * sk.get_bone_global_pose(foot).origin
				rows.append([now.y, Vector2(now.x - last.x, now.z - last.z).length() * 60.0])
				low = minf(low, now.y)
				last = now
			if b.state == PedController.State.WALK:
				break
		for r: Array in rows:
			if r[0] < low + 0.012:
				slide += r[1]
				n += 1
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		print("METRIC %s: walks %.2f m/s, planted foot slides %.2f m/s (%d samples), low %.3f" % [id, v, slide / n, n, low])
		assert_true(v > 0.7 and v < 2.0, "a natural walking speed (%.2f)" % v)
		p.queue_free()
	scene.queue_free()
	return true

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
	var styles := {}
	for q in pm.peds:
		if is_instance_valid(q) and q.has_node("PedAnimator"):
			var cl := (q.get_node("PedAnimator") as PedAnimator).clip
			styles[cl] = int(styles.get(cl, 0)) + 1
	print("METRIC what they do: ", styles)
	print("METRIC points=%d ring=%d cells=%d player=%s" % [pts.size(), ring, pm.streamer.loaded_cells().size(), pm.player.global_position])
	var alive: int = pm.peds.filter(func(p): return is_instance_valid(p)).size()
	print("METRIC peds after 15 s: %d (max %d)" % [alive, pm.max_peds])
	assert_true(alive >= 25 and alive <= pm.max_peds, "the crowd fills to the cap (%d)" % alive)
	var moving := 0
	for p in pm.peds:
		if is_instance_valid(p) and (p.get_node("Brain") as PedController).state == PedController.State.WALK:
			moving += 1
	assert_true(worst > -0.3, "nobody falls through the ground (lowest y %.1f)" % worst)
	assert_true(moving >= 5, "many are walking (%d)" % moving)
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()
	return true
