class_name M1Layout
extends RefCounted
## Single source of truth for the M1 greybox: the builder (tools/greybox/build_m1_greybox.gd)
## and the tests read these numbers, so they can't drift apart. Units: metres, world space.

const SEED := 1701
const VERTEX_SPACING := 2.0            # D-04: 2 m terrain vertex spacing
const TERRAIN_PIXELS := 512            # 512 px × 2 m = 1024 m square
const TERRAIN_ORIGIN := Vector3(-512, 0, -512)   # centred on the world origin

## Flat zone (height 0) holding the road loop and the town. Hills rise outside it.
const FLAT_HALF := Vector2(420, 170)   # |x| <= 420, |z| <= 170
const HILL_RAMP := 80.0                # metres over which hills fade in past the flat zone
const HILL_BASE := 12.0
const HILL_NOISE := 18.0

## Road loop: rectangle centreline, 10 m wide. Long sides are 800 m straights.
const ROAD_HALF := Vector2(400, 150)
const ROAD_WIDTH := 10.0

## Town blocks inside the loop.
const TOWN_HALF := Vector2(280, 110)
const BLOCK_PITCH := 40.0

## Movement test course (step heights and ramp angles to measure the character).
const COURSE_ORIGIN := Vector3(-360, 0, -60)
const STEP_HEIGHTS := [0.2, 0.35, 0.5]
const RAMP_ANGLES := [30.0, 45.0, 50.0]
const RAMP_HEIGHT := 4.0             # each ramp ends on a 4 m high platform

## Spawn, and the parked car at the start of the north 800 m straight (car faces +x).
const PLAYER_SPAWN := Vector3(-380, 0.1, -110)
const PLAYER_SPAWN_YAW_DEG := 180.0   # facing +z: the test course and the town
const CAR_SPAWN := Vector3(-360, 0.6, -150)
const CAR_SPAWN_YAW_DEG := 90.0       # VehicleBody3D drives along its +z; +90° yaw points it at +x

static func height_at(x: float, z: float, noise: FastNoiseLite) -> float:
	var dx := maxf(absf(x) - FLAT_HALF.x, 0.0)
	var dz := maxf(absf(z) - FLAT_HALF.y, 0.0)
	var d := sqrt(dx * dx + dz * dz)
	if d <= 0.0:
		return 0.0
	var blend := smoothstep(0.0, HILL_RAMP, d)
	return blend * maxf(HILL_BASE + noise.get_noise_2d(x, z) * HILL_NOISE, 0.0)

static func make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.004
	n.fractal_octaves = 4
	return n

## Road loop sample points along the centreline, every `step` metres (for tests and the perf route).
static func road_points(step: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var corners := [Vector3(-ROAD_HALF.x, 0, -ROAD_HALF.y), Vector3(-ROAD_HALF.x, 0, ROAD_HALF.y),
			Vector3(ROAD_HALF.x, 0, ROAD_HALF.y), Vector3(ROAD_HALF.x, 0, -ROAD_HALF.y)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var n := int(a.distance_to(b) / step)
		for k in n:
			pts.append(a.lerp(b, float(k) / n))
	return pts
