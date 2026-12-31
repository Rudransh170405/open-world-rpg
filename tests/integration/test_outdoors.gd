extends TestCase
## Out in the country: he rides, jumps a fence, whistles; boats float, run aground and let him out;
## a course is timed and paid once.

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

func test_a_horse() -> bool:
	await _game()
	await _at(&"farm_b", Vector3(18, 0, 2))
	var mine: Array = o._horses()
	assert_true(mine.size() >= 2, "horses in the pen (%d)" % mine.size())
	if mine.is_empty():
		g.free()
		return false
	var h: Animal = mine[0]
	p.teleport(h.global_position + h.global_basis.x * 1.1 + Vector3.UP * 0.05)
	h.hold(3.0)
	await _wait(8)
	if not await _go(&"horse"):
		g.free()
		return false
	h = st.pastimes.now.horse
	await _wait(90)
	assert_true(absf(p.global_position.y + Venues.SEAT - h.saddle_at().y) < 0.12, "he sits in the saddle")
	assert_true(not st.busy(), "the game goes on round a rider")
	var fence: float = Outdoors.place(&"farm_b").at(Vector3(40, 0, 2)).x   # out of the pen, over the rails
	g.rig.yaw = -PI * 0.5
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var fastest := 0.0
	var highest := 0.0
	for i in 420:
		await tree.physics_frame
		fastest = maxf(fastest, h.pace())
		highest = maxf(highest, h.global_position.y - g.country.ground(h.global_position))
		if h.global_position.x > fence - 3.2 and h.global_position.x < fence and not h.airborne():
			Input.action_press("jump")
			await tree.process_frame
			Input.action_release("jump")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	assert_true(fastest > 11.0, "it gallops (%.1f m/s)" % fastest)
	assert_true(highest > 0.9 and h.global_position.x > fence + 3.0, "and jumps the fence (%.2f m)" % highest)
	st.pastimes.activity._asked = true
	for i in 300:
		await tree.physics_frame
		if not st.pastimes.active():
			break
	assert_true(not st.pastimes.active() and not p.pinned and not p.has_meta(&"riding"), "he is off again")
	assert_true(absf(p.global_position.y - g.country.ground(p.global_position)) < 0.4, "on his feet")
	assert_true(st.profile.country.has("horse"), "the horse is his")
	p.teleport(h.global_position + Vector3(160, 0, 40))   # far away he whistles, and it comes
	p.global_position.y = g.country.ground(p.global_position) + 0.1
	g.streamer.prime()
	await _wait(40)
	o.whistle()
	var d := INF
	for i in 1200:
		await tree.physics_frame
		d = h.global_position.distance_to(p.global_position)
		if d < 4.0:
			break
	assert_true(d < 4.0, "it comes when he whistles (%.1f m)" % d)
	g.free()
	return true

func test_boats() -> bool:
	await _game()
	for r: Array in [[&"camp", Vector3(-71, 0, 5.6), &"row"], [&"harbour", Vector3(57.5, 0.1, -7.0), &"motor"]]:
		await _at(r[0], r[1])
		if not await _go(&"boat"):
			continue
		await _wait(120)
		var b: Boat = st.pastimes.activity.boat
		assert_eq(b.kind, r[2], "the right boat")
		assert_true(p.global_position.distance_to(b.global_position) < 1.2, "he sits in the boat")
		var from := b.global_position
		Input.action_press("move_forward")
		await _wait(240)
		assert_true(b.global_position.distance_to(from) > (5.0 if b.kind == &"row" else 20.0), "it goes (%.0f m)" % b.global_position.distance_to(from))
		assert_true(absf(b.global_position.y - Land.WATER) < 0.01, "on the water")
		b.global_position = from   # into the shore: it runs aground
		b.rotation.y += PI if b.kind == &"row" else 0.0
		b.speed = 0.0
		if b.kind == &"row":
			await _wait(900)
			assert_true(Water.depth(b.terrain, b.global_position) > 0.2, "it doesn't go over land")
		Input.action_release("move_forward")
		st.pastimes.activity._asked = true
		for i in 500:
			await tree.physics_frame
			if not st.pastimes.active():
				break
		assert_true(not st.pastimes.active() and not p.pinned, "he gets out")
		await _wait(60)
		assert_true(p.motor.swimming() or p.is_on_floor() or p.motor.state == CharacterMotor.State.GROUNDED, "he stands or swims")
	g.free()
	return true

func test_a_course() -> bool:
	await _game()
	var s: Vector2 = Course.ALL[&"farm"].start
	p.teleport(Vector3(s.x, g.country.ground(Vector3(s.x, 0, s.y)) + 0.1, s.y))
	g.streamer.prime()
	await _wait(60)
	var h: Animal = Animal.make(&"horse", g.country)
	g.country.wildlife.add_child(h)
	h.global_position = p.global_position + Vector3(1.1, 0, 0)
	o.take(h)
	st.pastimes.begin({pos = p.global_position, yaw = 0.0, text = "", do = &"horse", horse = h})
	await _wait(150)
	assert_true(o.course.here(&"horse") != "", "it can be begun from the saddle")
	o.course.begin(&"horse")
	assert_eq(o.course.gates.size(), 10, "ten gates")
	for round_ in 2:
		if o.course.id == &"":
			o.course.begin(&"horse")
		for k in 60 * 80:
			await tree.physics_frame
			if o.course.id == &"":
				break
			var to: Vector3 = o.course.gates[o.course.n] - h.global_position
			g.rig.yaw = atan2(-to.x, -to.z)
			Input.action_press("move_forward")
			Input.action_press("sprint")
			if h.pace() < 4.0 and k % 20 == 0:
				Input.action_press("jump")
				await tree.process_frame
				Input.action_release("jump")
		Input.action_release("move_forward")
		Input.action_release("sprint")
		if round_ == 0:
			assert_true(st.profile.country.get("medals", {}).get("farm", 0) > 0, "a medal (%s)" % str(st.profile.country))
			assert_eq(st.profile.money, 100 + [0, 10, 30, 70][st.profile.country.medals.farm], "paid for each medal")
			st.profile.money = 0
			st.profile.country.medals.farm = 3
			h.global_position = Vector3(s.x, g.country.ground(Vector3(s.x, 0, s.y)), s.y)
			await _wait(5)
	assert_eq(st.profile.money, 0, "but only once")
	assert_true(o.course._flags.is_empty() and o.course.id == &"", "the flags are gone")
	g.free()
	return true
