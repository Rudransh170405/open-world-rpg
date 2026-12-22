class_name CameraArm
extends Node3D
## The arm the camera hangs from, behind the pivot (local +z). It is measured anew for every
## picture, not only 60 times a second: however fast the mouse turns it, the camera never gets to
## the other side of a wall. In at once, out again softly.

const BALL := 0.18               ## m round the camera that stays free (more than its near plane needs)
const OUT_RATE := 7.0            ## 1/s

@export var spring_length := 4.0
var collision_mask := 0
var _ball := SphereShape3D.new()
var _length := 0.0
var _not: Array[RID] = []

func _ready() -> void:
	_ball.radius = BALL

func clear_excluded_objects() -> void:
	_not.clear()

func add_excluded_object(r: RID) -> void:
	_not.append(r)

## How far out the camera is now.
func get_hit_length() -> float:
	return _length

func measure(delta: float, at_once: bool) -> void:
	var out := global_position + global_basis.z * spring_length
	var free := spring_length * reach(get_world_3d().direct_space_state, global_position, out, _ball, collision_mask, _not)
	_length = free if at_once or free < _length else lerpf(_length, free, 1.0 - exp(-OUT_RATE * delta))

## How much of the way (0..1) a ball can go from a to b.
static func reach(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ball: SphereShape3D, mask: int, but: Array[RID]) -> float:
	var way := b - a
	var far := way.length()
	if far < 0.001:
		return 1.0
	var ray := PhysicsRayQueryParameters3D.create(a, b + way / far * ball.radius, mask, but)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = a
	q.motion = way
	q.collision_mask = mask
	q.exclude = but
	var k := space.cast_motion(q)[0]
	# a ball that touches something where it starts knows nothing: the line through its middle does
	var hit := space.intersect_ray(ray)
	if k <= 0.0 and hit.is_empty() or k <= 0.0 and a.distance_to(hit.position) > ball.radius * 1.6:
		return clampf((far if hit.is_empty() else a.distance_to(hit.position) - ball.radius) / far, 0.0, 1.0)
	return k
