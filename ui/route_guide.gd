class_name RouteGuide
extends Node
## The way to where he wants to go: to his own mark if he has set one, otherwise to where the story
## sends him. Found along the roads (RoadMap), used up as he goes, found anew when he leaves it.

const LOOK := 0.2              ## s
const NEAR := 45.0             ## m: closer than this he sees it himself
const OFF := 30.0              ## m beside the line: he has left it
const AGAIN := 1.2             ## s at least between two searches
const BEND := 38.0             ## degrees: a turn worth saying

signal changed

var game: Node
var line := PackedVector2Array()     ## from him to the goal; empty: none
var left := 0.0                      ## m to go
var mine := false                    ## to his own mark
var turn := ""                       ## "left", "right" or nothing in sight
var turn_in := 0.0                   ## m
var _goal := Vector2.INF
var _t := 0.0
var _wait := 0.0

func goal() -> Vector2:
	var hud: StoryHud = game.story.hud
	mine = hud.waypoint != Vector3.INF
	var g := hud.waypoint if mine else hud.target
	return Vector2(g.x, g.z) if g != Vector3.INF else Vector2.INF

func _process(delta: float) -> void:
	_t -= delta
	_wait -= delta
	if _t <= 0.0:
		_t = LOOK
		look()

func look() -> void:
	var me := game.controller.pawn as Node3D
	var g := goal()
	if me == null or not is_instance_valid(me) or g == Vector2.INF:
		_clear()
		return
	var here := Vector2(me.global_position.x, me.global_position.z)
	if here.distance_to(g) < NEAR:
		_goal = g
		_clear()
		return
	var new := _goal == Vector2.INF or _goal.distance_to(g) > 6.0
	if new and (_wait <= 0.0 or _goal == Vector2.INF or _goal.distance_to(g) > 60.0) or line.is_empty() or not _use_up(here):
		if _wait > 0.0 and not line.is_empty() and not new:
			return
		_wait = AGAIN
		_goal = g
		line = RoadMap.route(here, g)
	left = RoadMap.length(line)
	_find_turn()
	changed.emit()

func _clear() -> void:
	if line.is_empty():
		return
	line = PackedVector2Array()
	left = 0.0
	turn = ""
	_goal = Vector2.INF
	changed.emit()

## Takes away what lies behind him; false if he isn't on it any more.
func _use_up(here: Vector2) -> bool:
	var best := INF
	var at := 0
	var on := here
	var gone := 0.0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(here, line[i], line[i + 1])
		var d := q.distance_to(here)
		if d < best - 0.5:
			best = d
			at = i
			on = q
		gone += line[i].distance_to(line[i + 1])
		if gone > 160.0:
			break
	if best > OFF and not (at == 0 and line.size() > 2 and here.distance_to(line[1]) <= line[0].distance_to(line[1]) + 4.0):
		return false
	var rest := PackedVector2Array([on])
	for i in range(at + 1, line.size()):
		if i == line.size() - 1 or line[i].distance_to(on) > 1.0:
			rest.append(line[i])
	line = rest
	return true

func _find_turn() -> void:
	turn = ""
	var gone := 0.0
	for i in range(1, line.size() - 1):
		gone += line[i - 1].distance_to(line[i])
		if gone > 1000.0:
			return
		var a := line[i] - _along(i, -1, 12.0)
		var b := _along(i, 1, 12.0) - line[i]
		var by := rad_to_deg(a.angle_to(b))
		if absf(by) > BEND and gone > 6.0:
			turn = "right" if by > 0.0 else "left"   # (z points down on the map)
			turn_in = gone
			return

## The point `d` metres along the line from node i, forward or back.
func _along(i: int, step: int, d: float) -> Vector2:
	var p := line[i]
	var k := i + step
	while k >= 0 and k < line.size():
		var far := p.distance_to(line[k])
		if far >= d:
			return p.lerp(line[k], d / far)
		d -= far
		p = line[k]
		k += step
	return p
