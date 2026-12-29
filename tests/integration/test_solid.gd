extends TestCase
## Nobody walks through anything in the city: what can be seen at body height is solid in the baked
## cells, he bumps into chairs from every side, and whoever is walked by a scene or a pastime goes
## round what is in the way and sits down from the front.

const CHARACTER := preload("res://actors/character/character.tscn")

var world: Node3D

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _setup() -> void:
	world = Node3D.new()
	tree.root.add_child(world)

func _put(box: AABB) -> void:
	var b := SmallSolids.new()
	b.add(box.get_center(), box.size)
	world.add_child(b)

## Every venue and lot, with its cells there.
func _each_place(what: Callable) -> void:
	var by_cell := {}
	for v in CityLots.everywhere():
		var c := WorldGrid.cell_of(v.origin)
		if not by_cell.has(c):
			by_cell[c] = []
		by_cell[c].append(v)
	for c: Vector2i in by_cell:
		var cells: Array[Node] = []
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var path := WorldGrid.cell_scene_path(c + Vector2i(dx, dz))
				if ResourceLoader.exists(path):
					cells.append((load(path) as PackedScene).instantiate())
					world.add_child(cells[-1])
		await _ticks(2)
		for v: Venues in by_cell[c]:
			what.call(v)
		for n in cells:
			n.free()

func test_what_is_seen_is_solid() -> bool:
	_setup()
	Venues.baking = true
	CityLots._every = []
	var holes := {}
	var n := [0]
	await _each_place(func(v: Venues) -> void:
		var space := world.get_world_3d().direct_space_state
		for sh in v.shapes:
			if sh.type in [&"roof", &"cone", &"block"]:
				continue
			var box := Venues.bounds(sh)
			var lo := maxf(box.position.y, v.origin.y + Venues.KNEE + 0.02)
			var hi := minf(box.end.y, v.origin.y + Venues.CROWN)
			if hi - lo < 0.05:
				continue
			n[0] += 1
			var q := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = Venues.SLACK + 0.02
			q.shape = ball
			q.collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC
			q.transform.origin = Vector3(box.get_center().x, (lo + hi) * 0.5, box.get_center().z)
			var found := not space.intersect_shape(q, 1).is_empty()
			q.transform.origin.y = v.origin.y + 0.66   # or it stands on something he cannot get onto
			if not found and space.intersect_shape(q, 1).is_empty():
				holes["%s %s %s" % [v.kind, sh.type, box.size.snapped(Vector3.ONE * 0.1)]] = q.transform.origin)
	Venues.baking = false
	CityLots._every = []
	for k: String in holes:
		assert_true(false, "he can walk through: %s at %s" % [k, holes[k]])
	assert_true(n[0] > 5000, "%d things looked at" % n[0])
	print("METRIC %d things at body height, %d not solid" % [n[0], holes.size()])
	world.free()
	return true

func test_he_bumps_into_a_chair() -> bool:
	_setup()
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(40, 1, 40)
	cs.shape = s
	cs.position.y = -0.5
	floor_.add_child(cs)
	world.add_child(floor_)
	var v := Venues.new()
	v._chair(Vector3(0, 0, 0), 0.0)
	var chair := AABB(Vector3(-0.22, 0, -0.22), Vector3(0.44, 0.9, 0.44))
	for so in v.solids():
		_put(so.box)
	var pawn: CharacterPawn = CHARACTER.instantiate()
	world.add_child(pawn)
	for k in 12:
		var from := Vector3(0, 0.02, 2.0).rotated(Vector3.UP, k * TAU / 12.0)
		pawn.teleport(from, 0.0)
		await _ticks(3)
		var nearest := INF
		for i in 70:
			pawn.intent.move = -from.normalized() * (1.0 if k % 2 else 0.4)
			pawn.intent.sprint = k % 3 == 0
			await tree.physics_frame
			nearest = minf(nearest, Vector2(pawn.global_position.x, pawn.global_position.z).length())
			assert_true(not chair.grow(0.1).has_point(pawn.global_position + Vector3.UP * 0.2), "from %d°: he isn't in the chair" % (k * 30))
		assert_true(nearest < 1.0 and pawn.global_position.y < 0.2, "from %d°: he got there and didn't climb it" % (k * 30))
	world.free()
	return true

## Where a pastime sends him, he can stand; and to every chair he can walk up from its front.
func test_room_at_every_pastime() -> bool:
	_setup()
	var him: CharacterPawn = CHARACTER.instantiate()
	world.add_child(him)
	him.pinned = true
	him.process_mode = Node.PROCESS_MODE_DISABLED
	var by_cell := {}
	for e in PastimePlaces.all():
		by_cell[WorldGrid.cell_of(e.pos)] = by_cell.get(WorldGrid.cell_of(e.pos), []) + [e]
	var bad := {}
	var n := 0
	for c: Vector2i in by_cell:
		var cell := (load(WorldGrid.cell_scene_path(c)) as PackedScene).instantiate()
		world.add_child(cell)
		await _ticks(2)
		for e: Dictionary in by_cell[c]:
			n += 1
			var off := Footing.near(him, e.pos).distance_to(e.pos)
			if off > 0.45 and not e.has("seat"):   # (a chair at a table: he comes from its side)
				bad["%s: no room, %.1f m off" % [e.text, off]] = e.pos
			for seat: String in ["seat", "table_seat"]:
				if e.has(seat):
					var yaw: float = e.yaw if seat == "seat" else e.table_yaw
					var by := Footing.by_seat(him, e[seat], yaw)
					if not Footing.room(him, by) or by.distance_to(e[seat]) > 1.0:
						bad["%s: cannot get to the %s" % [e.text, seat]] = e[seat]
					elif (by - e[seat]).normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, yaw)) < -0.1:
						bad["%s: sits down from behind" % e.text] = e[seat]
		cell.free()
	for k: String in bad:
		assert_true(false, "%s, at %s" % [k, bad[k]])
	print("METRIC %d pastimes" % n)
	world.free()
	return true

func test_round_the_table() -> bool:
	_setup()
	_put(AABB(Vector3(-1.5, 0, -2.4), Vector3(3, 0.8, 0.8)))
	_put(AABB(Vector3(-0.22, 0, -4.22), Vector3(0.44, 0.45, 0.44)))        # a chair behind it, its back to him
	_put(AABB(Vector3(-0.22, 0.45, -4.02), Vector3(0.44, 0.5, 0.05)))
	var him: CharacterPawn = CHARACTER.instantiate()
	world.add_child(him)
	him.teleport(Vector3.ZERO, 0.0)
	him.pinned = true
	await _ticks(3)
	var anim := PedAnimator.borrow(him)
	var seat := Vector3(0, 0, -4)
	var w := WalkTo.to_seat(him, anim, [seat + Vector3(0, 0, -0.6)], seat, 0.0, "sit_chair_idle_neutral_01")
	var n := 0
	while not w.step(1.0 / 60.0) and n < 900:
		n += 1
		if w._slide < 0.0:
			assert_true(Footing.room(him, him.global_position) or not w.path.is_empty() and n < 3, "nothing in him at %s" % him.global_position)
		elif w._slide < 0.1:
			assert_true(him.global_position.z < seat.z - 0.3, "he stands in front of it before he sits (%s)" % him.global_position)
	assert_true(him.global_position.distance_to(seat) < 0.02, "he sits")
	assert_true(n < 600, "in %.1f s" % (n / 60.0))
	var up := WalkTo.from_seat(him, anim, [seat + Vector3(0, 0, -0.6)], 0.0)
	n = 0
	while not up.step(1.0 / 60.0) and n < 300:
		n += 1
	assert_true(Footing.room(him, him.global_position), "and is clear of it when he gets up")
	world.free()
	return true

## What is drawn, triangle by triangle: wherever something can be seen at body height there is
## something solid. Returns how many places were looked at. Out in the country it is the places that
## count (the land between them has no level ground; its trunks and fences have their own test).
func _look_at_drawn(root_: Node, bad: Dictionary, here: Array[Venues], core: bool) -> int:
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	q.shape = ball
	q.collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC
	var seen := {}
	for mi: MeshInstance3D in root_.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.global_transform
		var f := mi.mesh.get_faces()
		var lift := Vector3.ZERO
		if mi.name == &"LandRoads":
			continue
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var c := xf * f[i + 2]
			if not core:
				var level := NAN
				for v: LandPlaces in here:
					if absf(a.x - v.origin.x) < v.half.x and absf(a.z - v.origin.z) < v.half.y:
						level = v.origin.y
				if is_nan(level):
					continue
				a.y -= level
				b.y -= level
				c.y -= level
				lift.y = level
			if maxf(a.y, maxf(b.y, c.y)) < 0.5 or minf(a.y, minf(b.y, c.y)) > 1.7:
				continue
			var k := clampi(int(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 2.0), 1, 16)
			for u in k:
				for v in k - u:
					var p := a + (b - a) * ((u + 0.33) / k) + (c - a) * ((v + 0.33) / k)
					var key := Vector3i((p / 0.4).round())
					if p.y < 0.5 or p.y > 1.7 or seen.has(key):
						continue
					if (not core or maxf(absf(p.x), absf(p.z)) > 760.0) and minf(fposmod(p.x + 4.0, WorldGrid.CELL_SIZE), fposmod(p.z + 4.0, WorldGrid.CELL_SIZE)) < 8.0:
						continue   # across the border of two cells: the body may belong to the other one
					seen[key] = true
					q.transform.origin = p + lift
					if space.intersect_shape(q, 1).is_empty():
						bad["%s/%s at %s" % [mi.get_parent().name, mi.name, (p + lift).snapped(Vector3.ONE * 0.1)]] = true
	return seen.size()

func test_what_is_drawn_is_solid_and_the_pavements_are_free() -> bool:
	_setup()
	var bad := {}
	var n := 0
	var paved := 0
	var steps := {}   # cell -> where a couple walking abreast sets its feet
	for a in Sidewalks.everywhere():
		for b in Sidewalks.neighbours(a):
			if str(b) < str(a):
				continue
			var from := Sidewalks.pos(a)
			var d := (Sidewalks.pos(b) - from).normalized()
			for i in int(from.distance_to(Sidewalks.pos(b)) / 0.4):
				for s: float in [-Stroll.APART, Stroll.APART]:
					var p := from + d * i * 0.4 + d.cross(Vector3.UP) * s
					var c := WorldGrid.cell_of(p)
					if not steps.has(c):
						steps[c] = PackedVector3Array()
					steps[c].append(p)
	var body := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.3
	body.shape = capsule
	body.collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC
	for x in range(-8, 10):
		for z in range(-9, 10):
			var c := Vector2i(x, z)
			if not CityLayout.in_core(c) and not LandPlaces.all().any(func(v: Venues) -> bool: return WorldGrid.ring_distance(WorldGrid.cell_of(v.origin), c) <= 1):
				continue
			var cell := (load(WorldGrid.cell_scene_path(c)) as PackedScene).instantiate()
			world.add_child(cell)
			await _ticks(2)
			var here: Array[Venues] = []
			for v in LandPlaces.all():
				if WorldGrid.ring_distance(WorldGrid.cell_of(v.origin), c) <= 1:
					here.append(v)
			n += _look_at_drawn(cell, bad, here, CityLayout.in_core(c))
			for p: Vector3 in steps.get(c, PackedVector3Array()):
				paved += 1
				body.transform.origin = p + Vector3.UP * 1.05
				if not world.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty():
					bad["on the pavement at %s" % p.snapped(Vector3.ONE * 0.1)] = true
			cell.free()
	for k: String in bad.keys().slice(0, 20):
		assert_true(false, k)
	assert_true(n > 50000 and paved > 100000, "looked everywhere (%d, %d)" % [n, paved])
	print("METRIC %d drawn places, %d steps on the pavement, %d bad" % [n, paved, bad.size()])
	world.free()
	return true

## Cars and people are in the way too.
func test_cars_and_people_are_solid() -> bool:
	_setup()
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(60, 1, 60)
	cs.shape = s
	cs.position.y = -0.5
	floor_.add_child(cs)
	world.add_child(floor_)
	var car := (load("res://actors/vehicle/sedan.tscn") as PackedScene).instantiate() as Node3D
	world.add_child(car)
	car.global_position = Vector3(0, 0.6, 0)
	var ped: CharacterPawn = CHARACTER.instantiate()
	world.add_child(ped)
	ped.teleport(Vector3(15, 0.02, 0), 0.0)
	ped.collision_layer = Layers.NPC
	ped.pinned = true
	var pawn: CharacterPawn = CHARACTER.instantiate()
	world.add_child(pawn)
	await _ticks(60)
	for run: Array in [[Vector3(5, 0.02, 0), car], [Vector3(0, 0.02, 7), car], [Vector3(15, 0.02, 4), ped]]:
		pawn.teleport(run[0], 0.0)
		await _ticks(3)
		var to: Vector3 = ((run[1] as Node3D).global_position - run[0]) * Vector3(1, 0, 1)
		var nearest := INF
		for i in 100:
			pawn.intent.move = to.normalized()
			await tree.physics_frame
			nearest = minf(nearest, ((pawn.global_position - (run[1] as Node3D).global_position) * Vector3(1, 0, 1)).length())
		assert_true(nearest < to.length() - 1.0, "he walked up to it")
		assert_true(nearest > 0.5, "and not into it (%.2f m)" % nearest)
	world.free()
	return true
