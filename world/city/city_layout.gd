class_name CityLayout
extends RefCounted
## Single source of truth for the M2 city core: the builder (tools/world/build_city_core.gd),
## the streamer tests and the perf routes read these numbers. Units: metres, world space.
##
## Roads run along x = 64 + 128k and z = 64 + 128k, so every road sits inside one cell column or
## row and no road or building crosses a cell border. Blocks are centred on multiples of 128 m and
## split into 2 × 2 lots at ±LOT_OFFSET, so each lot (and its building) belongs to exactly one cell.

const SEED := 2024
const VERTEX_SPACING := 2.0                 # D-04
const TERRAIN_PIXELS := 1024                # 1024 px × 2 m = 2048 m square (4 × 4 regions)
const TERRAIN_ORIGIN := Vector3(-1024, 0, -1024)

## City core: cells -3..2 on both axes = 1536 m square, centred on the origin.
const CORE_MIN := -3
const CORE_MAX := 2
const FLAT_HALF := 800.0                    # flat (height 0) out to here, then hills
const HILL_RAMP := 120.0
const HILL_BASE := 10.0
const HILL_NOISE := 22.0

const ROAD_PITCH := 128.0
const ROAD_OFFSET := 64.0                   # road centrelines at 64 + 128k
const ROAD_WIDTH := 12.0
const ROAD_EXTENT := 704.0                  # outermost road centreline (ring road)
const MAP_AT := -720.0                     # corner (x and z) of the city's map picture, a pixel a metre
const LOT_OFFSET := 29.0                    # lot centres at 128k ± 29
const LOT_MAX := 44.0                       # widest building footprint (fits between roads)
const LAMP_SIDE := 7.5                      # lamp posts sit this far from a road centreline
const LAMP_PITCH := 32.0

## Spawn: player beside the car at the west end of the z = 64 straight; car faces +x.
const PLAYER_SPAWN := Vector3(-690, 0.1, 74)
const PLAYER_SPAWN_YAW_DEG := -90.0   # facing +x (Godot forward is -z): along the street into the city
const CAR_SPAWN := Vector3(-680, 0.6, 64)
const CAR_SPAWN_YAW_DEG := 90.0

static func core_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in range(CORE_MIN, CORE_MAX + 1):
		for x in range(CORE_MIN, CORE_MAX + 1):
			out.append(Vector2i(x, z))
	return out

static func in_core(c: Vector2i) -> bool:
	return c.x >= CORE_MIN and c.x <= CORE_MAX and c.y >= CORE_MIN and c.y <= CORE_MAX

## Road centreline coordinates (same set on x and z).
static func road_lines() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var v := -ROAD_EXTENT
	while v <= ROAD_EXTENT + 0.01:
		out.append(v)
		v += ROAD_PITCH
	return out

static func height_at(x: float, z: float, noise: FastNoiseLite) -> float:
	var dx := maxf(absf(x) - FLAT_HALF, 0.0)
	var dz := maxf(absf(z) - FLAT_HALF, 0.0)
	var d := sqrt(dx * dx + dz * dz)
	if d <= 0.0:
		return 0.0
	return smoothstep(0.0, HILL_RAMP, d) * maxf(HILL_BASE + noise.get_noise_2d(x, z) * HILL_NOISE, 0.0)

static func make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.004
	n.fractal_octaves = 4
	return n

## True if (x, z) is on a road surface.
static func on_road(x: float, z: float) -> bool:
	for v in [x, z]:
		var r := fposmod(v - ROAD_OFFSET, ROAD_PITCH)
		if (r <= ROAD_WIDTH * 0.5 or r >= ROAD_PITCH - ROAD_WIDTH * 0.5) and absf(v) <= ROAD_EXTENT + ROAD_WIDTH:
			var other: float = z if v == x else x
			if absf(other) <= ROAD_EXTENT + ROAD_WIDTH * 0.5:
				return true
	return false

## The full-throttle perf loop: the ring road, run counter-clockwise from the SW corner.
## Long straights (1408 m) cross every cell column/row of the core.
static func core_route_points(step: float) -> PackedVector3Array:
	var e := ROAD_EXTENT
	var corners := [Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(e, 0, -e), Vector3(-e, 0, -e)]
	var pts := PackedVector3Array()
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var n := int(a.distance_to(b) / step)
		for k in n:
			pts.append(a.lerp(b, float(k) / n))
	return pts
