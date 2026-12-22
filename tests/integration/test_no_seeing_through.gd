extends TestCase
## The camera stays in the room he is in: on the whole way from his flat to the street, on the
## roof, and in every room of the city he can walk into, however the mouse is turned.

const RIG := preload("res://camera/camera_rig.tscn")

var world: Node3D
var rig: CameraRig
var him: Node3D
var bad := {}
var looks := 0

func _setup() -> void:
	world = Node3D.new()
	tree.root.add_child(world)
	him = Node3D.new()
	him.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(him)
	rig = RIG.instantiate()
	world.add_child(rig)
	rig.set_target(him)
	rig.set_process(false)

func _cell(at: Vector3, had: Dictionary) -> void:
	var c := WorldGrid.cell_of(at)
	if had.has(c):
		return
	had[c] = (load(WorldGrid.cell_scene_path(c)) as PackedScene).instantiate()
	world.add_child(had[c])

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Looks round from `at` (where his feet are) in every direction, turning fast.
func _look_round(at: Vector3, where: String, inside := Callable()) -> void:
	var space := world.get_world_3d().direct_space_state
	him.global_position = at
	var head := at + Vector3.UP * 1.5
	for mode: String in ["OrbitFollow", "AimShoulder"]:
		rig.set_behaviour(rig.behaviour_named(mode))
		for i in 12 * 5:
			rig.yaw = i * TAU / 12.0 + 0.1
			rig.pitch = deg_to_rad([-60.0, -30.0, -10.0, 15.0, 40.0][i % 5])
			if i % 7 == 0:
				rig.cut()
			rig._process(0.016 if i % 3 else 0.1)
			looks += 1
			var cam := rig.camera
			var pts: Array[Vector3] = [cam.global_position]
			var h := tan(deg_to_rad(cam.fov * 0.5)) * cam.near
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					pts.append(cam.global_transform * Vector3(sx * h * 1.78, sy * h, -cam.near))
			var from := head
			for p: Vector3 in [rig.pivot.global_position] + pts:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, p, rig.arm.collision_mask))
				if not hit.is_empty():
					bad[where] = "%s: from %s to %s there is something at %s" % [mode, from, p, hit.position]
				if from == head:
					from = rig.pivot.global_position
			if inside.is_valid() and not inside.call(cam.global_position):
				bad[where] = "%s: standing at %s, the camera is outside, at %s" % [mode, at, cam.global_position]

## Is there room for him to stand?
func _free(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.35
	c.height = 1.8
	q.shape = c
	q.transform.origin = at + Vector3.UP
	q.collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC
	return world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _at_a_door(at: Vector3) -> bool:
	for d in world.find_children("*", "SwingDoor", true, false):
		if absf(d.to_local(at).z) < 0.5 and absf(d.to_local(at).x) < 1.5:
			return true
	return false

func _end() -> void:
	for k: String in bad:
		assert_true(false, "%s: %s" % [k, bad[k]])
	world.free()

func test_from_the_flat_to_the_street() -> bool:
	_setup()
	world.add_child(Flat.new())
	world.add_child(Stairwell.new())
	var had := {}
	for d: Vector3 in [Vector3.ZERO, Vector3(20, 0, 20), Vector3(-20, 0, -20)]:
		_cell(Vector3(Flat.LOT.x, 0, Flat.LOT.y) + d, had)
	await _ticks(3)
	var way := Stairwell.way_down()
	for i in way.size() - 1:
		var n := maxi(1, int(way[i].distance_to(way[i + 1]) / 0.8))
		for k in n:
			for side: float in [-0.55, 0.0, 0.55]:   # along the walls too
				var at := way[i].lerp(way[i + 1], float(k) / n)
				if absf(way[i + 1].y - way[i].y) > 0.5:
					at.x += side
				var home := Stairwell.inside(at) and at.y < 20.0 and Stairwell.inside(at + Vector3(0, 0, 0.6))
				if _at_a_door(at):   # (shut: nobody is there to open it)
					continue
				_look_round(at, "stairs, %d" % i, (func(p: Vector3) -> bool: return Stairwell.inside(p)) if home else Callable())
	for x in 8:
		for z in 6:
			var at := Flat.ORIGIN + Vector3(-3.9 + x * 1.1, 0, -2.9 + z * 1.15)
			if not _free(at):
				continue
			_look_round(at, "flat", func(p: Vector3) -> bool: return Flat.inside(p))
	print("METRIC looked %d times" % looks)
	_end()
	return true

func test_rooms_of_the_city() -> bool:
	_setup()
	var n := 0
	for v in CityLots.everywhere():
		var had := {}
		for r: Dictionary in v.rooms:
			_cell(r.pos, had)
		if had.is_empty():
			continue
		await _ticks(2)
		for r: Dictionary in v.rooms:
			n += 1
			var s: Vector2 = r.size
			for q: Vector2 in [Vector2.ZERO, Vector2(-0.42, -0.35), Vector2(0.42, 0.35), Vector2(-0.42, 0.4), Vector2(0.42, -0.35)]:
				var at := Vector3(r.pos.x + q.x * s.x, 0.06, r.pos.z + q.y * s.y)
				if _free(at):
					_look_round(at, "%s at %s" % [v.kind, at])
		for c: Vector2i in had:
			had[c].free()
	assert_true(n > 40, "%d rooms" % n)
	print("METRIC %d rooms, looked %d times" % [n, looks])
	_end()
	return true
