extends TestCase
## VehiclePawn on the greybox road (D-05) and the enter -> drive -> exit round trip (roadmap M1).
## Measured numbers are printed as METRIC lines for docs/M1_METRICS.md.

const SEDAN := "res://actors/vehicle/sedan.tscn"
const CHARACTER := "res://actors/character/character.tscn"

func _spawn_car(f: M1Fixture) -> VehiclePawn:
	var car: VehiclePawn = f.spawn(SEDAN, M1Layout.CAR_SPAWN)
	car.rotation_degrees.y = M1Layout.CAR_SPAWN_YAW_DEG
	return car

func test_drive_metrics() -> bool:
	var f := await M1Fixture.create(tree, M1Layout.CAR_SPAWN)
	var car := _spawn_car(f)
	await f.frames(60)
	assert_true(car.global_transform.basis.y.dot(Vector3.UP) > 0.99, "settles upright")
	var start := car.global_position
	var t := 0.0
	var t100 := -1.0
	var min_up := 1.0
	var max_dz := 0.0
	while car.global_position.x < 150.0 and t < 40.0:
		car.intent.throttle = 1.0
		await tree.physics_frame
		t += 1.0 / 60.0
		if t100 < 0.0 and car.speed_kmh() >= 100.0:
			t100 = t
		min_up = minf(min_up, car.global_transform.basis.y.dot(Vector3.UP))
		max_dz = maxf(max_dz, absf(car.global_position.z - start.z))
	var top := car.speed_kmh()
	var brake_from := top
	var brake_start := car.global_position
	var bt := 0.0
	while car.linear_velocity.length() > 0.3 and bt < 15.0:
		car.intent.brake = 1.0
		await tree.physics_frame
		bt += 1.0 / 60.0
		min_up = minf(min_up, car.global_transform.basis.y.dot(Vector3.UP))
	var brake_dist := car.global_position.distance_to(brake_start)
	assert_true(t100 > 0.0 and t100 < 10.0, "0-100 km/h under 10 s (%.1f s)" % t100)
	assert_true(min_up > 0.9, "stays upright (min up dot %.3f)" % min_up)
	assert_true(max_dz < 2.0, "drives straight with no steering (drift %.2f m)" % max_dz)
	assert_true(car.linear_velocity.length() < 0.3, "brakes to a stop")
	print("METRIC car 0-100=%.1f s, speed after %.0f m=%.0f km/h, brake %.0f->0 km/h in %.1f m (%.1f s)" % [t100, start.distance_to(brake_start), top, brake_from, brake_dist, bt])

	# Steering: positive steer turns toward the car's left (car faces +x, so left is -z).
	var z0 := car.global_position.z
	var yaw0 := car.rotation.y
	for i in 180:
		car.intent.throttle = 0.5
		car.intent.steer = 1.0
		car.intent.brake = 0.0
		await tree.physics_frame
	assert_true(car.global_position.z < z0 - 2.0, "steer +1 turns left")
	print("METRIC car yaw change in 3 s at half throttle, full lock: %.0f°" % rad_to_deg(absf(angle_difference(yaw0, car.rotation.y))))
	f.free_all()
	return true

func test_enter_drive_exit() -> bool:
	var f := await M1Fixture.create(tree, M1Layout.CAR_SPAWN)
	var car := _spawn_car(f)
	var pawn: CharacterPawn = f.spawn(CHARACTER, M1Layout.CAR_SPAWN + Vector3(0, -0.5, -2.6))   # driver side
	f.terrain.collision_target = car
	await f.frames(60)
	var pc := PlayerController.new()   # not in the tree: no device input, the test drives intents
	pc.possess(pawn)
	assert_eq(pc.find_vehicle(), car, "car found from the driver side")
	assert_true(pc.try_enter_vehicle(), "enter")
	assert_eq(pc.pawn, car, "controller possesses the car")
	assert_true(not pawn.visible and pawn.collision_layer == 0, "driver hidden, collision off")
	assert_eq(InputContexts.current(), InputContexts.Context.VEHICLE, "vehicle input context")

	var start := car.global_position
	var refused := false
	var guard := 0
	while car.global_position.distance_to(start) < 50.0 and guard < 900:
		guard += 1
		car.intent.throttle = 1.0
		await tree.physics_frame
		if not refused and car.forward_speed() > 5.0:
			refused = not pc.try_exit_vehicle()
	assert_true(refused, "no exit at speed")
	assert_true(pawn.global_position.distance_to(car.global_position) < 2.0, "driver carried along")
	guard = 0
	while car.linear_velocity.length() > 0.3 and guard < 600:
		guard += 1
		car.intent.brake = 1.0
		await tree.physics_frame

	# Block the driver side: the exit must fall back to the passenger side.
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 3.0, 1.0)
	cs.shape = box
	wall.add_child(cs)
	f.world.add_child(wall)
	wall.global_position = car.exit_points()[0] + Vector3(0, 1.2, 0)
	var passenger := car.exit_points()[1]
	await tree.physics_frame
	assert_true(pc.try_exit_vehicle(), "exit when stopped")
	assert_true(pawn.global_position.distance_to(passenger) < 0.1, "blocked driver side -> passenger side")
	assert_eq(pc.pawn, pawn, "controller possesses the character again")
	assert_true(pawn.visible and pawn.collision_layer == Layers.PLAYER, "character visible, collision back")
	assert_eq(InputContexts.current(), InputContexts.Context.ON_FOOT, "on-foot input context")
	f.terrain.collision_target = pawn
	await f.frames(30)
	assert_true(pawn.is_on_floor(), "character stands on the ground after exit")
	print("METRIC enter/drive %.0f m/exit round trip ok" % start.distance_to(car.global_position))
	wall.free()
	pc.free()
	f.free_all()
	return true
