extends TestCase
## M3 step 2f: the owner's avatar clips in gameplay: the library, dodge (roll, back-step, aerial
## evade), block, crouch, turns, jumps and landings, hit reactions, throws and deaths.

const CHARACTER := preload("res://actors/character/character.tscn")
const AVATAR := preload("res://actors/character/anims/avatar_anims.res")

var scene: Node3D

func _setup() -> CharacterPawn:
	await _ticks(1)   # when this file runs first, the tree has not ticked yet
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
	await _ticks(20)
	return pawn

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Holds `move` (and block / sprint) for n ticks: the intent is rewritten every tick, as a
## controller would.
func _hold(pawn: CharacterPawn, n: int, move := Vector3.ZERO, block := false, sprint := false) -> void:
	for i in n:
		pawn.intent.move = move
		pawn.intent.block = block
		pawn.intent.sprint = sprint
		await tree.physics_frame

func _hit(pawn: CharacterPawn, amount: float, from: Vector3, part := Hurtbox.Part.TORSO, throw := false) -> float:
	var src := Node3D.new()
	scene.add_child(src)
	src.global_position = from
	var e := DamageEvent.make(amount, DamageEvent.Type.MELEE, src, pawn.global_position + Vector3.UP)
	e.part = part
	e.throw = throw
	var dealt := pawn.health.apply_damage(e)
	src.queue_free()
	return dealt

func test_library_has_every_clip() -> bool:
	var clips := AVATAR.get_animation_list()
	assert_true(clips.size() >= 117, "all the owner's clips (%d)" % clips.size())
	var named: Array = []
	var A := CharacterAnimator
	assert_true(A.has_clip(A.TURN_RUN) and A.has_clip(A.TURN_WALK), "the turn clips")
	for list in [A.REACTIONS, A.BLOCK_REACTIONS, A.DEATHS_FRONT, A.DEATHS_BACK, A.JUMPS, A.TURN_GUARD_180,
			A.IDLE_FLOURISHES, [A.HEAD_REACTION, A.BIG_REACTION, A.BODY_BLOW, A.THROWN, A.DODGE_ROLL, A.DODGE_BACK,
			A.DODGE_AIR, A.LAND_HARD, A.TURN_GUARD_LEFT, A.TURN_GUARD_RIGHT,
			A.CROUCH_DOWN, A.CROUCH_UP, A.GUARD_ARMS, A.GUARD_ARMS_CROUCHED, A.HURT_IDLE, A.DEFEATED]]:
		named.append_array(list)
	for c: StringName in named:
		assert_true(AVATAR.has_animation(c), "clip %s is in the library" % c)
	for c in clips:
		var a := AVATAR.get_animation(c)
		assert_true(a.length > 0.1 and a.get_track_count() >= 50, "%s has its bone tracks" % c)
		assert_true(a.has_meta("travel") and a.has_meta("turn"), "%s has its travel and turn" % c)
	assert_true(CharacterAnimator.browser_clips().size() >= clips.size() + 60, "F7 browses the takes and the avatar clips")
	return true

func test_dodges() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	var start := pawn.global_position
	pawn.intent.dodge_pressed = true
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.DODGE_BACK, "standing: a back-step")
	assert_true(anim.dodging() and pawn.health.invulnerable, "invulnerable frames")
	assert_eq(_hit(pawn, 30.0, pawn.global_position - pawn.global_basis.z), 0.0, "a hit during them does nothing")
	assert_true(anim.input_locked(), "committed while it plays")
	await _hold(pawn, 50)
	var back := (pawn.global_position - start).dot(pawn.global_basis.z)
	assert_true(back > 1.2, "stepped back %.2f m" % back)
	await _hold(pawn, 40)
	assert_true(not anim.dodging() and not anim.input_locked(), "free again")
	# moving: a roll the way he is going
	start = pawn.global_position
	var dir := Vector3(1, 0, 0)
	pawn.intent.dodge_pressed = true
	await _hold(pawn, 2, dir)
	assert_eq(anim.action, CharacterAnimator.DODGE_ROLL, "moving: a roll")
	await _hold(pawn, 45, dir)
	var rolled := (pawn.global_position - start).dot(dir)
	assert_true(rolled > 2.5, "rolled %.2f m" % rolled)
	# in the air: the aerial evade, once a jump
	await _hold(pawn, 60)
	pawn.intent.jump_pressed = true
	pawn.intent.jump_held = true
	await _ticks(8)
	pawn.intent.dodge_pressed = true
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.DODGE_AIR, "airborne: the aerial evade")
	await _ticks(10)
	pawn.intent.dodge_pressed = true
	await _ticks(2)
	assert_true(anim.action != CharacterAnimator.DODGE_AIR or anim._air_dodged, "only one per jump")
	scene.free()
	return true

func test_block() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	await _hold(pawn, 20, Vector3.ZERO, true)
	assert_true(pawn.motor.guarding, "Q held: guard up")
	assert_eq(anim.current_state(), &"Guard", "guard locomotion")
	assert_true(anim.get("parameters/guard_up/active"), "guard arms up")
	var front := _hit(pawn, 20.0, pawn.global_position - pawn.global_basis.z * 2.0)
	assert_near(front, 20.0 * Character_block(), 0.01, "a hit from the front does %.0f %%" % (Character_block() * 100))
	await _hold(pawn, 2, Vector3.ZERO, true)
	assert_true(anim.action in CharacterAnimator.BLOCK_REACTIONS, "a block impact plays (%s)" % anim.action)
	var back := _hit(pawn, 20.0, pawn.global_position + pawn.global_basis.z * 2.0)
	assert_near(back, 20.0, 0.01, "a hit from behind is not blocked")
	# guard walk: slow, the guard walk clips
	await _hold(pawn, 40, Vector3(0, 0, -1), true)
	var speed := pawn.motor.horizontal_speed()
	assert_true(speed <= pawn.motor.def.guard_speed + 0.05, "guard walk speed %.2f" % speed)
	await _hold(pawn, 40, Vector3(0, 0, -1), true, true)
	speed = pawn.motor.horizontal_speed()
	assert_true(speed > 3.0 and speed <= pawn.motor.def.guard_run_speed + 0.05, "guard run speed %.2f" % speed)
	await _hold(pawn, 20)
	assert_true(not pawn.motor.guarding, "released: guard down")
	scene.free()
	return true

static func Character_block() -> float:
	return CharacterPawn.BLOCK_FACTOR

func test_crouch() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	var cap := (pawn.get_node("Shape") as CollisionShape3D).shape as CapsuleShape3D
	pawn.intent.crouch_pressed = true
	await _hold(pawn, 30)
	assert_true(pawn.motor.crouched, "Z: crouched")
	assert_near(cap.height, pawn.motor.def.crouch_height, 0.001, "capsule lowered")
	assert_eq(anim.current_state(), &"Crouch", "crouch locomotion")
	await _hold(pawn, 40, Vector3(0, 0, -1))
	assert_true(pawn.motor.horizontal_speed() <= pawn.motor.def.crouch_speed + 0.05, "crouch walk speed")
	# the other characters' capsules are not touched
	var other: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(other)
	other.teleport(Vector3(5, 0, 0))
	await _ticks(2)
	assert_near(((other.get_node("Shape") as CollisionShape3D).shape as CapsuleShape3D).height, 1.9, 0.001, "another character still stands")
	pawn.intent.crouch_pressed = true
	await _hold(pawn, 30)
	assert_true(not pawn.motor.crouched, "Z again: standing")
	assert_near(cap.height, 1.9, 0.001, "capsule back up")
	# a low ceiling stops him standing up
	pawn.intent.crouch_pressed = true
	await _hold(pawn, 10)
	var roof := StaticBody3D.new()
	roof.collision_layer = Layers.WORLD_STATIC
	var rs := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(4, 0.2, 4)
	rs.shape = rb
	roof.add_child(rs)
	scene.add_child(roof)
	roof.global_position = pawn.global_position + Vector3(0, 1.45, 0)
	await _ticks(2)
	pawn.intent.crouch_pressed = true
	await _hold(pawn, 5)
	assert_true(pawn.motor.crouched, "no room to stand: stays crouched")
	scene.free()
	return true

func test_running_turn_and_jumps() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	await _hold(pawn, 60, Vector3(0, 0, -1))
	assert_true(pawn.motor.horizontal_speed() > 4.0, "running")
	var yaw := pawn.rotation.y
	await _hold(pawn, 2, Vector3(0, 0, 1))
	assert_eq(anim.action, CharacterAnimator.TURN_RUN, "reversing at a run: the running turn")
	assert_near(absf(wrapf(pawn.rotation.y - yaw, -PI, PI)), PI, 0.05, "the body faces the new way")
	assert_true(not anim.input_locked(), "he keeps moving through the turn")
	assert_near(absf(anim._turn_offset), PI, 0.3, "the model still faces the old way as the turn starts")
	await _hold(pawn, 20, Vector3(0, 0, 1))
	assert_true(absf(anim._turn_offset) < PI - 0.3, "the model turns with the clip (%.2f)" % anim._turn_offset)
	await _hold(pawn, 70, Vector3(0, 0, 1))
	assert_true(pawn.velocity.z > 3.0, "running the new way (%.1f)" % pawn.velocity.z)
	assert_near(anim._turn_offset, 0.0, 0.1, "the model is square with the body again")
	# jumps: a take-off clip for the speed, ended by the landing
	pawn.intent.jump_pressed = true
	pawn.intent.jump_held = true
	await _hold(pawn, 2, Vector3(0, 0, 1))
	assert_eq(anim.action, CharacterAnimator.JUMP_RUN, "running jump")
	await _hold(pawn, 80)
	assert_true(not (anim.action in CharacterAnimator.JUMPS), "landed: the take-off clip ends")
	pawn.intent.jump_pressed = true
	await _hold(pawn, 2)
	assert_eq(anim.action, CharacterAnimator.JUMP_STAND, "standing jump")
	# a long drop: the hard landing
	await _hold(pawn, 80)
	pawn.teleport(pawn.global_position + Vector3(0, 4.0, 0))
	await _hold(pawn, 60)
	assert_eq(anim.action, CharacterAnimator.LAND_HARD, "a 4 m drop: the hard landing")
	scene.free()
	return true

func test_reactions_throws_and_death() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	var front := pawn.global_position - pawn.global_basis.z * 2.0
	_hit(pawn, 5.0, front)
	await _ticks(2)
	assert_true(anim.action in CharacterAnimator.REACTIONS, "a body hit: an impact (%s)" % anim.action)
	await _hold(pawn, 60)
	_hit(pawn, 5.0, front, Hurtbox.Part.HEAD)
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.HEAD_REACTION, "a head hit: the head reaction")
	await _hold(pawn, 60)
	_hit(pawn, 18.0, front)
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.BODY_BLOW, "a big body hit from the front: Big Body Blow")
	await _hold(pawn, 150)
	_hit(pawn, 18.0, pawn.global_position + pawn.global_basis.z * 2.0)
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.BIG_REACTION, "a big hit from behind: the spin")
	await _hold(pawn, 90)
	_hit(pawn, 5.0, front, Hurtbox.Part.TORSO, true)
	await _ticks(2)
	assert_eq(anim.action, CharacterAnimator.THROWN, "a throw: thrown to the ground")
	assert_true(anim.input_locked(), "down while thrown")
	await _hold(pawn, 260)
	assert_true(not anim.input_locked(), "up again")
	# death from the front: falls back, held, controls gone; a respawn brings him back
	_hit(pawn, 500.0, front)
	await _ticks(2)
	assert_true(anim.action in CharacterAnimator.DEATHS_FRONT, "killed from the front: %s" % anim.action)
	await _hold(pawn, 330, Vector3(0, 0, -1))
	assert_true(anim.dead() and anim.input_locked() and anim.action != &"", "the death pose stays")
	assert_true(pawn.motor.horizontal_speed() < 0.1, "a dead body doesn't walk")
	pawn.health.reset()
	await _ticks(3)
	assert_true(not anim.dead() and not anim.input_locked(), "respawned: alive again")
	pawn.rotation.y = 0.0
	_hit(pawn, 500.0, pawn.global_position + pawn.global_basis.z * 2.0)
	await _ticks(2)
	assert_true(anim.action in CharacterAnimator.DEATHS_BACK, "killed from behind: %s" % anim.action)
	scene.free()
	return true

func test_moments_use_avatar_clips() -> bool:
	var pawn := await _setup()
	var anim := pawn.animator
	assert_true(&"Standing Taunt Battlecry" in anim.OPENERS, "the battlecry opens fights")
	assert_true(&"Sword And Shield Power Up" in anim.TAUNT_IN_FIGHT, "power up is a fight taunt")
	anim.play_emote(&"Hip Hop Dancing")
	await _ticks(2)
	assert_eq(anim.emote, &"Hip Hop Dancing", "avatar clips play as emotes")
	await _hold(pawn, 5, Vector3(0, 0, -1))
	assert_eq(anim.emote, &"", "moving ends the dance")
	# badly hurt and standing still: the hurt idle
	pawn.health.health = pawn.health.max_health * 0.2
	await _hold(pawn, 30)
	anim._still = CharacterAnimator.IDLE_STILL
	anim._idle_wait = 0.0
	await _ticks(2)
	assert_eq(anim.emote, CharacterAnimator.HURT_IDLE, "hurt: nervously looking around")
	scene.free()
	return true
