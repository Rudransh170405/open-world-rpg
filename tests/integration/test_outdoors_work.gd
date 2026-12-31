extends TestCase
## Out in the country: the farm and the camp, stones on the water, photographs, Marthe's tins.

const GAME := preload("res://main.tscn")

var g: Node
var st: Story
var o: Outdoors
var p: CharacterPawn

func _wait(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _game() -> void:
	g = GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await _wait(5)
	st = g.story
	o = st.pastimes.outdoors
	p = g.player
	g.population.max_peds = 0
	p.health.invulnerable = true
	st.profile.money = 100
	st.profile.country = {}

func _at(k: StringName, q: Vector3) -> void:
	p.teleport(Outdoors.place(k).at(q) + Vector3.UP * 0.1)
	g.streamer.prime()
	await _wait(75)

## Begins the nearest thing of this kind, and waits until he is at it.
func _go(kind: StringName) -> bool:
	var f := (o.offers() + PastimePlaces.all()).filter(func(e: Dictionary) -> bool: return e.do == kind and e.pos.distance_to(p.global_position) < 5.0)
	assert_true(not f.is_empty(), "he can: %s (he %s, animals %s)" % [kind, p.global_position, g.country.wildlife.herd.map(func(a: Animal) -> Array: return [a.kind, a.state, a.global_position])])
	if f.is_empty():
		return false
	f.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_to(p.global_position) < b.pos.distance_to(p.global_position))
	st.pastimes.begin(f[0])
	for i in 400:
		await tree.physics_frame
		if st.pastimes.phase == &"do":
			break
	assert_eq(st.pastimes.phase, &"do", "he is at it: %s" % kind)
	return st.pastimes.phase == &"do"

func test_farm_and_camp() -> bool:
	await _game()
	for r: Array in [[&"farm_a", Vector3(-19.5, 0, -1.6), &"chop", 5], [&"farm_a", Vector3(5.3, 0, 12), &"hay", 2], [&"farm_a", Vector3(3.6, 0, -17.4), &"milk", 14]]:
		await _at(r[0], r[1])
		if not await _go(r[2]):
			continue
		var had: int = st.profile.money
		for i in 60 * 25:
			st.pastimes.activity.press()
			await tree.physics_frame
			if st.pastimes.count >= int(r[3]):
				break
		assert_true(st.pastimes.count >= int(r[3]), "%s: done %d" % [r[2], st.pastimes.count])
		if r[2] != &"hay":
			assert_true(st.profile.money > had, "%s is paid" % r[2])
		else:
			assert_true(g.country.wildlife.herd.any(func(a: Animal) -> bool: return a.state == Animal.State.COME), "the cows come for it")
		st.pastimes.quit()
		assert_true(st.pastimes.activity == null and not p.pinned, "he can go")
	await _at(&"camp", Vector3(1.9, 0, 3.0))
	if await _go(&"roast"):
		p.health.health = 40.0
		await _wait(60 * 11)
		st.pastimes.hit()
		await _wait(60 * 6)
		assert_true(p.health.health > 60.0 and not st.pastimes.active(), "a good sausage helps (%.0f)" % p.health.health)
	st.daylight.release(0.01)
	st.daylight.running = true
	await _at(&"camp", Vector3(-4.6, 0, 9.0))
	st.daylight.hour = 23.0
	if await _go(&"sleep_out"):
		var day: int = st.profile.day
		for i in 60 * 40:
			await tree.physics_frame
			if not st.pastimes.active():
				break
		assert_true(st.daylight.hour > 6.0 and st.daylight.hour < 9.0, "he sleeps until the morning (%.1f)" % st.daylight.hour)
		assert_true(not st.pastimes.active() and st.profile.day == day + 1, "a day later")
		assert_true((p.get_node(^"Model") as Node3D).transform.basis.y.y > 0.9 * (p.get_node(^"Model") as Node3D).transform.basis.get_scale().y, "and stands up")
	g.free()
	return true

func test_stones_pictures_and_tins() -> bool:
	await _game()
	await _at(&"camp", Vector3(-31, 0, 19))
	p.teleport(o._stones()[0].pos)
	await _wait(5)
	if await _go(&"skip"):
		for i in 400:   # at the best moment
			await tree.physics_frame
			if sin(st.pastimes.activity.t * Skipping.SWING) > 0.985:
				st.pastimes.hit()
				break
		await _wait(420)
		assert_true(int(st.profile.country.get("hops", 0)) >= 5, "the stone jumps (%s)" % str(st.profile.country.get("hops")))
		st.pastimes.quit()
	var deer: Animal = g.country.wildlife.add(&"deer", p.global_position + Vector3(14, 0, 0))
	deer.hold(10.0)
	st.pastimes.begin({pos = p.global_position, yaw = 0.0, text = "", do = &"photo", animal_ = deer, quiet = true})
	var had: int = st.profile.money
	await _wait(260)
	assert_true(int(o.album.book().get("deer", 0)) in [1, 2, 3], "the deer is in the album")
	assert_true(st.profile.money > had and not st.pastimes.active(), "and paid")
	assert_eq(Album.stars(&"deer", 5.0), 3, "near")
	assert_eq(Album.stars(&"deer", 30.0), 1, "far")
	for n in Outdoors.TINS.size():
		var t: Array = Outdoors.TINS[n]
		p.teleport(Outdoors.place(t[0]).at(t[1] + Vector3(0, 0, 1.6)) + Vector3.UP * 0.1)
		g.streamer.prime()
		await _wait(70)
		var f := o.offers().filter(func(e: Dictionary) -> bool: return e.do == &"tin")
		assert_eq(f.size(), 1, "a tin at %s" % t[0])
		if f.is_empty():
			break
		assert_true(Footing.room(p, f[0].pos + Vector3.UP * 0.05), "there is room to kneel at %s" % t[0])
		if not await _go(&"tin"):
			break
		for i in 60 * 12:
			await tree.physics_frame
			if not st.pastimes.active():
				break
		assert_eq(int(st.profile.country.tins), n + 1, "found at %s" % t[0])
	assert_true(st.profile.money >= Outdoors.PRIZE, "the last one has money in it")
	var copy := Profile.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(st.profile.to_dict())))
	assert_eq(int(copy.country.tins), 7, "all of it is kept")
	g.free()
	return true
