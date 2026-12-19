extends TestCase
## A hitscan-style ray finds a hurtbox on the `hurtbox` layer, and a wall in front blocks it.

func test_ray_hits_hurtbox_not_through_wall() -> bool:
	var scene := Node3D.new()
	tree.root.add_child(scene)
	var actor := Node3D.new()
	actor.position = Vector3(0, 1, -10)
	scene.add_child(actor)
	var h := HealthComponent.new()
	actor.add_child(h)
	var hb := Hurtbox.new()
	hb.part = Hurtbox.Part.HEAD
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	shape.shape = sphere
	hb.add_child(shape)
	actor.add_child(hb)
	await tree.physics_frame
	await tree.physics_frame
	var space := scene.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, 1, 0), Vector3(0, 1, -20),
			Layers.WORLD_STATIC | Layers.TERRAIN | Layers.HURTBOX)
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	assert_true(hit.get("collider") == hb, "ray hits the hurtbox")
	if hit.get("collider") == hb:
		(hit.collider as Hurtbox).receive(DamageEvent.make(25, DamageEvent.Type.BULLET, null, hit.position))
		assert_near(h.health, 50.0, 0.001, "headshot through the ray")
	# a wall between shooter and target
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD_STATIC
	var ws := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 4, 0.3)
	ws.shape = box
	wall.add_child(ws)
	wall.position = Vector3(0, 1, -5)
	scene.add_child(wall)
	await tree.physics_frame
	await tree.physics_frame
	hit = space.intersect_ray(q)
	assert_true(hit.get("collider") == wall, "the wall blocks the shot")
	scene.free()
	return true
