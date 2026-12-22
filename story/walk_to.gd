class_name WalkTo
extends RefCounted
## Somebody walks to his place by himself: to his mark in a scene, to a chair, to the counter.
## Whoever holds this calls step() every physics tick until it says he is there. Meanwhile his
## brain sleeps (Stage._hold) or he is pinned, and his body plays the light clips (PedAnimator).
## He goes round what is in the way (Footing), sits down on a chair from its front, and gets up
## from it the same way.

const SIT := 0.75                ## s, from standing before the chair to sitting on it

var pawn: CharacterPawn
var anim: PedAnimator
var path: Array[Vector3] = []
var yaw := 0.0                   ## which way he looks when he is there
var after := "idle_neutral_01"   ## what he does then
var speed := 1.5
var seat := Vector3.INF          ## he sits down there at the end
var patience := 9.0              ## s: whoever hasn't arrived by then is put there
var _t := 0.0
var _up := Vector3.INF           ## he sits: first up and to here
var _slide := -1.0
var _slid := Vector3.ZERO

static func make(p: CharacterPawn, a: PedAnimator, way: Array, yaw_: float, then := "idle_neutral_01") -> WalkTo:
	var w := WalkTo.new()
	w.pawn = p
	w.anim = a
	w.yaw = yaw_
	w.after = then
	w._plan(p.global_position, way)
	return w

## To a chair: `way` leads there, `then` is how he sits.
static func to_seat(p: CharacterPawn, a: PedAnimator, way: Array, seat_: Vector3, yaw_: float, then: String) -> WalkTo:
	var w := make(p, a, [], yaw_, then)
	var by := Footing.by_seat(p, seat_, yaw_)
	if not way.is_empty() and Footing.room(p, way[-1]) and (way[-1] as Vector3).distance_to(seat_) < 1.0:
		by = way[-1]
	w.seat = seat_
	w._plan(p.global_position, way.slice(0, -1) + [Vector3(by.x, seat_.y, by.z)])
	return w

## Up from the chair he sits on, and to where `way` leads.
static func from_seat(p: CharacterPawn, a: PedAnimator, way: Array, yaw_: float) -> WalkTo:
	var w := make(p, a, [], yaw_, "")
	var by := Footing.by_seat(p, p.global_position, p.rotation.y)
	if not way.is_empty() and Footing.room(p, way[0]) and p.global_position.distance_to(way[0]) < 1.0:
		by = way[0]
	w._up = by
	w._plan(by, way)
	return w

func _plan(from: Vector3, way: Array) -> void:
	path.clear()
	var far := 0.0
	var at := from
	for to: Vector3 in way:
		path.append_array(Footing.way(pawn, at, to))
		at = path[-1]
	at = from
	for q: Vector3 in path:
		far += Vector2(q.x - at.x, q.z - at.z).length()
		at = q
	speed = clampf(far / 2.6, 1.3, 3.4)
	patience = 5.0 + far / speed * 1.5

## True when he stands there, turned the right way.
func step(delta: float) -> bool:
	if not is_instance_valid(pawn):
		return true
	if _up != Vector3.INF:   # gets up, forwards
		if _slide < 0.0:
			_slide = 0.0
			_slid = pawn.global_position
			anim.play("idle_neutral_01", -1.0, SIT * 0.7)
		_slide += delta / SIT
		pawn.global_position = _slid.lerp(Vector3(_up.x, _slid.y, _up.z), smoothstep(0.1, 1.0, _slide))
		if _slide >= 1.0:
			_up = Vector3.INF
			_slide = -1.0
		return false
	_t += delta
	if _t > patience and not path.is_empty():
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
	if _slide >= 0.0:   # sits down, backwards
		_slide += delta / SIT
		pawn.rotation.y = lerp_angle(pawn.rotation.y, yaw, 1.0 - exp(-12.0 * delta))
		pawn.global_position = _slid.lerp(seat, smoothstep(0.0, 0.85, _slide))
		if _slide < 1.0:
			return false
		pawn.rotation.y = yaw
		return true
	pawn.rotation.y = lerp_angle(pawn.rotation.y, yaw, 1.0 - exp(-9.0 * delta))
	if anim.clip.begins_with("walk") or anim.clip.begins_with("run"):
		anim.play("idle_neutral_01", -1.0, 0.25)
	if absf(angle_difference(pawn.rotation.y, yaw)) > 0.06:
		return false
	if seat != Vector3.INF:
		_slide = 0.0
		_slid = pawn.global_position
		if after != "":
			anim.play(after, -1.0, SIT * 0.8)
		return false
	pawn.rotation.y = yaw
	if after != "":
		anim.play(after, -1.0, 0.45)
	return true
