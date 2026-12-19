class_name Hurtbox
extends Area3D
## Where an actor can be hit (Architecture §3.7). Sits on layer `hurtbox`; weapons find it with
## ray or shape queries (`collide_with_areas`). Forwards hits to the actor's HealthComponent
## with the body-part multiplier: head ×2, torso ×1, limbs ×0.7.
## On characters, hurtboxes are children of BoneAttachment3D nodes so they follow the animation.

enum Part { TORSO, HEAD, LIMB }

const MULTIPLIERS := { Part.TORSO: 1.0, Part.HEAD: 2.0, Part.LIMB: 0.7 }

@export var part: Part = Part.TORSO
## Leave empty to use the first HealthComponent found among the ancestors' children.
@export var health_path: NodePath

var health: HealthComponent

func _init() -> void:
	collision_layer = Layers.HURTBOX
	collision_mask = 0
	monitoring = false
	monitorable = true

func _ready() -> void:
	if health == null:
		health = find_health()

static func multiplier_for(p: Part) -> float:
	return MULTIPLIERS[p]

func find_health() -> HealthComponent:
	if not health_path.is_empty():
		return get_node_or_null(health_path) as HealthComponent
	var n := get_parent()
	while n != null:
		for c in n.get_children():
			if c is HealthComponent:
				return c
		n = n.get_parent()
	return null

## Applies the hit; returns the health actually lost (0 if already dead or no health).
func receive(event: DamageEvent) -> float:
	if health == null:
		health = find_health()
	if health == null:
		return 0.0
	event.part = part
	event.multiplier = multiplier_for(part)
	return health.apply_damage(event)
