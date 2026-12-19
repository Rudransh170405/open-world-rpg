extends TestCase
## CityRunner (M2 perf harness): argument parsing, the route geometry and the soak memory verdict.

func test_args() -> bool:
	assert_eq(CityRunner.from_args(PackedStringArray(["--perf-route=core"])).get("mode"), CityRunner.Mode.ROUTE, "core route")
	var soak := CityRunner.from_args(PackedStringArray(["--perf-soak=2"]))
	assert_true(soak.get("mode") == CityRunner.Mode.SOAK and is_equal_approx(soak.minutes, 2.0), "soak 2 min")
	assert_true(is_equal_approx(CityRunner.from_args(PackedStringArray(["--perf-soak"])).minutes, 20.0), "soak default 20 min")
	assert_true(CityRunner.from_args(PackedStringArray(["--perf-route"])).is_empty(), "bare --perf-route stays the M1 route")
	return true

func test_route_is_on_city_roads() -> bool:
	for w: Vector3 in CityRunner.LOOP:
		assert_true(CityLayout.on_road(w.x, w.z), "corner %s is a road crossing" % w)
	assert_near(CityRunner.off_route(Vector3(0, 0, 64)), 0.0, 0.001, "on the south straight")
	assert_near(CityRunner.off_route(Vector3(0, 0, 70)), 6.0, 0.001, "6 m off it")
	assert_near(CityRunner.off_route(CityLayout.CAR_SPAWN), 0.0, 0.001, "spawn is on the lead-in")
	var length := 0.0
	for i in CityRunner.LOOP.size():
		length += (CityRunner.LOOP[i] as Vector3).distance_to(CityRunner.LOOP[(i + 1) % CityRunner.LOOP.size()])
	assert_true(length > 3000.0, "lap is over 3 km (%.0f m)" % length)
	return true

## 10 laps of 60 s; memory = f(t). lap[i] = laps finished at sample i.
func _series(f: Callable) -> Array:
	var t := PackedFloat32Array()
	var m := PackedFloat32Array()
	var lap := PackedInt32Array()
	for i in 600:
		t.append(float(i))
		m.append(f.call(float(i)))
		lap.append(i / 60)
	return [t, m, lap]

func test_memory_verdict() -> bool:
	# Memory swings ±8 % along every lap (cells loaded change with position) but doesn't grow.
	var flat := _series(func(x: float) -> float: return 300.0 + sin(x / 60.0 * TAU) * 24.0)
	var v := CityRunner.memory_verdict(flat[0], flat[1], flat[2])
	assert_true(v.evaluated and v.ok and v.laps == 8, "swings within each lap but flat lap to lap passes (spread %.3f, trend %.4f)" % [v.band, v.growth])
	var leak := _series(func(x: float) -> float: return 300.0 + x * 0.03)   # +14 MiB over the judged laps
	v = CityRunner.memory_verdict(leak[0], leak[1], leak[2])
	assert_true(v.evaluated and not v.ok, "steady growth fails (trend %.3f)" % v.growth)
	var warm := _series(func(x: float) -> float: return 200.0 + minf(x, 60.0))   # rises during lap 0 only
	v = CityRunner.memory_verdict(warm[0], warm[1], warm[2])
	assert_true(v.ok, "growth during the first lap is ignored")
	var short := [flat[0].slice(0, 90), flat[1].slice(0, 90), flat[2].slice(0, 90)]   # lap 1 unfinished
	v = CityRunner.memory_verdict(short[0], short[1], short[2])
	assert_true(not v.evaluated and v.ok, "no complete judged lap: not evaluated")
	return true
