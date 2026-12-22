class_name WalkTo
extends RefCounted
## Somebody walks to his place by himself: to his mark in a scene, to a chair, to the counter.
## Whoever holds this calls step() every physics tick until it says he is there. Meanwhile his
## brain sleeps (Stage._hold) or he is pinned, and his body plays the light clips (PedAnimator).

const PATIENCE := 9.0            ## s: whoever hasn't arrived by then is put there

var pawn: CharacterPawn
var anim: PedAnimator
var path: Array[Vector3] = []
var yaw := 0.0                   ## which way he looks when he is there
var after := "idle_neutral_01"   ## what he does then
var speed := 1.5
var hurry := true                ## a long way is walked faster
var _t := 0.0

static func make(p: CharacterPawn, a: PedAnimator, way: Array, yaw_: float, then := "idle_neutral_01") -> WalkTo:
	var w := WalkTo.new()
	w.pawn = p
	w.anim = a
	w.path.assign(way)
	w.yaw = yaw_
	w.after = then
	var far := 0.0
	var at := p.global_position
	for q: Vector3 in way:
		far += Vector2(q.x - at.x, q.z - at.z).length()
		at = q
	w.speed = clampf(far / 2.6, 1.3, 3.4)
	return w

## True when he stands there, turned the right way.
func step(delta: float) -> bool:
	if not is_instance_valid(pawn):
		return true
	_t += delta
	if _t > PATIENCE and not path.is_empty():
		pawn.teleport(path[-1], yaw)
		path.clear()
	if not path.is_empty():
		var to := path[0] - pawn.global_position
		var rise := to.y
		to.y = 0.0
		var d := to.length()
		if d <= speed * delta + 0.02:
			pawn.global_position = path.pop_front()
			return false
		var dir := to / d
		pawn.global_position += dir * speed * delta + Vector3.UP * clampf(rise, -1.0, 1.0) * minf(1.0, speed * delta / d)
		pawn.rotation.y = lerp_angle(pawn.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-10.0 * delta))
		anim.play("walk_neutral_01" if speed < 2.1 else ("run_slow_01" if speed < 4.0 else "run_fast_01"), -1.0, 0.25)
		anim.match_speed(speed)
		return false
	pawn.rotation.y = lerp_angle(pawn.rotation.y, yaw, 1.0 - exp(-9.0 * delta))
	if anim.clip.begins_with("walk") or anim.clip.begins_with("run"):
		anim.play("idle_neutral_01", -1.0, 0.25)
	if absf(angle_difference(pawn.rotation.y, yaw)) > 0.06:
		return false
	pawn.rotation.y = yaw
	if after != "":
		anim.play(after, -1.0, 0.45)
	return true
