extends TestCase
## Romance and the companion: a talk opens and answers lead on, affection needs their story and
## the story needs affection, dates and embraces play through, a rival is found out, and the
## partner walks, fights, falls and gets up.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D
var player: CharacterPawn
var pop: PopulationManager
var ro: Romance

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
	box.size = Vector3(3000, 1, 3000)
	fs.shape = box
	fs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	scene.add_child(floor_body)
	player = CHARACTER.instantiate()
	player.add_to_group(&"player")
	scene.add_child(player)
	player.faction = &"player"
	player.teleport(Vector3.ZERO, 0.0)
	pop = PopulationManager.new()
	pop.player = player
	pop.actors = scene
	scene.add_child(pop)
	ro = Romance.new()
	ro.player = player
	ro.population = pop
	scene.add_child(ro)
	await _ticks(5)

func _meet(id: StringName, at := Vector3(0, 0, -2)) -> CharacterPawn:
	return ro.appear(id, {pos = at, yaw = PI, clips = ["idle_neutral_01"], hold = &"", role = &""})

func _done() -> void:
	scene.queue_free()
	await _ticks(3)

## Answers with the first option until the talk is back at the topics (or over).
func _play_on() -> void:
	for i in 60:
		if ro.phase == &"ask" or ro.phase == &"reply":
			ro.choose(0)
		elif ro.phase == &"embrace" or ro.phase == &"wait":
			await _ticks(20)
		else:
			return

func test_stories_are_whole() -> bool:
	var remembered := {}
	for id in Lovers.IDS:
		var d := Lovers.of(id)
		assert_true(d.age >= 25, "%s is a grown woman" % d.name)
		assert_true(PedCast.is_female(d.person), "%s has a woman's body" % d.name)
		assert_eq(d.scenes.size(), Relationship.NEEDS.size(), "%s has every chapter" % d.name)
		assert_true(Lovers.DEAR.has(id), "%s has words for a couple" % d.name)
		var v := Venues.named(d.venue)
		for b in v.buildings:
			var gap: Vector3 = (v.at(d.spot) - b.centre).abs()
			assert_true(gap.x > b.size.x * 0.5 or gap.z > b.size.z * 0.5, "%s does not stand in a wall" % d.name)
		for s in v.spots:
			assert_true((s.pos as Vector3).distance_to(v.at(d.spot)) > 0.7, "%s's place is her own" % d.name)
		for c: String in d.clips:
			assert_true(PedAnimator.LIB.has_animation("f_" + c) or PedAnimator.LIB.has_animation("m_" + c), c)
		remembered.clear()
		for s: Dictionary in d.scenes:
			assert_true(s.beats.size() >= 2, "%s: %s" % [d.name, s.title])
			for b: Array in s.beats:
				if b[0] is Dictionary:   # what she refers to can have been said before
					assert_true(b[0].has(""), "%s: a line for everyone in %s" % [d.name, s.title])
					for k: String in b[0]:
						assert_true(k == "" or remembered.has(k), "%s remembers '%s'" % [d.name, k])
				for o: Array in b[1]:
					assert_true(o[0] is String and o[2] is String and (o[1] is int or o[1] is float), s.title)
			for b: Array in s.beats:
				for o: Array in b[1]:
					if o.size() > 3:
						remembered[o[3]] = true
	return true

func test_affection_needs_the_story() -> bool:
	var r := Relationship.new(&"rosa")
	r.change(500.0)
	assert_eq(r.love, 10.0, "sweet talk alone doesn't carry it")
	assert_true(r.ready_for_scene(), "their first talk is open")
	r.finish_scene()
	assert_true(not r.ready_for_scene(), "the next chapter wants more affection")
	r.change(500.0)
	assert_eq(r.love, 22.0, "talking")
	assert_true(r.ready_for_scene(), "as it should")
	assert_true(r.counts(&"flirt", 100.0) and not r.counts(&"flirt", 120.0) and r.counts(&"flirt", 161.0), "the same again doesn't count at once")
	r.memory["quiet"] = true
	assert_eq(r.line({"quiet": "a", "": "b"}), "a", "she remembers")
	r.apart = true
	var copy := Relationship.new(&"rosa")
	copy.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_true(copy.love == r.love and copy.scene == 1 and copy.memory.has("quiet") and copy.apart, "saved and loaded")
	return true

func test_talk_and_story() -> bool:
	await _setup()
	var p := _meet(&"rosa")
	await _ticks(40)
	assert_true(ro._near == p, "she can be talked to")
	ro.interact()
	assert_eq(ro.talking, &"rosa", "back at the topics")
	assert_true(InputContexts.is_active(InputContexts.Context.MENU) and player.bystander, "his controls rest")
	assert_eq(ro.phase, &"ask", "she introduces herself")
	await _play_on()
	assert_eq(ro.rel(&"rosa").scene, 1, "the first chapter is played")
	assert_true(ro.rel(&"rosa").love > 5.0, "she likes him (%.0f)" % ro.rel(&"rosa").love)
	assert_eq(ro.phase, &"menu", "free")
	assert_true(player.global_position.distance_to(p.global_position) > 0.8, "they stand at a talking distance")
	ro.choose(ro._acts.find(&"bye"))
	assert_true(ro.talking == &"" and not player.bystander and not player.pinned, "he has his body back")
	assert_true(InputContexts.is_active(InputContexts.Context.ON_FOOT), "as it should")
	# a talk is cut short when something hits him, and the chapter doesn't count
	ro.rel(&"rosa").change(50.0)
	ro.start_talk(&"rosa")
	ro._do(&"scene")
	ro.choose(0)
	player.health.apply_damage(DamageEvent.make(5.0, DamageEvent.Type.MELEE, null, Vector3.UP, Vector3.ZERO))
	assert_true(ro.talking == &"" and ro.rel(&"rosa").scene == 1, "cut short")
	assert_true(InputContexts.is_active(InputContexts.Context.ON_FOOT), "as it should")
	# hitting her: no harm, but she minds
	var before := ro.rel(&"rosa").love
	p.health.apply_damage(DamageEvent.make(40.0, DamageEvent.Type.MELEE, player, p.global_position, Vector3.ZERO))
	assert_true(not p.health.dead and p.health.health == p.health.max_health and ro.rel(&"rosa").love < before, "she is offended")
	await _done()
	return true

func test_date_and_kiss() -> bool:
	await _setup()
	var p := _meet(&"zara")
	var r := ro.rel(&"zara")
	r.scene = 2
	r.change(100.0)
	await _ticks(20)
	ro.start_talk(&"zara")
	assert_true(ro._acts.has(&"date"), "he can ask her out")
	ro.choose(ro._acts.find(&"date"))
	ro.choose(0)
	assert_eq(ro.with_him, &"zara", "she comes along")
	assert_true(not ro.date.is_empty(), "as it should")
	var seat: Vector3 = ro.date.seats[0].pos
	player.teleport(seat + Vector3(0, 0, 3), 0.0)
	p.teleport(seat + Vector3(1.5, 0, 3), 0.0)
	for i in 30:
		await _ticks(10)
		if ro.phase == &"ask":
			break
	assert_eq(ro.phase, &"ask", "the date begins")
	assert_true(player.global_position.distance_to(seat) < 0.1, "he sits at the table")
	assert_true(p.global_position.distance_to(player.global_position) < 2.0, "with her")
	while ro.phase == &"ask" or ro.phase == &"reply":
		ro.choose(0)
	assert_eq(ro.phase, &"embrace", "it ends in a kiss")
	await _ticks(50)
	assert_true(Closeness.on(p).kind == Closeness.Kind.KISS and Closeness.on(p).weight > 0.5, "lips to lips (test_closeness measures them)")
	var gap := player.global_position.distance_to(p.global_position)
	assert_true(gap < 0.6, "close (%.2f m)" % gap)
	await _play_on()
	assert_true(r.dating(), "they are seeing each other")
	ro.stop_talk()
	await _done()
	return true

func test_two_women() -> bool:
	await _setup()
	_meet(&"maya")
	for id: StringName in [&"maya", &"kira"]:
		ro.rel(id).scene = 3
		ro.rel(id).love = 55.0
	ro.talking = &"kira"
	ro._found_out()
	ro.talking = &""
	assert_eq(ro.rel(&"maya").rival, &"kira", "she hears about it")
	ro.start_talk(&"maya")
	assert_true(ro._acts.has(&"honest"), "and wants an answer")
	ro.choose(ro._acts.find(&"honest"))
	ro.choose(0)
	assert_true(ro.rel(&"maya").apart and ro.talking == &"", "she needs time")
	ro.rel(&"maya").change(20.0)
	ro.start_talk(&"maya")
	ro.choose(ro._acts.find(&"make_up"))
	await _play_on()
	assert_true(not ro.rel(&"maya").apart, "and forgives him")
	ro.stop_talk()
	await _done()
	return true

func test_companion() -> bool:
	await _setup()
	var p := _meet(&"kira")
	ro.rel(&"kira").scene = 1
	ro.invite(&"kira")
	player.teleport(Vector3(0, 0, 14), 0.0)
	await _ticks(420)
	var d := p.global_position.distance_to(player.global_position)
	assert_true(d < 2.5, "she catches up and stays with him (%.1f m)" % d)
	player.teleport(Vector3(200, 0, 0), 0.0)
	await _ticks(30)
	assert_true(p.global_position.distance_to(player.global_position) < 8.0, "she never gets lost")
	# a fight: she joins in
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.teleport(p.global_position + Vector3(0, 0, -5), 0.0)
	e.faction = &"shade"
	e.add_to_group(&"enemies")
	var hits := [0]
	e.health.damaged.connect(func(ev: DamageEvent, _x: float) -> void:
		if ev.source == p:
			hits[0] += 1)
	for i in 40:
		await _ticks(15)
		if hits[0] >= 2:
			break
	assert_true(hits[0] >= 2, "she hits the enemy (%d)" % hits[0])
	p.health.apply_damage(DamageEvent.make(9999.0, DamageEvent.Type.MELEE, e, p.global_position, Vector3.ZERO))
	await _ticks(3)
	assert_true(not p.health.dead and ro.companion.state == CompanionController.State.DOWN, "she goes down, she doesn't die")
	e.queue_free()
	ro.companion.help_up()
	await _ticks(30)
	assert_eq(ro.companion.state, CompanionController.State.FOLLOW, "he helps her up")
	ro.part()
	await _ticks(5)
	assert_true(ro.with_him == &"" and p.get_node("Brain") is PedController, "they part")
	await _done()
	return true

func test_stranger_flirts() -> bool:
	await _setup()
	var p := pop.spawn_person("female_adult_09", Vector3(0, 0, -2))
	(p.get_node("Brain") as PedController).waypoints = PackedVector3Array([Vector3(0, 0, -2)])
	ro.flirt_from(p)
	await _ticks(40)
	assert_true(ro._near == p, "he can answer her")
	ro.interact()
	assert_eq(ro.talking, &"stranger", "as it should")
	ro.choose(0)
	ro.choose(0)
	assert_true(ro.talking == &"" and InputContexts.is_active(InputContexts.Context.ON_FOOT), "and they go their ways")
	await _done()
	return true

## On the way they talk to each other, one after the other.
func test_amble() -> bool:
	await _setup()
	_meet(&"rosa")
	ro.rel(&"rosa").scene = 1
	ro.invite(&"rosa")
	ro.amble()
	var said := {}
	for i in 1500:
		await _ticks(1)
		for b: Array in ro.ui._bubbles:
			said[b[1]] = true
		if ro._amble.is_empty():
			break
	assert_true(said.has("Cole") and said.size() == 2 and ro._amble.is_empty(), "both of them: %s" % [said.keys()])
	await _done()
	return true

## Once they are together he can whisper to her, and a night has its way to the door, a kiss, a morning.
func test_whispers_and_nights() -> bool:
	for id in Lovers.IDS:
		assert_eq((Nights.WHISPER[id] as Array).size(), 2, "%s: two of them" % id)
		assert_true(Nights.DOOR.has(id), "%s: a door" % id)
		assert_true(int(Lovers.of(id).age) >= 25, "%s is a grown woman" % id)
	return true
