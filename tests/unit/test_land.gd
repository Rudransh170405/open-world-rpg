extends TestCase
## The plan of the land (Land) and what was built from it: the coast is where the places say it is,
## roads stay dry and gentle, nothing stands on them.

func test_places_lie_where_they_should() -> bool:
	for k: StringName in [&"beach", &"harbour", &"lighthouse"]:
		var p := Land.place(k)
		assert_true(Land.inland(p.x, p.y) < 130.0, "%s is by the sea (%.0f m inland)" % [k, Land.inland(p.x, p.y)])
	var c := Land.place(&"camp")
	assert_true(Land.off_lake(c.x, c.y) < 70.0, "the camp is by the lake (%.0f m)" % Land.off_lake(c.x, c.y))
	for k: StringName in Land.PLACES:
		assert_true(Land.level(k) > Land.WATER + 1.0, "%s stays dry" % k)
	return true

func test_roads_are_dry_and_gentle() -> bool:
	for id: StringName in Land.ROADS:
		var l := Land.line(id)
		var h := Land.heights(id)
		assert_eq(h.size(), l.size(), "%s has a height at every point" % id)
		var steep := 0.0
		var low := INF
		for i in l.size() - 1:
			steep = maxf(steep, absf(h[i + 1] - h[i]) / l[i].distance_to(l[i + 1]))
			low = minf(low, h[i])
		assert_true(steep < 0.2, "%s: no wall in it (%.0f %%)" % [id, steep * 100.0])
		assert_true(low > Land.WATER + 0.8, "%s stays out of the water (%.1f)" % [id, low])
	return true

func test_nothing_stands_on_a_road() -> bool:
	var lots := LandPlaces.all()
	for id: StringName in Land.ROADS:
		var half := Land.width(id) * 0.5
		for p in Land.line(id):
			for v in lots:
				if absf(v.origin.x - p.x) > 90.0 or absf(v.origin.z - p.y) > 90.0:
					continue
				for so in v.solids():
					var b: AABB = so.box
					if b.position.y > v.origin.y + 3.5 or b.end.y < v.origin.y + 0.3:
						continue
					var d := Vector2(maxf(maxf(b.position.x - p.x, p.x - b.end.x), 0.0), maxf(maxf(b.position.z - p.y, p.y - b.end.z), 0.0)).length()
					if d < half - 0.2:
						assert_true(false, "%s: something of %s %s stands on it at %s" % [id, v.kind, v.origin, p])
	assert_true(lots.size() > 80, "places (%d)" % lots.size())
	return true

func test_edge_to_edge_way() -> bool:
	var w := LandRunner.build_way()
	var long := 0.0
	for i in w.size() - 1:
		long += w[i].distance_to(w[i + 1])
		assert_true(w[i].distance_to(w[i + 1]) < 12.0, "no gap at %s" % w[i])
	assert_true(long > 4500.0, "it is long (%.0f m)" % long)
	return true
