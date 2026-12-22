class_name Sidewalks
extends RefCounted
## The sidewalk network of the city core, worked out from CityLayout: every block has a pavement
## loop SIDE metres from the road centrelines, joined to the neighbouring blocks' loops by the
## crossings at the junctions. A node is a block corner: Vector4i(block x, block z, corner x,
## corner z), the blocks being centred on multiples of ROAD_PITCH and the corners -1 or 1.

const SIDE := 10.2                 ## m from the road centreline: between the lamps and the walls
const HALF := CityLayout.ROAD_OFFSET - SIDE   ## m from the block centre to its walking line
const BLOCK_MIN := -5
const BLOCK_MAX := 5

static func pos(n: Vector4i) -> Vector3:
	return Vector3(n.x * CityLayout.ROAD_PITCH + n.z * HALF, 0.0, n.y * CityLayout.ROAD_PITCH + n.w * HALF)

static func inside(n: Vector4i) -> bool:
	return n.x >= BLOCK_MIN and n.x <= BLOCK_MAX and n.y >= BLOCK_MIN and n.y <= BLOCK_MAX

## Every corner.
static func everywhere() -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	for x in range(BLOCK_MIN, BLOCK_MAX + 1):
		for z in range(BLOCK_MIN, BLOCK_MAX + 1):
			for cx: int in [-1, 1]:
				for cz: int in [-1, 1]:
					out.append(Vector4i(x, z, cx, cz))
	return out

## The corners reachable from `n`: two along its own block, two across the streets.
static func neighbours(n: Vector4i) -> Array[Vector4i]:
	var out: Array[Vector4i] = [Vector4i(n.x, n.y, -n.z, n.w), Vector4i(n.x, n.y, n.z, -n.w)]
	for c: Vector4i in [Vector4i(n.x + n.z, n.y, -n.z, n.w), Vector4i(n.x, n.y + n.w, n.z, -n.w)]:
		if inside(c):
			out.append(c)
	return out

## True if a -> b crosses a street.
static func crossing(a: Vector4i, b: Vector4i) -> bool:
	return a.x != b.x or a.y != b.y

## The corner nearest to `p`.
static func nearest(p: Vector3) -> Vector4i:
	var bx := clampi(roundi(p.x / CityLayout.ROAD_PITCH), BLOCK_MIN, BLOCK_MAX)
	var bz := clampi(roundi(p.z / CityLayout.ROAD_PITCH), BLOCK_MIN, BLOCK_MAX)
	return Vector4i(bx, bz, 1 if p.x > bx * CityLayout.ROAD_PITCH else -1, 1 if p.z > bz * CityLayout.ROAD_PITCH else -1)

## Where to go next at `at`, coming from `from`: mostly straight on, never straight back unless
## there is no other way.
static func next(at: Vector4i, from: Vector4i, rng: RandomNumberGenerator) -> Vector4i:
	var came := pos(at) - pos(from)
	var opts := neighbours(at)
	var weights := PackedFloat32Array()
	for o in opts:
		if o == from:
			weights.append(0.02)
		elif came.length() > 0.1 and (pos(o) - pos(at)).normalized().dot(came.normalized()) > 0.9:
			weights.append(3.0)
		else:
			weights.append(1.0)
	return opts[rng.rand_weighted(weights)]

## A random place on a pavement within [near, far] of `around`: {pos, a, b} on the edge a -> b,
## or an empty dictionary.
static func random_spot(around: Vector3, near: float, far: float, rng: RandomNumberGenerator) -> Dictionary:
	for k in 12:
		var ang := rng.randf() * TAU
		var p := around + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(near, far)
		var a := nearest(p)
		var opts: Array[Vector4i] = [Vector4i(a.x, a.y, -a.z, a.w), Vector4i(a.x, a.y, a.z, -a.w)]
		var b := opts[rng.randi() % 2]
		var at := pos(a).lerp(pos(b), rng.randf_range(0.04, 0.96))
		var d := Vector2(at.x - around.x, at.z - around.z).length()
		if d >= near and d <= far:
			return {pos = at, a = a, b = b}
	return {}
