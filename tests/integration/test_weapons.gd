extends TestCase
## Weapons (M3 step 2): damage falloff, fire rate, ammo and reload, hitscan damage and body
## parts, the muzzle check (no shooting through a wall the aim ray sees past), the punch hit
## window, the character's bone hurtboxes, and the aim/punch animation layers.

const CHARACTER := preload("res://actors/character/character.tscn")
const PISTOL := preload("res://combat/weapons/pistol.tres")

var scene: Node3D

func _setup() -> CharacterPawn:
	scene = Node3D.new()
	tree.root.add_child(scene)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD_STATIC
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	fs.shape = box
	fs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	scene.add_child(floor_body)
	var pawn: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(pawn)
	pawn.teleport(Vector3.ZERO, 0.0)
	pawn.weapons.rng.seed = 7
	return pawn

func _dummy(at: Vector3) -> TargetDummy:
	var d := TargetDummy.new()
	d.reset_time = 100.0
	scene.add_child(d)
	d.global_position = at
	return d

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _equip(pawn: CharacterPawn, id: StringName) -> void:
	for i in pawn.weapons.weapons.size():
		if pawn.weapons.weapons[i].id == id:
			pawn.weapons.equip(i)
	await _ticks(20)   # past the raise time

func test_damage_falloff() -> bool:
	assert_near(PISTOL.damage_at(5.0), 25.0, 0.001, "full damage up close")
	assert_near(PISTOL.damage_at(35.0), 18.75, 0.001, "half way down the falloff")
	assert_near(PISTOL.damage_at(50.0), 12.5, 0.001, "min damage at falloff end")
	assert_near(PISTOL.damage_at(100.0), 12.5, 0.001, "stays at min")
	assert_eq(PISTOL.damage_at(500.0), 0.0, "nothing past max range")
	return true

func test_fire_rate_ammo_reload() -> bool:
	var pawn := _setup()
	var w := pawn.weapons
	await _equip(pawn, &"rifle")
	assert_eq(w.ammo(), 30, "full magazine")
	var heard := {"n": 0, "loud": 0.0}
	var on_shot := func(_p: Vector3, _s: Node, loud: float) -> void:
		heard.n += 1
		heard.loud = loud
	Events.shot_fired.connect(on_shot)
	for i in 60:   # hold the trigger for 1 s
		pawn.intent.fire_held = true
		await tree.physics_frame
	pawn.intent.fire_held = false
	print("    rifle: %d shots in 1 s (interval %.2f s)" % [w.shots, w.current().fire_interval])
	assert_true(w.shots >= 9 and w.shots <= 11, "rifle fires ~10/s while held (got %d)" % w.shots)
	assert_eq(w.ammo(), 30 - w.shots, "one round per shot")
	assert_eq(heard.n, w.shots, "every shot is heard on the bus")
	assert_eq(heard.loud, 100.0, "rifle loudness")
	pawn.intent.reload_pressed = true
	await _ticks(2)
	assert_true(w.is_reloading(), "reloading")
	pawn.intent.fire_pressed = true
	await _ticks(2)
	assert_eq(w.ammo(), 30 - w.shots, "can't fire while reloading")
	await _ticks(125)   # 2.0 s reload
	assert_true(not w.is_reloading(), "reload done")
	assert_eq(w.ammo(), 30, "magazine refilled")
	assert_eq(w.reserve_ammo(), 120 - w.shots, "reserve paid for it")
	# semi-auto pistol: holding fires once
	await _equip(pawn, &"pistol")
	var before := w.shots
	pawn.intent.fire_pressed = true
	for i in 30:
		pawn.intent.fire_held = true
		await tree.physics_frame
	assert_eq(w.shots - before, 1, "pistol is semi-automatic")
	# empty magazine: a trigger pull reloads by itself
	w.mag[w.index] = 0
	pawn.intent.fire_pressed = true
	await _ticks(2)
	assert_true(w.is_reloading(), "dry fire starts a reload")
	Events.shot_fired.disconnect(on_shot)
	scene.free()
	return true

func test_hitscan_damage_and_parts() -> bool:
	var pawn := _setup()
	var w := pawn.weapons
	await _equip(pawn, &"pistol")
	var d := _dummy(Vector3(0, 0, -10))
	await _ticks(3)
	pawn.intent.aim = true
	pawn.intent.aim_origin = pawn.eye_position()
	pawn.intent.aim_direction = (Vector3(0, 1.25, -10) - pawn.eye_position()).normalized()
	pawn.intent.fire_pressed = true
	await _ticks(3)
	assert_near(d.health.health, 75.0, 0.01, "torso shot at 10 m: 25 damage")
	await _ticks(20)
	pawn.intent.aim_direction = (Vector3(0, 1.75, -10) - pawn.eye_position()).normalized()
	pawn.intent.fire_pressed = true
	await _ticks(3)
	assert_near(d.health.health, 25.0, 0.01, "head shot: ×2")
	scene.free()
	return true

func test_muzzle_blocked_by_wall() -> bool:
	var pawn := _setup()
	var w := pawn.weapons
	await _equip(pawn, &"pistol")
	pawn.intent.aim = true
	pawn.intent.aim_direction = Vector3.FORWARD
	await _ticks(30)   # arm raised, gun in the hand
	var muzzle := w.muzzle_position()
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	var target := muzzle + fwd * 10.0
	var d := _dummy(Vector3(target.x, 0, target.z))
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD_STATIC
	var ws := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 4, 0.3)
	ws.shape = box
	wall.add_child(ws)
	scene.add_child(wall)
	wall.global_position = Vector3(muzzle.x, 1.5, muzzle.z - 5.0)
	await _ticks(3)
	var hits := {"wall": false}
	w.fired.connect(func(_m: Vector3, _e: Vector3, hit: Dictionary) -> void: hits.wall = hit.get("collider") == wall)
	# The aim ray starts 1 m to the right: it passes the wall and would hit the dummy.
	var origin := muzzle + right * 1.0
	var aim_at := Vector3(target.x, 1.25, target.z)
	var space := scene.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, aim_at + (aim_at - origin).normalized(), WeaponHolder.SHOT_MASK)
	q.collide_with_areas = true
	assert_true(space.intersect_ray(q).get("collider") is Hurtbox, "the aim ray alone sees the dummy")
	pawn.intent.aim_origin = origin
	pawn.intent.aim_direction = (aim_at - origin).normalized()
	pawn.intent.fire_pressed = true
	await _ticks(3)
	assert_eq(w.shots, 1, "fired")
	assert_true(hits.wall, "the shot stops on the wall")
	assert_eq(d.health.health, 100.0, "dummy behind the wall unharmed")
	scene.free()
	return true

func test_punch_hit_window() -> bool:
	var pawn := _setup()
	var w := pawn.weapons
	await _equip(pawn, &"fists")
	var d := _dummy(Vector3(0, 0, -1.2))
	await _ticks(3)
	pawn.intent.fire_pressed = true
	await _ticks(12)   # 0.2 s: fist not out yet
	assert_eq(d.health.health, 100.0, "no damage before the hit window")
	assert_true((pawn.get_node("AnimationTree") as CharacterAnimator).punching(), "punch layer playing")
	await _ticks(30)
	assert_near(d.health.health, 88.0, 0.01, "one punch lands once (12)")
	await _ticks(60)   # let the combo window close
	d.global_position = pawn.global_position + Vector3(0, 0, -4.5)
	await _ticks(3)
	pawn.intent.fire_pressed = true
	await _ticks(45)
	assert_near(d.health.health, 88.0, 0.01, "out of reach: no damage")
	scene.free()
	return true

func test_character_hurtboxes() -> bool:
	var pawn := _setup()
	await _ticks(5)
	var rig := pawn.get_node("HurtboxRig") as HurtboxRig
	assert_eq(rig.hurtboxes.size(), 11, "11 bone hurtboxes")
	var head: Hurtbox = null
	for hb in rig.hurtboxes:
		if hb.part == Hurtbox.Part.HEAD:
			head = hb
	assert_true(head != null and head.health == pawn.health, "head hurtbox wired to the pawn's health")
	var hp := (head.get_child(0) as Node3D).global_position
	print("    head hurtbox centre at %.2f m (character 1.83 m, head 1.1-1.73 m)" % hp.y)
	assert_true(hp.y > 1.25 and hp.y < 1.6, "head hurtbox at head height")
	var space := scene.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(hp.x, hp.y, -5), hp, Layers.HURTBOX)
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	assert_true(hit.get("collider") == head, "a ray at the head finds the head hurtbox")
	q = PhysicsRayQueryParameters3D.create(Vector3(0, 0.75, -5), Vector3(0, 0.75, 0), Layers.HURTBOX)
	q.collide_with_areas = true
	hit = space.intersect_ray(q)
	assert_true(hit.get("collider") is Hurtbox and (hit.collider as Hurtbox).part == Hurtbox.Part.TORSO, "chest height is torso")
	# the body capsule is not on the hurtbox layer, the hurtboxes don't collide with the world
	assert_eq(head.collision_mask, 0, "hurtboxes detect nothing")
	assert_true(pawn.collision_mask & Layers.HURTBOX == 0, "the body ignores hurtboxes")
	scene.free()
	return true

func test_aim_pose_and_gun_model() -> bool:
	var pawn := _setup()
	await _equip(pawn, &"pistol")
	var anim := pawn.get_node("AnimationTree") as CharacterAnimator
	assert_true(anim.aim_amount < 0.1, "arm down when not aiming")
	pawn.intent.aim = true
	pawn.intent.aim_direction = Vector3.FORWARD
	await _ticks(30)
	assert_true(anim.aim_amount > 0.9, "arm up while aiming (%.2f)" % anim.aim_amount)
	var gun := pawn.find_child("Weapon", true, false) as Node3D
	assert_true(gun != null, "gun model in the hand")
	var m := pawn.weapons.muzzle_position()
	print("    pistol muzzle at %s (aiming forward)" % m)
	assert_true(m.y > 0.9 and m.y < 1.35, "muzzle at shoulder height while aiming")
	assert_true(m.z < -0.4, "muzzle out in front")
	await _equip(pawn, &"fists")
	assert_true(pawn.find_child("Weapon", true, false) == null, "no model for fists")
	scene.free()
	return true

func test_combo_and_target_lock() -> bool:
	var pawn := _setup()
	var w := pawn.weapons
	await _equip(pawn, &"fists")
	# a dummy 2 m away, 40° to the right of where the pawn faces: the swing locks on and steps in
	var d := _dummy(Vector3(2.0 * sin(deg_to_rad(40.0)), 0, -2.0 * cos(deg_to_rad(40.0))))
	await _ticks(3)
	var hooks := {"n": 0}
	w.swung.connect(func(_s: int, fin: bool) -> void: if fin: hooks.n += 1)
	var dealt := []
	w.hit_landed.connect(func(_t: Node, amount: float, melee: bool, fin: bool, _k: bool) -> void:
		if melee: dealt.append([amount, fin]))
	for i in 3:
		pawn.intent.fire_pressed = true
		await _ticks(30 if i < 2 else 50)   # each press inside the combo window
	assert_eq(w.swing_target, null, "lock released after the swing")
	assert_eq(dealt.size(), 3, "three hits landed (locked on, stepped in)")
	assert_eq(hooks.n, 1, "the third swing is the hook")
	if dealt.size() == 3:
		assert_near(dealt[0][0], 12.0, 0.01, "jab 12")
		assert_near(dealt[2][0], 21.6, 0.01, "hook ×1.8")
		assert_true(dealt[2][1], "hook reported as finisher")
	var to := d.global_position - pawn.global_position
	var facing := -pawn.global_basis.z
	assert_true(Vector2(facing.x, facing.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.95, "turned to face the target")
	# after a pause the combo starts again from a jab
	await _ticks(60)
	var n := dealt.size()
	pawn.intent.fire_pressed = true
	await _ticks(30)
	print("    combo hits: %s; dummy at %.2f m" % [str(dealt), (d.global_position - pawn.global_position).length()])
	assert_eq(dealt.size(), n + 1, "fourth swing lands")
	assert_near(dealt[dealt.size() - 1][0], 12.0, 0.01, "combo reset after the window")
	scene.free()
	return true

func test_strafe_leg_offset() -> bool:
	var r := CharacterAnimator.leg_offset(deg_to_rad(90.0))
	assert_near(r[0], deg_to_rad(75.0), 0.001, "strafe left: legs turn 75°")
	assert_true(not r[1], "strafe runs forward")
	r = CharacterAnimator.leg_offset(deg_to_rad(-30.0))
	assert_near(r[0], deg_to_rad(-30.0), 0.001, "diagonal: legs follow exactly")
	r = CharacterAnimator.leg_offset(deg_to_rad(180.0))
	assert_true(r[1] and absf(r[0]) < 0.001, "straight back: backpedal, legs straight")
	r = CharacterAnimator.leg_offset(deg_to_rad(-150.0))
	assert_true(r[1], "back-diagonal: backpedal")
	assert_near(r[0], deg_to_rad(30.0), 0.001, "back-diagonal legs 30°")
	# in motion: aiming forward while walking right turns the model, not the body
	var pawn := _setup()
	await _equip(pawn, &"pistol")
	var anim := pawn.get_node("AnimationTree") as CharacterAnimator
	for i in 40:
		pawn.intent.aim = true
		pawn.intent.aim_direction = Vector3.FORWARD
		pawn.intent.face_direction = Vector3.FORWARD
		pawn.intent.move = Vector3.RIGHT
		await tree.physics_frame
	assert_near(pawn.rotation.y, 0.0, 0.05, "body keeps facing the aim")
	assert_true(anim.leg_yaw < deg_to_rad(-60.0), "legs turned to the right (%.0f°)" % rad_to_deg(anim.leg_yaw))
	assert_near(anim.twist.twist, -anim.leg_yaw, 0.001, "upper body twisted back")
	for i in 40:
		pawn.intent.aim = true
		pawn.intent.aim_direction = Vector3.FORWARD
		pawn.intent.face_direction = Vector3.FORWARD
		pawn.intent.move = Vector3.BACK
		await tree.physics_frame
	assert_true(anim.backpedal, "walking backwards backpedals")
	assert_true(anim.get("parameters/base/Locomotion/rate/scale") < 0.0, "run clip plays in reverse")
	scene.free()
	return true

func test_hit_stop_always_ends() -> bool:
	var feel := HitFeel.new()
	tree.root.add_child(feel)
	feel.hit_stop(0.05)
	feel.hit_stop(0.02)   # overlapping, shorter: must not cut the first short
	assert_near(Engine.time_scale, HitFeel.STOP_SCALE, 0.001, "time frozen during the stop")
	var start := Time.get_ticks_msec()
	while Engine.time_scale != 1.0 and Time.get_ticks_msec() - start < 1000:
		await tree.process_frame
	var took := Time.get_ticks_msec() - start
	assert_eq(Engine.time_scale, 1.0, "time back to normal")
	assert_true(took >= 40 and took < 300, "stop lasted ~50 ms real time (%d ms)" % took)
	feel.free()
	Engine.time_scale = 1.0
	return true
