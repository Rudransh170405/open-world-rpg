class_name DamageEvent
extends RefCounted
## One hit, as plain data (Architecture §3.7): what hit, how hard, where, from whom.
## Hurtbox scales `amount` by its body-part multiplier; HealthComponent applies armour.

enum Type { BULLET, MELEE, VEHICLE, FALL, EXPLOSION }

var amount := 0.0
var type: Type = Type.BULLET
var source: Node = null          ## the attacking actor (pawn), may be null (fall, world)
var hit_point := Vector3.ZERO    ## world position of the hit
var impulse := Vector3.ZERO      ## push given to a ragdoll on death (N·s)
var part := Hurtbox.Part.TORSO   ## set by the hurtbox that received the hit
var multiplier := 1.0            ## set by the hurtbox that received the hit
var move: StringName = &""       ## the melee move that dealt it (MeleeMove.id), &"" otherwise
var unblockable := false          ## no guard helps against it (a boss's red marks); a magic shield does
var throw := false               ## a throw: the victim is thrown down (Getting Thrown)

static func make(p_amount: float, p_type: Type, p_source: Node = null,
		p_hit_point := Vector3.ZERO, p_impulse := Vector3.ZERO) -> DamageEvent:
	var e := DamageEvent.new()
	e.amount = p_amount
	e.type = p_type
	e.source = p_source
	e.hit_point = p_hit_point
	e.impulse = p_impulse
	return e

## The damage after the body-part multiplier, before armour.
func scaled_amount() -> float:
	return amount * multiplier
