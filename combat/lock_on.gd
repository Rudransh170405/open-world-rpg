class_name LockOn
extends RefCounted
## The enemy the player has picked (tap Tab). The camera keeps him in the picture, he faces him,
## and every blow, power and arrow goes to him. A flick of the mouse to the side takes the next
## one on that side; when one falls, the next nearest is taken.

const REACH := 24.0
const LOSE := 32.0
const NEXT := 12.0             ## m: how near the next one must be when one falls
const FLICK := 0.16            ## rad of mouse turning within FLICK_TIME
const FLICK_TIME := 0.16
const FLICK_PAUSE := 0.45

signal changed(target: Node3D)

var pawn: CharacterPawn
var target: Node3D
var _turned := 0.0
var _since := 0.0
var _pause := 0.0

func _init(p: CharacterPawn) -> void:
	pawn = p

func on() -> bool:
	return is_instance_valid(target)

static func alive(n: Variant) -> bool:
	if not is_instance_valid(n) or not n is Node3D or not (n as Node3D).is_inside_tree():
		return false
	var h := (n as Node3D).get_node_or_null(^"Health") as HealthComponent
	return (h == null or not h.dead) and (n as Node3D).visible

## Those who fight him; training dummies only when nobody does.
func foes(within: float) -> Array:
	var all := Array(pawn.fight.living_targets(within))
	var real := all.filter(func(n: Node) -> bool: return n.is_in_group(&"enemies"))
	return real if not real.is_empty() else all

func _take(n: Node3D) -> void:
	if n == target:
		return
	target = n
	_turned = 0.0
	_pause = FLICK_PAUSE
	if n != null and pawn.weapons.effects:
		Sfx.play(pawn, "clue", pawn.global_position + Vector3.UP * 1.5, -16.0, 0.0)
	changed.emit(n)

func toggle(look: Vector3) -> void:
	_take(null if on() else pick(look))

func drop() -> void:
	_take(null)

## The one nearest to the middle of the picture, near ones first.
func pick(look: Vector3) -> Node3D:
	var best: Node3D = null
	var low := INF
	for n: Node3D in foes(REACH):
		var to := _flat(n)
		var off := absf(look.signed_angle_to(to, Vector3.UP)) if to.length() > 0.1 else 0.0
		var score := to.length() * (1.0 + off * 1.6)
		if score < low:
			low = score
			best = n
	return best

func _flat(n: Node3D) -> Vector3:
	return (n.global_position - pawn.global_position) * Vector3(1, 0, 1)

func tick(delta: float) -> void:
	_pause = maxf(_pause - delta, 0.0)
	if target == null:
		return
	if not alive(target):
		target = null
		var next: Node3D = null
		var d := NEXT
		for n: Node3D in foes(NEXT):
			if _flat(n).length() < d:
				d = _flat(n).length()
				next = n
		target = pawn   # so that the change counts
		_take(next)
	elif _flat(target).length() > LOSE:
		_take(null)

## Mouse turning while locked (rad, + = to the left).
func look(x: float, delta: float) -> void:
	_since += delta
	if _since > FLICK_TIME:
		_since = 0.0
		_turned = 0.0
	_turned += x
	if on() and _pause <= 0.0 and absf(_turned) > FLICK:
		var side := signf(_turned)
		_turned = 0.0
		_pause = FLICK_PAUSE
		var now := _flat(target)
		var best: Node3D = null
		var low := INF
		for n: Node3D in foes(REACH):
			var a := now.signed_angle_to(_flat(n), Vector3.UP) * side
			if n != target and a > 0.02 and a + _flat(n).length() * 0.05 < low:
				low = a + _flat(n).length() * 0.05
				best = n
		if best != null:
			_take(best)

## His chest: where blows and shots go.
func point() -> Vector3:
	return target.global_position + Vector3.UP * 1.2

func dir() -> Vector3:
	var d := _flat(target)
	return d.normalized() if d.length() > 0.05 else -pawn.global_basis.z
