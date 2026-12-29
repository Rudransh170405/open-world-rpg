extends TestCase
## The city's venues: laid out on their blocks, baked into the cells, and staffed: the right
## people at the right spots, seated ones on their seats, joggers running laps.

func _city() -> Node:
	var main = load("res://main.tscn").instantiate()
	main.world_name = "city"
	tree.root.add_child(main)
	return main

func test_layout() -> bool:
	var kinds := {}
	for v in Venues.all():
		kinds[v.kind] = true
		assert_true(v.spots.size() >= 4, "%s has people (%d spots)" % [v.kind, v.spots.size()])
		for s in v.spots:
			assert_true(absf(s.pos.x - v.origin.x) <= v.half.x and absf(s.pos.z - v.origin.z) <= v.half.y, "%s spot on its ground" % v.kind)
			assert_true(not CityLayout.on_road(s.pos.x, s.pos.z), "%s spot off the road" % v.kind)
			for c: String in s.clips:
				if not c.contains("/"):
					assert_true(PedAnimator.LIB.has_animation("m_" + c) or PedAnimator.LIB.has_animation("f_" + c), "clip " + c)
			for b in v.buildings:   # nobody stands inside a wall
				var d: Vector3 = (s.pos - b.centre).abs()
				assert_true(d.x > b.size.x * 0.5 or d.z > b.size.z * 0.5 or b.centre.y - b.size.y * 0.5 > s.pos.y + 2.0, "%s: %s not in a wall" % [v.kind, s.clips[0]])
		for b in v.buildings:
			assert_true(absf(b.centre.x - v.origin.x) + b.size.x * 0.5 <= v.half.x + 0.1, "%s wall inside its lot" % v.kind)
	for k in [&"park", &"hospital", &"school", &"cafe", &"police", &"site"]:
		assert_true(kinds.has(k), "the city has a %s" % k)
	return true

## Every other lot: the fixed places stand, both ways of asking (with walls for the builder, without
## at run time) give the same people and cars, nobody in a wall or on the road, story corners free.
func test_lots() -> bool:
	var plain := CityLots.lots()
	Venues.baking = true
	var full := CityLots.lots()
	Venues.baking = false
	assert_eq(plain.size(), full.size(), "as many lots")
	var kinds := {}
	var fixed := {}
	for i in full.size():
		var l := full[i] as CityLots
		kinds[l.kind] = int(kinds.get(l.kind, 0)) + 1
		if CityLots.FIXED.has(l.lot):
			fixed[l.lot] = true
			assert_eq(l.kind, CityLots.FIXED[l.lot], "fixed place")
		assert_eq(plain[i].spots, l.spots, "%s %s: the same people" % [l.kind, l.lot])
		assert_eq(plain[i].cars, l.cars, "%s %s: the same cars" % [l.kind, l.lot])
		for s in l.spots:
			assert_true(not CityLayout.on_road(s.pos.x, s.pos.z), "%s spot off the road" % l.kind)
			for c: String in s.clips:
				assert_true(PedAnimator.LIB.has_animation("m_" + c) or PedAnimator.LIB.has_animation("f_" + c), "clip " + c)
			for b in l.buildings:
				var d: Vector3 = (s.pos - b.centre).abs()
				assert_true(d.x > b.size.x * 0.5 or d.z > b.size.z * 0.5 or b.centre.y - b.size.y * 0.5 > s.pos.y + 2.0, "%s %s: %s not in a wall" % [l.kind, l.lot, s.clips[0]])
		for k in l.cars:
			for b in l.buildings:
				var d: Vector3 = (k.pos - b.centre).abs()
				assert_true(d.x > b.size.x * 0.5 + 0.9 or d.z > b.size.z * 0.5 + 0.9, "%s %s: car not in a wall" % [l.kind, l.lot])
		if l.kind != &"street":   # the pavement stays free
			for sh in l.shapes + l.buildings:
				if sh.get("solid", true):
					for a: float in [absf(sh.centre.x - l.lot.x * 128.0) + (sh.size.x * 0.5 if sh.get("type", &"box") == &"box" else 0.0),
							absf(sh.centre.z - l.lot.y * 128.0) + (sh.size.z * 0.5 if sh.get("type", &"box") == &"box" else 0.0)]:
						assert_true(a < 51.6, "%s %s keeps off the pavement (%.1f)" % [l.kind, l.lot, a])
	print("METRIC lots: %s" % kinds)
	assert_eq(fixed.size(), CityLots.FIXED.size(), "no fixed place under a venue: %s" % [CityLots.FIXED.keys().filter(func(k) -> bool: return not fixed.has(k))])
	assert_true(kinds.size() >= 22, "many kinds of places (%d)" % kinds.size())
	return true

## Who walks up to a shop or a desk finds somebody behind it, even with his eyes on it all the way.
func test_somebody_keeps_the_shop() -> bool:
	var main := _city()
	var pm: PopulationManager = main.population
	for i in 300:
		await tree.physics_frame
	var here: Vector3 = main.player.global_position
	var rooms: Array = []
	for v in CityLots.everywhere():
		for s in v.spots:
			if s.get("keeper", false) and s.pos.distance_to(here) > 150.0:
				rooms.append([v.kind, s])
	for k: StringName in [&"police", &"shops", &"cinema", &"library"]:
		var s: Dictionary = rooms.filter(func(r: Array) -> bool: return r[0] == k)[0][1]
		var out := Vector3.FORWARD.rotated(Vector3.UP, s.yaw)
		main.player.teleport(s.pos + out * 45.0 + Vector3.UP * 0.1, s.yaw + PI)
		main.rig.yaw = s.yaw + PI
		main.streamer.prime()
		var there := false
		for i in 900:   # no longer than he needs to walk there
			await tree.physics_frame
			there = there or pm.peds.any(func(p: CharacterPawn) -> bool: return is_instance_valid(p) and p.global_position.distance_to(s.pos) < 0.3)
			if there:
				break
		assert_true(there, "%s: somebody stands behind the counter" % k)
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()
	return true

func test_people_do_their_jobs() -> bool:
	var main := _city()
	var pm: PopulationManager = main.population
	for i in 360:
		await tree.physics_frame
	var roles := {}
	var runner: CharacterPawn = null
	var busy := 0
	for p in pm.peds:
		if not is_instance_valid(p) or not p.has_node("Brain"):
			continue
		var b := p.get_node("Brain") as PedController
		if b == null or b.spot.is_empty():
			continue
		busy += 1
		roles[b.spot.venue] = int(roles.get(b.spot.venue, 0)) + 1
		if not b.laps.is_empty():
			runner = p
			continue
		assert_true(p.global_position.distance_to(b.spot.pos) < 0.05, "%s stays at the spot (%.2f m)" % [b.spot.venue, p.global_position.distance_to(b.spot.pos)])
	print("METRIC at venues near the spawn: %d of %d people %s" % [busy, pm.peds.size(), roles])
	assert_true(busy >= 15, "people at the venues (%d)" % busy)
	assert_true(roles.has(&"park"), "the park beside the spawn is alive")
	assert_true(pm.peds.size() <= pm.max_peds, "within the crowd cap")
	if runner != null:
		var from := runner.global_position
		for i in 120:
			await tree.physics_frame
			if not is_instance_valid(runner):   # he ran out of the crowd's reach
				break
		assert_true(not is_instance_valid(runner) or runner.global_position.distance_to(from) > 2.5, "the jogger runs")
	# trouble in the park: the seated get up and run
	var seated: CharacterPawn = null
	for p in pm.peds:
		var b := p.get_node_or_null("Brain") as PedController
		if b != null and not b.spot.is_empty() and String(b.spot.clips[0]).begins_with("sit"):
			seated = p
	if seated != null:
		var at := seated.global_position
		(seated.get_node("Brain") as PedController).scare(at + Vector3(1, 0, 1), 5.0)
		for i in 150:
			await tree.physics_frame
		assert_true(seated.global_position.distance_to(at) > 3.0, "gets up and runs (%.1f m)" % seated.global_position.distance_to(at))
	# the player walks to the school: people there, although every place was taken in the park
	var school := Venues.named(&"school")
	main.player.teleport(school.at(Vector3(0, 0.1, 60)), 0.0)
	var there := 0
	for i in 40:
		for k in 30:
			await tree.physics_frame
		there = pm.peds.filter(func(p) -> bool: return is_instance_valid(p) and p.get_node_or_null("Brain") is PedController and (p.get_node("Brain") as PedController).spot.get("venue", &"") == &"school").size()
		if there >= 5:
			break
	assert_true(there >= 5, "the school fills when he comes (%d)" % there)
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()
	return true
