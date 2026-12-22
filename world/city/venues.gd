class_name Venues
extends RefCounted
## The city's places with a purpose: a park with an open gym, a hospital, a school, a café, a
## police station and a building site. One source for the builder (tools/world/build_city_core.gd
## bakes the shapes into the cells) and for the PopulationManager (who does what where).
##
## Each venue is laid out in its own frame: +z is the front (the street), x runs along it, metres.
## SITES places it on a block; `flip` turns the front to the north street.

## kind, block, centre offset from the block centre, front to the north.
const SITES := [
	[&"park", Vector2i(-5, 1), Vector2(0, 0), true],
	[&"hospital", Vector2i(-5, 0), Vector2(0, 29), false],
	[&"school", Vector2i(-4, 1), Vector2(-29, -29), true],
	[&"cafe", Vector2i(-4, 1), Vector2(29, -29), true],
	[&"police", Vector2i(-4, 0), Vector2(-29, 29), false],
	[&"site", Vector2i(-4, 0), Vector2(29, 29), false],
	[&"park", Vector2i(1, 1), Vector2(0, 0), true],
	[&"hospital", Vector2i(1, 0), Vector2(0, 29), false],
	[&"school", Vector2i(2, 1), Vector2(-29, -29), true],
	[&"cafe", Vector2i(2, 1), Vector2(29, -29), true],
	[&"police", Vector2i(2, 0), Vector2(-29, 29), false],
	[&"site", Vector2i(2, 0), Vector2(29, 29), false],
	[&"cafe", Vector2i(-2, 1), Vector2(-29, -29), true],
	[&"cafe", Vector2i(-1, 0), Vector2(29, 29), false],
]
## Half size (m) of each venue's ground.
const HALF := {&"park": Vector2(51, 51), &"hospital": Vector2(51, 22), &"school": Vector2(22, 22),
	&"cafe": Vector2(22, 22), &"police": Vector2(22, 22), &"site": Vector2(22, 22)}

const WHITE := Color(0.9, 0.91, 0.92)
const STEEL := Color(0.35, 0.37, 0.4)
const WOOD := Color(0.5, 0.33, 0.19)
const GRASS := Color(0.2, 0.34, 0.14)
const LEAF := Color(0.2, 0.4, 0.16)
const PATH := Color(0.47, 0.43, 0.36)
const RED := Color(0.75, 0.1, 0.1)
const DARK := Color(0.12, 0.12, 0.13)

const SIT := ["sit_chair_idle_neutral_01", "sit_chair_idle_relaxed_01", "sit_chair_idle_look_around"]
const SIT_WAIT := ["sit_chair_idle_waiting_01", "sit_chair_idle_neutral_01", "sit_chair_gestic_thoughtful"]
const SIT_TABLE := ["sit_table_idle_neutral_01", "sit_table_idle_relaxed_01", "sit_table_gestic_thoughtful", "sit_table_idle_look_around"]
const SEAT := 0.47   ## m, the height the sitting clips sit at

var kind := &""
var origin := Vector3.ZERO
var flip := false
var half := Vector2.ZERO
var buildings: Array[Dictionary] = []   ## {centre, size, color}: walls with windows (world space)
var shapes: Array[Dictionary] = []      ## {type, centre, size, color, solid, tilt}: everything else
var signs: Array[Dictionary] = []       ## {text, pos, yaw, size, color}
var cars: Array[Dictionary] = []        ## {pos, yaw, kind, paint}: parked here, drivable (CarSpots)
var labels: Array[Dictionary] = []      ## {text, pos, yaw}: shop signs, kept at run time too (PastimePlaces)
var seats: Array[Dictionary] = []       ## {pos, yaw}: every place on a bench or café chair
var stops: Array[Dictionary] = []       ## {pos, yaw}: bus stops
var rooms: Array[Dictionary] = []       ## {pos, size}: rooms open to the street (Rooms), lit at night
var uses: Array[Array] = []            ## [place, degrees, text, what, more]: what can be done here (PastimePlaces)
var swings: Array[Vector3] = []         ## the seats of swings, hanging still (Swing)
var spots: Array[Dictionary] = []       ## {pos, yaw, clips, role, hold, who, laps, venue}

static var baking := false      ## the city builder is asking: lots (CityLots) lay out their walls too
static var _all: Array[Venues] = []

static func all() -> Array[Venues]:
	if _all.is_empty():
		for s: Array in SITES:
			var v := Venues.new()
			v.kind = s[0]
			v.flip = s[3]
			v.half = HALF[s[0]]
			v.origin = Vector3(s[1].x * CityLayout.ROAD_PITCH + s[2].x, 0, s[1].y * CityLayout.ROAD_PITCH + s[2].y)
			v.call("_" + String(s[0]))
			_all.append(v)
	return _all

## True if (x, z) lies on a venue's ground (no ordinary building or bin goes there).
static func covers(x: float, z: float) -> bool:
	for v in all():
		if absf(x - v.origin.x) <= v.half.x and absf(z - v.origin.z) <= v.half.y:
			return true
	return false

static func named(k: StringName) -> Venues:
	for v in all():
		if v.kind == k:
			return v
	return null

# --- frame ------------------------------------------------------------------------------------

func at(p: Vector3) -> Vector3:
	return origin + (Vector3(-p.x, p.y, -p.z) if flip else p)

## World yaw of a pawn facing `deg` in the venue's frame (0 = the street, 90 = +x).
func yaw(deg: float) -> float:
	var a := deg_to_rad(deg)
	var d := Vector3(sin(a), 0, cos(a)) * (-1.0 if flip else 1.0)
	return atan2(-d.x, -d.z)

func _wall(centre: Vector3, size: Vector3, color: Color) -> void:
	if not baking and self is CityLots:
		return
	buildings.append({centre = at(centre), size = size, color = color})

func _box(centre: Vector3, size: Vector3, color: Color, solid := true) -> void:
	if not baking and self is CityLots:
		return
	shapes.append({type = &"box", centre = at(centre), size = size, color = color, solid = solid})

## Something solid that isn't drawn: one box for a chair or a full shelf instead of many small ones.
func _block(centre: Vector3, size: Vector3) -> void:
	if not baking and self is CityLots:
		return
	shapes.append({type = &"block", centre = at(centre), size = size, color = Color.WHITE, solid = true})

## An upright post; `lie` lays it along x or z.
func _rod(centre: Vector3, radius: float, length: float, color: Color, lie := &"", solid := true) -> void:
	if not baking and self is CityLots:
		return
	shapes.append({type = &"rod", centre = at(centre), size = Vector3(radius, length, radius), color = color, solid = solid, lie = lie})

func _ball(centre: Vector3, size: Vector3, color: Color) -> void:
	if not baking and self is CityLots:
		return
	shapes.append({type = &"ball", centre = at(centre), size = size, color = color, solid = false})

func _sign(text: String, pos: Vector3, size: float, color := Color.WHITE, deg := 0.0) -> void:
	labels.append({text = text, pos = at(pos), yaw = yaw(deg)})
	if not baking and self is CityLots:
		return
	signs.append({text = text, pos = at(pos), yaw = yaw(deg) + PI, size = size, color = color})

func _spot(p: Vector3, deg: float, clips: Array, role: StringName = &"street", more := {}) -> void:
	var s := {pos = at(p), yaw = yaw(deg), clips = clips, role = role, venue = kind}
	s.merge(more)
	spots.append(s)

## Something he can do here: a pastime (Pastimes) at p, looking towards `deg`.
func _use(p: Vector3, deg: float, text: String, what: StringName, more := {}) -> void:
	uses.append([p, deg, text, what, more])

# --- what is solid -----------------------------------------------------------------------------

const KNEE := 0.35     ## m: lower than this he steps over it (CharacterMovementDef.step_height)
const CROWN := 1.8     ## m: higher than this he walks under it
const ROUND := 0.3     ## m: a thicker post (a fountain, a table) is solid as a cylinder, not as a box with corners
const CRUMB := 0.2     ## m: a cup or a plate stops nobody
const SLACK := 0.14    ## m a trim may stand out from the solid thing it belongs to

## The box a shape fills.
static func bounds(sh: Dictionary) -> AABB:
	var s: Vector3 = sh.size
	if sh.type == &"rod":
		s = Vector3(s.x * 2, s.y, s.x * 2)
		if sh.get("lie", &"") == &"x":
			s = Vector3(s.y, s.x, s.x)
		elif sh.get("lie", &"") == &"z":
			s = Vector3(s.x, s.x, s.y)
	return AABB(sh.centre - s * 0.5, s)

## Everything here that nobody walks through: what was built solid, and besides that whatever can
## be seen between a man's knees and the top of his head and isn't the trim of something solid.
## So nothing new in the city can be forgotten: only what is flat, or overhead, is not solid.
## [{shape, box: AABB, small, round}]; `small` (chairs, posts, goods) doesn't push the camera about.
func solids() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hard: Array[AABB] = []
	for b in buildings:
		hard.append(AABB(b.centre - b.size * 0.5, b.size))
	for sh in shapes:
		if sh.solid and sh.type != &"roof" and sh.type != &"cone":
			var box := bounds(sh)
			hard.append(box)
			out.append({shape = sh, box = box, small = sh.type == &"block" and maxf(box.size.x, box.size.z) < 1.3, round = _round(sh)})
	for sh in shapes:
		if sh.solid or sh.type == &"roof" or sh.type == &"cone":
			continue
		var box := bounds(sh)
		var lo := maxf(box.position.y, KNEE)
		var hi := minf(box.end.y, CROWN)
		if hi - lo < 0.02 or box.get_longest_axis_size() < CRUMB or _is_trim(box, lo, hi, hard):
			continue
		out.append({shape = sh, box = box, small = maxf(box.size.x, box.size.z) < 1.3 or minf(box.size.x, box.size.z) < 0.12, round = _round(sh)})
	return out

static func _round(sh: Dictionary) -> bool:
	return sh.type == &"rod" and sh.size.x > ROUND and not sh.get("lie", &"") in [&"x", &"z"] or sh.type == &"ball" and absf(sh.size.x - sh.size.z) < 0.01

static func _is_trim(box: AABB, lo: float, hi: float, hard: Array[AABB]) -> bool:
	for h in hard:
		if h.position.y < lo + 0.35 and h.end.y > hi - 0.25 \
				and box.position.x > h.position.x - SLACK and box.end.x < h.end.x + SLACK \
				and box.position.z > h.position.z - SLACK and box.end.z < h.end.z + SLACK:
			return true
	return false

# --- furniture ---------------------------------------------------------------------------------

func _ground(centre: Vector3, size: Vector2, color: Color, top := 0.03) -> void:
	_box(Vector3(centre.x, top * 0.5, centre.z), Vector3(size.x, top, size.y), color, false)

## A bench for two facing `deg` (0, 90, 180 or 270); `people` of them get a person.
func _bench(p: Vector3, deg: float, people: Array = [SIT, SIT], role: StringName = &"street") -> void:
	var f := Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
	var side := Vector3(f.z, 0, -f.x)
	var long := side.abs() * 1.7
	_box(p + Vector3(0, SEAT - 0.03, 0), long + f.abs() * 0.46 + Vector3(0, 0.06, 0), WOOD)
	_box(p - f * 0.25 + Vector3(0, SEAT + 0.28, 0), long + f.abs() * 0.05 + Vector3(0, 0.36, 0), WOOD)
	for e: float in [-0.7, 0.7]:
		_box(p + side * e + Vector3(0, SEAT * 0.5 - 0.03, 0), side.abs() * 0.07 + f.abs() * 0.4 + Vector3(0, SEAT - 0.06, 0), STEEL, false)
	for i in 2:
		seats.append({pos = at(p + side * (0.42 - 0.84 * i) + f * 0.02), yaw = yaw(deg)})
	for i in people.size():
		_spot(p + side * (0.42 - 0.84 * i) + f * 0.02, deg, people[i], role)

func _chair(p: Vector3, deg: float, color := WOOD) -> void:
	var f := Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
	var side := Vector3(f.z, 0, -f.x)
	_box(p + Vector3(0, SEAT - 0.025, 0), Vector3(0.44, 0.05, 0.44), color, false)
	_box(p - f * 0.22 + Vector3(0, SEAT + 0.24, 0), side.abs() * 0.44 + f.abs() * 0.04 + Vector3(0, 0.45, 0), color, false)
	_block(p + Vector3(0, SEAT * 0.5, 0), Vector3(0.44, SEAT, 0.44))
	for i in 4:
		_rod(p + Vector3(0.19 if i % 2 == 0 else -0.19, SEAT * 0.5 - 0.02, 0.19 if i < 2 else -0.19), 0.018, SEAT - 0.04, STEEL, &"", false)

func _tree(p: Vector3, h := 6.0) -> void:
	_rod(p + Vector3(0, h * 0.22, 0), 0.16, h * 0.44, WOOD.darkened(0.3))
	var shade := LEAF.lightened(0.08 * absf(sin(p.x * 1.7 + p.z)))
	_ball(p + Vector3(0, h * 0.66, 0), Vector3(1, 0.85, 1) * h * 0.62, shade)
	_ball(p + Vector3(h * 0.17, h * 0.52, h * 0.1), Vector3(1, 0.8, 1) * h * 0.42, shade.darkened(0.12))
	_ball(p + Vector3(-h * 0.16, h * 0.55, -h * 0.12), Vector3(1, 0.8, 1) * h * 0.44, shade.darkened(0.06))

## A real, drivable car on this ground, pointing along `deg` (90 = +x).
func _car(p: Vector3, model: StringName, deg := 90.0, paint := Color.WHITE) -> void:
	cars.append({pos = at(p), yaw = yaw(deg) + PI, kind = model, paint = paint})

# --- venues ------------------------------------------------------------------------------------

func _park() -> void:
	_ground(Vector3.ZERO, Vector2(102, 102), GRASS)
	_ground(Vector3.ZERO, Vector2(102, 5), PATH, 0.045)
	_ground(Vector3.ZERO, Vector2(5, 102), PATH, 0.05)
	for s: float in [-46.0, 46.0]:
		_ground(Vector3(0, 0, s), Vector2(95, 3), PATH, 0.055)
		_ground(Vector3(s, 0, 0), Vector2(3, 95), PATH, 0.06)
	_sign("CITY PARK", Vector3(0, 3.6, 51), 1.0, Color(0.9, 0.95, 0.85))
	for x: float in [-3.6, 3.6]:
		_rod(Vector3(x, 1.6, 51), 0.12, 3.2, STEEL)
	_box(Vector3(0, 3.6, 50.9), Vector3(7.4, 1.1, 0.12), Color(0.12, 0.26, 0.13))
	# fountain
	_ground(Vector3.ZERO, Vector2(16, 16), PATH, 0.065)
	_rod(Vector3(0, 0.25, 0), 4.0, 0.5, Color(0.7, 0.7, 0.68))
	_rod(Vector3(0, 0.27, 0), 3.7, 0.5, Color(0.25, 0.5, 0.62), &"", false)
	_rod(Vector3(0, 1.0, 0), 0.35, 2.0, Color(0.7, 0.7, 0.68))
	_rod(Vector3(0, 1.75, 0), 1.3, 0.16, Color(0.7, 0.7, 0.68))
	_bench(Vector3(0, 0, 6.8), 180, [SIT])
	_bench(Vector3(6.8, 0, 0), 270, [["sit_chair_idle_relaxed_01"], ["sit_chair_idle_look_around", "sit_chair_idle_neutral_01"]])
	_bench(Vector3(-6.8, 0, 0), 90)
	_spot(Vector3(1.5, 0, -7), 0, ["take_picture", "idle_look_around_01"], &"street", {hold = &"phone"})
	for p: Vector3 in [Vector3(-12, 0, 40), Vector3(-26, 0, 38), Vector3(-40, 0, 40), Vector3(-40, 0, 24), Vector3(-41, 0, 9), Vector3(-10, 0, 13),
			Vector3(10, 0, -12), Vector3(41, 0, -10), Vector3(40, 0, -24), Vector3(40, 0, -40), Vector3(24, 0, -41), Vector3(9, 0, -40),
			Vector3(-10, 0, -40), Vector3(-26, 0, -41), Vector3(-41, 0, -40), Vector3(-41, 0, -12), Vector3(-11, 0, -12), Vector3(42, 0, 10)]:
		_tree(p, 5.6 + 1.6 * absf(sin(p.x + p.z * 0.7)))
	for z: float in [30.0, -30.0]:
		_bench(Vector3(3.4, 0, z), 270)
		_bench(Vector3(-3.4, 0, z + 5), 90, [SIT] if z > 0 else [])
	_gym(Vector3(26, 0, 27))
	# tai chi and martial arts on the lawn
	for i in 4:
		_spot(Vector3(-20 - (i % 2) * 4, 0, 24 - (i / 2) * 4), 0, ["mocap/TaiChi_Open", "mocap/TaiChi_Push", "mocap/TaiChi_Close"], &"street",
			{who = ["male_adult_03", "male_adult_14", "male_adult_13", "female_adult_05", "female_adult_09", "male_adult_17"]})
	# a dance group with an audience
	_box(Vector3(-24, 0.35, -18), Vector3(0.9, 0.7, 0.45), DARK)
	_ball(Vector3(-24.2, 0.4, -17.76), Vector3(0.4, 0.4, 0.06), STEEL)
	for i in 4:
		_spot(Vector3(-28 + i * 2.6, 0, -22 - (i % 2) * 1.6), 0, [["dancing_cool", "dancing_neutral"], ["dancing_neutral", "dancing_silly"]][i % 2])
	_spot(Vector3(-26, 0, -13.5), 180, ["claphands_01", "cheer_01", "idle_neutral_02"])
	_spot(Vector3(-23, 0, -13.2), 180, ["take_picture", "cheer_01", "idle_neutral_01"], &"street")
	# the gardener and flower beds
	for x: float in [16.0, 22.0]:
		_box(Vector3(x, 0.16, -20), Vector3(3.6, 0.32, 1.6), WOOD.darkened(0.2))
		for i in 6:
			_ball(Vector3(x - 1.4 + i * 0.56, 0.42, -20 + 0.3 * sin(i * 2.0)), Vector3.ONE * 0.42, [Color(0.8, 0.2, 0.3), Color(0.9, 0.75, 0.2), Color(0.6, 0.35, 0.75)][i % 3])
	_spot(Vector3(16, 0, -18.7), 180, ["crouch_idle", "work_mid"], &"gardener")
	_use(Vector3(22, 0, -18.6), 180, "smell the flowers", &"act", {clip = "crouch_idle", secs = 5.0, calm = 1.0, note = "Roses. He'd forgotten that one"})
	_use(Vector3(0, 0, 4.9), 180, "wash your face in the fountain", &"act", {clip = "crouch_idle", secs = 4.0, calm = 0.5, heal = 5, note = "Cold, and very awake"})
	# joggers on the ring path
	var ring := PackedVector3Array()
	for c: Vector3 in [Vector3(46, 0, 46), Vector3(46, 0, -46), Vector3(-46, 0, -46), Vector3(-46, 0, 46)]:
		ring.append(at(c))
	_spot(Vector3(46, 0, 0), 180, ["run_slow_01"], &"sport", {laps = ring})
	_spot(Vector3(-46, 0, -10), 0, ["run_slow_01"], &"street", {laps = ring, who = ["female_adult_12", "male_adult_06", "female_adult_17"]})

## The open gym in the park.
func _gym(o: Vector3) -> void:
	_ground(o, Vector2(30, 22), Color(0.2, 0.2, 0.23), 0.07)
	_ground(o, Vector2(28, 20), Color(0.55, 0.24, 0.16), 0.08)
	_sign("OPEN GYM", o + Vector3(0, 2.9, 11.2), 0.7)
	_box(o + Vector3(0, 2.9, 11.1), Vector3(4.4, 0.8, 0.1), DARK)
	for x: float in [-2.0, 2.0]:
		_rod(o + Vector3(x, 1.3, 11.1), 0.06, 2.6, STEEL)
	# pull-up bars: three posts, two bars
	for x: float in [-11.0, -9.0, -7.0]:
		_rod(o + Vector3(x, 1.2, -6), 0.05, 2.4, Color(0.85, 0.6, 0.1))
	_rod(o + Vector3(-9, 2.27, -6), 0.025, 4.0, STEEL, &"x")
	_spot(o + Vector3(-10, 0, -6.1), 0, ["pullup"], &"sport")
	_spot(o + Vector3(-8, 0, -4.2), 180, ["idle_neutral_01", "idle_stretch_arms_01", "idle_shake_arms_01"], &"sport")
	# parallel bars
	for x: float in [-0.35, 0.35]:
		_rod(o + Vector3(-2 + x, 1.15, -6), 0.025, 2.4, STEEL, &"z")
		for z: float in [-1.1, 1.1]:
			_rod(o + Vector3(-2 + x, 0.57, -6 + z), 0.04, 1.15, Color(0.85, 0.6, 0.1))
	# mats
	for i in 3:
		_ground(o + Vector3(4 + i * 3.4, 0, -5), Vector2(1.5, 2.4), [Color(0.15, 0.3, 0.6), Color(0.15, 0.5, 0.35), Color(0.6, 0.2, 0.35)][i], 0.1)
	_spot(o + Vector3(4, 0.07, -5), 0, ["pushup"], &"sport", {who = ["sports_male_03", "male_adult_06", "male_adult_04"]})
	_spot(o + Vector3(7.4, 0.07, -5), 0, ["squat"], &"sport", {who = ["sports_female_02", "female_adult_12", "female_adult_08"]})
	_spot(o + Vector3(10.8, 0.07, -5), 0, ["jumping_jack", "squat"], &"street", {who = ["male_adult_18", "male_adult_10", "female_adult_17"]})
	# weights: a rack of dumb-bells, a bench with a barbell
	_box(o + Vector3(12.6, 0.45, 3), Vector3(0.5, 0.1, 3.4), STEEL)
	_box(o + Vector3(12.6, 0.22, 3), Vector3(0.4, 0.44, 0.1), STEEL)
	for i in 6:
		_rod(o + Vector3(12.6, 0.6, 1.6 + i * 0.55), 0.09, 0.3, DARK, &"x", false)
	_box(o + Vector3(8, 0.42, 4), Vector3(0.36, 0.12, 1.4), DARK)
	_rod(o + Vector3(8, 1.0, 3.4), 0.016, 2.0, STEEL, &"x", false)
	for x: float in [-0.9, 0.9]:
		_rod(o + Vector3(8 + x, 1.0, 3.4), 0.2, 0.08, DARK, &"x", false)
		_rod(o + Vector3(8 + x * 0.6, 0.5, 3.4), 0.03, 1.0, STEEL)
	_spot(o + Vector3(10.8, 0, 5.2), 90, ["idle_shake_arms_01", "idle_stretch_arms_01", "headphones_idle"], &"sport")
	# a punch bag on its frame, a shadow boxer beside it
	_rod(o + Vector3(-9.8, 1.3, 4), 0.07, 2.6, STEEL)
	_rod(o + Vector3(-9.0, 2.6, 4), 0.05, 1.7, STEEL, &"x")
	_rod(o + Vector3(-8.3, 1.4, 4), 0.2, 1.1, RED.darkened(0.2))
	_spot(o + Vector3(-7.2, 0, 4), 270, ["avatar/Boxing"], &"sport", {who = ["male_adult_10", "male_adult_06", "sports_male_04"]})
	_spot(o + Vector3(-3.0, 0, 4.5), 0, ["mocap/Kata_Blocks", "mocap/Kata_Strikes", "idle_neutral_01"], &"street", {who = ["male_adult_05", "male_adult_12", "male_adult_18"]})
	_bench(o + Vector3(3, 0, 8.6), 180, [["sit_chair_idle_relaxed_01"]], &"sport")

func _hospital() -> void:
	_ground(Vector3(0, 0, 0), Vector2(102, 44), Color(0.42, 0.42, 0.41))
	_wall(Vector3(0, 11, -10), Vector3(92, 22, 24), WHITE)
	_wall(Vector3(-32, 7, 7), Vector3(24, 14, 12), WHITE.darkened(0.06))
	_sign("CITY HOSPITAL", Vector3(0, 8.2, 14.3), 2.2, RED)
	_box(Vector3(0, 8.2, 14.1), Vector3(20, 2.8, 0.2), WHITE)
	_box(Vector3(17, 16, 2.2), Vector3(5, 1.5, 0.3), RED, false)
	_box(Vector3(17, 16, 2.2), Vector3(1.5, 5, 0.3), RED, false)
	_open_hall(0.0, 32.0, 2.0, 14.0, 5.2, WHITE, Color(0.72, 0.78, 0.8))
	_sign("EMERGENCY", Vector3(9, 4.4, 14.35), 0.8, RED)
	_sign("RECEPTION", Vector3(-8, 3.4, 2.5), 0.5, Color(0.1, 0.3, 0.5))
	# reception desk
	_box(Vector3(-8, 0.55, 5.4), Vector3(5, 1.1, 0.7), Color(0.75, 0.62, 0.45))
	_box(Vector3(-9, 1.3, 5.3), Vector3(0.6, 0.4, 0.05), DARK, false)
	_spot(Vector3(-8, 0, 4.3), 0, ["work_table", "gestic_talk_neutral_01", "documents_check"], &"medical", {who = ["medical_female_01", "medical_female_02"]})
	_spot(Vector3(-8, 0, 6.9), 180, ["gestic_talk_nervous_01", "gestic_listen_neutral_01", "idle_waiting_01"])
	_spot(Vector3(-6.7, 0, 8.6), 200, ["idle_waiting_01", "idle_nervous_01", "cell_phone_textmessage"])
	# waiting chairs
	for i in 5:
		var x := -13.0 + i * 1.0
		_chair(Vector3(x, 0, 12.4), 180, Color(0.2, 0.42, 0.55))
		if i % 2 == 0:
			_spot(Vector3(x, 0, 12.4), 180, SIT_WAIT)
	# treatment beds
	for i in 2:
		var x := 5.0 + i * 5.5
		_box(Vector3(x, 0.5, 4.2), Vector3(1.0, 0.2, 2.1), WHITE)
		_box(Vector3(x, 0.66, 3.5), Vector3(0.7, 0.12, 0.45), Color(0.8, 0.88, 0.95), false)
		_box(Vector3(x, 0.22, 4.2), Vector3(0.7, 0.4, 1.7), STEEL, false)
		_box(Vector3(x + 1.9, 1.1, 4.0), Vector3(0.05, 2.2, 3.0), Color(0.55, 0.75, 0.78))
		_rod(Vector3(x - 0.8, 0.95, 3.3), 0.015, 1.9, STEEL, &"", false)
	_spot(Vector3(5.0, 0.13, 5.0), 0, ["sit_chair_idle_waiting_01", "sit_chair_idle_neutral_01"])   # a patient on the bed's edge
	_spot(Vector3(5.2, 0, 6.6), 180, ["gestic_talk_neutral_02", "documents_note", "gestic_listen_accept_01"], &"medical", {hold = &"note"})
	_spot(Vector3(9.4, 0, 4.4), 90, ["work_mid", "documents_check"], &"medical")
	_spot(Vector3(12.6, 0, 10), 270, ["gestic_talk_neutral_02", "gestic_talk_neutral_01"], &"medical")
	_spot(Vector3(11.1, 0, 10), 90, ["gestic_listen_neutral_02", "documents_note"], &"medical", {hold = &"note"})
	_use(Vector3(-5.6, 0, 12.0), 0, "keep somebody company for a while", &"act", {clip = "idle_neutral_01", secs = 7.0, calm = 2.0, note = "They only wanted somebody to stand there"})
	# outside: ambulance and crew, people waiting, a smoker's break
	_car(Vector3(27, 0, 11), &"ambulance")
	_spot(Vector3(23.4, 0, 12.4), 60, ["documents_note", "gestic_talk_relaxed_01"], &"medical", {who = ["medical_male_02", "medical_male_03"]})
	_spot(Vector3(24.8, 0, 13.4), 230, ["gestic_listen_relaxed_01", "drink_drinking"], &"medical", {hold = &"cup"})
	_bench(Vector3(-18.5, 0, 18), 0, [SIT_WAIT, ["sit_chair_idle_waiting_01"]])
	_bench(Vector3(20, 0, 18.6), 0, [SIT])
	_spot(Vector3(-13, 0, 18), 20, ["cell_phone_talk_01", "cell_phone_listen_01"], &"street", {hold = &"phone"})
	for x: float in [-45.0, -38.0, -28.0, 38.0, 45.0]:
		_tree(Vector3(x, 0, 18), 5.5)

## A ground-floor hall open to the street: floor, back and side walls, pillars and a roof.
func _open_hall(x: float, w: float, z0: float, z1: float, h: float, wall: Color, inside: Color) -> void:
	var d := z1 - z0
	_ground(Vector3(x, 0, (z0 + z1) * 0.5), Vector2(w, d), inside, 0.05)
	_box(Vector3(x, h + 0.2, (z0 + z1) * 0.5), Vector3(w + 0.6, 0.4, d + 0.6), wall)
	_box(Vector3(x, h * 0.5, z0 + 0.1), Vector3(w, h, 0.2), inside)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(x + s * w * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(0.3, h, d), wall)
	var n := int(w / 8.0)
	n += 1 if n == 2 else 0   # no pillar in the middle of the view
	for i in range(1, n):
		_rod(Vector3(x - w * 0.5 + i * w / n, h * 0.5, z1 - 0.2), 0.16, h, wall)

func _school() -> void:
	_ground(Vector3.ZERO, Vector2(44, 44), Color(0.4, 0.38, 0.36))
	_wall(Vector3(0, 6, -12), Vector3(42, 12, 20), Color(0.66, 0.34, 0.26))
	_open_hall(-9.0, 22.0, -2.0, 9.0, 4.0, Color(0.78, 0.7, 0.55), Color(0.85, 0.83, 0.74))
	_sign("CITY SCHOOL", Vector3(-9, 5.2, 9.5), 1.3, Color(0.98, 0.95, 0.85))
	_box(Vector3(-9, 5.2, 9.3), Vector3(12, 1.7, 0.2), Color(0.16, 0.26, 0.42))
	_sign("evening classes for adults", Vector3(-9, 3.6, 9.45), 0.42, Color(0.2, 0.15, 0.1))
	# the lesson: blackboard, teacher, desks
	_box(Vector3(-9, 1.75, -1.75), Vector3(7, 1.7, 0.1), Color(0.08, 0.2, 0.14))
	_sign("E = m c²      a² + b² = c²", Vector3(-9, 1.9, -1.66), 0.42, Color(0.92, 0.95, 0.9))
	_spot(Vector3(-7.2, 0, -0.6), 0, ["gestic_presentation_left_01", "gestic_talk_neutral_02", "gestic_presentation_right_01", "gestic_talk_neutral_01"], &"business")
	for i in 8:
		var p := Vector3(-14.0 + (i % 4) * 3.2, 0, 2.6 + (i / 4) * 3.2)
		_box(p + Vector3(0, 0.72, -0.62), Vector3(1.1, 0.05, 0.6), WOOD.lightened(0.2))
		_box(p + Vector3(0, 0.36, -0.85), Vector3(1.0, 0.7, 0.04), STEEL, false)
		_chair(p, 180)
		if i != 5 and i != 2:
			_spot(p, 180, SIT_TABLE)
	# courtyard: flag, friends, readers, basketball hoop
	_rod(Vector3(8, 4, 16), 0.06, 8, STEEL)
	_box(Vector3(9.1, 7.2, 16), Vector3(2.1, 1.3, 0.04), Color(0.15, 0.3, 0.6), false)
	_bench(Vector3(14, 0, 1), 0, [["sit_chair_gestic_thoughtful", "sit_chair_idle_neutral_01"], SIT])
	_spot(Vector3(13, 0, 9), 90, ["gestic_talk_excited_01", "gestic_laugh_low", "gestic_listen_neutral_01"])
	_spot(Vector3(14.6, 0, 9), 270, ["gestic_listen_relaxed_01", "gestic_laugh_loud", "gestic_talk_relaxed_01"])
	_spot(Vector3(3.8, 0, 13), 0, ["newspaper_hand_idle", "documents_idle"], &"street", {hold = &"note"})
	_rod(Vector3(19.5, 1.6, 14), 0.08, 3.2, STEEL)
	_box(Vector3(19.1, 3.3, 14), Vector3(0.08, 1.1, 1.7), WHITE, false)
	_rod(Vector3(18.8, 3.0, 14), 0.23, 0.04, Color(0.9, 0.4, 0.1), &"", false)
	for p: Vector3 in [Vector3(-19, 0, 16), Vector3(-11, 0, 17), Vector3(18, 0, 19)]:
		_tree(p, 5.0)

func _cafe() -> void:
	_ground(Vector3.ZERO, Vector2(44, 44), Color(0.46, 0.38, 0.31))
	_wall(Vector3(0, 5, -14), Vector3(36, 10, 16), Color(0.72, 0.5, 0.36))
	_open_hall(0.0, 16.0, -6.0, 0.0, 3.4, Color(0.3, 0.2, 0.14), Color(0.8, 0.7, 0.55))
	_sign("CAFÉ ROSA", Vector3(0, 4.7, 0.55), 1.2, Color(1.0, 0.85, 0.6))
	_box(Vector3(0, 4.7, 0.3), Vector3(9, 1.5, 0.2), Color(0.35, 0.1, 0.12))
	for i in 8:   # striped awning
		_box(Vector3(-7 + i * 2, 3.3, 1.2), Vector3(2, 0.08, 2.0), RED if i % 2 == 0 else WHITE, false)
	_box(Vector3(0, 0.55, -2.6), Vector3(8, 1.1, 0.8), WOOD)
	_box(Vector3(2.4, 1.35, -2.7), Vector3(0.9, 0.5, 0.5), STEEL, false)
	_spot(Vector3(0, 0, -3.8), 0, ["work_table", "gestic_talk_relaxed_01"], &"chef")
	_spot(Vector3(0.4, 0, -1.4), 180, ["gestic_talk_neutral_02", "idle_waiting_01"], &"business")
	_spot(Vector3(1.9, 0, 0.2), 190, ["idle_waiting_01", "cell_phone_textmessage"])
	var t := 0
	for p: Vector3 in [Vector3(-13, 0, 6), Vector3(-6, 0, 8.5), Vector3(6, 0, 8.5), Vector3(13, 0, 6), Vector3(-10, 0, 14.5), Vector3(10, 0, 14.5), Vector3(0, 0, 15)]:
		_rod(p + Vector3(0, 0.72, 0), 0.5, 0.04, WHITE)
		_rod(p + Vector3(0, 0.36, 0), 0.04, 0.72, STEEL)
		_rod(p + Vector3(0, 1.5, 0), 0.025, 2.0, STEEL, &"", false)
		_box(p + Vector3(0, 2.5, 0), Vector3(2.4, 0.07, 2.4), [RED, Color(0.85, 0.78, 0.62)][t % 2], false)
		_rod(p + Vector3(0.15, 0.79, 0.12), 0.035, 0.1, WHITE, &"", false)
		for e: float in [-1.0, 1.0]:
			seats.append({pos = at(p + Vector3(0.85 * e, 0, 0)), yaw = yaw(-90 * e)})
		_chair(p + Vector3(-0.85, 0, 0), 90)
		_chair(p + Vector3(0.85, 0, 0), 270)
		if t != 4 and t != 6:   # one table stays free (for the player and a date), one is half taken
			_spot(p + Vector3(-0.85, 0, 0), 90, SIT_TABLE)
		if t != 4 and t != 3:
			_spot(p + Vector3(0.85, 0, 0), 270, [SIT_TABLE, ["sit_table_idle_relaxed_01", "sit_table_idle_look_around"]][t % 2])
		t += 1
	for x: float in [-20.0, 20.0]:
		_tree(Vector3(x, 0, 18), 5.0)

func _police() -> void:
	_ground(Vector3.ZERO, Vector2(44, 44), Color(0.36, 0.37, 0.39))
	Rooms.lobby(self, Vector3(0, 8, -8), Vector3(38, 16, 26), Color(0.4, 0.5, 0.64), 13.0, 7.0, 3.4, "talk to the officer at the desk", "POLICE DESK", &"police")
	_use(Vector3(-5.6, 0, 0.6), 270, "read the missing persons board", &"act", {clip = "idle_look_around_01", secs = 7.0, calm = 0.5, note = "Two hundred and six photographs"})
	for i in 24:
		_box(Vector3(-6.4, 1.2 + 0.36 * (i % 4), -0.6 + (i / 4) * 0.42), Vector3(0.04, 0.28, 0.3), WHITE.darkened(0.06 * (i % 3)), false)
	_sign("POLICE", Vector3(0, 5.6, 5.6), 2.0, WHITE)
	_box(Vector3(0, 5.6, 5.3), Vector3(11, 2.6, 0.3), Color(0.08, 0.14, 0.32))
	_box(Vector3(0, 3.6, 6.4), Vector3(6, 0.25, 3.0), Color(0.08, 0.14, 0.32))
	for x: float in [-2.7, 2.7]:
		_rod(Vector3(x, 1.75, 7.6), 0.12, 3.5, WHITE)
	_spot(Vector3(-2.0, 0, 8.6), 0, ["idle_neutral_01", "idle_look_around_01", "idle_neutral_03"], &"police")
	_spot(Vector3(6, 0, 11), 90, ["documents_note", "gestic_listen_neutral_01"], &"police", {hold = &"note"})
	_spot(Vector3(7.4, 0, 11), 270, ["gestic_talk_angry_01", "gestic_talk_nervous_01", "gestic_shrug_01"])
	_car(Vector3(-12, 0, 13), &"police")
	_car(Vector3(14, 0, 17), &"police")
	_spot(Vector3(-9, 0, 15.2), 300, ["drink_idle", "drink_drinking"], &"police", {hold = &"cup"})
	_bench(Vector3(-6, 0, 18.6), 0, [SIT_WAIT])

func _site() -> void:
	_ground(Vector3.ZERO, Vector2(44, 44), Color(0.48, 0.4, 0.3))
	var con := Color(0.62, 0.61, 0.58)
	for f in 4:   # the bare frame of a building going up
		var y := f * 3.6
		if f > 0:
			_box(Vector3(-4, y - 0.15, -8), Vector3(24, 0.3, 20), con)
		if f < 3:
			for x: float in [-15.0, -7.6, -0.4, 7.0]:
				for z: float in [-17.0, -8.0, 1.0]:
					_box(Vector3(x, y + 1.7, z), Vector3(0.45, 3.4, 0.45), con)
	# crane
	_box(Vector3(15.5, 0.4, -13), Vector3(3.4, 0.8, 3.4), con)
	_box(Vector3(15.5, 13, -13), Vector3(0.9, 25, 0.9), Color(0.92, 0.7, 0.1))
	_box(Vector3(6, 25.6, -13), Vector3(30, 0.7, 0.8), Color(0.92, 0.7, 0.1), false)
	_box(Vector3(19.5, 24.8, -13), Vector3(3, 1.6, 1.2), con, false)
	_rod(Vector3(-4, 20.6, -13), 0.03, 9.6, DARK, &"", false)
	_box(Vector3(-4, 15.6, -13), Vector3(3, 0.4, 1.2), STEEL, false)
	# fence with a gate, material stacks, mixer
	for i in 10:
		if i == 4 or i == 5:
			continue
		_box(Vector3(-20 + i * 4.4, 1.0, 21), Vector3(4.2, 2.0, 0.08), Color(0.85, 0.5, 0.12) if i % 2 == 0 else WHITE)
	_sign("CONSTRUCTION SITE\nhard hats only", Vector3(-11, 2.6, 21.1), 0.6, Color(0.1, 0.1, 0.1))
	_box(Vector3(-11, 2.6, 21.0), Vector3(6, 1.5, 0.08), Color(0.95, 0.8, 0.1))
	for i in 3:
		_box(Vector3(12 + i * 2.2, 0.45, 8), Vector3(1.6, 0.9, 1.1), Color(0.65, 0.3, 0.22))
	_box(Vector3(-16, 0.4, 9), Vector3(5, 0.8, 1.2), WOOD.lightened(0.15))
	_rod(Vector3(7, 0.9, 13), 0.6, 1.1, Color(0.9, 0.45, 0.1), &"x")
	_box(Vector3(7, 0.25, 13), Vector3(1.4, 0.5, 0.9), STEEL)
	_spot(Vector3(12, 0, 9.2), 180, ["work_mid", "work_table"], &"builder")
	_use(Vector3(14.2, 0, 9.3), 180, "help with the bricks", &"act", {clip = "work_mid", secs = 9.0, wage = 6, stat = &"body", gain = 3, note = "An honest hour's work"})
	_use(Vector3(-17, 0, 10.4), 180, "help with the planks", &"act", {clip = "work_table", secs = 9.0, wage = 6, stat = &"body", gain = 3, note = "An honest hour's work"})
	_spot(Vector3(7, 0, 14.4), 180, ["work_mid"], &"builder")
	_spot(Vector3(-15, 0, 10.4), 180, ["work_table", "work_mid"], &"builder")
	_spot(Vector3(0, 0, 9), 90, ["documents_check", "gestic_presentation_left_01"], &"business", {hold = &"note"})
	_spot(Vector3(1.5, 0, 9), 270, ["gestic_listen_accept_01", "gestic_listen_neutral_01"], &"builder")
