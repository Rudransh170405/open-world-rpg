extends StoryCase
## The clock, the light of its hours, and the weather: what they do to the streets, the people and
## the cars, and that the story keeps its own time.

func after_all() -> void:
	Weather._publish(0.0, 0.0)

func test_no_hour_jumps() -> bool:
	var last := Daylight.at_hour(0.0)
	var worst := 0.0
	for i in range(1, 24 * 60):
		var d := Daylight.at_hour(i / 60.0)
		worst = maxf(worst, absf(d.energy - last.energy) + absf(d.lamps - last.lamps))
		if absf(d.yaw - last.yaw) > 2.0:   # the moon takes over from the sun
			assert_true(d.energy < 0.1 and last.energy < 0.1, "%d:%02d: they change places unseen (%.2f)" % [i / 60, i % 60, d.energy])
		last = d
	assert_true(worst < 0.06, "the light never jumps (%.3f a minute)" % worst)
	assert_true(Daylight.at_hour(7.0).yaw > 40.0 and Daylight.at_hour(18.5).yaw < -40.0, "up in the east, down in the west")
	assert_true(Daylight.at_hour(12.5).lamps == 0.0 and Daylight.at_hour(23.0).lamps == 1.0, "lamps at night")
	for h in 24:
		assert_true((Daylight.at_hour(h).tint as Color).get_luminance() > 0.4, "%d o'clock is readable" % h)
	return true

func test_story_holds_the_light() -> bool:
	await setup()
	var d := st.daylight
	d.set_mood("night", 0.01)
	await ticks(3)
	assert_true(d.held and d.lamps > 0.9 and d.hour >= 21.0, "night while it is held")
	var h := d.hour
	await ticks(20)
	assert_eq(d.hour, h, "and the clock waits")
	await ticks(80)
	assert_true(not d.held and d.mood == "night", "nobody holds it: the clock goes on from there")
	h = d.hour
	await ticks(30)
	assert_true(d.hour > h, "it goes")
	var day := st.profile.day
	d.hour = 23.9999
	await ticks(10)
	assert_eq(st.profile.day, day + 1, "past midnight it is the next day")
	st.save()
	var p := Profile.new()
	p.from_dict(st.profile.to_dict())
	assert_true(absf(p.hour - d.hour) < 0.1, "the hour is in the save file")
	assert_true(p.from_dict({"version": 1}) and p.hour == 9.0, "and an old file has one too")
	await done()
	return true

func test_a_mission_keeps_its_time() -> bool:
	await setup()
	var by := func(id: String) -> Dictionary: return StoryBook.main().filter(func(m: Dictionary) -> bool: return m.id == id)[0]
	st.daylight.go_to(23.0, 0.01)
	st._light_for(by.call("p02"))
	assert_eq(st.daylight.mood, "day", "the walk to the market is by day")
	st._light_for(by.call("m09"))
	assert_eq(st.daylight.mood, "night", "after Ward six it is night")
	st.weather.kind = &"storm"
	st.weather._left = 1000.0
	assert_eq(st.weather.wanted(), &"storm", "out of the story it comes as it comes")
	st.weather.quiet = true
	assert_eq(st.weather.wanted(), &"clear", "in it the weather is fair")
	st.stage.rain("on")
	assert_eq(st.weather.wanted(), &"rain", "unless the script says rain")
	st.stage.rain("off")
	assert_eq(st.weather.wanted(), &"clear", "and stops")
	await done()
	return true

func test_weather_turns_by_itself() -> bool:
	var w := Weather.new()
	w.set_process(false)
	tree.root.add_child(w)
	w.set_process(false)
	w.rng.seed = 5
	var seen := {}
	var rainy := 0
	var wettest := 0.0
	var dry_again := false
	for i in 6 * 3600:   # six hours of play, a look every second
		w._process(1.0)
		seen[w.kind] = true
		rainy += 1 if w.now.rain > 0.05 else 0
		wettest = maxf(wettest, w.wet)
		dry_again = dry_again or wettest > 0.9 and w.wet == 0.0
		if w.now.rain > 0.0 and w.now.cover < 0.55:
			assert_true(false, "rain out of a clear sky")
	print("METRIC rain %.0f %% of the time, seen %s" % [rainy / 216.0, seen.keys()])
	assert_true(seen.has(&"rain") and seen.has(&"clear") and seen.has(&"grey"), "all kinds come")
	assert_true(rainy > 6 * 3600 * 0.08 and rainy < 6 * 3600 * 0.45, "it rains sometimes, not always")
	assert_true(wettest > 0.9 and dry_again, "the streets get wet and dry again")
	w.wet = 1.0
	Weather._publish(1.0, 1.0)
	assert_true(VehiclePawn.grip() < 0.85 and VehiclePawn.grip() > 0.6, "a wet road is slippery, not ice")
	w.free()
	assert_eq(VehiclePawn.grip(), 1.0, "a dry one holds")
	return true

func _roof(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	scene.add_child(b)
	b.global_position = at

func test_no_rain_under_a_roof() -> bool:
	await setup()
	_roof(Vector3(40, 4, 40), Vector3(12, 0.3, 12))
	await ticks(2)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.global_position = Vector3(40, 1.7, 40)
	cam.make_current()
	var r := Rain.start(scene)
	await ticks(3)
	assert_true(r.over(Vector3(40, 0, 40)) > 3.9, "it knows the roof")
	assert_true(absf(r.over(Vector3(50, 0, 50))) < 0.1, "and the open ground beside it")
	assert_true(r.covered, "he stands dry")
	cam.global_position = Vector3(400, 1.7, 40)   # far away at once
	await ticks(25)
	assert_true(not r.covered and absf(r.over(Vector3(400, 0, 40))) < 0.1, "out in the open it falls on him")
	r.stop()
	await ticks(70)
	assert_true(not is_instance_valid(r), "and it ends")
	await done()
	return true

func test_people_mind_the_rain() -> bool:
	await setup()
	st.weather.set_process(false)   # by hand
	var with := pop.spawn_person("female_adult_01", Vector3(12, 0, 0), 0.0)
	var without := pop.spawn_person("male_adult_06", Vector3(16, 0, 0), 0.0)
	var a := with.get_node(^"Brain") as PedController
	var b := without.get_node(^"Brain") as PedController
	for q: PedController in [a, b]:
		q.umbrella = q == a
		q.dawdles = false
		q.habit = 0
		q.waypoints = PackedVector3Array([Vector3(12, 0, 90), Vector3(12, 0, 95)])
	await ticks(150)
	Weather._publish(0.5, 0.8)
	await ticks(60)
	var h := with.get_node_or_null(^"Umbrella") as Node3D
	assert_true(h != null, "she puts up her umbrella")
	if h != null:
		assert_true(h.global_basis.y.y > 0.95, "it stands upright")
		var over := h.global_position.y + 0.9 - with.global_position.y
		print("METRIC umbrella %.2f m over the ground" % over)
		assert_true(over > 1.75 and over < 2.4, "over her head")
	assert_eq(b._clip, "walk_fast_01", "he has none and hurries")
	Weather._publish(0.5, 0.0)
	await ticks(60)
	assert_true(with.get_node_or_null(^"Umbrella") == null, "she closes it afterwards")
	assert_true(pop.sheltered(Vector3(5, 0, 5)) == false, "no roof here")
	await done()
	return true

func test_the_ground_dries_as_it_was() -> bool:
	var world := (load("res://world/city/city_core.tscn") as PackedScene).instantiate()
	var t := world.get_node("Terrain3D") as Node3D
	var a: Resource = t.assets.get_texture_asset(5)
	var dry: Color = a.albedo_color
	assert_eq(Weather.WET_GROUND.size(), LandKit.SURFACES.size(), "every surface can get wet")
	var w := Weather.new()
	w.ground = t
	w._soak(1.0)
	assert_true((a.albedo_color as Color).r < dry.r * 0.7 and a.roughness < -0.2, "wet soil is darker and shines")
	w._soak(0.0)
	assert_true((a.albedo_color as Color).is_equal_approx(dry) and is_zero_approx(a.roughness), "and dries as it was")
	w.free()
	world.free()
	return true

func test_the_city_empties_at_night() -> bool:
	await setup()
	st.daylight.go_to(12.0, 0.01)
	st._own_time = 5.0
	st._time_goes_on(0.01)
	assert_eq(pop.share, 1.0, "noon: everybody")
	st.daylight.go_to(2.0, 0.01)
	st._time_goes_on(0.01)
	assert_true(pop.share < 0.6 and pop.room_for() > 10, "two at night: about half")
	await done()
	return true
