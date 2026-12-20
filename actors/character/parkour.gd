class_name Parkour
extends Node
## Parkour moves on the jump key (Architecture §3.4): near a wall he climbs it, a low thin
## obstacle he vaults, at a ledge edge he jumps down. Each move is one of the owner's clips; the
## body follows the clip (collision off) and the model is offset so the clip's own rise or drop
## lines up with the real height:
##   body(t)  = start + forward · dist · p(t) + up · height · p(t)
##   model(t) = o0 − clip_rise · p(t)
## where p(t) is the clip's hips height progress (0 → 1) and o0 lifts the clip's first pose to
## where he stands. At the end the model offset fades back to 0 while the clip fades out.

signal started(kind: StringName, clip: StringName)
signal finished(kind: StringName)

const HIPS := NodePath("AvatarRoot/Skeleton3D:Hips")
const REACH := 0.9          ## m: a wall this close in front can be climbed or vaulted
const PROBE_LOW := 0.35     ## m: the wall ray height (knees)
const VAULT := {clip = &"Running Jump", speed = 1.0, min = 0.45, max = 1.35}
const CLIMB_LOW := {clip = &"Climbing To Top", speed = 1.35, min = 1.35, max = 2.35}
const CLIMB_HIGH := {clip = &"Climbing", speed = 1.3, min = 2.35, max = 3.2}
const DROP := {clip = &"Jumping Down 1", speed = 1.25, min = 0.9, max = 2.4}
const DROP_HIGH := {clip = &"Jumping Down", speed = 1.2, min = 2.4, max = 5.5}
const STANDING_HIPS := 0.85  ## clip-space hips height standing (the S&S idle)
const FADE := 0.25           ## s the model offset takes to settle after a move

var pawn: CharacterPawn
var active := false
var kind := &""
var _clip := &""
var _t := 0.0
var _len := 0.0              ## s at speed
var _speed := 1.0
var _start := Vector3.ZERO
var _travel := Vector3.ZERO  ## horizontal, world
var _height := 0.0           ## + up, - down
var _arc := 0.0              ## vault: extra height at the middle
var _o0 := 0.0
var _rise := 0.0             ## clip's own hips rise (world m), start to end
var _hips: Array = []        ## clip hips heights sampled at 30 Hz (clip space)
var _scale := 1.0            ## skeleton → world
var _settle := 0.0
var _settle_from := 0.0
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
		# a thin obstacle with ground behind it: vault over
		var beyond := near + into * 0.9
		var land := _ray(space, beyond + Vector3.UP * (h - 0.1), beyond + Vector3.DOWN * 1.0, mask, ex)
		var thin := not land.is_empty() and absf((land.position as Vector3).y - base.y) < 0.4
		if thin and h >= VAULT.min and h <= VAULT.max:
			return {kind = &"vault", clip = VAULT.clip, speed = VAULT.speed, height = (land.position as Vector3).y - base.y,
					dist = to_face + 1.6, dir = into, over = h}
		for c: Dictionary in [CLIMB_LOW, CLIMB_HIGH]:
			if h >= c.min and h < c.max:
				return {kind = &"climb", clip = c.clip, speed = c.speed, height = h, dist = to_face + 0.45, dir = into, over = 0.0}
		if h >= VAULT.min and h < CLIMB_LOW.min:   # a low ledge: hop up onto it
			return {kind = &"climb", clip = CLIMB_LOW.clip, speed = 1.8, height = h, dist = to_face + 0.45, dir = into, over = 0.0}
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
			var land := _ray(space, spot + Vector3.UP * 0.3, spot + Vector3.DOWN * 6.0, mask, ex)
			if land.is_empty():
				return {}
			return {kind = &"drop", clip = c.clip, speed = c.speed, height = (land.position as Vector3).y - base.y,
					dist = 1.6, dir = dir, over = 0.0}
	return {}

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, mask: int, ex: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, ex)
	return space.intersect_ray(q)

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
		_hips.append((a.position_track_interpolate(hp, t) as Vector3).y)
		t += 1.0 / 30.0
	kind = m.kind
	_clip = m.clip
	_speed = m.speed
	_len = a.length / _speed
	_t = 0.0
	_start = pawn.global_position
	var dir: Vector3 = m.dir
	_travel = dir * float(m.dist)
	_height = m.height
	_arc = maxf(float(m.over) + 0.15, 0.0) if kind == &"vault" else 0.0
	var h0: float = _hips[0]
	var h1: float = _hips[_hips.size() - 1]
	_o0 = -(h0 - STANDING_HIPS) * _scale
	_rise = (h1 - h0) * _scale
	if kind == &"vault":
		_o0 = 0.0
		_rise = 0.0
	pawn.rotation.y = atan2(-dir.x, -dir.z)
	pawn.velocity = Vector3.ZERO
	_mask = pawn.collision_mask
	_layer = pawn.collision_layer
	pawn.collision_mask = 0
	active = true
	_settle = 0.0
	if pawn.animator != null:
		pawn.animator.play_action(_clip, _speed, _len + 0.1)
	_apply()
	started.emit(kind, _clip)
	return true

## Progress 0 → 1 of the move at its current time, from the clip's hips (never goes back).
func progress() -> float:
	if kind == &"vault":
		return clampf(_t / _len, 0.0, 1.0)
	var n := _hips.size()
	var h0: float = _hips[0]
	var h1: float = _hips[n - 1]
	if absf(h1 - h0) < 0.05:
		return clampf(_t / _len, 0.0, 1.0)
	var i := mini(int(_t * _speed * 30.0), n - 1)
	var best := 0.0
	for k in i + 1:
		best = maxf(best, clampf((float(_hips[k]) - h0) / (h1 - h0), 0.0, 1.0))
	return best

func _apply() -> void:
	var p := progress()
	var f := clampf(_t / _len, 0.0, 1.0)
	var pos := _start + _travel * (f if kind != &"climb" else p) + Vector3.UP * _height * p
	if kind == &"vault":
		# the clip's own hop is replaced by an arc over the obstacle
		pos.y = _start.y + lerpf(0.0, _height, f) + _arc * 4.0 * f * (1.0 - f)
	pawn.global_position = pos
	var m := _model()
	if m != null:
		var clip_y := 0.0
		if kind == &"vault":
			var i := mini(int(_t * _speed * 30.0), _hips.size() - 1)
			clip_y = -(float(_hips[i]) - float(_hips[0])) * _scale
		m.position.y = _o0 - _rise * p + clip_y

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
	var m := _model()
	_settle_from = m.position.y if m != null else 0.0
	_settle = FADE
	if pawn.animator != null:
		pawn.animator.stop_action()
	pawn.reset_physics_interpolation()
	finished.emit(kind)

func _tick_settle(delta: float) -> void:
	if _settle <= 0.0:
		return
	_settle = maxf(_settle - delta, 0.0)
	var m := _model()
	if m != null:
		m.position.y = _settle_from * (_settle / FADE)
