extends TestCase
## DebugOverlay.percentile (used for p95 in the overlay and the perf harness) and off-road distance.

func test_percentile() -> bool:
	var v := PackedFloat32Array()
	for i in 100:
		v.append(float(i + 1))   # 1..100
	assert_near(DebugOverlay.percentile(v, 0.5), 50.0, 0.001, "p50")
	assert_near(DebugOverlay.percentile(v, 0.95), 95.0, 0.001, "p95")
	assert_near(DebugOverlay.percentile(v, 1.0), 100.0, 0.001, "max")
	assert_near(DebugOverlay.percentile(PackedFloat32Array(), 0.95), 0.0, 0.001, "empty -> 0")
	return true

func test_off_road() -> bool:
	assert_near(RouteRunner.off_road(Vector3(0, 0, -150)), 0.0, 0.001, "on the north centreline")
	assert_near(RouteRunner.off_road(Vector3(0, 0, -145)), 5.0, 0.001, "5 m inside")
	assert_near(RouteRunner.off_road(Vector3(403, 0, 154)), 5.0, 0.001, "outside a corner")
	return true
