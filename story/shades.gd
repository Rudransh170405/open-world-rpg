class_name Shades
extends RefCounted
## Puts fighters into the world: Shades (dark copies of a man, brawlers or archers), and bosses.

const CHARACTER := preload("res://actors/character/character.tscn")
const BODY_TIME := 8.0

static func spawn(parent: Node, kind: EnemyController.Kind, at: Vector3, yaw: float) -> CharacterPawn:
	var c := EnemyController.new()
	c.kind = kind
	return _shade(parent, c, at, yaw)

static func _shade(parent: Node, brain: EnemyController, at: Vector3, yaw: float) -> CharacterPawn:
	var e := body(parent, at, yaw)
	brain.name = "Brain"
	e.add_child(brain)
	brain.possess(e)
	e.health.died.connect(func(_ev: DamageEvent) -> void:
		gone_in(e, BODY_TIME))
	return e

## Takes `n` out of the world in `secs` (with it, if it goes earlier).
static func gone_in(n: Node, secs: float) -> void:
	if n.is_inside_tree():
		n.create_tween().tween_callback(n.queue_free).set_delay(secs)

## A Shade's body with nobody in it (yet).
static func body(parent: Node, at: Vector3, yaw: float, half := false) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	e.name = "Shade%d" % (Time.get_ticks_usec() % 1000000)
	parent.add_child(e)
	e.teleport(at, yaw)
	if half:
		ShadeLook.half(e)
	else:
		ShadeLook.apply(e)
	return e

## One of the big fights: a boss of BossBook. `p` = the body he had until now (one of the city's
## people), else he gets one.
static func fighter(parent: Node, style: StringName, at: Vector3, yaw: float, health: float, p: CharacterPawn = null) -> CharacterPawn:
	var b := BossFighter.make(style)
	if p != null:
		person(p, health, b)
		p.global_position = at
		p.rotation.y = yaw
	else:
		p = body(parent, at, yaw, style in [&"mirror", &"echo"])
		b.name = "Brain"
		p.add_child(b)
		b.possess(p)
		toughen(p, health)
		p.health.died.connect(func(_ev: DamageEvent) -> void: gone_in(p, BODY_TIME))
	if style == &"lorne":
		ShadeLook.apply(p)
	grow(p, b.size)
	return p

## Makes somebody bigger: his body, and the room he takes.
static func grow(p: CharacterPawn, k: float) -> void:
	if is_equal_approx(k, 1.0):
		return
	for n in p.get_children():
		if n is Node3D and not n.find_children("*", "Skeleton3D", true, false).is_empty():
			(n as Node3D).scale *= k
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is CapsuleShape3D:
			var c := (n as CollisionShape3D).shape.duplicate() as CapsuleShape3D
			c.height *= k
			c.radius = minf(c.radius * k, 0.7)
			(n as CollisionShape3D).shape = c
			(n as CollisionShape3D).position.y = c.height * 0.5

static func boss(parent: Node, at: Vector3, yaw: float, health: float) -> CharacterPawn:
	return toughen(_shade(parent, BossBrain.new(), at, yaw), health)

## Turns one of the city's people into a fighter (a boxer, a guard, a thug).
static func person(p: CharacterPawn, health: float, b: BossBrain = null) -> CharacterPawn:
	var old := p.get_node_or_null(^"Brain")
	if old != null:
		old.name = "OldBrain"
		old.queue_free()
	var a := p.get_node_or_null(^"PedAnimator") as PedAnimator
	if a != null:
		a.wake()
	p.pinned = false
	p.remove_from_group(&"peds")
	p.controller = null
	p.motor.def = PopulationManager.DEFAULT_MOVEMENT
	if b == null:
		b = BossBrain.new()
		b.human = true
	b.name = "Brain"
	p.add_child(b)
	b.possess(p)
	return toughen(p, health)

static func toughen(p: CharacterPawn, health: float) -> CharacterPawn:
	p.health.max_health = health
	p.health.reset()
	return p
