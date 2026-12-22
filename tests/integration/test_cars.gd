extends TestCase
## Every car can be driven, and people don't stop them.

const PERSON := preload("res://actors/character/character.tscn")

func _world() -> Node3D:
	var scene := Node3D.new()
	tree.root.add_child(scene)
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	cs.shape = box
	cs.position.y = -0.5
	ground.add_child(cs)
	scene.add_child(ground)
	return scene

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _person(scene: Node3D, at: Vector3) -> CharacterPawn:
	var p := PERSON.instantiate() as CharacterPawn
	scene.add_child(p)
	p.teleport(at)
	return p

func test_every_kind_drives_and_stops() -> bool:
	await _ticks(1)
	var scene := _world()
	var x := 0.0
	var cars: Array[VehiclePawn] = []
	for kind: StringName in CarModel.KINDS.keys() + CarModel.LIVERIES.keys():
		var car := CarModel.make(kind)
		car.position = Vector3(x, CarModel.GROUND, 0)
		x += 8.0
		scene.add_child(car)
		cars.append(car)
	await _ticks(90)
	for car in cars:
		assert_true(absf(car.global_position.y - CarModel.GROUND) < 0.12, "%s stands on its wheels (%.2f)" % [car.kind, car.global_position.y])
		car.intent.throttle = 1.0
	await _ticks(180)
	for car in cars:
		assert_true(car.forward_speed() > 8.0, "%s gets going (%.1f m/s)" % [car.kind, car.forward_speed()])
		assert_true(car.global_basis.y.y > 0.95, "%s stays upright" % car.kind)
		car.intent.throttle = 0.0
		car.intent.brake = 1.0
	var slow := {}
	for i in 420:
		await tree.physics_frame
		for car in cars:
			if car.forward_speed() < 0.5:
				car.intent.brake = 0.0
				slow[car.kind] = true
	assert_eq(slow.size(), cars.size(), "all stop")
	scene.free()
	return true

func test_running_somebody_over() -> bool:
	await _ticks(1)
	var scene := _world()
	var car := CarModel.make(&"sedan")
	car.position = Vector3(0, CarModel.GROUND, 0)
	scene.add_child(car)
	var victim := _person(scene, Vector3(0.3, 0.05, 25))
	var other := _person(scene, Vector3(4, 0.05, 25))
	await _ticks(30)
	car.linear_velocity = Vector3(0, 0, 15)
	car.intent.throttle = 0.4
	var least := INF
	var high := 0.0
	for i in 150:
		await tree.physics_frame
		least = minf(least, car.forward_speed())
		high = maxf(high, victim.global_position.y)
	assert_true(victim.health.dead, "he is dead")
	assert_true(high > 0.5, "and thrown (%.1f m up)" % high)
	assert_true(least > 12.0, "the car goes on (slowest %.1f m/s)" % least)
	assert_true(car.global_position.z > 32.0, "well past him")
	assert_true(absf(car.global_position.x) < 1.5 and car.global_basis.y.y > 0.95, "without being thrown off its line")
	assert_true(not other.health.dead and other.health.fraction() == 1.0, "the one beside the road is fine")
	scene.free()
	return true

func test_a_crawl_only_hurts() -> bool:
	await _ticks(1)
	var scene := _world()
	var car := CarModel.make(&"sedan")
	car.position = Vector3(0, CarModel.GROUND, 0)
	scene.add_child(car)
	var p := _person(scene, Vector3(0.3, 0.05, 5))
	await _ticks(30)
	for i in 60:
		car.linear_velocity = Vector3(0, car.linear_velocity.y, 3.5)
		await tree.physics_frame
	assert_true(not p.health.dead and p.health.fraction() < 1.0, "hurt, not dead (%.2f)" % p.health.fraction())
	var before := p.health.health
	car.linear_velocity = Vector3.ZERO
	car.global_position = Vector3(0, CarModel.GROUND, 60)
	p.teleport(Vector3(0, 0.05, 63.2))
	await _ticks(60)
	assert_eq(p.health.health, before, "a standing car hurts nobody")
	scene.free()
	return true

func test_the_city_is_full_of_cars() -> bool:
	assert_true(CarSpots.all().size() > 300, "cars all over the city (%d)" % CarSpots.all().size())
	var kinds := {}
	for s in CarSpots.all():
		kinds[s.kind] = true
	assert_true(kinds.size() >= 8, "of many kinds (%d)" % kinds.size())
	var main: Node = load("res://main.tscn").instantiate()
	main.world_name = "city"
	tree.root.add_child(main)
	var park: CarPark = main.car_park
	await _ticks(60)
	assert_true(park.cars.size() >= 6, "parked cars near the spawn (%d)" % park.cars.size())
	# the nearest police car: scenery before, now his
	var best := -1
	for i in CarSpots.all().size():
		if CarSpots.all()[i].kind == &"police":
			best = i
			break
	var at: Vector3 = CarSpots.all()[best].pos
	main.player.teleport(at + Vector3(0, 0.1, 2.0))
	var c: PlayerController = main.controller
	for i in 120:
		await tree.physics_frame
		if park.cars.has(best):
			break
	assert_true(park.cars.has(best), "the police car stands there")
	if park.cars.has(best):
		await _ticks(30)
		var car: VehiclePawn = park.cars[best]
		assert_true(not car.freeze, "and is ready to go")
		main.player.teleport(car.global_position + car.global_basis.x * 1.8 - Vector3.UP * 0.5)
		assert_true(c.try_enter_vehicle(), "he gets in")
		assert_eq(c.pawn, car, "into the police car")
	main.free()
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	WorldState.clear()
	return true
