extends TestCase
## AI enemies (the Shades): brawlers close in and hit the player with the player's own moves,
## they take turns with a pause between strings, archers shoot him from range; allies don't hurt each other; rage fills
## from hits; the enemies' decisions don't flicker.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D

func _setup() -> CharacterPawn:
	await _ticks(1)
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
	var player: CharacterPawn = CHARACTER.instantiate()
	player.add_to_group(&"player")
	scene.add_child(player)
	player.faction = &"player"
	player.teleport(Vector3.ZERO, 0.0)
	await _ticks(10)
	return player

func _enemy(at: Vector3, kind: EnemyController.Kind) -> EnemyController:
	var e: CharacterPawn = CHARACTER.instantiate()
	scene.add_child(e)
	e.teleport(at, 0.0)
	var c := EnemyController.new()
	c.kind = kind
	e.add_child(c)
	c.possess(e)
	ShadeLook.apply(e)
	return c

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _done() -> void:
	scene.free()
	scene = null

func test_brawler_chases_and_hits() -> bool:
	var player := await _setup()
	var c := _enemy(Vector3(0, 0, -10), EnemyController.Kind.BRAWLER)
	var start := player.health.health
	var closest := INF
	for i in 600:   # 10 s
		await tree.physics_frame
		closest = minf(closest, c.pawn.global_position.distance_to(player.global_position))
		if player.health.health < start:
			break
	assert_true(closest < 2.0, "brawler closed in (%.2f m)" % closest)
	assert_true(player.health.health < start, "brawler hurt the player (%.1f)" % player.health.health)
	assert_true(player.rage.value > 0.0, "getting hurt fills rage (%.1f)" % player.rage.value)
	assert_true(c.pawn.is_in_group(&"enemies"), "in the enemies group")
	_done()
	return true

func test_attack_tokens_and_no_flicker() -> bool:
	var player := await _setup()
	var cs: Array[EnemyController] = []
	for i in 4:
		cs.append(_enemy(Vector3(-6 + i * 4, 0, -8), EnemyController.Kind.BRAWLER))
	var most := 0
	for i in 480:   # 8 s
		await tree.physics_frame
		most = maxi(most, EnemyController.attackers())
		player.health.health = player.health.max_health   # keep him alive
	assert_true(most <= EnemyController.MAX_ATTACKERS, "at most %d attack at once (%d)" % [EnemyController.MAX_ATTACKERS, most])
	assert_true(most >= 1, "someone attacks")
	for c in cs:
		var per_s := c.transitions / 8.0
		assert_true(per_s < 2.0, "%s: %.2f state changes/s (< 2)" % [c.pawn.name, per_s])
	_done()
	return true

func test_archer_shoots_the_player() -> bool:
	var player := await _setup()
	var c := _enemy(Vector3(0, 0, -14), EnemyController.Kind.ARCHER)
	await _ticks(30)
	assert_true(c.pawn.weapons.current() != null and c.pawn.weapons.current().aim_move != null, "archer holds the bow")
	var start := player.health.health
	for i in 900:   # 15 s
		await tree.physics_frame
		if player.health.health < start:
			break
	assert_true(player.health.health < start, "an arrow hit the player (%.1f)" % player.health.health)
	var d := c.pawn.global_position.distance_to(player.global_position)
	assert_true(d > 7.0, "archer keeps its distance (%.1f m)" % d)
	_done()
	return true

func test_allies_dont_hurt_each_other() -> bool:
	var player := await _setup()
	player.teleport(Vector3(0, 0, 50), 0.0)   # far away: they stay idle
	var a := _enemy(Vector3(0, 0, 0), EnemyController.Kind.BRAWLER)
	var b := _enemy(Vector3(0, 0, -1.0), EnemyController.Kind.BRAWLER)
	await _ticks(5)
	var hb := b.pawn.find_children("*", "Hurtbox", true, false)[0] as Hurtbox
	assert_true(a.pawn.weapons.is_ally(hb), "same faction is an ally")
	assert_true(a.pawn.weapons.find_melee_target(Vector3(0, 0, -1)) == null, "no lock on an ally")
	assert_true(a.pawn.weapons.hurtboxes_near(b.pawn.global_position + Vector3.UP, 1.0).is_empty(), "area hits skip allies")
	var phb := player.find_children("*", "Hurtbox", true, false)[0] as Hurtbox
	assert_true(not a.pawn.weapons.is_ally(phb), "the player is not an ally")
	_done()
	return true

func test_rage_fills_from_hits_and_drains() -> bool:
	var player := await _setup()
	var r := player.rage
	r.add(30.0)
	assert_near(r.value, 30.0, 0.01, "rage added")
	r.add(200.0)
	assert_near(r.value, RageMeter.MAX, 0.01, "capped")
	for i in int((RageMeter.CALM_DELAY + 1.0) * 60.0):
		await tree.physics_frame
	assert_true(r.value < RageMeter.MAX, "drains when calm (%.1f)" % r.value)
	assert_true(r.spend(10.0), "spend")
	_done()
	return true

func test_dead_enemy_stops() -> bool:
	var player := await _setup()
	var c := _enemy(Vector3(0, 0, -4), EnemyController.Kind.BRAWLER)
	await _ticks(10)
	c.pawn.health.apply_damage(DamageEvent.make(1000.0, DamageEvent.Type.MELEE, player, c.pawn.global_position, Vector3.ZERO))
	await _ticks(5)
	assert_eq(c.state, EnemyController.State.DEAD, "dead state")
	assert_eq(EnemyController.attackers(), 0, "gives up its attack turn")
	_done()
	return true

## Room to fight back (owner: like The Witcher 3): the strings of a group come with gaps between them.
func test_group_leaves_gaps_between_strings() -> bool:
	var player := await _setup()
	for i in 4:
		_enemy(Vector3(-6 + i * 4, 0, -6), EnemyController.Kind.BRAWLER)
	var gaps: Array[float] = []
	var hits := [0]
	player.health.damaged.connect(func(_e: DamageEvent, _d: float) -> void: hits[0] += 1)
	var quiet := 0.0
	var was := false
	var started := false
	for i in 1500:   # 25 s
		await tree.physics_frame
		player.health.health = player.health.max_health
		var now := EnemyController.string_running()
		if now and not was and started:
			gaps.append(quiet)
		if now:
			started = true
			quiet = 0.0
		else:
			quiet += 1.0 / 60.0
		was = now
	print("METRIC string gaps %s, hits in 25 s: %d" % [gaps, hits[0]])
	assert_true(gaps.size() >= 2, "they keep attacking (%d strings)" % (gaps.size() + 1))
	assert_true(hits[0] >= 1, "and still hit a player who stands there")
	for g in gaps:
		assert_true(g >= EnemyController.LULL.x - 0.1, "a pause of %.1f s before the next string" % g)
	_done()
	return true

func test_archers_share_one_arrow_turn() -> bool:
	var player := await _setup()
	for i in 3:
		_enemy(Vector3(-6 + i * 6, 0, -14), EnemyController.Kind.ARCHER)
	var shots := [0]
	scene.child_entered_tree.connect(func(n: Node) -> void:
		if n is Projectile:
			shots[0] += 1)
	for i in 1200:   # 20 s
		await tree.physics_frame
		player.health.health = player.health.max_health
	assert_true(shots[0] >= 1 and shots[0] <= 4, "3 archers together shot %d arrows in 20 s (1 to 4)" % shots[0])
	_done()
	return true

## The owner's rule: the player only flinches; he never goes down until he dies.
func test_player_never_falls_until_dead() -> bool:
	var player := await _setup()
	var anim := player.animator
	var e := DamageEvent.make(player.health.max_health * 0.5, DamageEvent.Type.MELEE, null, player.global_position + Vector3.UP)
	e.throw = true
	player.health.apply_damage(e)
	await _ticks(4)
	assert_true(not anim.knocked_down(), "a huge hit doesn't knock the player down")
	assert_true(anim.action in anim.REACTIONS or anim.action == anim.HEAD_REACTION, "he flinches (%s)" % anim.action)
	player.health.apply_damage(DamageEvent.make(1000.0, DamageEvent.Type.MELEE, null, player.global_position))
	await _ticks(4)
	assert_true(player.health.dead, "dead at 0")
	assert_true(anim.action in anim.DEATHS_FRONT or anim.action in anim.DEATHS_BACK, "and only then falls (%s)" % anim.action)
	_done()
	return true
