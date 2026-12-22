class_name Stroll
extends RefCounted
## Two people walking side by side round a block while they talk. Whoever uses it calls step()
## every physics frame; the pawns are pinned meanwhile.

const PACE := 1.05
const APART := 0.42
const HAND_APART := 0.3

var apart := APART
var _two: Array[Closeness] = []

var him: CharacterPawn
var her: CharacterPawn
var him_anim: PedAnimator
var her_anim: PedAnimator
var dir := Vector3.FORWARD
var centre := Vector3.ZERO
var _corner: Vector4i
var _before: Vector4i

func _init(a: CharacterPawn, b: CharacterPawn, a_anim: PedAnimator, b_anim: PedAnimator) -> void:
	him = a
	her = b
	him_anim = a_anim
	her_anim = b_anim
	# onto the pavement, towards the corner that is further off
	var p := him.global_position
	var n := Sidewalks.nearest(p)
	var best := INF
	for side in 2:
		var o := Sidewalks.neighbours(n)[side]
		var on := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), Sidewalks.pos(n), Sidewalks.pos(o))
		if on.distance_to(p) < best:
			best = on.distance_to(p)
			centre = on
			_corner = o if on.distance_to(Sidewalks.pos(o)) > on.distance_to(Sidewalks.pos(n)) else n
			_before = n if _corner == o else o
	dir = _flat(Sidewalks.pos(_corner) - centre)
	place()
	speaks(true)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()

func take_hands() -> void:
	apart = HAND_APART
	_two = Closeness.pair(him, her)
	_two[0].right_hand = true
	_two[1].right_hand = false
	for c in _two:
		c.kind = Closeness.Kind.HANDS
	place()

func let_go() -> void:
	for c in _two:
		if is_instance_valid(c):
			c.kind = Closeness.Kind.NONE
	_two.clear()

func place() -> void:
	var right := dir.cross(Vector3.UP)
	him.teleport(centre - right * apart, atan2(-dir.x, -dir.z))
	her.teleport(centre + right * apart, atan2(-dir.x, -dir.z))

## The one who speaks uses the hands.
func speaks(his: bool) -> void:
	him_anim.play("walk_talk" if his else "walk_neutral_01", -1.0, 0.4)
	her_anim.play("walk_neutral_01" if his else "walk_talk", -1.0, 0.4)
	him_anim.match_speed(PACE)
	her_anim.match_speed(PACE)

func step(delta: float) -> void:
	if not is_instance_valid(him) or not is_instance_valid(her):
		return
	var to := Sidewalks.pos(_corner) - centre
	to.y = 0.0
	if to.length() < 1.6:   # round the corner, on along the block
		for o in Sidewalks.neighbours(_corner).slice(0, 2):
			if o != _before:
				_before = _corner
				_corner = o
				break
	dir = _flat(dir.slerp(_flat(to), 1.0 - exp(-1.8 * delta)))
	centre += dir * PACE * delta
	var right := dir.cross(Vector3.UP)
	var yaw := atan2(-dir.x, -dir.z)
	for row: Array in [[him, -1.0], [her, 1.0]]:
		var p := row[0] as CharacterPawn
		var want := centre + right * apart * float(row[1])
		var at := p.global_position.lerp(Vector3(want.x, p.global_position.y, want.z), 1.0 - exp(-10.0 * delta))
		p.global_position = at
		p.rotation.y = lerp_angle(p.rotation.y, yaw + 0.16 * float(row[1]), 1.0 - exp(-6.0 * delta))   # half turned to each other
