class_name FightState
extends Node
## Tracks the moment a character is in, so the animator can play the owner's mocap where it
## makes sense (an opener when a fight starts, the get-up after a knockdown, a taunt after a win,
## tai chi when calm, crowd talk). It never plays clips itself: it only emits.
## In a fight: a living target within RANGE, or this character hit or was hit in the last LINGER s.
## Fight over: LINGER s with none of that. Knocked down: one hit taking KNOCKDOWN_FRACTION of
## max health. Crowd: CROWD_MIN nodes of group "npc" within CROWD_RANGE (pedestrians, M3 step 6).

signal fight_started
signal fight_won
signal fight_over
signal knocked_down
signal crowd_near(count: int)

const RANGE := 6.0              ## m, a living target this close starts / keeps a fight
const LINGER := 8.0             ## s after the last blow or target before the fight is over
const KNOCKDOWN_FRACTION := 0.25
const CROWD_RANGE := 10.0
const CROWD_MIN := 5
const SCAN_EVERY := 0.25        ## s between target / crowd scans
const WON_FOR := 8.0            ## s after a win that counts as "just won" (for the taunt key)

@export var pawn_path: NodePath = ^".."
var pawn: CharacterPawn
var in_fight := false
var fought := false              ## there has been one
var calm_time := 0.0            ## s since the last fight ended (or since spawning)
var since_won := INF            ## s since the last win
var crowd := 0                  ## npcs within CROWD_RANGE at the last scan
var _since_action := INF        ## s since this character last hit or was hit
var _target_near := false
var _scan_left := 0.0

func _ready() -> void:
	pawn = get_node(pawn_path) as CharacterPawn
	if pawn == null:
		return
	# (children are ready before the pawn, so its @onready fields aren't set yet: look them up)
	var weapons := pawn.get_node_or_null(^"Weapons") as WeaponHolder
	var health := pawn.get_node_or_null(^"Health") as HealthComponent
	if weapons != null:
		weapons.hit_landed.connect(_on_hit_landed)
	if health != null:
		health.damaged.connect(_on_damaged)

func _physics_process(delta: float) -> void:
	if pawn == null:
		return
	_since_action += delta
	since_won += delta
	if pawn.get(&"faction") == &"civilian":
		return   # bystanders don't look for fights (and 40 of them scanning would cost a lot)
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = SCAN_EVERY
		_target_near = living_targets(RANGE).any(func(n: Node3D) -> bool: return not n is Animal or n.state == Animal.State.ATTACK)   # a cow is no enemy
		var c := _count_crowd()
		if c >= CROWD_MIN and crowd < CROWD_MIN:
			crowd_near.emit(c)
		crowd = c
	if _target_near or _since_action < LINGER:
		_start()
	elif in_fight:
		in_fight = false
		calm_time = 0.0
		fight_over.emit()
	if not in_fight:
		calm_time += delta

func just_won() -> bool:
	return since_won < WON_FOR and not in_fight

## Living actors with hurtboxes (not this pawn) within `radius`.
func living_targets(radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not pawn.is_inside_tree():
		return out
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	q.shape = sphere
	q.transform = Transform3D(Basis(), pawn.global_position + Vector3.UP)
	q.collision_mask = Layers.HURTBOX
	q.collide_with_areas = true
	q.collide_with_bodies = false
	for r in pawn.get_world_3d().direct_space_state.intersect_shape(q, 1024):
		var hb := r.collider as Hurtbox
		if hb == null or hb.health == null or hb.health.dead:
			continue
		var actor := hb.health.actor() as Node3D
		if actor == null or actor == pawn or actor in out:
			continue
		var mine: Variant = pawn.get(&"faction")
		if mine != null and mine != &"" and actor.get(&"faction") == mine:
			continue   # an ally
		if actor.get(&"faction") == &"civilian":
			continue   # a bystander is not an opponent: no fight, no auto-target
		out.append(actor)
	return out

func _count_crowd() -> int:
	var n := 0
	for node in pawn.get_tree().get_nodes_in_group(&"npc"):
		var n3 := node as Node3D
		if n3 != null and n3 != pawn and n3.global_position.distance_to(pawn.global_position) <= CROWD_RANGE:
			n += 1
	return n

func _start() -> void:
	fought = true
	if not in_fight:
		in_fight = true
		fight_started.emit()

func _on_hit_landed(_target: Node, _dealt: float, _melee: bool, _finisher: bool, killed: bool) -> void:
	_since_action = 0.0
	_start()
	if killed and living_targets(RANGE).is_empty():
		in_fight = false
		_target_near = false
		_since_action = INF
		calm_time = 0.0
		since_won = 0.0
		fight_won.emit()

func _on_damaged(_event: DamageEvent, dealt: float) -> void:
	_since_action = 0.0
	_start()
	var health := pawn.get_node_or_null(^"Health") as HealthComponent
	if health != null and dealt >= health.max_health * KNOCKDOWN_FRACTION and not health.dead and not pawn.is_in_group(&"player"):   # the player never falls (owner), only flinches
		knocked_down.emit()
