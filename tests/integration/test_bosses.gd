extends StoryCase
## The big fights: every boss with every move, the marks, the perfect block, his stance, the stages
## and what the place does.

func fight(boss: String, hp := 600, at := "tower_pit") -> BossFighter:
	await setup()
	var who := {"kess": "KESS", "mirror": "MIRROR", "echo": "MIRROR", "lorne": "LORNE"}
	var m: Dictionary = StoryBook.parse("=== t1 | A test | %s\n? Nothing\n> boss %s %d %s at %s | Fight" % [at, who.get(boss, "SHADE"), hp, boss, at])[0]
	player.teleport(Places.pos(StringName(at)) + Vector3.UP * 0.05)
	await ticks(3)
	st.runner.start(m)
	await ticks(10)
	return st.runner._fighter

func quiet(b: BossFighter) -> void:   # nothing but what the test asks of him
	b._safe = 0.0
	b._free_t = 9999.0
	b._talk = 9999.0
	b._attack_cd = 9999.0

func marks() -> Array:
	return tree.get_nodes_in_group(&"boss_things").filter(func(n: Node) -> bool: return n is StrikeMark and not n.is_queued_for_deletion())

func test_every_move_of_everybody() -> bool:
	for id: StringName in BossBook.ALL:
		var b: BossFighter = await fight(String(id))
		assert_true(b != null, "%s is there" % id)
		if b == null:
			await done()
			continue
		assert_eq(st.stage.music, null, "(no music in the test city)")
		for i in b.book.stages.size():
			if i > 0:
				b._next_stage(i)
				assert_eq(b.stage, i, "stage %d" % i)
				await ticks(130)   # the towers are up
			for m: String in b.book.stages[i].moves:
				quiet(b)
				b._busy = 0.0
				b._plan.clear()
				player.health.health = player.health.max_health
				var before := int(b.used.get(StringName(m), 0))
				if m == "topple" and st.runner.arena.towers.is_empty():
					continue
				b._do(StringName(m))
				assert_eq(int(b.used[StringName(m)]), before + 1, "%s: %s" % [id, m])
				assert_true(b._busy > 0.3 and b._busy < 7.0, "%s: %s takes %.1f s" % [id, m, b._busy])
				for n in int(b._busy * 60.0) + 20:
					player.health.health = player.health.max_health
					await ticks(1)
				player.health.health = player.health.max_health
				assert_true(StrikeMark._flat(b.pawn.global_position - st.runner.arena.global_position).length() <= st.runner.arena.radius + 0.6, "%s stays in the ring after %s" % [id, m])
		b.pawn.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, player))
		b._safe = 0.0
		b._shield = 0.0
		b.pawn.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, player))
		for n in 400:
			for f in st.runner.foes:
				if is_instance_valid(f) and not f.health.dead:
					f.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, player))
			await ticks(1)
			if not st.runner.active():
				break
		assert_true(not st.runner.active(), "%s: over when he is down" % id)
		assert_eq(tree.get_nodes_in_group(&"boss_things").size(), 0, "nothing of it stays")
		assert_true(player.powers.stolen.is_empty(), "and nothing stays taken")
		await done()
	return true

func test_red_and_gold() -> bool:
	var b: BossFighter = await fight("mirror")
	quiet(b)
	b.set_physics_process(false)
	b.pawn.set_physics_process(false)
	var to := b.pawn.global_position - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	# red: the guard doesn't help
	player.intent.block = true
	await ticks(40)
	var h := player.health.health
	b._circle(player.global_position, 2.0, 0.2, 20.0)
	await _hold_block(30)
	assert_true(player.health.health < h - 10.0, "red goes through the guard (%.1f)" % (h - player.health.health))
	# gold, guard long up: little gets through
	player.health.reset()
	b._circle(player.global_position, 2.0, 0.2, 20.0, {gold = true})
	await _hold_block(30)
	var lost := player.health.max_health - player.health.health
	assert_true(lost > 0.0 and lost < 8.0, "gold is blocked (%.1f lost)" % lost)
	# at the last moment: nothing gets through and his stance suffers
	player.intent.block = false
	await ticks(50)
	player.health.reset()
	b._circle(player.global_position, 2.0, 0.3, 20.0, {gold = true})
	await ticks(12)
	await _hold_block(12)
	assert_near(player.health.health, player.health.max_health, 0.01, "a perfect block")
	assert_true(b.poise > 20.0, "it wears him down (%.0f)" % b.poise)
	# out of it: nothing
	player.intent.block = false
	await ticks(30)
	b._circle(player.global_position + Vector3(4, 0, 0), 2.0, 0.2, 20.0)
	await ticks(25)
	assert_near(player.health.health, player.health.max_health, 0.01, "beside it is safe")
	# a wave is jumped
	b._ring(player.global_position + Vector3(3.0, 0, 0))
	await ticks(8)
	player.motor.shove(Vector3.UP * 7.0, 0.05)
	await ticks(60)
	assert_near(player.health.health, player.health.max_health, 0.01, "jumped over")
	b._ring(player.global_position + Vector3(3.0, 0, 0))
	await ticks(60)
	assert_true(player.health.health < player.health.max_health, "and not jumped, it hits")
	await done()
	return true

func _hold_block(n: int) -> void:
	for i in n:
		player.intent.block = true
		await ticks(1)

func test_an_orb_comes_back() -> bool:
	var b: BossFighter = await fight("mirror")
	quiet(b)
	b.set_physics_process(false)
	var to := (b.pawn.global_position - player.global_position) * Vector3(1, 0, 1)
	player.rotation.y = atan2(-to.x, -to.z)
	await ticks(5)
	var from := player.global_position + to.normalized() * 5.0 + Vector3.UP * 1.1
	var o := BossOrb.send(scene, from, -to.normalized() * 11.0, b.pawn, player, 11.0, Color.GOLD)
	await ticks(20)
	await _hold_block(8)
	assert_true(is_instance_valid(o) and o.back, "thrown back")
	var h := b.pawn.health.health
	await ticks(60)
	assert_true(b.pawn.health.health < h, "and it hits him")
	await done()
	return true

func test_on_his_knees() -> bool:
	var b: BossFighter = await fight("kess", 460, "tower")
	assert_near(b.pawn.health.apply_damage(DamageEvent.make(50.0, DamageEvent.Type.MELEE, player)), 0.0, 0.01, "while he says his first line nobody hits him")
	quiet(b)
	var one := b.pawn.health.apply_damage(DamageEvent.make(180.0, DamageEvent.Type.EXPLOSION, player))
	assert_near(one, 460.0 * BossFighter.ONE_HIT, 0.5, "no blow takes it all")
	b.shake(500.0)
	assert_true(b.kneeling(), "his stance breaks")
	player.teleport(b.pawn.global_position + Vector3(0, 0.05, 1.6))
	await ticks(20)
	assert_true(st.runner.claims_e and st.runner.prompt.contains("great blow"), "E is offered (%s)" % st.runner.prompt)
	var h := b.pawn.health.health
	st.runner.great_blow()
	await ticks(60)
	assert_true(h - b.pawn.health.health > 460.0 * 0.11, "it lands (%.0f)" % (h - b.pawn.health.health))
	await ticks(60)
	assert_true(not b.kneeling(), "he is up again")
	await done()
	return true

func test_the_place_changes() -> bool:
	var b: BossFighter = await fight("lorne", 820)
	var a := st.runner.arena
	quiet(b)
	b._next_stage(1)
	assert_near(b.pawn.health.apply_damage(DamageEvent.make(50.0, DamageEvent.Type.MELEE, player)), 0.0, 0.01, "nobody hits him while he changes")
	await ticks(120)
	quiet(b)
	assert_true(a.towers.size() >= 3, "towers stand (%d)" % a.towers.size())
	assert_eq(a.lights(), 1, "a light to fetch")
	# it heals
	player.health.health = 40.0
	player.teleport(a._lights[0].global_position + Vector3.DOWN * 0.95)
	await ticks(5)
	assert_true(player.health.health > 40.0 + 0.3 * player.health.max_health, "it heals him")
	# a tower falls on him
	player.health.reset()
	player.teleport(a.global_position + Vector3.UP * 0.05)
	var n := a.towers.size()
	a.topple(b, 1)
	assert_eq(a.towers.size(), n - 1, "one falls")
	await ticks(110)
	assert_true(player.health.health < player.health.max_health - 15.0, "whoever stays under it is hit (%.0f)" % player.health.health)
	# nobody gets out, not over it either
	player.global_position = a.global_position + Vector3(a.radius + 3.0, 14.0, 0)
	await ticks(8)
	assert_true(StrikeMark._flat(player.global_position - a.global_position).length() < a.radius + 0.1 and player.global_position.y < a.floor_y + BossArena.HEIGHT + 0.1, "the mist holds")
	# cars stop before it
	assert_near(a.gap_to(a.global_position + Vector3(a.radius + 11.0, 0, 0), Vector3.LEFT), 10.0, 0.1, "how far a car may come")
	assert_eq(a.gap_to(a.global_position + Vector3(a.radius + 11.0, 0, 0), Vector3.RIGHT), INF, "away from it: free")
	# a power is taken and comes back with his stance
	player.powers.select(&"fireball")
	a.steal(player)
	assert_true(not player.powers.can_fire(player.powers.moves[&"fireball"]), "he can't do it")
	assert_true(player.powers.can_fire(player.powers.moves[&"laser_eyes"]), "the others he can")
	b.shake(500.0)
	assert_true(player.powers.can_fire(player.powers.moves[&"fireball"]), "it is his again")
	await done()
	return true

func test_dying_begins_it_again() -> bool:
	var b: BossFighter = await fight("mirror")
	b._safe = 0.0
	player.health.apply_damage(DamageEvent.make(9999.0, DamageEvent.Type.EXPLOSION))
	await ticks(5)
	assert_eq(st.runner.phase, &"failed", "he lost")
	player.health.reset()
	st.on_respawn()
	await ticks(150)
	var again := st.runner._fighter
	assert_true(again != null and again != b, "he waits for him once more")
	assert_near(again.pawn.health.fraction(), 1.0, 0.01, "at full strength")
	assert_eq(tree.get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return not (e as CharacterPawn).health.dead and not e.is_queued_for_deletion()).size(), 1, "only the one")
	st.runner.abort()
	await ticks(5)
	assert_true(st.runner.arena == null, "given up: the ring is gone")
	await done()
	return true

func test_the_giant_is_big() -> bool:
	var b: BossFighter = await fight("oldest", 900)
	quiet(b)
	await ticks(10)
	var top := 0.0
	for n in b.pawn.find_children("*", "Hurtbox", true, false):
		top = maxf(top, (n as Node3D).global_position.y - b.pawn.global_position.y)
	assert_true(top > 3.0, "his head is up there (%.1f m)" % top)
	assert_true(player.fight.living_targets(12.0).has(b.pawn), "he can be aimed at")
	await done()
	return true
