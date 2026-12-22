class_name Parkour
extends Node
## Parkour moves on the jump key (Architecture §3.4): near a wall he climbs it, a low thin
## obstacle he vaults, at a ledge edge he jumps down. Each move is one of the owner's clips. The
## clip works the limbs; where the body goes is decided here (HipsHold keeps the hips there), and
## it goes round the obstacle, never through it:
##   climb  to an arm's length before the face, up along it, and over the edge when the legs are clear
##   vault  off the ground before it, over it at the height of the tucked legs, down behind it
##   drop   from the ledge out past its edge, then down
## A climb begins at the moment of the clip at which the hips are as far below the top as his are,
## so the hands find the edge of a crate as well as of a high wall.

signal started(kind: StringName, clip: StringName)
signal finished(kind: StringName)

const HIPS := NodePath("AvatarRoot/Skeleton3D:Hips")
const REACH := 0.9          ## m: a wall this close in front can be climbed or vaulted
const PROBE_LOW := 0.35     ## m: the wall ray height (knees)
## top: how high what he climbs (or stands on) is in the clip; from, to: the part of it that is used.
const VAULT := {clip = &"Running Jump", speed = 1.0, min = 0.45, max = 1.35, top = 0.0, from = 0.0, to = 0.92}
const CLIMB_LOW := {clip = &"Climbing To Top", speed = 1.35, min = 1.35, max = 2.35, top = 1.64, from = 0.0, to = 0.8}
const CLIMB_HIGH := {clip = &"Climbing", speed = 1.3, min = 2.35, max = 3.2, top = 2.12, from = 0.23, to = 0.98}
const DROP := {clip = &"Jumping Down 1", speed = 1.25, min = 0.9, max = 2.4, top = 0.92, from = 0.0, to = 0.9}
const DROP_HIGH := {clip = &"Jumping Down", speed = 1.2, min = 2.4, max = 5.5, top = 0.92, from = 0.0, to = 0.98}
const STAND := 0.9           ## m, his hips over the ground when he stands
const FADE := 0.25           ## s the hips are still held after a move, while the clip fades out
const RELEASE := 0.15        ## s until they are free again
const ARM := 0.44            ## m between his middle and the face he climbs
const OVER := 0.45           ## m past the edge he stands up
const TUCK := 0.64           ## m from the hips to the feet at the top of a vault

var pawn: CharacterPawn
var active := false
var kind := &""
var _clip := &""
var _t := 0.0
var _len := 0.0              ## s at speed
var _speed := 1.0
var _start := Vector3.ZERO
var _dir := Vector3.FORWARD
var _face := 0.0             ## m to the face (or the edge), along _dir
var _far := 0.0              ## m to the back of what he vaults
var _dist := 0.0             ## m he gets along
var _height := 0.0           ## + up, - down
var _over := 0.0             ## how high what he vaults is
var _hips: Array = []        ## clip hips heights sampled at 30 Hz (world m)
var _scale := 1.0            ## skeleton → world
var _from := 0.0             ## s of the clip at which it begins
var _cross := 0.0            ## s of the clip: over the edge from here on
var _land := 0.0             ## s of the clip: feet on the ground (drop)
var _lift := 0.0             ## m the wall is higher than the clip's
var _set := {}
var _hold: HipsHold
var _was_at := Vector3(0, STAND, 0)   ## his hips when the move began
var _settle := 0.0
var _settle_from := STAND
var _mask := 0
var _layer := 0

func _ready() -> void:
	pawn = get_parent() as CharacterPawn

func _model() -> Node3D:
	return pawn.get_node_or_null(^"Model") as Node3D

func _skeleton_scale() -> float:
	var m := _model()
	if m == null:
		return 1.0
	var found := m.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return 1.0
	return (found[0] as Skeleton3D).global_basis.get_scale().y / maxf(pawn.global_basis.get_scale().y, 0.0001)

## Looks for a move where he faces (`dir`, horizontal). Returns {kind, clip, height, dist} or {}.
func probe(dir: Vector3) -> Dictionary:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var space := pawn.get_world_3d().direct_space_state
	var base := pawn.global_position
	var mask := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	var ex: Array[RID] = [pawn.get_rid()]
	var wall := _ray(space, base + Vector3.UP * PROBE_LOW, base + Vector3.UP * PROBE_LOW + dir * REACH, mask, ex)
	if not wall.is_empty():
		var n: Vector3 = wall.normal
		if absf(n.y) > 0.5:
			return {}   # a slope, not a wall
		var into := -Vector3(n.x, 0, n.z).normalized()
		var near: Vector3 = wall.position
		# the top just past the face (closer in for thin rails and planks)
		var top := {}
		for inset: float in [0.06, 0.02]:
			top = _ray(space, near + into * inset + Vector3.UP * 3.6, near + into * inset + Vector3.UP * 0.05, mask, ex)
			if not top.is_empty() and (top.position as Vector3).y - base.y >= VAULT.min and absf((top.normal as Vector3).y) >= 0.7:
				break
		if top.is_empty():
			return {}
		var h: float = (top.position as Vector3).y - base.y
		if absf((top.normal as Vector3).y) < 0.7 or _ray(space, top.position + Vector3.UP * 0.05, top.position + Vector3.UP * 1.9, mask, ex).size() > 0:
			return {}   # not flat, or no room to stand on it
		var to_face := (near - base).dot(into)
		var on := OVER   # where he stands up there: not beyond a narrow top
		while on > 0.1 and _ray(space, near + into * on + Vector3.UP * (h + 0.3 - PROBE_LOW), near + into * on + Vector3.UP * (h - 0.3 - PROBE_LOW), mask, ex).is_empty():
			on -= 0.07
		# a thin obstacle with ground behind it: vault over
		var beyond := near + into * 0.9
		var land := _ray(space, beyond + Vector3.UP * (h - 0.1), beyond + Vector3.DOWN * 1.0, mask, ex)
		var thin := not land.is_empty() and absf((land.position as Vector3).y - base.y) < 0.4
		if thin and h >= VAULT.min and h <= VAULT.max:
			var back := _ray(space, beyond, near, mask, ex)   # how thick it is
			var far := to_face + (0.9 - beyond.distance_to(back.position) if not back.is_empty() else 0.1)
			for k in 6:   # and its highest part
				var over := near + into * lerpf(0.05, far - to_face - 0.02, k / 5.0)
				var crest := _ray(space, over + Vector3.UP * 2.2, over + Vector3.UP * 0.05, mask, ex)
				if not crest.is_empty():
					h = maxf(h, (crest.position as Vector3).y - base.y)
			if h <= VAULT.max and _room(space, base + into * (far + 0.8) + Vector3.UP * ((land.position as Vector3).y - base.y), mask, ex):
				return {kind = &"vault", set = VAULT, clip = VAULT.clip, speed = VAULT.speed, height = (land.position as Vector3).y - base.y,
						face = to_face, far = far, dist = far + 0.8, dir = into, over = h}
		for c: Dictionary in [CLIMB_LOW, CLIMB_HIGH]:
			if h >= c.min and h < c.max:
				return {kind = &"climb", set = c, clip = c.clip, speed = c.speed, height = h, face = to_face, dist = to_face + on, dir = into, over = 0.0}
		if h >= VAULT.min and h < CLIMB_LOW.min:   # a low ledge: hop up onto it
			return {kind = &"climb", set = CLIMB_LOW, clip = CLIMB_LOW.clip, speed = 1.7, height = h, face = to_face, dist = to_face + on, dir = into, over = 0.0}
		return {}
	# no wall: a ledge edge just ahead?
	var ahead := base + dir * 0.7
	if not _ray(space, base + Vector3.UP * 0.3, ahead + Vector3.UP * 0.3, mask, ex).is_empty():
		return {}
	var down := _ray(space, ahead + Vector3.UP * 0.3, ahead + Vector3.DOWN * 6.0, mask, ex)
	if down.is_empty():
		return {}
	var drop: float = base.y - (down.position as Vector3).y
	for c: Dictionary in [DROP, DROP_HIGH]:
		if drop >= c.min and drop < c.max:
			var spot := ahead + dir * 0.9
			var rim := _ray(space, ahead + Vector3.DOWN * 0.12, base + Vector3.DOWN * 0.12, mask, ex)
			var edge := 0.7 - ahead.distance_to((rim.position as Vector3) + Vector3.UP * 0.12) if not rim.is_empty() else 0.35
			var land := _ray(space, spot + Vector3.UP * 0.3, spot + Vector3.DOWN * 6.0, mask, ex)
			if land.is_empty():
				return {}
			return {kind = &"drop", set = c, clip = c.clip, speed = c.speed, height = (land.position as Vector3).y - base.y,
					face = edge, dist = 1.6, dir = dir, over = 0.0}
	return {}

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, mask: int, ex: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, ex)
	return space.intersect_ray(q)

## Is there room for him to stand there?
func _room(space: PhysicsDirectSpaceState3D, p: Vector3, mask: int, ex: Array[RID]) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.3
	c.height = 1.6
	q.shape = c
	q.transform.origin = p + Vector3.UP * 1.0
	q.collision_mask = mask
	q.exclude = ex
	return space.intersect_shape(q, 1).is_empty()

## Starts the move `probe` found, facing its direction. Returns true when it started.
func start(m: Dictionary) -> bool:
	if m.is_empty() or active:
		return false
	var a := CharacterAnimator.clip(m.clip)
	if a == null:
		return false
	var hp := a.find_track(HIPS, Animation.TYPE_POSITION_3D)
	if hp < 0:
		return false
	_scale = _skeleton_scale()
	_hips.clear()
	var t := 0.0
	while t <= a.length + 0.0001:
		_hips.append((a.position_track_interpolate(hp, t) as Vector3).y * _scale)
		t += 1.0 / 30.0
	kind = m.kind
	_clip = m.clip
	_speed = m.speed
	_set = m.set
	_start = pawn.global_position
	_dir = m.dir
	_face = m.face
	_far = m.get("far", 0.0)
	_dist = m.dist
	_height = m.height
	_over = m.over
	_from = a.length * float(_set.from)
	_lift = 0.0
	if kind == &"climb":
		_lift = maxf(_height - float(_set.top), 0.0)
		while _hips_at(_from) < float(_set.top) - _height + STAND and _from < a.length * 0.5:
			_from += 1.0 / 60.0
		_cross = _from
		while _hips_at(_cross) < float(_set.top) + 0.45 and _cross < a.length * 0.8:
			_cross += 1.0 / 60.0
	elif kind == &"drop":
		_cross = 0.3 * a.length
		for i in int(a.length * 18.0):   # the top of the leap, then the ground
			if _hips_at(i / 30.0) > _hips_at(_cross) and i / 30.0 > _cross:
				_cross = i / 30.0
		_land = _cross
		while _hips_at(_land) > STAND and _land < a.length * 0.9:
			_land += 1.0 / 60.0
	_len = (a.length * float(_set.to) - _from) / _speed
	_t = 0.0
	pawn.rotation.y = atan2(-_dir.x, -_dir.z)
	pawn.velocity = Vector3.ZERO
	_mask = pawn.collision_mask
	_layer = pawn.collision_layer
	pawn.collision_mask = 0
	active = true
	_settle = 0.0
	_find_hips()
	if pawn.animator != null:
		pawn.animator.play_action(_clip, _speed, _len + 0.1, _from)
	_apply()
	started.emit(kind, _clip)
	return true

func _find_hips() -> void:
	var found := _model().find_children("*", "Skeleton3D", true, false) if _model() != null else []
	if found.is_empty():
		return
	if not is_instance_valid(_hold) or _hold.get_parent() != found[0]:
		_hold = HipsHold.new()
		_hold.name = "HipsHold"
		_hold.pawn = pawn
		(found[0] as Node).add_child(_hold)
	var sk := found[0] as Skeleton3D
	var hips := sk.find_bone("Hips")
	_was_at = pawn.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(hips).origin) if hips >= 0 else Vector3(0, STAND, 0)

## The clip's own hips height at `t` s of it.
func _hips_at(t: float) -> float:
	var i := clampf(t * 30.0, 0.0, _hips.size() - 1.001)
	return lerpf(_hips[int(i)], _hips[int(i) + 1], i - int(i))

## Where his hips are at `t` s of the clip: x = along the way, y = over the ground he came from.
func _way(t: float) -> Vector2:
	var u := (t - _from) / maxf(_len * _speed, 0.01)
	match kind:
		&"climb":
			var before := _face - ARM
			var x := lerpf(0.0, before, smoothstep(0.0, 0.2, t - _from))
			x = lerpf(x, _dist, smoothstep(_cross, _cross + 0.6, t))
			var y := _hips_at(t) + (_lift * smoothstep(0.0, 0.5, t - _from) if _lift > 0.0 else _height - float(_set.top))
			return Vector2(x, y)
		&"vault":
			var before := minf(_face - 0.62, 0.0 if _face < 0.62 else _face)
			var top := _over + TUCK
			var x := lerpf(0.0, before, smoothstep(0.0, 0.2, u))
			x = lerpf(x, _far + 0.55, clampf((u - 0.2) / 0.4, 0.0, 1.0))
			x = lerpf(x, _dist, smoothstep(0.6, 0.9, u))
			var y := lerpf(STAND, top, sin(clampf(u / 0.25, 0.0, 1.0) * PI * 0.5)) + 0.08 * sin(clampf((u - 0.25) / 0.3, 0.0, 1.0) * PI)
			y = lerpf(y, _height + STAND, 1.0 - cos(clampf((u - 0.56) / 0.28, 0.0, 1.0) * PI * 0.5))
			return Vector2(x, y)
	# drop
	var fall := clampf((t - _cross) / maxf(_land - _cross, 0.01), 0.0, 1.0)
	var x := lerpf(0.0, _face + 0.45, smoothstep(_cross - 0.45, _cross + 0.35 * (_land - _cross), t))
	x = lerpf(x, _dist, smoothstep(0.3, 1.0, fall))
	return Vector2(x, _hips_at(t) - float(_set.top) + (_height + float(_set.top)) * fall * fall)

func _apply() -> void:
	var w := _way(_from + _t * _speed)
	var low := minf(0.0, _height)
	var y := clampf(w.y - STAND, low, maxf(_height, _over if kind == &"vault" else 0.0))
	pawn.global_position = _start + _dir * w.x + Vector3.UP * y
	if is_instance_valid(_hold):
		_hold.at = _was_at.lerp(Vector3(0, w.y - y, 0), clampf(_t / 0.12, 0.0, 1.0))
		_hold.weight = 1.0

## Called by the pawn each physics tick while active (instead of the motor).
func tick(delta: float) -> void:
	if not active:
		_tick_settle(delta)
		return
	_t += delta
	if _t >= _len:
		_t = _len
		_apply()
		_end()
		return
	_apply()

func _end() -> void:
	active = false
	pawn.collision_mask = _mask
	pawn.velocity = Vector3.ZERO
	pawn.global_position = _start + _dir * _dist + Vector3.UP * (_height + 0.01)
	_settle_from = _hold.at.y if is_instance_valid(_hold) else STAND
	_settle = FADE + RELEASE
	if pawn.animator != null:
		pawn.animator.stop_action()
	finished.emit(kind)

func _tick_settle(delta: float) -> void:
	if _settle <= 0.0:
		return
	_settle = maxf(_settle - delta, 0.0)
	if is_instance_valid(_hold):
		_hold.at.y = lerpf(STAND, _settle_from, clampf((_settle - RELEASE) / FADE, 0.0, 1.0))
		_hold.weight = clampf(_settle / RELEASE, 0.0, 1.0)
