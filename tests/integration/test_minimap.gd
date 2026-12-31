extends TestCase
## The way along the roads (RoadMap, RouteGuide) and the small map that shows it.

const GAME := preload("res://main.tscn")

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _off_road(p: Vector2) -> float:
	return p.distance_to(RoadMap.nearest(p)[0])

func test_every_road_is_reached() -> bool:
	var net := RoadMap.net()
	var from := net.get_closest_point(Vector2(64, 64))
	var alone := 0
	for id in net.get_point_ids():
		if net.get_id_path(from, id).is_empty():
			alone += 1
	assert_eq(alone, 0, "all %d points hang together" % net.get_point_count())
	var worst := 0.0
	var slowest := 0
	var all: Array[Vector2] = []
	for k: StringName in Land.PLACES:
		all.append(Land.place(k))
	for k: StringName in Places.AT:
		var p := Places.pos(k)
		all.append(Vector2(p.x, p.z))
	for p in all:
		var t := Time.get_ticks_usec()
		var way := RoadMap.route(Vector2(-690, 74), p)
		slowest = maxi(slowest, Time.get_ticks_usec() - t)
		assert_true(way[0] == Vector2(-690, 74) and way[-1].distance_to(p) < 1.0, "from him to there %s" % p)
		for i in range(1, way.size() - 1):   # between, only on roads
			worst = maxf(worst, _off_road((way[i] + way[mini(i + 1, way.size() - 2)]) * 0.5))
		var straight := Vector2(-690, 74).distance_to(p)
		assert_true(RoadMap.length(way) < straight * 2.6 + 200.0, "no silly way round to %s (%.0f m for %.0f)" % [p, RoadMap.length(way), straight])
	assert_true(worst < 1.0, "never beside the road (%.1f m)" % worst)
	print("    METRIC net of %d points, slowest search %.1f ms" % [net.get_point_count(), slowest / 1000.0])
	assert_true(slowest < 30000, "quickly found")
	for to: Vector2 in [Vector2(330, -330), Vector2(-440, 580), Vector2(700, -700), Vector2(-190, 200)]:
		assert_true(RoadMap._bends(RoadMap.route(Vector2(64, 100), to)) <= 3, "no staircase to %s (%d turns)" % [to, RoadMap._bends(RoadMap.route(Vector2(64, 100), to))])
	# same street, same block
	var near := RoadMap.route(Vector2(70, 80), Vector2(70, 160))
	assert_true(RoadMap.length(near) < 100.0, "straight down the street (%.0f m)" % RoadMap.length(near))
	assert_eq(RoadMap.route(Vector2(10, 0), Vector2(-10, 0)).size(), 2, "across a yard: straight")
	return true

func test_the_small_map_leads_him() -> bool:
	var g := GAME.instantiate()
	g.world_name = "city"
	tree.root.add_child(g)
	await _ticks(5)
	g.player.health.invulnerable = true
	var guide: RouteGuide = g.map.guide
	var m: Minimap = g.minimap
	var hud: StoryHud = g.story.hud
	g.player.teleport(Vector3(64, 0.1, 100), 0.0)
	await _ticks(30)
	assert_true(m.visible, "it is there")
	hud.target = Vector3.INF
	hud.waypoint = Vector3.INF
	guide.look()
	assert_true(guide.line.is_empty(), "nowhere to go: no line")
	g.map.mark(Vector2(330, -330))
	assert_true(guide.mine and guide.line.size() > 2 and absf(guide.left - RoadMap.length(guide.line)) < 1.0, "a mark gets a way at once")
	assert_true(guide.turn != "", "and he is told where to turn")
	# along it he uses it up; it isn't searched anew
	var last := guide.left
	for i in 5:
		var p: Vector2 = guide.line[0].move_toward(guide.line[1], 70.0)
		g.player.teleport(Vector3(p.x, 0.1, p.y))
		await _ticks(2)
		guide.look()
		assert_true(guide.left < last, "shorter (%.0f m)" % guide.left)
		last = guide.left
	# off it: a new one from where he is
	g.player.teleport(Vector3(-320, 0.1, 300))
	await _ticks(100)
	guide._wait = 0.0
	guide.look()
	assert_true(guide.line[0].distance_to(Vector2(-320, 300)) < 3.0, "found anew")
	# what lies ahead of the camera is above him on the map
	g.rig.yaw = PI * 0.5
	await _ticks(60)
	var cam := tree.root.get_viewport().get_camera_3d()
	var ahead := -cam.global_basis.z
	var at: Vector3 = g.player.global_position
	var up := m.spot(at + Vector3(ahead.x, 0, ahead.z).normalized() * 50.0) - m.spot(at)
	assert_true(up.y < -30.0 and absf(up.x) < 4.0, "the map is turned the way he looks (%s)" % up)
	# there
	g.player.teleport(Vector3(330, 0.1, -322))
	await _ticks(30)
	assert_true(hud.waypoint == Vector3.INF and guide.line.is_empty() or not guide.mine, "arrived: the mark and the line are gone")
	hud.target = Vector3(-400, 0, 400)
	guide.look()
	# the story's way, when he has no mark of his own (Story may put its own target back)
	assert_true(not guide.mine, "then the story's way")
	Settings.put("minimap", false)
	await _ticks(3)
	assert_true(not m.visible, "it can be switched off")
	Settings.put("minimap", true)
	var t := Time.get_ticks_usec()
	for i in 100:
		m._process(0.016)
	print("    METRIC small map %.3f ms a frame, looking for the way %.2f ms" % [(Time.get_ticks_usec() - t) / 100000.0, _cost(guide)])
	g.free()
	return true

func _cost(guide: RouteGuide) -> float:
	var t := Time.get_ticks_usec()
	for i in 50:
		guide.look()
	return (Time.get_ticks_usec() - t) / 50000.0

func test_left_and_right() -> bool:
	var guide := RouteGuide.new()
	guide.line = PackedVector2Array([Vector2(0, 0), Vector2(0, -100), Vector2(100, -100)])   # north, then east
	guide._find_turn()
	assert_eq(guide.turn, "right", "north then east is right")
	assert_near(guide.turn_in, 100.0, 0.1, "in 100 m")
	guide.line = PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, -100)])
	guide._find_turn()
	assert_eq(guide.turn, "left", "east then north is left")
	guide.free()
	return true
