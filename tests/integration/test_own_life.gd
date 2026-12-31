extends TestCase
## His own life in the city: clothes, the flat and what he does in it, his cars, and the women who
## ring him up, wait for him, visit him, and have eyes.

const GAME := preload("res://main.tscn")

var g: Node
var st: Story
var life: OwnLife
var p: CharacterPawn

func _wait(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _game(home := true) -> void:
	g = GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await _wait(5)
	st = g.story
	life = st.own_life
	p = g.player
	g.population.max_peds = 0
	p.health.invulnerable = true
	st.profile.money = 2000
	st.profile.life = {}
	st.profile.changed.emit()
	if home:
		p.teleport(Flat.ORIGIN + Vector3(0.6, 0.1, -1.0))
		await _wait(20)

func _do(kind: StringName) -> bool:
	var f := life.at_home().filter(func(e: Dictionary) -> bool: return e.do == kind)
	assert_eq(f.size(), 1, "it can be done at home: %s" % kind)
	if f.is_empty():
		return false
	st.pastimes.begin(f[0])
	return await _at_it(kind)

func _at_it(kind: StringName) -> bool:
	for i in 700:
		await tree.physics_frame
		if st.pastimes.phase == &"do":
			break
	assert_eq(st.pastimes.phase, &"do", "he is at it: %s" % kind)
	return st.pastimes.phase == &"do"

func _until(what: Callable, n := 900) -> bool:
	for i in n:
		if what.call():
			return true
		await tree.physics_frame
	return false

func _item(menu: String, starts: String) -> Dictionary:
	return PastimePlaces.menus()[menu].things.filter(func(t: Dictionary) -> bool: return t.fx.begins_with(starts))[0]

func test_every_piece_exists() -> bool:
	for m: String in PastimePlaces.menus():
		for t: Dictionary in PastimePlaces.menus()[m].things:
			var what: String = t.fx.get_slice(",", 0)
			if t.how == &"wear":
				assert_true(Look.has(StringName(what.get_slice(":", 0)), StringName(what.get_slice(":", 1))), "%s sells something he can put on: %s" % [m, what])
			elif t.how == &"own":
				assert_true(what in FlatThings.BIG or what in FlatThings.SMALL or what in ["kite", "dance"] or FlatThings.PAINTS.has(StringName(what.trim_prefix("paint_"))), "%s sells something that is seen in the flat: %s" % [m, what])
	return true

func test_clothes() -> bool:
	await _game()
	var shirt := _item("TAILOR", "top:white")
	assert_true(life.wants(shirt), "he hasn't got it yet")
	st.pastimes._buy({pos = p.global_position, yaw = 0.0, menu = "TAILOR"}, shirt)
	assert_eq(life.worn(&"top"), &"white", "he puts it on")
	assert_eq(st.profile.money, 2000 - shirt.price, "and pays")
	assert_true(not life.wants(shirt), "nobody sells it to him twice")
	st.pastimes._next = {}
	if await _do(&"dress"):
		st.pastimes.activity.change(1)
		await _until(func() -> bool: return life.worn(&"top") != &"white", 200)
		assert_eq(life.worn(&"top"), &"own", "the old one again, out of the wardrobe")
		st.pastimes.hit()
		assert_true(await _until(func() -> bool: return not st.pastimes.active(), 200), "done")
	st.pastimes._buy({pos = p.global_position, yaw = 0.0, menu = "BARBER"}, _item("BARBER", "cut:short"))
	assert_eq(life.worn(&"cut"), &"short", "a haircut")
	st.profile.day += OwnLife.GROWS_BACK
	await _wait(10)
	assert_eq(life.worn(&"cut"), &"own", "hair grows")
	# kept in the save
	var q := Profile.new()
	q.from_dict(JSON.parse_string(JSON.stringify(st.profile.to_dict())))
	assert_true(q.life.closet.has("top:white"), "saved")
	g.free()
	return true

func test_the_flat() -> bool:
	await _game()
	for id: String in ["armchair", "guitar", "player", "dance", "paint_blue", "robot"]:
		life.gets(StringName(id))
		assert_true(life.things.has(id), "it stands in the flat: %s" % id)
	if await _do(&"guitar"):
		for i in 8:
			st.pastimes.hit()
			await _wait(30)
		assert_eq(st.pastimes.count, 8, "eight chords")
		assert_true(not (life.things._all["guitar"] as Node3D).visible, "it isn't in two places")
		st.pastimes.leave()
		await _until(func() -> bool: return not st.pastimes.active())
		assert_true((life.things._all["guitar"] as Node3D).visible, "back in its corner")
	if await _do(&"record"):
		await _until(func() -> bool: return life.record() != "", 200)
		assert_eq(life.record(), "slow", "music")
		st.pastimes.leave()
		await _until(func() -> bool: return not st.pastimes.active())
	var before := life.plant()
	if await _do(&"water"):
		await _until(func() -> bool: return not st.pastimes.active())
		assert_true(life.plant() > before, "it grows")
		assert_true(not life.thirsty(), "once a day")
	if await _do(&"paint"):
		for i in Painting.STROKES:
			st.pastimes.hit()
			await _wait(70)
		assert_eq(life.wall(), &"blue", "the walls are blue")
		assert_true(not life.has(&"paint_blue"), "the tin is empty")
		await _until(func() -> bool: return not st.pastimes.active())
	assert_true(Flat.inside(p.global_position), "he never left the room")
	g.free()
	return true

func test_pancakes() -> bool:
	await _game()
	if await _do(&"cook"):
		var c: Cooking = st.pastimes.activity
		await _until(func() -> bool: return c._side[0] >= 4.5, 600)
		st.pastimes.hit()
		await _until(func() -> bool: return c._down == 1 and c._side[1] >= 4.5, 700)
		p.health.health = 30.0
		st.pastimes.hit()
		await _wait(5)
		assert_true(await _at_it(&"eat"), "he eats at the table")
		assert_eq(st.pastimes.now.do, &"eat", "a meal")
		for i in 12:
			st.pastimes.hit()
			await _wait(60)
			if not st.pastimes.active():
				break
		assert_true(p.health.health > 60.0, "it did him good (%d)" % p.health.health)
	g.free()
	return true

func test_cars() -> bool:
	await _game(false)
	var ga := life.garage
	assert_true(await _until(func() -> bool: return PedCast.ready_now(Garage.WHO), 1200), "the dealer can come")
	var v: Venues = Garage.stations()[0]
	p.teleport(v.at(Garage.LOT + Vector3(3.6, 0.1, Garage.GAP)))
	g.streamer.prime()
	assert_true(await _until(func() -> bool: return not ga.lot.is_empty(), 300), "cars for sale")
	await _wait(30)
	assert_eq(ga.lot.cars.size(), 4, "four of them")
	for c: VehiclePawn in ga.lot.cars:   # nothing stands in the pumps, the walls or another car
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = (c.get_node(^"Shape") as CollisionShape3D).shape
		q.transform = c.global_transform.translated(Vector3.UP * 0.2)
		q.collision_mask = Layers.WORLD_STATIC | Layers.VEHICLE
		q.exclude = [c.get_rid()]
		assert_true(p.get_world_3d().direct_space_state.intersect_shape(q, 2).is_empty(), "%s has room" % c.kind)
	var e: Dictionary = ga.lot.stock[1]
	var c := ga.lot.cars[1] as VehiclePawn
	ga.buy(1, e.price)
	assert_eq(ga.list().size(), 2, "his second car")
	assert_true(ga.car() == c, "the one he uses now")
	assert_eq(st.profile.money, 2000 - e.price, "paid")
	var was: String = c.get_meta(&"paint")
	var new_ := Color("1f3f80") if was != "1f3f80" else Color("bf291f")
	ga._spray(new_)
	st.pastimes.begin(st.pastimes._next)
	if await _at_it(&"spray"):
		for i in Spraying.STRETCHES:
			st.pastimes.hit()
			await _wait(150)
		assert_eq(ga.list()[1].paint, new_.to_html(false), "a new colour")
		assert_true(await _until(func() -> bool: return not st.pastimes.active()), "done")
	# somebody drives off with another one: that is noticed, and it isn't his
	var other := ga.lot.cars[2] as VehiclePawn
	p.teleport(other.global_transform * Vector3(1.8, -0.4, 0.3))
	await _wait(10)
	assert_true(g.controller.try_enter_vehicle(), "every car can be driven")
	await _until(func() -> bool: return ga.lot.cars[2] == null, 90)
	assert_true(ga.lot.cars[2] == null, "it is missed")
	assert_eq(ga.list().size(), 2, "but not his")
	g.controller.try_exit_vehicle()
	await _wait(5)
	# far from here: his car is at his door
	ga.brings_home = true
	p.teleport(Vector3(320, 0.1, -448))
	g.streamer.prime()
	assert_true(await _until(func() -> bool: return ga.car() != null and ga.car().global_position.distance_to(Garage.door()[0]) < 2.0, 300), "it waits at his door")
	assert_true(ga.lot.is_empty(), "nothing is left behind")
	var spot := ga.kerb(p.global_position)
	ga.bring(0)
	await _wait(3)
	assert_eq(ga.car().kind, &"sedan", "the old one is brought")
	assert_true(not spot[2] or ga.car().global_position.distance_to(p.global_position) < 111.0, "close by")
	g.free()
	return true

func test_she_rings() -> bool:
	await _game(false)
	var ph := life.phone
	var rom: Romance = g.romance
	for id: StringName in Calls.ALL:
		assert_eq(Calls.ALL[id].size(), 11, "%s has every line" % id)
	rom.rel(&"maya").scene = 3
	rom.rel(&"maya").love = 55.0
	rom.rel(&"kira").scene = 3
	rom.rel(&"kira").love = 55.0
	st.profile.life = {"calls": {"met": {"maya": -5, "kira": 0}}}
	st.profile.day = 1
	assert_eq(ph.reasons()[0], [&"maya", &"miss"], "whoever he has forgotten rings first")
	ph.ring()
	assert_eq(ph.who, &"maya", "Maya")
	ph.answer()
	assert_true(st.stage.playing and st.stage.on_phone, "he is on the phone")
	st.stage.skip()
	st.stage.choose(0)
	st.stage.skip()
	assert_true(not st.stage.playing, "and hangs up")
	assert_eq(ph._day_met(&"maya"), 1, "that counts")
	# he lets her wait
	ph.wait_for_him(&"kira", &"park")
	ph.meet.left = 0.2
	await _until(func() -> bool: return ph.meet.is_empty(), 200)
	assert_eq(ph.reasons()[0], [&"kira", &"stood"], "she has something to say about it")
	# he comes
	ph._book("stood").clear()
	ph.wait_for_him(&"kira", &"park")
	assert_true(await _until(func() -> bool: return PedCast.ready_now(Lovers.of(&"kira").person), 1200), "Kira can come")
	p.teleport((ph.meet.at as Vector3) + Vector3(0, 0.1, 3.0))
	g.streamer.prime()
	assert_true(await _until(func() -> bool: return ph.meet.is_empty(), 600), "they meet (%s, he %s, free %s, she %s)" % [ph.meet, p.global_position, ph._free(), rom.her_pawn(&"kira")])
	assert_eq(rom.with_him, &"kira", "and go on together")
	# and Maya sees them
	var m := rom.appear(&"maya", {pos = p.global_position + Vector3(4, 0, 0), yaw = 0.0, clips = ["idle_neutral_01"], role = &"", hold = &""})
	await _until(func() -> bool: return rom.rel(&"maya").rival != &"", 200)
	assert_eq(rom.rel(&"maya").rival, &"kira", "she has eyes")
	assert_true(is_instance_valid(m), "Maya is there")
	g.free()
	return true

func test_she_visits() -> bool:
	await _game(false)
	var ph := life.phone
	var rom: Romance = g.romance
	rom.rel(&"rosa").scene = 3
	rom.rel(&"rosa").love = 52.0
	assert_true(await _until(func() -> bool: return PedCast.ready_now(Lovers.of(&"rosa").person), 1200), "Rosa can come")
	p.teleport(Stairwell.doorstep() + Vector3.UP * 0.1)
	g.streamer.prime()
	await _wait(20)
	ph.comes_over(&"rosa")
	assert_true(await _until(func() -> bool: return rom.her_pawn(&"rosa") != null and Flat.inside(rom.her_pawn(&"rosa").global_position), 300), "she is upstairs")
	p.teleport(Flat.mark(&"door")[0] + Vector3.UP * 0.1)
	await _until(func() -> bool: return ph.company() == &"rosa", 200)
	assert_eq(ph.company(), &"rosa", "she waited for him")
	await _wait(60)
	assert_true(Flat.inside(rom.her_pawn(&"rosa").global_position), "and stands on the floor")
	var love := rom.rel(&"rosa").love
	life.cooked_for(2)
	assert_true(rom.rel(&"rosa").love > love, "she likes his pancakes")
	love = rom.rel(&"rosa").love
	life.cooked_for(2)
	assert_eq(rom.rel(&"rosa").love, love, "once")
	rom.start_talk(&"rosa")
	assert_true(rom.topics().all(func(t: Array) -> bool: return t[0] in Ringing.AT_HOME), "up here they stay where they are")
	rom.stop_talk()
	ph.guest.left = 0.0
	p.teleport(Vector3(-300, 0.1, 64))
	g.streamer.prime()
	assert_true(await _until(func() -> bool: return ph.guest.is_empty(), 200), "she goes home")
	g.free()
	return true
