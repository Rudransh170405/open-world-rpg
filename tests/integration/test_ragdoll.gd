extends StoryCase
## Bodies that physics has: they fall the way they are hit, hold together, lie on the ground, and
## who still lives gets up again.

func _man(at: Vector3, yaw := 0.0) -> CharacterPawn:
	var p := CHARACTER.instantiate() as CharacterPawn
	scene.add_child(p)
	p.teleport(at, yaw)
	return p

func _hit(p: CharacterPawn, amount: float, push: Vector3, type := DamageEvent.Type.MELEE) -> void:
	p.health.apply_damage(DamageEvent.make(amount, type, player, p.global_position + Vector3.UP * 1.3, push))

## How far a hinge is bent (degrees, + the way it should).
func _bend(r: Ragdoll, i: int) -> float:
	var on: int = Ragdoll.PARTS[i][2]
	var sk := r.get_skeleton()
	var rel := func(k: int) -> Basis: return r.bodies[k].global_basis * sk.get_bone_global_rest(r._bones[k]).basis.orthonormalized().inverse()
	var a: Basis = rel.call(on)
	var b: Basis = rel.call(i)
	var q := (a.inverse() * b).get_rotation_quaternion()
	var axis: Vector3 = Ragdoll.PARTS[i][6]
	if String(Ragdoll.PARTS[i][0]).begins_with("Right"):
		axis = axis * Vector3(1, -1, 1)
	return rad_to_deg(wrapf(q.get_angle(), -PI, PI)) * signf(q.get_axis().dot(axis))

func _joint_gap(r: Ragdoll) -> float:
	var sk := r.get_skeleton()
	var worst := 0.0
	for i in range(1, r.bodies.size()):
		var on: int = Ragdoll.PARTS[i][2]
		var pa := sk.get_bone_global_rest(r._bones[on])
		var pb := sk.get_bone_global_rest(r._bones[i]).origin
		var at := r.bodies[on].global_transform * (Transform3D(pa.basis.orthonormalized(), pa.origin).affine_inverse() * pb)
		worst = maxf(worst, at.distance_to(r.bodies[i].global_position))
	return worst

func test_killed_he_falls() -> bool:
	await setup()
	var worst := {gap = 0.0, back = 0.0, far = 0.0, low = INF}
	var lengths: Array = []
	for k in 6:
		var p := _man(Vector3(10 + k * 6, 0, 0), k * 1.1)
		await ticks(20)
		var from := p.global_position
		var dir := Vector3.FORWARD.rotated(Vector3.UP, k * 0.9)
		_hit(p, 500.0, dir * (2.0 + k * 1.6))
		assert_true(p.fallen() and p.health.dead, "physics has him")
		var n := 0
		while p.ragdoll.phase == Ragdoll.Phase.DOWN and n < 600:
			n += 1
			await tree.physics_frame
			if p.ragdoll.bodies.is_empty():
				break
			worst.gap = maxf(worst.gap, _joint_gap(p.ragdoll))
			for i: int in [4, 6, 8, 10]:
				var b := _bend(p.ragdoll, i)
				worst.back = minf(worst.back, b)
				worst.far = maxf(worst.far, b)
			for b in p.ragdoll.bodies:
				worst.low = minf(worst.low, b.global_position.y)
		lengths.append(n / 60.0)
		assert_eq(p.ragdoll.phase, Ragdoll.Phase.LYING, "he comes to rest")
		await tree.process_frame
		await tree.process_frame
		var sk := p.ragdoll.get_skeleton()
		var head := 9.0
		for a: BoneAttachment3D in sk.find_children("Hurt_*", "BoneAttachment3D", false, false):
			head = minf(head, a.global_position.y) if a.bone_name == "Hips" else head
		assert_true(head < 0.45, "and lies (hips at %.2f m)" % head)
		assert_true((p.global_position - from).dot(dir) > 0.1, "the way he was hit (%.1f m)" % (p.global_position - from).dot(dir))
		p.free()
	print("    METRIC joints apart %.3f m, elbows and knees %.0f..%.0f deg, lowest %.2f m, at rest after %s s" % [worst.gap, worst.back, worst.far, worst.low, lengths])
	assert_true(worst.gap < 0.09, "he holds together (%.3f m)" % worst.gap)
	assert_true(worst.back > -25.0 and worst.far < 160.0, "elbows and knees bend one way (%.0f..%.0f)" % [worst.back, worst.far])
	assert_true(worst.low > -0.05, "not through the floor (%.2f)" % worst.low)
	assert_eq(Ragdoll.live, 0, "nothing left over")
	await done()
	return true

func test_he_gets_up() -> bool:
	await setup()
	for k in 4:
		var p := _man(Vector3(10 + k * 6, 0, 0), k * 1.5)
		await ticks(20)
		assert_true(p.fall(Vector3(sin(k * 2.0) * 9.0, 4.0, cos(k * 2.0) * 9.0), p.global_position + Vector3.UP * 1.3, player), "thrown")
		assert_true(p.animator.knocked_down() and p.suspended, "he can't do anything")
		var n := 0
		var jump := 0.0
		var was := Vector3.INF
		var hurt: BoneAttachment3D
		for a: BoneAttachment3D in p.find_children("Hurt_Hips", "BoneAttachment3D", true, false):
			hurt = a
		while p.fallen() and n < 900:
			n += 1
			await tree.physics_frame
			await tree.process_frame
			var h := hurt.global_position
			if was != Vector3.INF:
				jump = maxf(jump, h.distance_to(was))
			was = h
		assert_true(not p.fallen() and not p.suspended and p.collision_layer != 0, "up again after %.1f s" % (n / 60.0))
		assert_true(jump < 0.45, "without a jump (%.2f m in a frame)" % jump)
		var tall := 0.0
		for i in 30:   # (he may bow or stretch right after)
			await tree.physics_frame
			tall = maxf(tall, hurt.global_position.y)
		assert_true(absf(tall - 1.0) < 0.15 and absf(p.global_position.y) < 0.1, "on his feet (hips %.2f)" % tall)
		p.intent.move = Vector3(1, 0, 0)
		var x := p.global_position.x
		for i in 30:
			p.intent.move = Vector3(1, 0, 0)
			await tree.physics_frame
		assert_true(p.global_position.x > x + 0.5, "and walks")
		if k == 0:
			print("    METRIC up after %.1f s, largest step of the hips %.2f m" % [n / 60.0, jump])
		p.free()
	await done()
	return true

func test_into_a_wall() -> bool:
	await setup()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 6, 0.5)
	cs.shape = box
	wall.add_child(cs)
	scene.add_child(wall)
	wall.global_position = Vector3(20, 3, -5)
	var p := _man(Vector3(20, 0, 0))
	await ticks(20)
	p.fall(Vector3(0, 3, -13), p.global_position + Vector3.UP, player)
	await ticks(90)
	assert_true(p.ragdoll.slammed and p.health.health < p.health.max_health, "the wall hurts (%.0f)" % p.health.health)
	assert_true(p.global_position.z > -4.9, "and holds (%.1f)" % p.global_position.z)
	# into somebody else
	var a := _man(Vector3(40, 0, 0))
	var b := _man(Vector3(40, 0, -4))
	await ticks(20)
	a.fall(Vector3(0, 2, -12), a.global_position + Vector3.UP, player)
	await ticks(60)
	assert_true(b.fallen() and b.health.health < b.health.max_health, "he takes the next one with him")
	await done()
	return true

func test_who_stays_standing() -> bool:
	await setup()
	assert_true(not player.fall(Vector3(0, 5, 15)), "Cole never falls while he lives")
	var boss := _man(Vector3(10, 0, 0))
	Shades.toughen(boss, 600.0)
	await ticks(10)
	assert_true(not boss.fall(Vector3(8, 2, 0)), "a boss isn't thrown by a little")
	assert_true(boss.fall(Vector3(14, 5, 0)), "but by a lot")
	var many := 0
	var all: Array = []
	for i in 10:
		var p := _man(Vector3(10 + i * 3, 0, 20))
		all.append(p)
		await ticks(1)
		_hit(p, 500.0, Vector3(0, 0, 4))
		many += 1 if p.fallen() else 0
	assert_true(many <= Ragdoll.MOST and Ragdoll.live <= Ragdoll.MOST, "not too many at once (%d)" % many)
	for p: CharacterPawn in all:
		assert_true(p.animator.dead(), "the others fall with a clip")
	# he dies, and wakes up somewhere else
	player.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.MELEE, boss, player.global_position + Vector3.UP, Vector3(0, 0, 3)))
	var fell := player.fallen()
	await ticks(60)
	player.health.reset()
	player.teleport(Vector3(-50, 0, -50))
	await ticks(5)
	assert_true(not player.fallen() and not player.suspended and player.global_position.distance_to(Vector3(-50, 0, -50)) < 1.0, "back on his feet (%s)" % fell)
	await done()
	await ticks(3)
	assert_eq(Ragdoll.live, 0, "nothing left over")
	return true

func test_run_over_and_what_it_costs() -> bool:
	await setup()
	var car := (load("res://actors/vehicle/sedan.tscn") as PackedScene).instantiate() as VehiclePawn
	scene.add_child(car)
	car.global_position = Vector3(30, 0.6, 20)
	await ticks(60)
	var one := _man(Vector3(30, 0, 5))
	await ticks(10)
	var from := one.global_position
	for i in 90:
		car.linear_velocity = Vector3(0, car.linear_velocity.y, -14)
		await tree.physics_frame
	assert_true(one.fallen() or one.health.dead, "a car throws him down")
	assert_true(one.global_position.distance_to(from) > 2.0, "and some way (%.1f m)" % one.global_position.distance_to(from))
	car.queue_free()
	# as many as may fall at once
	var t := {base = 0.0, down = 0.0}
	var people: Array[CharacterPawn] = []
	for i in Ragdoll.MOST:
		people.append(_man(Vector3(-20 - i * 2, 0, -20)))
	await ticks(120)
	for phase: String in ["base", "down"]:
		if phase == "down":
			for p in people:
				p.fall(Vector3(3, 3, 5), Vector3.INF, null)
		var all: Array[float] = []
		for i in 60:
			var a := Time.get_ticks_usec()
			await tree.physics_frame
			await tree.process_frame
			all.append((Time.get_ticks_usec() - a) / 1000.0)
		all.sort()
		t[phase] = all[30]
	print("    METRIC a frame with %d standing %.2f ms, with %d falling %.2f ms" % [people.size(), t.base, people.size(), t.down])
	assert_true(t.down < t.base + 12.0, "affordable (%.1f ms more)" % (t.down - t.base))
	await done()
	return true

func test_a_blow_shows_and_the_last_one_is_slow() -> bool:
	await setup()
	var p := _man(Vector3(10, 0, 0))
	await ticks(20)
	_hit(p, 10.0, Vector3(0, 0, -4))
	var bent := 0.0
	for i in 20:
		await tree.process_frame
		var f := p.animator._flex
		if f != null:
			bent = maxf(bent, (f._x[0] as Vector3).length())
	assert_true(bent > 0.08 and bent < 0.75, "his chest gives way (%.2f)" % bent)
	await ticks(120)
	assert_true(not p.animator._flex.active, "and is still again")
	var feel := HitFeel.new()
	scene.add_child(feel)
	feel.last_blow()
	assert_near(Engine.time_scale, HitFeel.LAST_SCALE, 0.01, "slow")
	var t := Time.get_ticks_msec()
	while Engine.time_scale < 1.0 and Time.get_ticks_msec() - t < 3000:
		await tree.process_frame
	assert_eq(Engine.time_scale, 1.0, "and time goes on")
	assert_true(not feel.stopped(), "over")
	await done()
	return true
