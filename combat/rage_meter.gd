class_name RageMeter
extends Node
## Rage (0..100): fills when he lands hits and when he gets hurt, drains after a few calm seconds.
## Shown on the HUD under health; the powers will spend it later (DECISIONS: meters per affinity).

signal full

const MAX := 100.0
const PER_DAMAGE_DEALT := 0.6     ## rage per point of damage he deals
const PER_DAMAGE_TAKEN := 1.0     ## rage per point of damage he takes
const KILL_BONUS := 12.0
const CALM_DELAY := 4.0           ## s without fighting before it drains
const DRAIN := 8.0                ## per s once calm

var value := 0.0
var _calm := 0.0

func bind(health: HealthComponent, weapons: WeaponHolder) -> void:
	if health != null:
		health.damaged.connect(func(_e: DamageEvent, dealt: float) -> void: add(dealt * PER_DAMAGE_TAKEN))
	if weapons != null:
		weapons.hit_landed.connect(func(_hb: Hurtbox, dealt: float, _melee: bool, _fin: bool, kill: bool) -> void:
			add(dealt * PER_DAMAGE_DEALT + (KILL_BONUS if kill else 0.0)))

func add(amount: float) -> void:
	if amount <= 0.0:
		return
	var was := value
	value = minf(value + amount, MAX)
	_calm = 0.0
	if was < MAX and value >= MAX:
		full.emit()

func fraction() -> float:
	return value / MAX

## Spends `amount` if there is that much (for the powers later).
func spend(amount: float) -> bool:
	if value < amount:
		return false
	value -= amount
	return true

func reset() -> void:
	value = 0.0
	_calm = 0.0

func _physics_process(delta: float) -> void:
	_calm += delta
	if _calm > CALM_DELAY and value > 0.0:
		value = maxf(value - DRAIN * delta, 0.0)
