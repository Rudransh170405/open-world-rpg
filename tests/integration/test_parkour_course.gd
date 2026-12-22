extends TestCase
## The parkour course behind the city spawn: every piece triggers the move it was built for
## (vaults on railings, fence and barrier; climbs on crates, brick wall and container; the big
## drop off the container tower).

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D
var course: ParkourCourse

func _setup() -> CharacterPawn:
	await _ticks(1)
	scene = Node3D.new()
	tree.root.add_child(scene)
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	cs.shape = box
	b.add_child(cs)
	b.position = Vector3(0, -0.5, 0)
	scene.add_child(b)
	course = ParkourCourse.new()
	scene.add_child(course)
	course.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(5, 0, 3))   # any placement works
	var pawn: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(pawn)
	pawn.teleport(Vector3(-40, 0, 0), 0.0)
	await _ticks(10)
	return pawn

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## What the jump key would do at course-local `at` (on the ground, or `y` up), facing local +X.
func _probe_at(pawn: CharacterPawn, at: Vector3, z_offsets := [0.0, 0.7, -0.7]) -> Array[StringName]:
	var out: Array[StringName] = []
	for dz: float in z_offsets:
		pawn.teleport(course.global_transform * (at + Vector3(0, 0, dz)), 0.0)
		await _ticks(2)
		var dir := course.global_basis.x
		var r := pawn.parkour.probe(dir)
		out.append(r.get("kind", &"") as StringName)
	return out

func _all(kinds: Array[StringName], want: StringName) -> bool:
	for k in kinds:
		if k != want:
			return false
	return true

func test_course_vaults() -> bool:
	var pawn := await _setup()
	for x: float in [3.0, 8.0, 13.0, 18.0]:   # railing, fence, railing, barrier (lane 1, z = -4)
		var k := await _probe_at(pawn, Vector3(x - 0.75, 0.05, -4.0))
		assert_true(_all(k, &"vault"), "vault at x=%.0f (%s)" % [x, k])
	scene.free()
	return true

func test_course_climbs() -> bool:
	var pawn := await _setup()
	var k := await _probe_at(pawn, Vector3(3.0 - 1.1, 0.05, 0.0), [0.0])
	assert_eq(k[0], &"climb", "crate hop")
	k = await _probe_at(pawn, Vector3(11.0 - 2.1, 0.05, 0.0))
	assert_true(_all(k, &"climb"), "brick wall climb (%s)" % [k])
	k = await _probe_at(pawn, Vector3(20.0 - 3.6, 0.05, 0.0))
	assert_true(_all(k, &"climb"), "container climb (%s)" % [k])
	scene.free()
	return true

func test_course_big_drop() -> bool:
	var pawn := await _setup()
	# on top of the upper tower container (5.2 m), at its +X end, facing out
	var k := await _probe_at(pawn, Vector3(30.5 + 2.6, 5.25, 1.0), [0.0])
	assert_true(k[0] != &"", "a move off the tower top (%s)" % k[0])
	scene.free()
	return true

func test_vault_carries_him_over() -> bool:
	var pawn := await _setup()
	pawn.teleport(course.global_transform * Vector3(2.25, 0.05, -4.3), 0.0)
	await _ticks(5)
	var dir := course.global_basis.x
	pawn.intent.move = dir
	pawn.intent.jump_pressed = true
	pawn.intent.jump_held = true
	await _ticks(2)
	pawn.intent.jump_held = false
	var guard := 0
	while pawn.parkour.active and guard < 600:
		pawn.intent.move = Vector3.ZERO
		await tree.physics_frame
		guard += 1
	await _ticks(20)
	var local := course.global_transform.affine_inverse() * pawn.global_position
	assert_true(local.x > 3.3, "landed past the railing (local x %.2f)" % local.x)
	assert_near(local.y, 0.0, 0.15, "on the ground")
	scene.free()
	return true

const PARTS: Array[String] = ["Hips", "Spine1", "Spine2", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand",
	"LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]

## Over everything on the course and boxes of every height, from close by and from a step away: no
## part of him ever goes into what he climbs, vaults or jumps down from.
func test_never_through_the_box() -> bool:
	var pawn := await _setup()
	var starts: Array[Array] = []
	for gap: float in [0.38, 0.75]:
		for piece: Array in [[2.95, -4.0], [7.93, -4.2], [12.95, -4.0], [17.7, -4.0], [2.4, 0.0], [9.5, 0.0], [17.0, 0.0], [25.0, -1.6], [37.4, -4.0]]:
			starts.append([Vector3(piece[0] - gap, 0.02, piece[1]), "piece at x %.1f" % piece[0]])
	starts.append([Vector3(30.5 + 2.6, 5.22, 1.0), "off the tower"])
	starts.append([Vector3(11.0 + 1.2, 2.02, 0.0), "off the wall"])
	var n := 0
	for h: float in [0.5, 0.7, 0.9, 1.1, 1.3, 1.5, 1.7, 1.9, 2.1, 2.3, 2.5, 2.8, 3.1]:
		course._solid(Vector3(100.0 + n * 6.0, h * 0.5, 0), Vector3(2, h, 3), Color.WHITE, 1.0, 0.0)
		starts.append([Vector3(99.0 + n * 6.0 - 0.5, 0.02, 0), "a box %.1f m high" % h])
		n += 1
	course._solid(Vector3(140, -0.5, 0), Vector3(120, 1, 30), Color.WHITE, 1.0, 0.0)
	await _ticks(2)
	var space := pawn.get_world_3d().direct_space_state
	var bad := {}
	var moves := 0
	var sk := pawn.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var seen := {}   # the pose as it is drawn, with HipsHold (outside this signal it is the bare clip)
	sk.skeleton_updated.connect(func() -> void:
		for part in PARTS:
			seen[part] = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(part))).origin)
	for s: Array in starts:
		pawn.teleport(course.global_transform * (s[0] as Vector3), atan2(-course.global_basis.x.x, -course.global_basis.x.z))
		await _ticks(6)
		var m := pawn.parkour.probe(course.global_basis.x)
		assert_true(pawn.parkour.start(m), "%s: he does something about it" % s[1])
		moves += 1
		while pawn.parkour.active or pawn.parkour._settle > 0.0:
			await tree.physics_frame
			await tree.process_frame
			for part in PARTS:
				var at: Vector3 = seen[part]
				var q := PhysicsPointQueryParameters3D.new()
				q.collision_mask = Layers.WORLD_STATIC
				q.position = at
				var hit := space.intersect_point(q, 1)
				if not hit.is_empty() and at.y > 0.03 and _depth(hit[0].collider, at) > 0.07:
					bad["%s: his %s" % [s[1], part]] = "%.2f m deep at %.2f of the %s" % [_depth(hit[0].collider, at), pawn.parkour._t / pawn.parkour._len, m.kind]
	for k: String in bad:
		assert_true(false, "%s %s" % [k, bad[k]])
	print("METRIC %d moves over and off things" % moves)
	scene.free()
	return true

## How far inside the box a point is.
func _depth(body: Node3D, at: Vector3) -> float:
	var half := ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size * 0.5
	var p := body.to_local(at).abs()
	return minf(minf(half.x - p.x, half.y - p.y), half.z - p.z)
