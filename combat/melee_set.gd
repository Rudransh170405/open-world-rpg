class_name MeleeSet
extends Resource
## A fighting style: strings of MeleeMoves for punches and kicks, plus close-range (clinch) and
## running variants (Architecture §3.7). Punches and kicks share one combo counter: press n of a
## string plays move n of the list for that button (the last one repeats), so jab, cross, kick
## ends in the head kick. A list's last move is its finisher; the string restarts after it.

@export var punches: Array[MeleeMove] = []   ## jab, cross, hook, uppercut
@export var kicks: Array[MeleeMove] = []     ## front kick, roundhouse, question mark
@export var clinch_punches: Array[MeleeMove] = []   ## elbow, knee, headbutt
@export var clinch_kick: MeleeMove
@export var sprint_punch: MeleeMove
@export var sprint_kick: MeleeMove
@export var base_damage := 12.0              ## × each move's damage_mult (torso; head ×2)
@export var base_impulse := 3.0
@export var lock_range := 3.0                ## m: a move turns to and steps toward the nearest target in front
@export var lock_angle_deg := 70.0
@export var approach_time := 0.4             ## s at most rushing in to a locked target before the move
@export var clinch_range := 0.7             ## m: a locked target this close switches to the clinch
@export var combo_window := 0.45             ## s after a move's recovery to continue the string

## The move for a press. `step` is 0-based in the current string.
func pick(kind: MeleeMove.Kind, step: int, clinch: bool, sprinting: bool) -> MeleeMove:
	if sprinting and step == 0:
		var s := sprint_kick if kind == MeleeMove.Kind.KICK else sprint_punch
		if s != null:
			return s
	if clinch:
		if kind == MeleeMove.Kind.KICK and clinch_kick != null:
			return clinch_kick
		if not clinch_punches.is_empty():
			return _at(clinch_punches, step)
	var list := kicks if kind == MeleeMove.Kind.KICK else punches
	return _at(list, step)

static func _at(list: Array[MeleeMove], step: int) -> MeleeMove:
	return null if list.is_empty() else list[mini(step, list.size() - 1)]

func all_moves() -> Array[MeleeMove]:
	var out: Array[MeleeMove] = []
	for m in punches + kicks + clinch_punches + [clinch_kick, sprint_punch, sprint_kick]:
		if m != null and not m in out:
			out.append(m)
	return out
