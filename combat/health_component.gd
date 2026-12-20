class_name HealthComponent
extends Node
## Health and armour of one actor (Architecture §3.7). Armour mitigates with the ratio formula
## from the `rpg` skill: dealt = dmg·K / (K + armour), so armour never makes anything immune and
## each point is worth less than the one before. Dies once; later hits are ignored until reset.
## Emits locally (`damaged`, `died`) and on the Events bus for cross-domain listeners.

signal damaged(event: DamageEvent, dealt: float)
signal died(event: DamageEvent)
signal evaded(event: DamageEvent)   ## a hit that did nothing because of invulnerable frames (a dodge)

const ARMOUR_K := 50.0

@export var max_health := 100.0
@export var armour := 0.0
## The actor this belongs to, reported on the Events bus. Defaults to the parent.
@export var actor_path: NodePath

var health := 100.0
var dead := false
var last_event: DamageEvent = null
## While true, hits do nothing (a dodge's invulnerable frames).
var invulnerable := false
## Optional: called with each DamageEvent before armour, returns a damage multiplier (a block).
var damage_filter: Callable

func _ready() -> void:
	health = max_health

static func mitigate(amount: float, defence: float, k := ARMOUR_K) -> float:
	if amount <= 0.0:
		return 0.0
	return amount * k / (k + maxf(defence, 0.0))

func actor() -> Node:
	if not actor_path.is_empty():
		return get_node_or_null(actor_path)
	return get_parent()

func fraction() -> float:
	return clampf(health / max_health, 0.0, 1.0) if max_health > 0.0 else 0.0

## Returns the health lost. Fall damage ignores armour.
func apply_damage(event: DamageEvent) -> float:
	if dead:
		return 0.0
	if invulnerable:
		evaded.emit(event)
		return 0.0
	var raw := event.scaled_amount()
	if damage_filter.is_valid():
		raw *= float(damage_filter.call(event))
	var dealt := raw if event.type == DamageEvent.Type.FALL else mitigate(raw, armour)
	dealt = minf(dealt, health)
	if dealt <= 0.0:
		return 0.0
	health -= dealt
	last_event = event
	damaged.emit(event, dealt)
	Events.damaged.emit(actor(), event, dealt)
	if health <= 0.0:
		health = 0.0
		dead = true
		died.emit(event)
		Events.died.emit(actor(), event)
	return dealt

func heal(amount: float) -> void:
	if not dead:
		health = minf(health + maxf(amount, 0.0), max_health)

func reset() -> void:
	dead = false
	health = max_health
	last_event = null
