extends TestCase
## Damage core (M3 step 1): body-part multipliers, armour ratio formula, death once only,
## and the Events bus.

func _actor() -> Node3D:
	var a := Node3D.new()
	a.name = "Actor"
	var h := HealthComponent.new()
	h.name = "Health"
	a.add_child(h)
	for p: int in [Hurtbox.Part.HEAD, Hurtbox.Part.TORSO, Hurtbox.Part.LIMB]:
		var hb := Hurtbox.new()
		hb.part = p as Hurtbox.Part
		hb.name = "Hurtbox%d" % p
		a.add_child(hb)
	tree.root.add_child(a)
	return a

func test_multipliers() -> bool:
	var a := _actor()
	var h: HealthComponent = a.get_node("Health")
	assert_eq(a.get_node("Hurtbox1").health, h, "hurtbox finds the actor's health")
	assert_near(a.get_node("Hurtbox1").receive(DamageEvent.make(10, DamageEvent.Type.BULLET)), 20.0, 0.001, "head ×2")
	assert_near(a.get_node("Hurtbox0").receive(DamageEvent.make(10, DamageEvent.Type.BULLET)), 10.0, 0.001, "torso ×1")
	var e := DamageEvent.make(10, DamageEvent.Type.BULLET)
	assert_near(a.get_node("Hurtbox2").receive(e), 7.0, 0.001, "limb ×0.7")
	assert_eq(e.part, Hurtbox.Part.LIMB, "event records the part hit")
	assert_near(h.health, 63.0, 0.001, "health after three hits")
	a.free()
	return true

func test_armour_formula() -> bool:
	assert_near(HealthComponent.mitigate(100, 0), 100.0, 0.001, "no armour")
	assert_near(HealthComponent.mitigate(100, 50), 50.0, 0.001, "armour = K halves damage")
	assert_near(HealthComponent.mitigate(100, 150), 25.0, 0.001, "3K quarters it")
	assert_true(HealthComponent.mitigate(100, 100000) > 0.0, "never immune")
	assert_eq(HealthComponent.mitigate(-5, 0), 0.0, "negative damage does nothing")
	var a := _actor()
	var h: HealthComponent = a.get_node("Health")
	h.armour = 50
	assert_near(h.apply_damage(DamageEvent.make(40, DamageEvent.Type.BULLET)), 20.0, 0.001, "armour applies")
	assert_near(h.apply_damage(DamageEvent.make(10, DamageEvent.Type.FALL)), 10.0, 0.001, "fall ignores armour")
	a.free()
	return true

func test_death_once_and_events() -> bool:
	var a := _actor()
	var h: HealthComponent = a.get_node("Health")
	var log := {"damaged": 0, "died": 0, "bus_died": 0, "victim": null, "dealt": 0.0}
	h.damaged.connect(func(_e: DamageEvent, _d: float) -> void: log.damaged += 1)
	h.died.connect(func(_e: DamageEvent) -> void: log.died += 1)
	var on_bus_died := func(victim: Node, _e: DamageEvent) -> void:
		log.bus_died += 1
		log.victim = victim
	var on_bus_damaged := func(_v: Node, _e: DamageEvent, d: float) -> void: log.dealt += d
	Events.died.connect(on_bus_died)
	Events.damaged.connect(on_bus_damaged)
	var killer := Node.new()
	var e := DamageEvent.make(70, DamageEvent.Type.BULLET, killer, Vector3(1, 2, 3), Vector3(0, 0, -5))
	h.apply_damage(e)
	assert_true(not h.dead, "alive at 30")
	assert_near(h.apply_damage(DamageEvent.make(70, DamageEvent.Type.MELEE, killer)), 30.0, 0.001, "overkill capped at remaining health")
	assert_true(h.dead, "dead")
	assert_eq(h.apply_damage(DamageEvent.make(70, DamageEvent.Type.BULLET)), 0.0, "no damage after death")
	assert_eq(log.died, 1, "died emitted once")
	assert_eq(log.bus_died, 1, "Events.died once")
	assert_eq(log.victim, a, "victim is the actor")
	assert_eq(log.damaged, 2, "damaged twice")
	assert_near(log.dealt, 100.0, 0.001, "bus reports health lost")
	assert_eq(h.last_event.source, killer, "killer recorded")
	h.heal(50)
	assert_eq(h.health, 0.0, "no healing the dead")
	h.reset()
	assert_true(not h.dead and h.health == 100.0, "reset revives")
	h.heal(500)
	assert_eq(h.health, 100.0, "heal capped at max")
	Events.died.disconnect(on_bus_died)
	Events.damaged.disconnect(on_bus_damaged)
	killer.free()
	a.free()
	return true
