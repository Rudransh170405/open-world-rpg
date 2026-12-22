extends TestCase
## Traffic in the real city: it moves, keeps its lane, stops for lights and people, and can be taken.

const GAME := preload("res://main.tscn")

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _game(at: Vector3) -> Node:
	var g := GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await _ticks(5)
	g.player.teleport(at)
	await _ticks(90)
	return g

func test_way_is_smooth() -> bool:
	var t := Traffic.new()
	for row: Array in [[Vector2i(3, 3), Vector2i(4, 3)], [Vector2i(4, 5), Vector2i(4, 4)]]:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c := Traffic.Car.new()
			c.from = row[0]
			c.to = row[1]
			c.after = c.to + d
			if c.after == c.from:
				continue
			var end: Array = Traffic._on_way(c, Traffic._long(c))
			c.turning = true
			var a: Array = Traffic._on_way(c, 0.0)
			assert_true((end[0] as Vector3).distance_to(a[0]) < 0.01, "lane meets turn")
			var b: Array = Traffic._on_way(c, Traffic._long(c))
			c.from = c.to
			c.to = c.after
			c.turning = false
			var n: Array = Traffic._on_way(c, 0.0)
			assert_true((b[0] as Vector3).distance_to(n[0]) < 0.01 and (b[1] as Vector3).dot(n[1]) > 0.999, "turn meets the next lane")
	t.free()
	for i in 40:   # never green for both streets
		Signals.clock = i * 0.9
		assert_true(not (Signals.state(3, 4, true) != Signals.RED and Signals.state(3, 4, false) != Signals.RED), "one street at a time")
	return true

func test_it_flows() -> bool:
	var g := await _game(Vector3(10, 0.1, 40))
	var t: Traffic = g.traffic
	assert_true(t.cars.size() >= 8, "cars about (%d)" % t.cars.size())
	g.player.health.invulnerable = true
	var rolled := {}
	var stuck := {}
	var worst := 0.0
	var close := INF
	var was := {}
	for i in 60 * 40:
		await tree.physics_frame
		for c in t.cars:
			var id := c.get_instance_id()
			var p := c.pawn.global_position
			if was.has(id):
				var step: float = p.distance_to(was[id])
				rolled[id] = float(rolled.get(id, 0.0)) + step
				assert_true(step < 0.5, "no jumps (%.2f m)" % step) if step >= 0.5 else null
			was[id] = p
			stuck[id] = 0.0 if c.v > 0.3 else float(stuck.get(id, 0.0)) + 1.0 / 60.0
			worst = maxf(worst, stuck[id])
			for o in t.cars:
				if o != c:
					close = minf(close, o.pawn.global_position.distance_to(p))
	var far := 0
	for id: int in rolled:
		far += 1 if rolled[id] > 60.0 else 0
	assert_true(far >= 8, "%d of %d cars drove more than 60 m in 40 s" % [far, rolled.size()])
	assert_true(worst < 34.0, "nobody stands longer than a red light (%.1f s)" % worst)
	assert_true(close > 2.4, "they don't drive through each other (%.2f m)" % close)
	g.free()
	return true

## The player stands in the lane: the car stops for him, then he takes it.
func test_stops_and_is_taken() -> bool:
	var g := await _game(Vector3(10, 0.1, 40))
	var t: Traffic = g.traffic
	t.max_cars = 0
	for c in t.cars:
		c.pawn.free()
	t.cars.clear()
	g.population.max_peds = 0
	for p in g.population.peds:
		p.queue_free()
	var c := Traffic.Car.new()
	c.from = Vector2i(5, 5)
	c.to = Vector2i(6, 5)
	c.s = 20.0
	t._add(c)
	var ahead: Vector3 = Traffic._on_way(c, 50.0)[0]
	g.player.teleport(ahead + Vector3.UP * 0.1)
	await _ticks(60 * 5)
	var d: float = c.pawn.global_position.distance_to(g.player.global_position)
	assert_true(c.v < 0.1 and d > 2.5 and d < 9.0, "it waits in front of him (%.1f m, %.1f m/s)" % [d, c.v])
	assert_eq(g.player.health.fraction(), 1.0, "unhurt")
	g.player.teleport((c.pawn.get_node(^"ExitDriver") as Node3D).global_position)
	await _ticks(3)
	assert_true(g.controller.try_enter_vehicle(), "he gets in")
	await _ticks(5)
	assert_eq(t.cars.size(), 0, "no longer traffic")
	assert_true(not c.pawn.freeze and g.car_park.own.has(c.pawn), "a real car, his now")
	c.pawn.intent.throttle = 1.0
	assert_eq(g.population.peds.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion()).size(), 1, "the driver is in the street")
	g.free()
	return true

## A car standing in the lane is gone round.
func test_goes_round() -> bool:
	var g := await _game(Vector3(10, 0.1, 40))
	var t: Traffic = g.traffic
	t.max_cars = 0
	g.population.max_peds = 0
	for c in t.cars:
		c.pawn.free()
	t.cars.clear()
	for p in g.population.peds:
		p.queue_free()
	var c := Traffic.Car.new()
	c.from = Vector2i(5, 5)
	c.to = Vector2i(6, 5)
	c.s = 5.0
	t._add(c)
	var wreck := CarModel.make(&"hatch")
	var at: Vector3 = Traffic._on_way(c, 32.0)[0]
	wreck.transform = Transform3D(c.pawn.basis, at + Vector3.UP * CarModel.GROUND)
	g.world.get_node("Actors").add_child(wreck)
	var gone := false
	for i in 60 * 14:
		await tree.physics_frame
		gone = gone or c.turning or c.s > 45.0
	assert_true(gone, "past the wreck (s %.1f, gap %.1f)" % [c.s, c.gap])
	assert_true(wreck.global_position.distance_to(at) < 1.0, "without pushing it")
	g.free()
	return true
