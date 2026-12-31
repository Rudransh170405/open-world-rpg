class_name LandPlaces
extends CityLots
## What stands out in the country: the suburbs along the roads out of town, the village of
## Saltmere, three farms, the old harbour, a petrol station, the beach, the lighthouse, a camp by the
## lake, the viewpoint in the mountains and the wind turbines. Laid out like the city's lots
## (CityLots: shapes, people, cars, things to do), so everything that works there works here.
## `origin.y` is the level of its ground (Land.level).

const SIDE := 31.0        ## m from the middle of the street to the middle of a lot
const PITCH_ := 44.0

## Rows of lots along a street: middle of the first lot, z of the street, how many, and what stands
## on its north and its south side ("" = nothing).
const ROWS := [
	[740.0, 64.0, 0.0, [&"warehouse", &"yard", &"factory", &"warehouse", &"yard", &"warehouse", &"office", &"parking"], [&"yard", &"warehouse", &"warehouse", &"fuel", &"factory", &"yard", &"warehouse", &"yard"]],
	[-1066.0, 64.0, 0.0, [&"house", &"house", &"garden", &"house", &"house", &"terrace", &"house", &"shops"], [&"house", &"terrace", &"house", &"playground", &"house", &"house", &"flats", &"house"]],
	[108.0, 880.0, 0.0, [&"house", &"house", &"garden", &"house", &"house"], [&"shops", &"house", &"house", &"house", &"court"]],
	[-156.0, 880.0, 0.0, [&"house", &"playground", &"house", &"terrace", &"house"], [&"house", &"house", &"house", &"terrace", &"house"]],
	[108.0, -880.0, 0.0, [&"flats", &"house", &"court", &"house", &"house"], [&"shops", &"terrace", &"house", &"house", &"garden"]],
	[-156.0, -880.0, 0.0, [&"house", &"house", &"chapel", &"house", &"terrace"], [&"house", &"house", &"playground", &"terrace", &"flats"]],
	[-1908.0, 64.0, 1.0, [&"cottage", &"", &"chapel", &"inn", &"cottage", &"cottage"], [&"cottage", &"cottage", &"green", &"village_shops", &"cottage", &"cottage"]],
]

var grass := true          ## the land itself is the ground

static var _places: Array[Venues] = []
static var _places_baked := false

static func all() -> Array[Venues]:
	if not _places.is_empty() and _places_baked == Venues.baking:
		return _places
	_places = []
	_places_baked = Venues.baking
	var n := 0
	for row: Array in ROWS:
		for south in 2:
			var kinds: Array = row[3 + south]
			for i in kinds.size():
				n += 1
				if kinds[i] == &"":
					continue
				var at_ := Vector3(row[0] + i * PITCH_, Land.level(&"village") if row[2] > 0.0 else 0.0, row[1] + (SIDE if south else -SIDE))
				_add(kinds[i], at_, south == 1, n, Vector2(22, 22), row[2] > 0.0)
	for k: StringName in Land.PLACES:
		if k == &"village":
			continue
		n += 1
		var c := Land.place(k)
		if k == &"station":
			c.x += 12.0
		_add(_builder(k), Vector3(c.x, Land.level(k), c.y), Land.PLACES[k][2], n, Land.PLACES[k][1], false, k)
	return _places

static func _builder(k: StringName) -> StringName:
	return &"farm" if String(k).begins_with("farm") else (&"fuel" if k == &"station" else k)

static func named_place(k: StringName) -> LandPlaces:
	for v: LandPlaces in all():
		if v.name_ == k:
			return v
	return null

var name_ := &""

static func _add(what: StringName, at_: Vector3, turned: bool, n: int, size: Vector2, old: bool, called := &"") -> void:
	var v := LandPlaces.new()
	v.name_ = called
	v.kind = what
	v.lot = Vector4i(1000 + n, 0, 1 if n % 2 else -1, -1 if turned else 1)
	v.origin = at_
	v.flip = turned
	v.half = size
	v.street = v.lot.z * (-1.0 if turned else 1.0)
	v.district = OLD_TOWN if old else HOMES
	v.rng.seed = hash([CityLayout.SEED, "land", n])
	if what in [&"warehouse", &"factory", &"yard", &"parking", &"office"]:
		v.district = INDUSTRY
		v._ground(Vector3.ZERO, Vector2(43.8, 43.8), FLOOR[INDUSTRY], 0.02)
	elif what in [&"shops", &"flats", &"village_shops", &"inn"]:
		v.district = SHOPS
		v._ground(Vector3(0, 0, 4), Vector2(43.8, 35.8), FLOOR[SHOPS], 0.02)
	if size.x < 23.0:   # the pavement in front, with its kerb and a tree
		v._ground(Vector3(0, 0, 23.6), Vector2(44, 3.2), Color(0.41, 0.405, 0.39), 0.05)
		v._ground(Vector3(0, 0, 25.3), Vector2(44, 0.3), Color(0.54, 0.53, 0.5), 0.12)
		v._tree(Vector3(-21, 0, 24.4), v.rng.randf_range(5.0, 7.0), 1)
	v.call("_" + String(what))
	_places.append(v)

## The level ground it stands on, as rectangles round its middle (x, z): the lots with their pavement.
func slabs() -> Array[Rect2]:
	if name_ == &"harbour":
		return [Rect2(-half.x, -half.y, half.x + 36.7, half.y * 2.0)]
	var front := 26.0 if name_ == &"" else half.y
	return [Rect2(-half.x, -front if flip else -half.y, half.x * 2.0, front + half.y)]

# --- the village -----------------------------------------------------------------------------------

func _cottage() -> void:
	var c := _tint(_pick([Color(0.86, 0.83, 0.74), Color(0.72, 0.62, 0.5), Color(0.8, 0.74, 0.64), Color(0.62, 0.58, 0.52)]), COTTAGE)
	var w := rng.randf_range(11.0, 14.0)
	var x := -street * 4.0
	_wall(Vector3(x, 1.8, 0), Vector3(w, 3.6, 8), c)
	_roof(Vector3(x, 5.5, 0), Vector3(w + 0.9, 3.8, 9.4), Color(0.36, 0.28, 0.2) if rng.randf() < 0.6 else SHINGLE[1], &"x")
	_deco(Vector3(x + w * 0.36, 6.6, 0), Vector3(0.9, 2.8, 0.9), BRICKS[4])
	_door(Vector3(x, 0, 4.05), _pick([Color(0.12, 0.3, 0.22), Color(0.45, 0.12, 0.1), Color(0.14, 0.24, 0.4), WOOD]), 1.0)
	_ground(Vector3(x, 0, 14), Vector2(1.4, 20), PATH, 0.04)
	for s: float in [-1.0, 1.0]:   # a dry stone wall with a gap for the path
		_box(Vector3(x + s * 9.4, 0.45, 21.2), Vector3(16.4, 0.9, 0.5), Color(0.46, 0.45, 0.42))
	_bench(Vector3(x + 3.4, 0, 5.0), 0, [SIT] if rng.randf() < 0.5 else [])
	for i in 4:
		_deco(Vector3(x - 5.4 + i * 0.9, 0.3, 5.0), Vector3(0.7, 0.5, 0.6), [Color(0.75, 0.25, 0.35), Color(0.9, 0.75, 0.25), Color(0.55, 0.4, 0.75), LEAF][i])
	_tree(Vector3(street * 13, 0, rng.randf_range(-14, -4)), rng.randf_range(6.0, 9.0), 0)
	_tree(Vector3(-street * 16, 0, -15), rng.randf_range(5.0, 8.0), 1)
	for i in 3:   # beans and cabbages behind the house
		_box(Vector3(street * (6.0 + i * 3.0), 0.12, 8), Vector3(1.8, 0.24, 7), WOOD.darkened(0.35), false)
		_deco(Vector3(street * (6.0 + i * 3.0), 0.34, 8), Vector3(1.3, 0.24, 6.4), LEAF)
	if rng.randf() < 0.6:
		_spot(Vector3(street * 7.5, 0, 12.4), 180, ["crouch_idle", "work_mid"], &"gardener")
	_use(Vector3(street * 10.5, 0, 12.4), 180, "pull up some weeds", &"act", {clip = "crouch_idle", secs = 7.0, calm = 1.5, note = "The cabbages look better for it"})
	if rng.randf() < 0.5:
		_parked(Vector3(street * 16.5, 0, 17), 0.0, _pick([&"pickup", &"hatch", &"suv"]))

func _inn() -> void:
	var c := Color(0.87, 0.84, 0.76, SHOPFRONT)
	var shell := [Vector3(0, 3.6, -4), Vector3(30, 7.2, 22), c]
	_roof(Vector3(0, 9.4, -4), Vector3(31, 4.4, 23.4), Color(0.33, 0.25, 0.2), &"x")
	for i in 7:   # timber
		_deco(Vector3(-14.6 + i * 4.87, 5.4, 7.06), Vector3(0.28, 3.4, 0.14), WOOD.darkened(0.45))
	_deco(Vector3(0, 3.75, 7.06), Vector3(30, 0.3, 0.16), WOOD.darkened(0.45))
	_sign("THE DROWNED BELL", Vector3(0, 4.6, 7.2), 0.75, Color(0.2, 0.13, 0.08))
	Rooms.shop(self, shell[0], shell[1], shell[2], 0.0, 9.0, 3.4, "THE DROWNED BELL")
	for x: float in [-9.0, 9.0]:
		_box(Vector3(x, 0.72, 13), Vector3(2.2, 0.07, 0.9), WOOD)
		_box(Vector3(x, 0.36, 13), Vector3(0.12, 0.7, 0.7), WOOD.darkened(0.2), false)
		_bench(Vector3(x, 0, 14.0), 180, [SIT, SIT_WAIT])
		_bench(Vector3(x, 0, 12.0), 0, [SIT])
	_two(Vector3(2, 0, 16))
	_parked(Vector3(-16, 0, 18), 90.0, &"pickup")
	_tree(Vector3(18, 0, 10), 8.0, 0)

func _village_shops() -> void:
	for i in 3:
		var x := -14.0 + i * 14.0
		var c := _tint(_pick(PLASTER), SHOPFRONT)
		var name: String = ["VILLAGE STORE", "BAKERY", "BAIT & TACKLE"][i]
		_roof(Vector3(x, 6.6, -2), Vector3(14, 3.2, 21), _pick(SHINGLE), &"x")
		_deco(Vector3(x, 3.5, 8.15), Vector3(12.6, 0.7, 0.2), [Color(0.12, 0.3, 0.2), RED.darkened(0.25), Color(0.12, 0.24, 0.42)][i])
		_sign(name, Vector3(x, 3.5, 8.3), 0.5, Color(1, 0.96, 0.86))
		Rooms.shop(self, Vector3(x, 2.5, -2), Vector3(13.9, 5.0, 20), c, x, 9.0, 3.4, name)
	_two(Vector3(-4, 0, 14))
	_alone(Vector3(9, 0, 13), 40)
	_parked(Vector3(6, 0, 18.4), 90.0)
	_bench(Vector3(-13, 0, 12), 0, [SIT, SIT])

## The village green: a well, an old oak with a bench round it, a stall with eggs.
func _green() -> void:
	_use(Vector3(-3, 0, 20), 180, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(-4.2, 1.4, 20.6), 0.05, 2.8, STEEL)
	_deco(Vector3(-4.2, 2.7, 20.6), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	_ground(Vector3.ZERO, Vector2(2.2, 43), PATH, 0.04)
	_tree(Vector3(-10, 0, -5), 13.0, 0)
	_bench(Vector3(-10, 0, -2.2), 0, [SIT, ["sit_chair_idle_relaxed_01"]])
	_bench(Vector3(-7.2, 0, -5), 90, [SIT])
	_rod(Vector3(8, 0.45, 2), 1.1, 0.9, Color(0.52, 0.5, 0.47))
	_rod(Vector3(8, 0.5, 2), 0.85, 0.84, Color(0.05, 0.07, 0.08), &"", false)
	for x: float in [7.0, 9.0]:
		_rod(Vector3(x, 1.4, 2), 0.07, 2.8, WOOD, &"", false)
	_roof(Vector3(8, 3.1, 2), Vector3(3.0, 1.0, 2.4), Color(0.36, 0.28, 0.2), &"x")
	_use(Vector3(8, 0, 3.7), 180, "drink from the well", &"act", {clip = "crouch_idle", secs = 4.0, calm = 1.0, heal = 10, note = "So cold it hurts his teeth"})
	_box(Vector3(12, 0.45, 13), Vector3(2.6, 0.9, 1.1), WOOD)
	_deco(Vector3(12, 2.3, 13), Vector3(3.2, 0.08, 2.0), Color(0.85, 0.82, 0.7))
	for x: float in [10.7, 13.3]:
		_rod(Vector3(x, 1.15, 13.4), 0.04, 2.3, WOOD, &"", false)
	for i in 8:
		_ball(Vector3(11.2 + (i % 4) * 0.5, 0.95, 12.8 + (i / 4) * 0.4), Vector3(0.09, 0.12, 0.09) * 1.6, Color(0.85, 0.72, 0.58))
	_spot(Vector3(12, 0, 11.7), 0, ["work_table", "gestic_talk_relaxed_01"], &"street")
	_use(Vector3(12, 0, 14.6), 180, "buy eggs from the stall ($2)", &"act", {clip = "documents_check", secs = 3.0, price = 2, heal = 10, note = "Six eggs, still warm. He eats one on the spot"})
	_two(Vector3(2, 0, 10))
	for p: Vector3 in [Vector3(16, 0, -14), Vector3(-17, 0, 14)]:
		_tree(p, 8.0, 1)

# --- the farms -------------------------------------------------------------------------------------

func _farm() -> void:
	_use(Vector3(-8, 0, 26), 180, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(-9.2, 1.4, 26.6), 0.05, 2.8, STEEL)
	_deco(Vector3(-9.2, 2.7, 26.6), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	var red := Color(0.5, 0.13, 0.1, BLANK)
	_ground(Vector3(0, 0, 6), Vector2(34, 26), Color(0.44, 0.37, 0.28), 0.03)
	# the house
	_wall(Vector3(-28, 3.2, 14), Vector3(12, 6.4, 10), Color(0.88, 0.86, 0.8, COTTAGE))
	_roof(Vector3(-28, 8.0, 14), Vector3(13, 3.6, 11.2), SHINGLE[1], &"x")
	_door(Vector3(-28, 0, 19.05), Color(0.14, 0.28, 0.2), 1.1)
	_deco(Vector3(-24.4, 9.0, 14), Vector3(0.9, 2.6, 0.9), BRICKS[0])
	_bench(Vector3(-24.4, 0, 20.0), 0, [SIT])
	# the barn, open to the yard
	_open_hall(-2.0, 18.0, -26.0, -12.0, 5.6, red, Color(0.34, 0.2, 0.14))
	_roof(Vector3(-2, 8.4, -19), Vector3(20, 5.0, 16), Color(0.3, 0.3, 0.33), &"x")
	for i in 9:   # bales
		_box(Vector3(-9.0 + (i % 3) * 1.7, 0.45 + (i / 3) * 0.9, -23.5), Vector3(1.6, 0.88, 1.0), Color(0.78, 0.64, 0.34))
	for i in 5:   # and round ones on the grass
		_rod(Vector3(20.0 + i * 3.4, 0.75, -30.0 + (i % 2) * 2.5), 0.75, 1.3, Color(0.74, 0.6, 0.32), &"x")
	_rod(Vector3(16, 5.5, -20), 2.4, 11, Color(0.72, 0.73, 0.74))
	_ball(Vector3(16, 11, -20), Vector3(4.8, 3.0, 4.8), Color(0.6, 0.62, 0.64))
	# the pen: rails you can climb, a gate, a trough
	_pen(Vector3(24, 0, 2), Vector2(32, 32))
	_box(Vector3(12.0, 0.3, 2), Vector3(0.9, 0.6, 3.0), STEEL.lightened(0.2))
	_deco(Vector3(12.0, 0.56, 2), Vector3(0.7, 0.05, 2.8), Color(0.3, 0.45, 0.5))
	if name_ == &"farm_b":   # the bull has a field of his own
		_pen(Vector3(24, 0, 29), Vector2(16, 16))
		_deco(Vector3(15.94, 0.95, 29), Vector3(0.05, 0.5, 1.5), Color(0.93, 0.9, 0.82))
		_sign("MIND THE BULL", Vector3(15.9, 0.95, 29), 0.22, Color(0.7, 0.12, 0.08), 270.0)
	_wood_block(Vector3(-19.5, 0, -3))
	_hay_heap(Vector3(6.35, 0, 13.1))
	_use(Vector3(5.5, 0, 12), 90, "fork hay over the fence", &"hay", {to = Vector3(10.6, 0, 12), stat = &"body"})
	_use(Vector3(6.9, 0, 6), 90, "scratch the cow behind the ears", &"act", {clip = "work_mid", secs = 6.0, calm = 2.0, note = "It leans on the fence and wants more"})
	_use(Vector3(-4.6, 0, -13.6), 180, "stack the bales", &"act", {clip = "work_mid", secs = 9.0, wage = 7, stat = &"body", gain = 3, note = "Straw in his hair, seven dollars in his pocket"})
	_spot(Vector3(-1.0, 0, -14.6), 200, ["work_mid", "work_table"], &"builder")
	_spot(Vector3(5.8, 0, -3.0), 90, ["idle_look_around_01", "drink_idle"], &"gardener", {hold = &"cup"})
	for i in 6:   # the orchard
		var p := Vector3(-40.0 + (i % 3) * 8.0, 0, -28.0 + (i / 3) * 9.0)
		_tree(p, 5.4, 0)
		for j in 5:
			_ball(p + Vector3(sin(j * 2.1) * 1.3, 2.5 + 0.3 * (j % 3), cos(j * 2.1) * 1.3), Vector3.ONE * 0.15, Color(0.75, 0.12, 0.08))
	_use(Vector3(-32, 0, -26.4), 180, "pick an apple", &"act", {clip = "take_picture", secs = 3.0, calm = 0.5, heal = 8, note = "Sour, and very good"})
	_car(Vector3(-12, 0, 4), &"pickup", 0.0, PAINTS[6])
	_parked(Vector3(-20, 0, 26), 90.0, &"truck" if rng.randf() < 0.5 else &"van")
	_sign({&"farm_a": "MILLER'S FARM", &"farm_b": "HOLLOW FARM", &"farm_c": "HILL FARM"}[name_], Vector3(-2, 4.9, -11.7), 1.0, Color(0.95, 0.93, 0.85))

## Loose hay: a heap of handfuls, each lying its own way.
func _hay_heap(p: Vector3) -> void:
	for i in 22:
		var a := i * 2.399963
		var r := 0.68 * sqrt(i / 22.0)
		var y := 0.46 * (1.0 - r / 0.8)
		_ball(p + Vector3(cos(a) * r, y * 0.75, sin(a) * r), Vector3(0.52 + 0.14 * sin(i * 1.7), 0.26 + y * 0.35, 0.46 + 0.14 * cos(i * 2.3)), Color(0.74, 0.62, 0.35).darkened(0.06 * (i * 7 % 5)))
	_block(p + Vector3(0, 0.2, 0), Vector3(0.9, 0.4, 0.9))

## A block to split wood on, and the wall of split wood beside it.
func _wood_block(p: Vector3) -> void:
	_rod(p + Vector3(0, 0.25, 0), 0.29, 0.5, Color(0.33, 0.27, 0.2))
	for i in 18:
		_rod(p + Vector3(-2.4, 0.13 + (i / 6) * 0.24, -0.62 + (i % 6) * 0.25), 0.125, 0.5, Color(0.55, 0.46, 0.33).darkened(0.1 * (i % 3)), &"x", false)
	_block(p + Vector3(-2.4, 0.4, 0), Vector3(0.5, 0.8, 1.6))
	_use(p + Vector3(0, 0, 1.12), 180, "split some wood", &"chop", {stat = &"fury", near = 2.0})

## A ladder on the side of a quay or a jetty, down to the water. `out` = away from it.
func _ladder(p: Vector3, out: Vector3) -> void:
	var side := Vector3(out.z, 0, -out.x)
	for s: float in [-0.24, 0.24]:
		_box(p + out * 0.1 + side * s + Vector3(0, -1.0, 0), Vector3(0.06, 2.9, 0.06), STEEL, false)
	for i in 9:
		_box(p + out * 0.1 + Vector3(0, -2.2 + i * 0.28, 0), side.abs() * 0.48 + Vector3(0.035, 0.035, 0.035), STEEL, false)

## A square of posts and two rails.
func _pen(c: Vector3, size: Vector2) -> void:
	for k in 4:
		var along := Vector3(1, 0, 0) if k < 2 else Vector3(0, 0, 1)
		var long := size.x if k < 2 else size.y
		var off := (Vector3(0, 0, size.y * 0.5) if k < 2 else Vector3(size.x * 0.5, 0, 0)) * (1.0 if k % 2 else -1.0)
		var n := int(long / 2.7)
		for i in n + 1:
			_rod(c + off + along * (long * (float(i) / n - 0.5)) + Vector3(0, 0.62, 0), 0.06, 1.24, WOOD.darkened(0.2), &"", false)
		for y: float in [0.55, 1.05]:
			_box(c + off + Vector3(0, y, 0), along * long + Vector3(0.07, 0.13, 0.07) * (Vector3.ONE - along), WOOD.lightened(0.1))

# --- by the water ----------------------------------------------------------------------------------

## The old harbour: a quay, sheds, a crane, boats, and a pier for the anglers. The sea is to the east.
func _harbour() -> void:
	_use(Vector3(-20, 0, 8), 180, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(-21.2, 1.4, 8.6), 0.05, 2.8, STEEL)
	_deco(Vector3(-21.2, 2.7, 8.6), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	var stone := Color(0.45, 0.44, 0.42)
	_ground(Vector3(-16, 0, 0), Vector2(106, 148), Color(0.4, 0.39, 0.37), 0.03)
	_box(Vector3(38, -2.6, 0), Vector3(2.6, 5.7, 150), stone)
	_block(Vector3(38, 0.06, 0), Vector3(2.6, 0.36, 150))
	for z: float in [-60.0, -40.0, -20.0, 20.0, 40.0, 60.0]:
		_rod(Vector3(37.6, 0.55, z), 0.16, 0.7, DARK)
	for i in 2:   # sheds
		var z := -46.0 + i * 92.0
		_wall(Vector3(-18, 4, z), Vector3(46, 8, 24), Color(0.45, 0.24, 0.2, HALL) if i == 0 else Color(0.4, 0.47, 0.5, HALL))
		_roof(Vector3(-18, 9.6, z), Vector3(47, 3.2, 25), Color(0.3, 0.3, 0.32), &"x")
		_sign(["OLD HARBOUR  -  FISH MARKET", "SALT & ROPE"][i], Vector3(-18, 6.6, z + 12.2), 1.2, Color(0.95, 0.93, 0.86))
	for i in 7:
		_box(Vector3(12 + (i % 3) * 2.2, 0.5 + 0.8 * float(i / 6), -44 + (i / 3) * 1.7), Vector3(1.6, 0.8, 1.2), WOOD.lightened(0.1 * (i % 3)))
	# the crane
	for x: float in [20.0, 28.0]:
		for z: float in [28.0, 36.0]:
			_box(Vector3(x, 7, z), Vector3(0.8, 14, 0.8), Color(0.8, 0.55, 0.12))
	_deco(Vector3(24, 14.6, 32), Vector3(11, 1.6, 10), Color(0.8, 0.55, 0.12))
	_deco(Vector3(38, 16.0, 32), Vector3(40, 1.2, 1.4), Color(0.8, 0.55, 0.12))
	_rod(Vector3(52, 11.5, 32), 0.05, 8, DARK, &"", false)
	# the pier, out over the water
	_box(Vector3(59, -0.04, -8), Vector3(42, 0.24, 4.4), WOOD.lightened(0.05))
	for i in 7:
		for z: float in [-10.0, -6.0]:
			_rod(Vector3(42 + i * 6.2, -4.0, z), 0.16, 8.4, WOOD.darkened(0.3), &"", false)
			_rod(Vector3(42 + i * 6.2, 0.6, z), 0.07, 1.1, WOOD)
	_deco(Vector3(60.5, 1.1, -10.0), Vector3(38, 0.09, 0.09), WOOD)
	for a: Vector2 in [Vector2(41.5, 54.4), Vector2(60.6, 79.5)]:   # a gap for the ladder
		_deco(Vector3((a.x + a.y) * 0.5, 1.1, -6.0), Vector3(a.y - a.x, 0.09, 0.09), WOOD)
	_ladder(Vector3(57.5, 0.08, -5.8), Vector3(0, 0, 1))
	_bench(Vector3(62, 0.08, -9.3), 0, [SIT])
	for x: float in [79.0, 70.0]:
		_use(Vector3(x, 0.08, -6.9), 0, "fish", &"fish", {near = 1.8, catch = &"sea"})
	_spot(Vector3(74.5, 0.08, -6.9), 0, ["idle_waiting_01", "idle_look_around_01"], &"street")
	# boats
	_boat(Vector3(46, -1.9, 14), 9.0, Color(0.75, 0.2, 0.15))
	_boat(Vector3(47, -1.9, 50), 12.0, Color(0.16, 0.3, 0.5))
	_boat(Vector3(46, -1.9, -34), 8.0, Color(0.9, 0.88, 0.82))
	_kiosk(Vector3(2, 0, 8), "FISH & CHIPS", Color(0.2, 0.45, 0.6))
	_use(Vector3(2, 0, 11.0), 180, "buy something at the hatch", &"order", {menu = "FISH & CHIPS"})
	_bench(Vector3(10, 0, 14), 90, [SIT, SIT])
	_bench(Vector3(32, 0, 4), 90, [SIT])
	_bench(Vector3(32, 0, -2), 90, [])
	_use(Vector3(9.6, 0, -40), 180, "carry the fish boxes", &"act", {clip = "work_mid", secs = 9.0, wage = 7, stat = &"body", gain = 3, note = "He smells of herring until Thursday"})
	_two(Vector3(18, 0, 6), &"builder")
	_spot(Vector3(10.4, 0, -38.8), 200, ["work_mid", "documents_check"], &"builder")
	for x: float in [-60.0, -54.0, -48.0]:
		_parked(Vector3(x, 0, -14), 0.0, _pick([&"van", &"pickup", &"truck", &"hatch"]))

## A fishing boat, its bow to the north.
func _boat(p: Vector3, long: float, c: Color) -> void:
	var w := long * 0.32
	_box(p, Vector3(w, 1.7, long * 0.72), c)
	_box(p + Vector3(0, 0.05, -long * 0.42), Vector3(w * 0.72, 1.6, long * 0.14), c, false)
	_box(p + Vector3(0, 0.1, -long * 0.52), Vector3(w * 0.36, 1.5, long * 0.1), c, false)
	_deco(p + Vector3(0, 0.88, -long * 0.04), Vector3(w + 0.16, 0.14, long * 0.76), WHITE)
	_box(p + Vector3(0, 1.9, long * 0.12), Vector3(w * 0.62, 2.0, long * 0.24), WHITE)
	_deco(p + Vector3(0, 2.2, -long * 0.004), Vector3(w * 0.5, 0.7, 0.05), DARK)
	_rod(p + Vector3(0, 4.0, -long * 0.06), 0.07, 5.4, WOOD, &"", false)

func _beach() -> void:
	_use(Vector3(16, 0, -18), 0, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(17.2, 1.4, -18.6), 0.05, 2.8, STEEL)
	_deco(Vector3(17.2, 2.7, -18.6), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	for i in 4:   # huts
		var x := -26.0 + i * 5.0
		var c: Color = [Color(0.3, 0.55, 0.7), Color(0.85, 0.75, 0.4), Color(0.8, 0.4, 0.35), Color(0.45, 0.65, 0.5)][i]
		_wall(Vector3(x, 1.3, -18), Vector3(3.4, 2.6, 3.2), Color(c.r, c.g, c.b, BLANK))
		_roof(Vector3(x, 3.1, -18), Vector3(3.8, 1.0, 3.8), WHITE, &"z")
		_deco(Vector3(x, 1.0, -16.35), Vector3(1.0, 2.0, 0.08), WHITE)
	for i in 4:   # parasols and towels
		var p := Vector3(-18.0 + i * 11.0, 0, 8.0 + (i % 2) * 5.0)
		var c: Color = [RED, Color(0.95, 0.8, 0.3), Color(0.2, 0.5, 0.7), Color(0.9, 0.5, 0.25)][i]
		_rod(p + Vector3(0, 1.1, 0), 0.03, 2.2, WHITE, &"", false)
		_cone(p + Vector3(0, 2.3, 0), Vector3(2.8, 0.6, 2.8), c)
		_ground(p + Vector3(1.4, 0, 0.4), Vector2(1.0, 2.0), c.lightened(0.3), 0.05)
		_use(p + Vector3(1.4, 0.05, 1.9), 0, "sit in the sun", &"sit", {seat = p + Vector3(1.4, -0.38, 0.3), clips = ["sit_chair_idle_relaxed_01"], near = 1.5, calm = 1.0})
	for s: float in [-1.0, 1.0]:   # a net
		_rod(Vector3(14 + s * 4.5, 1.25, -6), 0.05, 2.5, STEEL)
	_deco(Vector3(14, 2.0, -6), Vector3(9, 0.8, 0.02), WHITE)
	_spot(Vector3(12, 0, -3.5), 180, ["jumping_jack", "idle_stretch_arms_01"], &"sport")
	_spot(Vector3(16, 0, -8.8), 0, ["idle_shake_arms_01", "cheer_01"], &"sport")
	_spot(Vector3(-6, 0, 18), 0, ["take_picture", "idle_look_around_01"], &"street", {hold = &"phone"})
	_kiosk(Vector3(2, 0, -18), "ICE CREAM", Color(0.85, 0.5, 0.55))
	_use(Vector3(2, 0, -15.0), 180, "buy an ice cream", &"order", {menu = "ICE CREAM"})
	# the lifeguard's chair
	for x: float in [25.0, 26.6]:
		for z: float in [4.0, 5.6]:
			_rod(Vector3(x, 1.1, z), 0.06, 2.2, WHITE)
	_box(Vector3(25.8, 2.2, 4.8), Vector3(2.0, 0.12, 2.0), RED, false)
	_use(Vector3(-2, 0, 20), 0, "listen to the sea", &"act", {clip = "idle_neutral_01", secs = 8.0, calm = 3.0, note = "It says the same thing every time, and it's right"})
	_bench(Vector3(-10, 0, -13), 0, [SIT, SIT])
	_car(Vector3(20, 0, -20), &"suv", 90.0, PAINTS[1])

func _lighthouse() -> void:
	_ground(Vector3.ZERO, Vector2(20, 20), Color(0.5, 0.48, 0.44), 0.04)
	for i in 6:
		_rod(Vector3(4, 2.0 + i * 4.0, -4), 3.4 - i * 0.26, 4.0, WHITE if i % 2 == 0 else Color(0.72, 0.14, 0.12))
	_rod(Vector3(4, 24.2, -4), 2.9, 0.3, STEEL)
	_rod(Vector3(4, 25.6, -4), 1.3, 2.6, Color(0.95, 0.88, 0.6), &"", false)
	_cone(Vector3(4, 27.8, -4), Vector3(4.0, 1.8, 4.0), Color(0.72, 0.14, 0.12))
	_door(Vector3(4, 0, -0.55), Color(0.2, 0.3, 0.4), 1.0)
	_wall(Vector3(-11, 1.8, -8), Vector3(10, 3.6, 7), Color(0.9, 0.89, 0.84, COTTAGE))
	_roof(Vector3(-11, 4.8, -8), Vector3(11, 2.4, 8), SHINGLE[1], &"x")
	_door(Vector3(-11, 0, -4.45), Color(0.2, 0.3, 0.4), 1.0)
	_bench(Vector3(12, 0, 6), 90, [])
	_use(Vector3(15, 0, 3), 90, "look out to sea", &"act", {clip = "idle_look_around_01", secs = 8.0, calm = 3.0, note = "A ship, or the idea of one"})
	_spot(Vector3(-8, 0, -2.4), 10, ["drink_idle", "idle_look_around_01"], &"street", {hold = &"cup"})
	_car(Vector3(-14, 0, 12), &"pickup", 90.0, PAINTS[8])

## A camp on the lake's shore, west of it the water.
func _camp() -> void:
	_use(Vector3(20, 0, 16), 180, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(18.8, 1.4, 16.6), 0.05, 2.8, STEEL)
	_deco(Vector3(18.8, 2.7, 16.6), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	for i in 3:
		var p := Vector3(-6.0 + i * 11.0, 0, -14.0 + (i % 2) * 5.0)
		_roof(p + Vector3(0, 0.95, 0), Vector3(3.0, 1.9, 3.6), [Color(0.75, 0.45, 0.15), Color(0.2, 0.4, 0.35), Color(0.3, 0.35, 0.55)][i], &"z")
		_block(p + Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 3.4))
	for i in 7:   # the fire place
		_ball(Vector3(cos(i * 0.9) * 0.8, 0.12, 4 + sin(i * 0.9) * 0.8), Vector3(0.36, 0.3, 0.36), Color(0.42, 0.41, 0.39))
	for i in 3:
		_rod(Vector3(0, 0.16, 4 + (i - 1) * 0.16), 0.07, 0.9, WOOD.darkened(0.4), &"x", false)
	for a: Array in [[Vector3(-2.6, 0, 4), 90.0], [Vector3(2.6, 0, 4), 270.0], [Vector3(0, 0, 1.4), 0.0]]:
		_bench(a[0], a[1], [SIT] if a[1] == 90.0 else [])
	_use(Vector3(0, 0, 5.6), 180, "warm your hands at the fire", &"act", {clip = "crouch_idle", secs = 7.0, calm = 2.0, heal = 10, note = "Smoke, pine, and nobody asking anything"})
	# the jetty
	_box(Vector3(-54, -0.1, 6), Vector3(48, 0.2, 2.6), WOOD.lightened(0.05))
	_ladder(Vector3(-71, 0.0, 4.7), Vector3(0, 0, -1))
	_wood_block(Vector3(12, 0, 13))
	_use(Vector3(1.9, 0, 3.2), 270, "roast a sausage ($2)", &"roast", {seat = Vector3(2.58, 0, 3.58), fire = Vector3(0, 0.1, 4), clips = ["sit_chair_idle_neutral_01"], price = 2, near = 1.6})
	_ground(Vector3(-4.6, 0, 9.0), Vector2(1.1, 2.1), Color(0.3, 0.2, 0.42), 0.05)
	_use(Vector3(-4.6, 0.05, 9.0), 0, "lie down under the sky", &"sleep_out", {near = 1.8})
	for i in 8:
		for z: float in [4.8, 7.2]:
			_rod(Vector3(-32.0 - i * 5.8, -2.4, z), 0.11, 5.2, WOOD.darkened(0.3), &"", false)
	_use(Vector3(-76.4, 0.02, 6), 270, "fish", &"fish", {near = 1.8, catch = &"lake"})
	_spot(Vector3(-46, 0.02, 6.6), 0, ["idle_look_around_01", "idle_neutral_01"], &"street")
	_boat(Vector3(-50, -1.9, 12), 5.0, Color(0.3, 0.5, 0.35))
	_two(Vector3(8, 0, 6))
	_car(Vector3(24, 0, 10), &"suv", 0.0, PAINTS[6])

# --- high up ---------------------------------------------------------------------------------------

## Kestrel Point: the end of the mountain road, the whole island below. The view is to the south.
func _viewpoint() -> void:
	_use(Vector3(20, 0, 2), 270, "wait for the bus", &"ride", {near = 1.7})
	_rod(Vector3(20.6, 1.4, 3.2), 0.05, 2.8, STEEL)
	_deco(Vector3(20.6, 2.7, 3.2), Vector3(0.5, 0.5, 0.06), Color(0.1, 0.35, 0.6))
	_ground(Vector3.ZERO, Vector2(50, 38), Color(0.4, 0.39, 0.37), 0.03)
	for i in 13:
		_rod(Vector3(-24 + i * 4, 0.5, 18.4), 0.06, 1.0, STEEL, &"", false)
	for y: float in [0.5, 1.0]:
		_box(Vector3(0, y, 18.4), Vector3(48, 0.08, 0.08), STEEL)
	for x: float in [-9.0, 9.0]:
		_bench(Vector3(x, 0, 15.6), 0, [SIT] if x < 0 else [])
	_rod(Vector3(0, 0.6, 17), 0.08, 1.2, STEEL)
	_rod(Vector3(0, 1.35, 17.1), 0.11, 0.7, Color(0.2, 0.35, 0.5), &"z", false)
	_use(Vector3(0, 0, 16.0), 0, "look through the telescope", &"act", {clip = "take_picture", secs = 7.0, calm = 2.0, note = "There's his roof. There's his washing"})
	_sign("KESTREL POINT", Vector3(-17, 2.4, 16.1), 0.6, Color(0.95, 0.93, 0.85))
	_box(Vector3(-17, 2.4, 16), Vector3(6, 1.0, 0.1), Color(0.2, 0.3, 0.2), false)
	for x: float in [-19.6, -14.4]:
		_rod(Vector3(x, 1.4, 16), 0.07, 2.8, WOOD)
	_spot(Vector3(5, 0, 16.4), 0, ["take_picture", "idle_look_around_01"], &"street", {hold = &"phone"})
	_kiosk(Vector3(14, 0, -8), "HOT CHOCOLATE", Color(0.45, 0.28, 0.2))
	_use(Vector3(14, 0, -5.0), 180, "buy something hot", &"order", {menu = "TEA HOUSE"})
	for x: float in [-18.0, -12.0]:
		_parked(Vector3(x, 0, -6), 0.0)

## The turbines themselves turn (Turbines); here are their feet and the hut.
const TURBINES := [Vector3(-24, 0, -14), Vector3(6, 0, 10), Vector3(28, 0, -18)]

func _turbines() -> void:
	for p: Vector3 in TURBINES:
		_rod(p + Vector3(0, 0.3, 0), 2.6, 0.6, Color(0.55, 0.54, 0.52))
		_rod(p + Vector3(0, 11, 0), 1.0, 22, WHITE)
		_rod(p + Vector3(0, 32, 0), 0.8, 20, WHITE, &"", false)
		_rod(p + Vector3(0, 42.2, 0.6), 0.9, 4.4, WHITE, &"z", false)
	_wall(Vector3(-8, 1.6, -26), Vector3(6, 3.2, 4), Color(0.5, 0.53, 0.5, BLANK))
	_use(Vector3(6, 0, 13.6), 180, "lean on the tower and listen", &"act", {clip = "idle_neutral_01", secs = 7.0, calm = 2.0, note = "It hums. It's almost a tune"})
	_spot(Vector3(-6, 0, -22), 0, ["documents_check", "documents_note"], &"builder", {hold = &"note"})
	_car(Vector3(-16, 0, -24), &"van", 90.0, WHITE)
