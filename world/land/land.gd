class_name Land
extends RefCounted
## The country round the city, as a plan: one island of 6 x 6 km with the flat city in the middle,
## farmland in the south, hills and a lake in the west, mountains in the north, and the sea with the
## harbour bay in the east. The builder (tools/world/build_land.gd) turns it into terrain and cells;
## the game asks it for roads and places. Metres, world space; x = east, z = south.
##
## Heights are worked out on the terrain's 2 m grid by the builder (natural(), then the ground of the
## places and the roads laid into it). At run time the terrain itself knows them (Terrain3D.data).

const SEED := 2026
const SIZE := 3072                      ## grid points along a side: 12 x 12 regions of 512 m
const STEP := 2.0
const ORIGIN := Vector2(-3072, -3072)
const WATER := -3.0                     ## the level of the sea, the lake and the river
const CITY := 800.0                     ## the flat city reaches so far
const OUT := 1090.0                     ## the suburbs end here
const ROW := 880.0                      ## z of the streets across the roads north and south
const EDGE := 716.0                     ## from here on outward the ground is grass, not pavement
const SWIM_OUT := 3150.0                ## nobody gets further out than this

const LAKE := Vector4(-1760, 700, 300, 215)     ## x, z, half axes
const RIVER := [Vector2(-1690, 880), Vector2(-1560, 1180), Vector2(-1330, 1560), Vector2(-1180, 1980), Vector2(-1240, 2420), Vector2(-1290, 3000)]
const RIVER_HALF := 13.0

enum { HIGHWAY, LANE, TRACK }
const WIDTH := {HIGHWAY: 10.0, LANE: 7.0, TRACK: 4.5}
## Roads: kind, closed, the points they run through. An end that lies on an earlier road joins it.
const ROADS := {
	&"loop": [HIGHWAY, true, [Vector2(1190, 64), Vector2(1200, 520), Vector2(1130, 1050), Vector2(700, 1500), Vector2(64, 1610), Vector2(-560, 1530),
			Vector2(-1040, 1250), Vector2(-1270, 700), Vector2(-1260, 64), Vector2(-1290, -560), Vector2(-960, -1230), Vector2(-420, -1450),
			Vector2(64, -1470), Vector2(640, -1400), Vector2(1080, -1010), Vector2(1200, -430)]],
	&"east": [HIGHWAY, false, [Vector2(704, 64), Vector2(950, 64), Vector2(1190, 64)]],
	&"south": [HIGHWAY, false, [Vector2(64, 704), Vector2(64, 1100), Vector2(64, 1610)]],
	&"west": [HIGHWAY, false, [Vector2(-704, 64), Vector2(-980, 64), Vector2(-1260, 64)]],
	&"north": [HIGHWAY, false, [Vector2(64, -704), Vector2(64, -1080), Vector2(64, -1470)]],
	&"coast": [LANE, false, [Vector2(64, 1610), Vector2(150, 1900), Vector2(60, 2190), Vector2(-420, 2290), Vector2(-900, 2240), Vector2(-1240, 2220),
			Vector2(-1650, 2060), Vector2(-2080, 1650), Vector2(-2300, 1100), Vector2(-2290, 500), Vector2(-2160, 180), Vector2(-2010, 90), Vector2(-1945, 64), Vector2(-1870, 64), Vector2(-1660, 64), Vector2(-1560, 64), Vector2(-1260, 64)]],
	&"harbour": [LANE, false, [Vector2(1190, 64), Vector2(1330, 64), Vector2(1440, 64)]],
	&"mountain": [LANE, false, [Vector2(64, -1470), Vector2(330, -1640), Vector2(420, -1830), Vector2(160, -1880), Vector2(-180, -1800), Vector2(-430, -1900), Vector2(-420, -2090), Vector2(-150, -2120)]],
	&"light": [TRACK, false, [Vector2(1130, 1050), Vector2(1500, 1180), Vector2(1850, 1250), Vector2(2150, 1200), Vector2(2370, 1122)]],
	&"beach": [TRACK, false, [Vector2(150, 1900), Vector2(480, 2040), Vector2(700, 2260), Vector2(810, 2410), Vector2(838, 2510)]],
	&"turbines": [TRACK, false, [Vector2(-1290, -560), Vector2(-1600, -760), Vector2(-1850, -1010)]],
	&"farm_a": [TRACK, false, [Vector2(64, 1100), Vector2(-150, 1120), Vector2(-330, 1120)]],
	&"farm_b": [TRACK, false, [Vector2(64, 1100), Vector2(330, 1110), Vector2(520, 1110)]],
	&"farm_c": [TRACK, false, [Vector2(-1864, 64), Vector2(-1864, -50), Vector2(-1920, -190), Vector2(-1960, -330)]],
	&"camp": [TRACK, false, [Vector2(-1267, 690), Vector2(-1340, 662), Vector2(-1395, 650)]],
	&"south_row": [LANE, false, [Vector2(64, 880), Vector2(180, 880), Vector2(305, 880)]],
	&"south_row2": [LANE, false, [Vector2(64, 880), Vector2(-60, 880), Vector2(-178, 880)]],
	&"north_row": [LANE, false, [Vector2(64, -880), Vector2(180, -880), Vector2(305, -880)]],
	&"north_row2": [LANE, false, [Vector2(64, -880), Vector2(-60, -880), Vector2(-178, -880)]],
}

## Places: kind -> middle, half size of its level ground, front to the north. Built by LandPlaces.
const PLACES := {
	&"village": [Vector2(-1800, 64), Vector2(138, 62), false],
	&"farm_a": [Vector2(-385, 1100), Vector2(46, 40), false],
	&"farm_b": [Vector2(575, 1090), Vector2(46, 40), false],
	&"farm_c": [Vector2(-1960, -385), Vector2(46, 40), false],
	&"harbour": [Vector2(1462, 64), Vector2(70, 75), false],
	&"station": [Vector2(1240, -200), Vector2(32, 26), false],
	&"beach": [Vector2(835, 2535), Vector2(34, 26), false],
	&"lighthouse": [Vector2(2405, 1120), Vector2(24, 22), false],
	&"camp": [Vector2(-1425, 640), Vector2(34, 30), false],
	&"viewpoint": [Vector2(-115, -2125), Vector2(26, 20), false],
	&"turbines": [Vector2(-1880, -1040), Vector2(40, 34), false],
}
## The ground level of a place where it isn't simply the land's own height there.
const LEVEL := {&"harbour": -1.0, &"beach": -0.9, &"camp": -0.8}

static var _lines := {}        # road -> PackedVector2Array, a point every PITCH m
const PITCH := 4.0

# --- noise ----------------------------------------------------------------------------------------

static var _n := {}

static func noise(name: String, freq: float, octaves := 4, ridged := false) -> FastNoiseLite:
	if not _n.has(name):
		var n := FastNoiseLite.new()
		n.seed = SEED + name.hash() % 1000
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = freq
		n.fractal_octaves = octaves
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if ridged else FastNoiseLite.FRACTAL_FBM
		_n[name] = n
	return _n[name]

## Called once before threads use the noises.
static func warm() -> void:
	noise("shore", 0.0016, 3); noise("roll", 0.0021, 4); noise("ridge", 0.0011, 5, true); noise("small", 0.018, 3); noise("wood", 0.0034, 3)

# --- the shape of the land --------------------------------------------------------------------------

## Metres inland from the shore (negative: out at sea).
static func inland(x: float, z: float) -> float:
	var r := pow(pow(absf(x), 3.0) + pow(absf(z), 3.0), 1.0 / 3.0)
	var e := 2640.0 + noise("shore", 0.0016, 3).get_noise_2d(x, z) * 300.0 - r
	# the harbour bay: a wide mouth in the east that narrows towards the quay
	var along := clampf((x - 1500.0) / 1500.0, 0.0, 1.0)
	var bay := absf(z - lerpf(60.0, 150.0, along)) - lerpf(150.0, 700.0, along)
	if x < 1650.0:
		bay = maxf(bay, 1650.0 - 150.0 - x) if absf(z - 60.0) < 150.0 else Vector2(1500.0 - x, bay).length() if x < 1500.0 else bay
	var rough := smoothstep(0.0, 0.25, along)   # the quay itself stays straight
	return minf(e, bay + rough * (noise("shore", 0.0016, 3).get_noise_2d(x * 2.6 + 900.0, z * 2.6) * 170.0 + noise("small", 0.018, 3).get_noise_2d(x * 0.4, z * 0.4) * 14.0))

## > 0 outside the lake, in metres (roughly).
static func off_lake(x: float, z: float) -> float:
	var q := Vector2((x - LAKE.x) / LAKE.z, (z - LAKE.y) / LAKE.w)
	return (q.length() - 1.0) * minf(LAKE.z, LAKE.w) + noise("small", 0.018, 3).get_noise_2d(x * 0.5, z * 0.5) * 22.0

static func off_river(p: Vector2) -> float:
	if p.x > -900.0 or p.x < -2000.0 or p.y < 700.0:
		return 1e6
	var best := 1e6
	var line := river()
	for i in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best

static var _river := PackedVector2Array()

static func river() -> PackedVector2Array:
	if _river.is_empty():
		_river = _smooth(RIVER, false, 24.0)
	return _river

## The height of the land as nature made it.
static func natural(x: float, z: float) -> float:
	var out := Vector2(maxf(absf(x) - CITY, 0.0), maxf(absf(z) - CITY, 0.0)).length()
	if out <= 0.0:
		return 0.0
	var e := inland(x, z)
	if e < 0.0:
		return WATER - 11.0 * smoothstep(0.0, 170.0, -e) - 0.02 * minf(-e, 30.0)
	var roll := noise("roll", 0.0021, 4).get_noise_2d(x, z)
	var h := 7.0 + roll * 15.0 + noise("small", 0.018, 3).get_noise_2d(x, z) * 0.9
	h += 58.0 * smoothstep(900.0, 1900.0, -x) * smoothstep(-200.0, -1000.0, z) * (0.65 + roll)          # the hills in the north-west
	h += 34.0 * smoothstep(1250.0, 1900.0, x) * smoothstep(850.0, 1250.0, z) * (0.8 + roll)              # the cape with the lighthouse
	var north := smoothstep(-1380.0, -2150.0, z)
	if north > 0.0:
		var ridge := noise("ridge", 0.0011, 5, true).get_noise_2d(x, z) * 0.5 + 0.5
		h += north * (40.0 + 250.0 * ridge * ridge)
	h = maxf(h, 0.6)
	h *= smoothstep(0.0, 330.0, out)
	h *= 1.0 - suburb(x, z)
	# down to the water: a beach in the south and at the bay, cliffs elsewhere
	var gentle := smoothstep(200.0, 1400.0, z) * (1.0 - smoothstep(1300.0, 1900.0, x)) 
	h = lerpf(WATER, h, smoothstep(0.0, lerpf(70.0, 260.0, gentle), e)) + minf(e, 40.0) * 0.012
	var lake := off_lake(x, z)
	if lake < 130.0:
		h = WATER - 6.0 * smoothstep(0.0, 60.0, -lake) if lake < 0.0 else lerpf(WATER, h, smoothstep(0.0, 130.0, lake))
	var r := off_river(Vector2(x, z))
	if r < 95.0:
		h = minf(h, lerpf(WATER - 3.0, h, smoothstep(RIVER_HALF * 0.4, 95.0, r)))
	return h

## 0..1: the level strips where the suburbs stand: along the roads out of the city to the east and
## the west, and along a street across those to the north and the south.
static func suburb(x: float, z: float) -> float:
	var row := (1.0 - smoothstep(60.0, 130.0, absf(absf(z) - ROW))) * (1.0 - smoothstep(255.0, 350.0, absf(x - 64.0)))
	var a := (1.0 - smoothstep(60.0, 130.0, absf(z - 64.0))) * (1.0 - smoothstep(OUT - 10.0, OUT + 90.0, absf(x)))
	var b := (1.0 - smoothstep(12.0, 90.0, absf(x - 64.0))) * (1.0 - smoothstep(OUT - 10.0, OUT + 90.0, absf(z)))
	return maxf(maxf(a, b), row)

## 0..1: how thick the wood is there.
static func wood(x: float, z: float) -> float:
	var w := noise("wood", 0.0034, 3).get_noise_2d(x, z)
	var more := 0.42 * smoothstep(700.0, 1500.0, -x) * smoothstep(500.0, -400.0, z) + 0.42 * smoothstep(-1000.0, -1500.0, z) - 0.25 * farmed(x, z)
	return smoothstep(0.02, 0.40, w + more)

## 0..1: farmland (the south, and the plain round the city).
static func farmed(x: float, z: float) -> float:
	return smoothstep(820.0, 960.0, z) * (1.0 - smoothstep(1650.0, 1850.0, z)) * smoothstep(-1150.0, -1000.0, x) * (1.0 - smoothstep(950.0, 1080.0, x)) \
			+ smoothstep(-1000.0, -860.0, z) * 0.0 + (1.0 - smoothstep(170.0, 260.0, absf(x + 2050.0))) * (1.0 - smoothstep(130.0, 210.0, absf(z + 330.0)))

enum { MEADOW, WHEAT, PLOUGHED, RAPE, PASTURE }

## The field at (x, z): what grows there, and how far it is to its edge (m).
static func field(x: float, z: float) -> Array:
	var q := Vector2(x, z).rotated(0.13)
	var row := floori(q.y / 150.0)
	var wide := 210.0 + 40.0 * float(posmod(row * 7, 3))
	var col := floori((q.x + row * 83.0) / wide)
	var u := fposmod(q.x + row * 83.0, wide)
	var v := fposmod(q.y, 150.0)
	return [[WHEAT, PASTURE, PLOUGHED, RAPE, WHEAT, MEADOW, PASTURE][posmod(hash([row, col, SEED]), 7)], minf(minf(u, wide - u), minf(v, 150.0 - v))]

# --- roads -----------------------------------------------------------------------------------------

## The road's middle, a point every PITCH metres.
static func line(id: StringName) -> PackedVector2Array:
	if not _lines.has(id):
		_lines[id] = _smooth(ROADS[id][2], ROADS[id][1], PITCH)
	return _lines[id]

static func width(id: StringName) -> float:
	return WIDTH[ROADS[id][0]]

## A smooth line (Catmull-Rom, centripetal enough for these distances) through `pts`.
static func _smooth(pts: Array, closed: bool, pitch: float) -> PackedVector2Array:
	var fine := PackedVector2Array()
	var n := pts.size()
	for i in (n if closed else n - 1):
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		var a: Vector2 = pts[(i - 1 + n) % n] if closed or i > 0 else b * 2.0 - c
		var d: Vector2 = pts[(i + 2) % n] if closed or i + 2 < n else c * 2.0 - b
		var steps := maxi(int(b.distance_to(c)), 2)
		for k in steps:
			fine.append(b.cubic_interpolate(c, a, d, float(k) / steps))
	fine.append(pts[0] if closed else pts[-1])
	var out := PackedVector2Array([fine[0]])
	var long := 0.0
	for i in fine.size() - 1:
		long += fine[i].distance_to(fine[i + 1])
	var each := long / roundi(long / pitch)
	var gone := 0.0
	var want := each
	for i in fine.size() - 1:
		var seg := fine[i].distance_to(fine[i + 1])
		while gone + seg >= want - 0.0001 and out.size() < roundi(long / pitch):
			out.append(fine[i].lerp(fine[i + 1], clampf((want - gone) / maxf(seg, 0.0001), 0.0, 1.0)))
			want += each
		gone += seg
	if not closed:
		out.append(fine[-1])
	return out

const DATA := "res://world/land/land_data.res"
static var _data: LandData

static func data() -> LandData:
	if _data == null:
		_data = load(DATA) as LandData
	return _data

## How high the road is at each point of line(id).
static func heights(id: StringName) -> PackedFloat32Array:
	return data().roads[id]

## The level ground of a place.
static func level(kind: StringName) -> float:
	return data().levels[kind]

static func place(kind: StringName) -> Vector2:
	return PLACES[kind][0]
