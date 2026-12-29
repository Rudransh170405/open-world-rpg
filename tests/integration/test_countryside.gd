extends TestCase
## The country round the city with the game running: the ground carries him and the cars, trunks are
## solid, water is swum in, animals graze and run, cars drive the roads, the map takes a mark.

const GAME := preload("res://main.tscn")

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _game(at: Vector3) -> Node:
	var g := GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await _ticks(3)
	g.player.health.invulnerable = true
	await _bring(g, at)
	return g

func _bring(g: Node, at: Vector3) -> void:
	g.player.teleport(Vector3(at.x, maxf(g.country.ground(at), Land.WATER - 1.0) + at.y + 0.1, at.z))
	g.streamer.prime()
	await _ticks(20)

func _off(g: Node) -> float:
	return g.player.global_position.y - g.country.ground(g.player.global_position)

func test_he_stands_everywhere() -> bool:
	var g := await _game(Vector3(-385, 0, 1126))
	for k: StringName in Land.PLACES:
		var p := Land.place(k)
		await _bring(g, Vector3(p.x + 3.0, 0.4, p.y + Land.PLACES[k][1].y - 4.0))
		await _ticks(30)
		assert_true(absf(_off(g)) < 0.9, "%s carries him (%.2f m off the ground)" % [k, _off(g)])
	for id: StringName in [&"village", &"old_harbour", &"beach", &"farm", &"lake", &"viewpoint"]:
		var p := Places.pos(id)
		assert_true(absf(p.y - g.country.ground(p)) < 1.0, "%s lies on the ground (%.2f)" % [id, p.y - g.country.ground(p)])
	g.free()
	return true

func test_trunks_are_solid() -> bool:
	var g := await _game(Vector3(-900, 0, -1700))
	var at := Vector3.INF
	var o := Vector3.ZERO
	for c: Vector2i in g.streamer.loaded_cells():
		var cell: Cell = g.streamer.cell_node(c)
		for k: Vector2i in cell.trunks:
			var t: PackedFloat32Array = cell.trunks[k]
			for i in range(0, t.size(), 4):
				if t[i + 3] > 0.1:
					at = WorldGrid.cell_origin(c) + Vector3(t[i], t[i + 1], t[i + 2])
		if at != Vector3.INF:
			break
	assert_true(at != Vector3.INF, "a wood has trunks")
	if at != Vector3.INF:
		await _bring(g, at + Vector3(2.5, 0.3, 0))
		await _ticks(15)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(2.0, 1.2, 0), at + Vector3(0, 1.2, 0), Layers.WORLD_DYNAMIC)
		assert_true(not g.player.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "the trunk is solid")
		o = at
	assert_true(g.country._bodies.size() <= 25, "only those near him")
	g.free()
	return o != Vector3.ZERO

func test_he_swims_and_climbs_out() -> bool:
	var g := await _game(Vector3(-1760, 1.0, 700))
	await _ticks(120)
	var p: CharacterPawn = g.player
	assert_true(p.motor.swimming(), "deep water: he swims")
	assert_true(p.global_position.y > Land.WATER - 1.7 and p.global_position.y < Land.WATER - 0.9, "head above it (%.2f)" % (p.global_position.y - Land.WATER))
	var from := p.global_position
	for i in 120:
		p.intent.move = Vector3(1, 0, 0)
		p.motor.tick(1.0 / 60.0, p.intent)
	assert_true(p.global_position.x - from.x > 2.5, "he gets on (%.1f m)" % (p.global_position.x - from.x))
	# the quay of the old harbour, from the water
	await _bring(g, Vector3(1462 + 40.3, 0, 64))
	await _ticks(60)
	assert_true(p.motor.swimming(), "in the harbour too")
	var out := p.motor.way_out(Vector3(-1, 0, 0))
	assert_true(out != Vector3.INF, "the quay is within reach")
	if out != Vector3.INF:
		var it := PawnIntent.new()
		it.move = Vector3(-1, 0, 0)
		it.jump_pressed = true
		p.motor.tick(1.0 / 60.0, it)
		it.jump_pressed = false
		it.move = Vector3.ZERO
		for i in 90:
			p.motor.tick(1.0 / 60.0, it)
		assert_true(not p.motor.swimming() and p.global_position.y > Land.WATER, "he stands on it (%.2f)" % p.global_position.y)
	g.free()
	return true

func test_a_car_sinks_and_he_gets_out() -> bool:
	var g := await _game(Vector3(-1760, 1.0, 700))
	var car := CarModel.make(&"sedan")
	g.world.get_node("Actors").add_child(car)
	car.global_position = Vector3(-1756, Land.WATER + 1.0, 700)
	g.player.teleport(car.global_position + Vector3(2.0, 0, 0))
	await _ticks(2)
	assert_true(g.controller.try_enter_vehicle(), "he gets in")
	await _ticks(150)
	assert_true(g.controller.vehicle == null and g.player.motor.swimming(), "the car went down, he swims")
	g.free()
	return true

func test_animals_live_there() -> bool:
	var g := await _game(Vector3(-385 + 6.5, 0, 1100 + 2))
	await _ticks(60)
	var w: Wildlife = g.country.wildlife
	var cows := w.herd.filter(func(a: Animal) -> bool: return a.kind == &"cow")
	assert_true(cows.size() >= 3, "cows in the pen (%d)" % cows.size())
	assert_true(w.herd.size() <= Wildlife.MAX, "never too many")
	if cows.is_empty():
		g.free()
		return false
	var c: Animal = cows[0]
	assert_true(absf(c.global_position.y - g.country.ground(c.global_position)) < 0.05, "it stands on the ground")
	g.player.teleport(c.global_position + c.global_basis.x * 1.3 + Vector3.UP * 0.1)
	await _ticks(5)
	var o := w.offers()
	assert_true(not o.is_empty() and String(o[0].text).begins_with("stroke"), "it lets itself be stroked")
	c.health.apply_damage(DamageEvent.make(30.0, DamageEvent.Type.MELEE, g.player, c.global_position))
	assert_true(c.state == Animal.State.FLEE, "hurt, it runs")
	await _ticks(120)
	assert_true(absf(c.global_position.x - c.home.x) <= c.roam + 0.1 and absf(c.global_position.z - c.home.z) <= c.roam + 0.1, "but not through the fence")
	c.health.apply_damage(DamageEvent.make(9999.0, DamageEvent.Type.BULLET, g.player, c.global_position))
	assert_true(c.state == Animal.State.DEAD, "and it can be killed")
	# a deer in the open runs from him; a bull does not
	await _bring(g, Vector3(1500, 0, -700))
	var here: Vector3 = g.player.global_position
	var deer := w.add(&"deer", here + Vector3(10, 0, 0))
	await _ticks(180)
	var d := deer.global_position.distance_to(g.player.global_position)
	assert_true(d > 18.0, "the deer is gone (%.0f m)" % d)
	g.player.health.invulnerable = false
	var bull := w.add(&"bull", here + Vector3(6, 0, 0), 12.0)
	var full: float = g.player.health.health
	await _ticks(240)
	assert_true(bull.state == Animal.State.ATTACK or g.player.health.health < full, "the bull comes at him")
	assert_true(g.player.health.health < full, "and hits (%.0f left)" % g.player.health.health)
	g.free()
	return true

func test_cars_on_the_country_roads() -> bool:
	var g := await _game(Vector3(80, 0.2, 1300))
	var t: LandTraffic = g.land_traffic
	await _ticks(60)
	assert_true(t.cars.size() >= 4, "cars about (%d)" % t.cars.size())
	var was := {}
	for c in t.cars:
		was[c.pawn] = c.pawn.global_position
	var steep := 0.0
	var jump := 0.0
	var off := 0.0
	var last := {}
	for i in 600:
		await _ticks(1)
		for c in t.cars:
			var p := c.pawn.global_position
			if last.has(c.pawn):
				jump = maxf(jump, p.distance_to(last[c.pawn]))
			last[c.pawn] = p
			steep = maxf(steep, absf(c.pawn.global_basis.z.y))
			var gap: float = absf(p.y - CarModel.GROUND - g.country.ground(p))
			if not (absf(p.x + 1240.0) < 90.0 and absf(p.z - 2220.0) < 60.0):   # the bridge
				off = maxf(off, gap)
	assert_true(jump < 0.8, "no car jumps (%.2f m in a tick)" % jump)
	assert_true(steep < 0.25, "no cliff in the road (%.2f)" % steep)
	assert_true(off < 0.8, "wheels on the road (%.2f m off)" % off)
	var far := 0.0
	for p: Variant in was:
		if is_instance_valid(p):
			far = maxf(far, (p as Node3D).global_position.distance_to(was[p]))
	assert_true(far > 70.0, "they get somewhere (%.0f m)" % far)
	g.free()
	return true

func test_roads_all_join() -> bool:
	var t := LandTraffic.new()
	t._ready()
	for id in LandTraffic.ROADS:
		if id != &"loop":
			var n := Land.line(id).size()
			for end: int in [0, n - 1]:
				var j := LandTraffic.joins(id).any(func(x: Array) -> bool: return x[0] == end)
				assert_true(j or end == 0 and LandTraffic.RINGS.has(id), "%s goes on at %d" % [id, end])
	for id in LandTraffic.ROADS:   # drive every road for a long way, both directions
		for step: int in [1, -1]:
			var c := LandTraffic.LandCar.new()
			c.road = id
			c.k = Land.line(id).size() / 2
			c.step = step
			c.way = PackedVector3Array([t._lane(id, c.k, step)])
			var worst := 0.0
			for i in 900:
				t._extend(c)
				if c.way.size() < 3:
					break
				var a := c.way[1] - c.way[0]
				var b := c.way[2] - c.way[1]
				worst = maxf(worst, absf(rad_to_deg(a.angle_to(b))))
				c.way.remove_at(0)
			assert_true(worst < 40.0, "%s %d: no kink (%.0f deg)" % [id, step, worst])
	t.free()
	return true

func test_the_map_takes_a_mark() -> bool:
	var g := await _game(Vector3(-385, 0, 1126))
	var m: WorldMap = g.map
	m.toggle()
	assert_true(m.open and InputContexts.is_active(InputContexts.Context.MENU), "K opens it")
	await _ticks(2)
	m.zoom(3.0, m._page.size * 0.5)
	var w := Vector2(500, -900)
	assert_true(m.to_world(m.to_page(w)).distance_to(w) < 0.5, "there and back")
	m.mark(w)
	assert_true(g.story.hud.waypoint.distance_to(Vector3(500, g.country.ground(Vector3(500, 0, -900)), -900)) < 1.0, "his mark lies on the ground")
	m.mark(w)
	assert_true(g.story.hud.waypoint == Vector3.INF, "and can be taken away")
	m.toggle()
	assert_true(not m.open and InputContexts.is_active(InputContexts.Context.ON_FOOT), "and closes")
	g.free()
	return true

func test_he_catches_a_fish() -> bool:
	var g := await _game(Vector3(-1420, 0, 646))
	var spots := PastimePlaces.all().filter(func(e: Dictionary) -> bool: return e.do == &"fish")
	assert_true(spots.size() >= 2, "places to fish (%d)" % spots.size())
	var p: Pastimes = g.story.pastimes
	for e: Dictionary in spots.slice(0, 1):
		await _bring(g, e.pos)
		p.begin(e)
		await _ticks(90)
		assert_true(p.active(), "he has a rod")
		p._strike()
		await _ticks(100)
		assert_eq(p._i, 2, "the float lies on the water")
		p._k = 100.0
		await _ticks(3)
		assert_eq(p._i, 3, "it bites")
		p._strike()
		assert_true(p.count == 1, "caught")
		await _ticks(30)
		p.quit()
	g.free()
	return true
