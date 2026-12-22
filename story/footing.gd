class_name Footing
extends RefCounted
## Where somebody can stand, and how he gets there on foot without going through anything. For
## everybody who is walked by a scene or a pastime (WalkTo) instead of by his own legs and the
## physics: round the table, not across it.

const GIRTH := 0.27              ## m, half a man's width
const FROM := 0.42               ## m over the ground: lower things are stepped over
const TO := 1.75
const MASK := Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC | Layers.VEHICLE
const GRID := 0.22               ## m
const MOST := 5200               ## squares looked at for one way

static var _body: CylinderShape3D

static func _query(who: Node3D) -> PhysicsShapeQueryParameters3D:
	if _body == null:
		_body = CylinderShape3D.new()
		_body.radius = GIRTH
		_body.height = TO - FROM
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _body
	q.collision_mask = MASK
	var but: Array[RID] = []
	for d in who.get_tree().get_nodes_in_group(&"doors"):   # they open for him
		but.append((d as CollisionObject3D).get_rid())
	if who is CollisionObject3D:
		but.append((who as CollisionObject3D).get_rid())
	q.exclude = but
	return q

static func _ok(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, p: Vector3) -> bool:
	q.transform.origin = p + Vector3.UP * (FROM + TO) * 0.5
	return space.intersect_shape(q, 1).is_empty()

## Is there room for him to stand at p (his feet)?
static func room(who: Node3D, p: Vector3) -> bool:
	return _ok(who.get_world_3d().direct_space_state, _query(who), p)

## p, or the nearest place to it where he can stand (on the same side of the walls).
static func near(who: Node3D, p: Vector3, reach := 2.0) -> Vector3:
	var space := who.get_world_3d().direct_space_state
	var q := _query(who)
	if _ok(space, q, p):
		return p
	var other := Vector3.INF
	var r := GRID
	while r <= reach:
		var n := maxi(8, int(TAU * r / 0.3))
		for i in n:
			var at := p + Vector3(0, 0, r).rotated(Vector3.UP, i * TAU / n)
			if _ok(space, q, at):
				var wall := PhysicsRayQueryParameters3D.create(p + Vector3.UP * TO, at + Vector3.UP * TO, Layers.WORLD_STATIC)
				if space.intersect_ray(wall).is_empty():
					return at
				if other == Vector3.INF:
					other = at
		r += GRID
	return other if other != Vector3.INF else p

static func _straight(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, int(ceilf(a.distance_to(b) / 0.16)))
	for i in range(1, n + 1):
		if not _ok(space, q, a.lerp(b, float(i) / n)):
			return false
	return true

## The points from a to b (b included, a not). Straight on where nothing is in the way.
static func way(who: Node3D, a: Vector3, b: Vector3) -> Array[Vector3]:
	if absf(a.y - b.y) > 0.6 or a.distance_to(b) > 40.0:   # up or down stairs: only straight
		return [b]
	var space := who.get_world_3d().direct_space_state
	var q := _query(who)
	b = near(who, b)
	var out: Array[Vector3] = []
	if not _ok(space, q, a):   # he stands in something: out of it first
		a = near(who, a, 1.2)
		out.append(a)
	if _straight(space, q, a, b):
		out.append(b)
		return out
	for round_: float in [2.5, 8.0]:
		var found := _search(space, q, a, b, round_)
		if not found.is_empty():
			out.append_array(found)
			return out
	out.append(b)
	return out

static func _search(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, a: Vector3, b: Vector3, round_: float) -> Array[Vector3]:
	var lo := Vector2(minf(a.x, b.x) - round_, minf(a.z, b.z) - round_)
	var size := Vector2(absf(a.x - b.x), absf(a.z - b.z)) + Vector2.ONE * round_ * 2.0
	var step := maxf(GRID, sqrt(size.x * size.y / MOST))
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(size.x / step) + 1, int(size.y / step) + 1)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var y := (a.y + b.y) * 0.5
	for x in g.region.size.x:
		for z in g.region.size.y:
			if not _ok(space, q, Vector3(lo.x + x * step, y, lo.y + z * step)):
				g.set_point_solid(Vector2i(x, z))
	var s := _square(g, a, lo, step)
	var e := _square(g, b, lo, step)
	if s.x < 0 or e.x < 0:
		return []
	var ids := g.get_id_path(s, e)
	if ids.is_empty():
		return []
	var pts: Array[Vector3] = [a]
	for i in ids:
		pts.append(Vector3(lo.x + i.x * step, y, lo.y + i.y * step))
	pts.append(b)
	# cut the corners that can be cut
	var out: Array[Vector3] = []
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _straight(space, q, pts[i], pts[j]):
			j -= maxi(1, (j - i) / 4)
		i = j
		out.append(pts[i])
	return out

## The free square nearest to p.
static func _square(g: AStarGrid2D, p: Vector3, lo: Vector2, step: float) -> Vector2i:
	var c := Vector2i(roundi((p.x - lo.x) / step), roundi((p.z - lo.y) / step))
	var best := Vector2i(-1, -1)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var k := c + Vector2i(dx, dz)
			if g.region.has_point(k) and not g.is_point_solid(k) and (best.x < 0 or (k - c).length_squared() < (best - c).length_squared()):
				best = k
	return best

## Where he stands before he sits down on `seat`, or after he got up: in front of it, else beside it.
static func by_seat(who: Node3D, seat: Vector3, yaw: float) -> Vector3:
	for deg: float in [0.0, 40.0, -40.0, 90.0, -90.0]:
		for d: float in [0.55, 0.7]:
			var at := seat + Vector3.FORWARD.rotated(Vector3.UP, yaw + deg_to_rad(deg)) * d
			if room(who, at):
				return at
	return near(who, seat + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 0.55)
