extends Node
## Events (autoload): the cross-domain event bus (Architecture §3.2). Systems that should not know
## each other talk here: combat reports hits and deaths, AI hears shots, the wanted system hears
## crimes. Local, same-scene wiring still uses direct signals.

## A weapon fired. `loudness` is the hearing radius in metres (suppressed weapons are quieter).
signal shot_fired(position: Vector3, source: Node, loudness: float)
## A HealthComponent lost health.
signal damaged(victim: Node, event: DamageEvent, dealt: float)
## A HealthComponent reached zero (once per life).
signal died(victim: Node, event: DamageEvent)
## Something illegal happened. `witness` is who saw or reported it (null if nobody did yet).
signal crime(kind: StringName, position: Vector3, offender: Node, witness: Node)

const CRIME_SHOOTING := &"shooting"
const CRIME_ASSAULT := &"assault"
const CRIME_MURDER := &"murder"
const CRIME_HIT_PED := &"hit_pedestrian"
const CRIME_CARJACK := &"carjack"
const CRIME_ATTACK_POLICE := &"attack_police"
