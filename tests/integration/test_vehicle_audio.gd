extends TestCase
## Car sounds: the engine runs only while driven, follows speed, the horn plays, loops wrap.

const SEDAN := "res://actors/vehicle/sedan.tscn"

func test_engine_pitch_rises() -> bool:
	var lo := VehicleAudio.engine_pitch(0.0, 40.0, 0.0)
	var mid := VehicleAudio.engine_pitch(20.0, 40.0, 1.0)
	var hi := VehicleAudio.engine_pitch(40.0, 40.0, 1.0)
	assert_true(lo < mid and mid < hi, "pitch rises with speed (%.2f %.2f %.2f)" % [lo, mid, hi])
	return true

func test_loops_and_sounds_exist() -> bool:
	for n in ["engine_loop", "tyre_skid_loop"]:
		var s := VehicleAudio.looped(n)
		assert_true(s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, n + " loops")
	for n in ["car_horn", "car_crash", "car_door", "city_loop", "crowd_loop", "ped_yell"]:
		assert_true(Sfx.stream(n) != null, n + " exists")
	return true

func test_engine_only_when_driven() -> bool:
	var f := await M1Fixture.create(tree, M1Layout.CAR_SPAWN)
	var car: VehiclePawn = f.spawn(SEDAN, M1Layout.CAR_SPAWN)
	await f.frames(10)
	assert_true(not car.audio._engine.playing, "silent with no driver")
	car.driver = Node3D.new()
	car.add_child(car.driver)
	car.intent.throttle = 1.0
	await f.frames(5)
	assert_true(car.audio._engine.playing, "engine runs when driven")
	var p0 := car.audio._engine.pitch_scale
	for i in 90:
		car.intent.throttle = 1.0
		await tree.physics_frame
	assert_true(car.audio._engine.pitch_scale > p0, "pitch follows speed")
	car.driver.queue_free()
	car.driver = null
	await f.frames(3)
	assert_true(not car.audio._engine.playing, "stops when the driver leaves")
	return true
