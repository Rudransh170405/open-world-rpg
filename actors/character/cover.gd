class_name Cover
extends Node
## Taking cover (Architecture §3.4) on the crouch key: next to a wall he puts his shoulder to it,
## facing it: behind a low wall (under 1.6 m) he crouches and can look over it, behind a tall one
## he stays standing. In cover he only moves along the wall and keeps it in front. Hits from the
## wall's side do COVER_FACTOR of their damage. The crouch key, or pulling away from the wall,
## leaves cover: from a low wall he stands up (Cover To Stand), from a tall one he turns away
## (Standing Cover Turn).

signal entered(low: bool)
signal left

const REACH := 0.8           ## m: a wall this close ahead can be taken as cover
const LOW_MAX := 1.6         ## m: walls up to this high are low cover (crouched)
const MIN_HEIGHT := 0.8      ## m: anything lower is no cover
const GAP := 0.42            ## m kept between the body's centre and the wall
const PULL_AWAY := 0.6       ## stick amount away from the wall that leaves cover
const COVER_FACTOR := 0.25   ## damage let through from the wall's side
const STAND_UP := &"Cover To Stand"
const TURN_AWAY := &"Standing Cover Turn"

var pawn: CharacterPawn
var active := false
var low := false
var normal := Vector3.ZERO   ## the wall's face normal (points at him), horizontal

func _ready() -> void:
	pawn = get_parent() as CharacterPawn

## The wall in `dir` within reach, as {point, normal, height}, or {}.
func find_wall(dir: Vector3) -> Dictionary:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var space := pawn.get_world_3d().direct_space_state
	var mask := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	var ex: Array[RID] = [pawn.get_rid()]
	var base := pawn.global_position
	var q := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 0.5, base + Vector3.UP * 0.5 + dir * (REACH + GAP), mask, ex)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
		return {}
	var n := Vector3((hit.normal as Vector3).x, 0, (hit.normal as Vector3).z).normalized()
	var p: Vector3 = hit.position
	# its height: down from above, just behind the face
	var top_q := PhysicsRayQueryParameters3D.create(p - n * 0.05 + Vector3.UP * 3.0, p - n * 0.05 + Vector3.UP * 0.05, mask, ex)
	var top := space.intersect_ray(top_q)
	var h := 3.0 if top.is_empty() else (top.position as Vector3).y - base.y
	if h < MIN_HEIGHT:
		return {}
	return {point = p, normal = n, height = h}

## Takes cover at the wall in `dir`. Returns true when he did.
func enter(dir: Vector3) -> bool:
	if active:
		return false
	var w := find_wall(dir)
	if w.is_empty():
		return false
	normal = w.normal
	low = float(w.height) <= LOW_MAX
	if low and not pawn.motor.set_crouched(true):
		return false
	active = true
	var p: Vector3 = w.point
	var to := Vector3(p.x, pawn.global_position.y, p.z) + normal * GAP
	pawn.global_position = to
	pawn.velocity = Vector3.ZERO
	pawn.rotation.y = atan2(normal.x, normal.z)   # facing the wall
	if low and pawn.animator != null:
		pawn.animator.on_crouch(true)
	entered.emit(low)
	return true

func leave() -> void:
	if not active:
		return
	active = false
	if low:
		if pawn.motor.set_crouched(false) and pawn.animator != null:
			pawn.animator.play_action(STAND_UP, 1.5, 0.0, 0.0, -1.0, false, true)
	elif pawn.animator != null:
		pawn.animator.play_action(TURN_AWAY, 1.4, 0.0, 0.0, -1.0, false, true)
	left.emit()

## Each tick before the motor: keeps him on the wall. `intent` is changed for this tick.
func steer(intent: PawnIntent) -> void:
	if not active:
		return
	if intent.move.dot(normal) > PULL_AWAY:
		leave()
		return
	if low and not pawn.motor.crouched:
		leave()
		return
	# still a wall in front? (he may slide past its end)
	if find_wall(-normal).is_empty():
		leave()
		return
	var along := intent.move - normal * intent.move.dot(normal)
	along.y = 0.0
	intent.move = along.limit_length(1.0)
	intent.sprint = false
	intent.face_direction = -normal

## Damage scale for a hit from `from` (world): reduced from the wall's side.
func damage_scale(from: Vector3) -> float:
	if not active:
		return 1.0
	var to := from - pawn.global_position
	to.y = 0.0
	return COVER_FACTOR if to.length_squared() > 0.0001 and to.normalized().dot(-normal) > 0.3 else 1.0
