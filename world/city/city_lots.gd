class_name CityLots
extends Venues
## Every lot of the city that isn't one of the big venues: what stands on it, who is there, which
## cars. Blocks belong to districts, districts decide what gets built; a few lots are fixed places
## of the story (Places). Same frame as Venues: +z is the street in front, the lot reaches 22 m.
##
## At run time only people and cars are worked out (Venues.baking is false); the builder
## (tools/world/build_city_core.gd) turns baking on and gets the walls and everything else.
## The random draws never depend on that, so both see the same city.

enum { DOWNTOWN, SHOPS, OLD_TOWN, HOMES, INDUSTRY, HARBOUR }

## Lots with a fixed purpose: block x, z, corner x, z -> what.
const FIXED := {
	Vector4i(-2, 1, 1, -1): &"club",        # the Velvet
	Vector4i(-3, 1, -1, 1): &"flats",        # Cole's flat
	Vector4i(-1, -2, 1, 1): &"house",        # the Adlers
	Vector4i(-2, -4, 1, -1): &"terrace",     # Hedda
	Vector4i(1, 3, -1, -1): &"yellow_house", # Lena's
	Vector4i(0, -3, 1, 1): &"records",
	Vector4i(2, -2, -1, 1): &"chapel",
	Vector4i(3, 4, -1, -1): &"cemetery", Vector4i(3, 4, 1, -1): &"cemetery",
	Vector4i(0, 0, -1, -1): &"plaza", Vector4i(0, 0, 1, -1): &"city_hall",
	Vector4i(-1, 1, 1, -1): &"cinema", Vector4i(0, 1, -1, -1): &"hotel",
	Vector4i(-3, 0, 1, 1): &"fuel", Vector4i(4, 1, -1, -1): &"fuel", Vector4i(0, 4, 1, 1): &"fuel", Vector4i(-2, -3, -1, 1): &"fuel",
	Vector4i(-3, 0, -1, 1): &"market", Vector4i(1, -1, -1, 1): &"library",
	Vector4i(-2, 0, 1, 1): &"fire_station", Vector4i(3, -2, 1, 1): &"fire_station",
	Vector4i(-3, 1, -1, -1): &"playground", Vector4i(-1, 3, 1, 1): &"playground", Vector4i(-4, -3, 1, 1): &"court", Vector4i(2, 4, -1, 1): &"court",
	Vector4i(0, 2, 1, -1): &"garden", Vector4i(-4, 3, 1, 1): &"garden", Vector4i(-3, -4, 1, 1): &"plaza", Vector4i(4, 3, -1, 1): &"garden",
}
## What the other lots of a district hold, by weight.
const MIX := {
	DOWNTOWN: {&"tower": 6.0, &"office": 3.0, &"parking": 0.6, &"plaza": 0.6, &"hotel": 0.5},
	SHOPS: {&"shops": 5.0, &"flats": 4.0, &"office": 1.6, &"parking": 0.8, &"market": 0.4, &"cinema": 0.2},
	OLD_TOWN: {&"terrace": 5.0, &"shops": 2.0, &"flats": 1.5, &"garden": 0.6, &"court": 0.3},
	HOMES: {&"house": 6.0, &"terrace": 1.6, &"flats": 1.4, &"garden": 0.6, &"playground": 0.4},
	INDUSTRY: {&"warehouse": 4.0, &"factory": 2.5, &"yard": 2.0, &"parking": 0.6, &"office": 0.6},
	HARBOUR: {&"warehouse": 3.0, &"yard": 3.0, &"shops": 1.0, &"flats": 1.0},
}
const FLOOR := {DOWNTOWN: Color(0.5, 0.49, 0.47), SHOPS: Color(0.47, 0.43, 0.4), OLD_TOWN: Color(0.44, 0.38, 0.33),
	HOMES: Color(0.22, 0.35, 0.15), INDUSTRY: Color(0.32, 0.31, 0.3), HARBOUR: Color(0.4, 0.38, 0.35)}

## Wall styles for the building shader, carried in the colour's alpha.
const GRID := 1.0
const CURTAIN := 0.9
const SHOPFRONT := 0.8
const RIBBON := 0.7
const HALL := 0.6
const COTTAGE := 0.5
const BLANK := 0.4

const SHOP_NAMES := ["BAKERY", "BOOKS", "FLOWERS", "PHARMACY", "NOODLES", "RECORDS & TAPES", "TAILOR", "HARDWARE", "BARBER", "GROCERY", "PIZZA",
	"OPTICIAN", "TOYS", "LAUNDRY", "SHOES", "BIKES", "ANTIQUES", "TEA HOUSE", "TATTOO", "PAWN SHOP", "FISH & CHIPS", "CAMERAS", "PETS", "KEBAB",
	"SECOND HAND", "GUITARS", "SWEETS", "WINE", "LOCKSMITH", "COPY SHOP"]
const FIRMS := ["NORDVIK", "HALDEN BANK", "OSTRA", "KESTREL AIR", "VANTA", "MORROW & CO", "SOLVEIG", "ATLAS", "PALE HARBOUR", "TRIDENT", "MERIDIAN", "LUMEN"]
const TRADES := ["DEKKER CONCRETE", "NORTH FREIGHT", "ROLLER MILL", "HARBOUR ICE", "TYRES", "SCRAP & METAL", "PAPERWORKS", "COLD STORE", "BREWERY", "TIMBER"]
const BRICKS := [Color(0.55, 0.27, 0.21), Color(0.62, 0.36, 0.26), Color(0.47, 0.25, 0.2), Color(0.68, 0.5, 0.36), Color(0.4, 0.3, 0.27)]
const PLASTER := [Color(0.86, 0.8, 0.68), Color(0.8, 0.66, 0.5), Color(0.72, 0.78, 0.78), Color(0.86, 0.72, 0.62), Color(0.75, 0.74, 0.7), Color(0.62, 0.7, 0.6)]
const PASTEL := [Color(0.88, 0.86, 0.8), Color(0.65, 0.75, 0.8), Color(0.82, 0.68, 0.6), Color(0.72, 0.8, 0.68), Color(0.85, 0.8, 0.62), Color(0.78, 0.72, 0.8)]
const CONCRETES := [Color(0.62, 0.62, 0.6), Color(0.5, 0.53, 0.56), Color(0.72, 0.7, 0.65), Color(0.42, 0.45, 0.5)]
const GLASSES := [Color(0.36, 0.48, 0.56), Color(0.28, 0.36, 0.44), Color(0.45, 0.52, 0.5), Color(0.5, 0.44, 0.38)]
const SHINGLE := [Color(0.42, 0.2, 0.15), Color(0.3, 0.3, 0.33), Color(0.36, 0.26, 0.2), Color(0.24, 0.3, 0.3)]
const BOXES := [Color(0.65, 0.18, 0.13), Color(0.14, 0.32, 0.55), Color(0.12, 0.46, 0.4), Color(0.8, 0.5, 0.12), Color(0.55, 0.56, 0.58)]

## Cars at the kerbs and in the drives (CarModel builds them; the lists are here because the builder
## runs without the game's autoloads, which a car needs).
const PAINTS := [Color(0.75, 0.16, 0.12), Color(0.85, 0.86, 0.87), Color(0.1, 0.1, 0.12), Color(0.45, 0.47, 0.5), Color(0.12, 0.24, 0.5),
	Color(0.62, 0.64, 0.66), Color(0.1, 0.32, 0.26), Color(0.55, 0.42, 0.28), Color(0.5, 0.08, 0.12), Color(0.35, 0.5, 0.62)]
## What stands at the kerb: kind, weight.
const STREET := [[&"sedan", 5.0], [&"hatch", 5.0], [&"suv", 3.5], [&"van", 1.4], [&"pickup", 1.4], [&"sport", 0.7], [&"taxi", 1.0]]

const TALK := [["gestic_talk_neutral_01", "gestic_listen_neutral_01", "gestic_laugh_low"], ["gestic_listen_relaxed_01", "gestic_talk_relaxed_01", "gestic_laugh_loud"]]

var district := HOMES
var lot := Vector4i.ZERO       ## block x, z, corner x, z
var street := 1.0              ## the side (local x) where the other street runs
var trees: Array[Dictionary] = []   ## {pos, h, kind}: drawn as instances (Cell)
var rng := RandomNumberGenerator.new()

static var _lots: Array[Venues] = []
static var _lots_baked := false

static var _every: Array[Venues] = []

static func lots() -> Array[Venues]:
	if not _lots.is_empty() and _lots_baked == Venues.baking:
		return _lots
	_lots = []
	_lots_baked = Venues.baking
	for bx in range(-5, 6):
		for bz in range(-5, 6):
			for sx: int in [-1, 1]:
				for sz: int in [-1, 1]:
					var x := bx * CityLayout.ROAD_PITCH + sx * CityLayout.LOT_OFFSET
					var z := bz * CityLayout.ROAD_PITCH + sz * CityLayout.LOT_OFFSET
					if Venues.covers(x, z):
						continue
					var l := CityLots.new()
					l.lot = Vector4i(bx, bz, sx, sz)
					l._lay(Vector3(x, 0, z))
					_lots.append(l)
			var s := CityLots.new()
			s.lot = Vector4i(bx, bz, 0, 0)
			s._lay_street(Vector3(bx * CityLayout.ROAD_PITCH, 0, bz * CityLayout.ROAD_PITCH))
			_lots.append(s)
	return _lots

## Venues and lots together: everything with people or cars.
static func everywhere() -> Array[Venues]:
	if _every.is_empty():
		_every.append_array(Venues.all())
		_every.append_array(lots())
	return _every

static func district_of(b: Vector2i) -> int:
	if absi(b.x) <= 1 and b.y >= -1 and b.y <= 1:
		return DOWNTOWN
	if b.x >= 5:
		return HARBOUR
	if b.x >= 3 and b.y <= -1:
		return INDUSTRY
	if b.x <= -1 and b.y <= -2:
		return OLD_TOWN
	if b.y >= 2 and not (absi(b.x) <= 1 and b.y == 2):
		return HOMES
	return SHOPS

func _lay(at_: Vector3) -> void:
	origin = at_
	flip = lot.w < 0
	half = Vector2(22, 22)
	street = lot.z * (-1.0 if flip else 1.0)
	district = district_of(Vector2i(lot.x, lot.y))
	rng.seed = hash([CityLayout.SEED, lot.x, lot.y, lot.z, lot.w])
	var kinds: Array = MIX[district].keys()
	kind = kinds[rng.rand_weighted(PackedFloat32Array(MIX[district].values()))]
	kind = FIXED.get(lot, kind)
	# the ground reaches to the middle of the block
	_ground(Vector3(-street * 3.5, 0, -3.5), Vector2(51, 51), FLOOR[district], 0.02)
	call("_" + String(kind))

# --- the pavement round a block ------------------------------------------------------------------

const EDGE := 58.0          ## m from the block's middle to the kerb
const FURNITURE := 56.5     ## the strip between the kerb and the walkers

## Kerbs, trees, benches, bus stops, traffic lights: everything between the lots and the road.
func _lay_street(at_: Vector3) -> void:
	origin = at_
	kind = &"street"
	half = Vector2(EDGE, EDGE)
	district = district_of(Vector2i(lot.x, lot.y))
	rng.seed = hash([CityLayout.SEED, lot.x, lot.y, "street"])
	var slab := Color(0.41, 0.405, 0.39) if district != OLD_TOWN else Color(0.42, 0.37, 0.32)
	var green := district == HOMES or district == OLD_TOWN
	for k in 4:
		var out := Vector3(0, 0, 1).rotated(Vector3.UP, k * PI * 0.5).round()
		var along := Vector3(out.z, 0, -out.x)
		for h: float in [-1.0, 1.0]:   # in halves: each belongs to one cell
			_strip(out * 54.5 + along * h * 29.0, along, 58.0, 0.035 + 0.002 * (k % 2), 7.0, slab)
			_strip(out * 57.85 + along * h * 28.9, along, 57.8, 0.12, 0.3, Color(0.54, 0.53, 0.5))
			for j in 7:   # joints between the slabs
				_strip(out * 54.4 + along * h * (4.0 + j * 7.4), along, 0.07, 0.04, 6.4, slab.darkened(0.3))
			if green:
				_strip(out * 56.7 + along * h * 26.0, along, 40.0, 0.05, 1.6, GRASS)
		for t: float in [-32.0, 0.0, 32.0]:
			if district != INDUSTRY and rng.randf() < 0.8:
				_tree(out * (FURNITURE + 0.1) + along * (t + 1.5), rng.randf_range(5.0, 7.0), 1)
				if not green:
					_strip(out * (FURNITURE + 0.1) + along * (t + 1.5), along, 1.3, 0.055, 1.3, Color(0.25, 0.2, 0.16))
		var deg := rad_to_deg(atan2(out.x, out.z))
		var what := rng.randi() % 5
		var t := (rng.randi_range(0, 1) * 2 - 1) * 24.0
		if what <= 1 and absi(lot.x) + absi(lot.y) < 9:
			_bus_stop(out * (FURNITURE + 0.1) + along * t, out, along, deg)
		elif what <= 3:
			_bench(out * (FURNITURE + 0.4) + along * t, fposmod(deg + 180.0, 360.0), [SIT] if rng.randf() < 0.5 else [])
		if rng.randf() < 0.45:
			_ad(out * FURNITURE + along * -t, out, along)
		_signal(out * 56.7 + along * 56.7, out, along)

## A flat slab `long` along the street and `deep` across it, its top at `top`.
func _strip(c: Vector3, along: Vector3, long: float, top: float, deep: float, color: Color) -> void:
	var a := along.abs()
	_ground(c, Vector2(a.x * long + a.z * deep, a.z * long + a.x * deep), color, top)

func _dims(along: Vector3, long: float, h: float, deep: float) -> Vector3:
	var a := along.abs()
	return Vector3(a.x * long + a.z * deep, h, a.z * long + a.x * deep)

func _bus_stop(p: Vector3, out: Vector3, along: Vector3, deg: float) -> void:
	var glass := Color(0.55, 0.68, 0.72)
	_deco(p + Vector3(0, 2.5, 0), _dims(along, 4.4, 0.12, 1.5), STEEL)
	_box(p - out * 0.62 + Vector3(0, 1.25, 0), _dims(along, 4.2, 2.1, 0.06), glass)
	for e: float in [-2.1, 2.1]:
		_rod(p + along * e + out * 0.55 + Vector3(0, 1.25, 0), 0.05, 2.5, STEEL, &"", false)
	_box(p + along * 2.1 + Vector3(0, 1.25, 0) - out * 0.2, _dims(along, 0.08, 2.1, 0.8), [RED, Color(0.1, 0.3, 0.6), Color(0.85, 0.6, 0.1)][rng.randi() % 3])
	_box(p - out * 0.32 + Vector3(0, SEAT - 0.03, 0), _dims(along, 2.6, 0.06, 0.4), WOOD)
	_rod(p + along * 3.2 + out * 0.6 + Vector3(0, 1.5, 0), 0.05, 3.0, STEEL)
	_deco(p + along * 3.2 + out * 0.6 + Vector3(0, 2.8, 0), _dims(along, 0.7, 0.7, 0.08), Color(0.1, 0.3, 0.6))
	stops.append({pos = at(p + out * 0.35 + along * 1.4), yaw = yaw(deg)})
	_sign("BUS", p + along * 3.2 + out * 0.66 + Vector3(0, 2.8, 0), 0.26, Color.WHITE, deg)
	_spot(p - out * 0.3 + along * 0.6, deg, SIT_WAIT)
	if rng.randf() < 0.6:
		_spot(p - out * 0.3 - along * 0.5, deg, SIT)
	if rng.randf() < 0.6:
		_alone(p - along * 2.9, deg)

## An advertising column or a news stand.
func _ad(p: Vector3, out: Vector3, along: Vector3) -> void:
	_use(p - out * 1.35, rad_to_deg(atan2(out.x, out.z)), "read the posters", &"poster", {near = 1.4, quiet = true})
	var c: Color = _pick([Color(0.8, 0.3, 0.2), Color(0.15, 0.45, 0.55), Color(0.9, 0.7, 0.2), Color(0.45, 0.2, 0.5)])
	if rng.randf() < 0.5:
		_rod(p + Vector3(0, 1.4, 0), 0.55, 2.8, c)
		_rod(p + Vector3(0, 2.9, 0), 0.68, 0.25, DARK, &"", false)
		_rod(p + Vector3(0, 0.15, 0), 0.62, 0.3, DARK, &"", false)
	else:
		_box(p + Vector3(0, 1.15, 0), _dims(along, 1.3, 2.3, 0.22), DARK)
		_deco(p + Vector3(0, 1.3, 0), _dims(along, 1.1, 1.7, 0.26), c)

## A traffic light on the block's corner, facing the cars that drive towards the junction.
func _signal(p: Vector3, out: Vector3, along: Vector3) -> void:
	_rod(p + Vector3(0, 1.9, 0), 0.08, 3.8, DARK)
	for face: Vector3 in [along, out]:
		var c := p + Vector3(0, 3.4, 0) - face * 0.22
		_deco(c, Vector3(0.32, 0.95, 0.32), Color(0.1, 0.1, 0.1))
		for i in 3:
			_deco(c + Vector3(0, 0.3 - i * 0.3, 0) - face * 0.17, Vector3(0.2, 0.2, 0.2) - face.abs() * 0.16,
				[Color(0.25, 0.05, 0.05), Color(0.26, 0.18, 0.04), Color(0.04, 0.2, 0.09)][i])   # Signals lights them

func _pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]

func _tint(c: Color, style := GRID) -> Color:
	var v := rng.randf_range(-0.04, 0.04)
	return Color(clampf(c.r + v, 0, 1), clampf(c.g + v, 0, 1), clampf(c.b + v, 0, 1), style)

func _deco(centre: Vector3, size: Vector3, color: Color) -> void:
	_box(centre, size, color, false)

## A swing: the frame is baked, the seat moves (Swing). `p` = the bar over it.
func _swing_seat(p: Vector3) -> void:
	swings.append(at(p))
	_use(Vector3(p.x, 0, p.z + 0.6), 0, "swing", &"swing", {bar = p, near = 1.5, calm = 1.0})

func _tree(p: Vector3, h := 6.0, sort := 0) -> void:
	trees.append({pos = at(p), h = h, kind = sort})

func _roof(centre: Vector3, size: Vector3, color: Color, ridge := &"x") -> void:
	if baking:
		shapes.append({type = &"roof", centre = at(centre), size = size, color = color, solid = false, lie = ridge})

func _cone(centre: Vector3, size: Vector3, color: Color) -> void:
	if baking:
		shapes.append({type = &"cone", centre = at(centre), size = size, color = color, solid = false})

func _hedge(a: Vector3, b: Vector3, h := 1.0) -> void:
	var d := (b - a).abs()
	_box((a + b) * 0.5 + Vector3(0, h * 0.5, 0), Vector3(maxf(d.x, 0.6), h, maxf(d.z, 0.6)), LEAF.darkened(0.15))

## Somebody lives behind every door: he can knock.
func _door(p: Vector3, color := DARK, w := 1.1) -> void:
	_use(p + Vector3(0, 0, 0.75), 180, "knock", &"knock", {near = 1.2, quiet = true})
	_deco(p + Vector3(0, 1.1, 0), Vector3(w, 2.2, 0.12), color)
	_deco(p + Vector3(0, 2.35, 0.35), Vector3(w + 0.7, 0.1, 0.8), color.lightened(0.2))

## Parapet, lift house, air units, a mast now and then: nothing on top looks alike.
func _roof_stuff(c: Vector3, size: Vector2, y: float, wall: Color) -> void:
	for s: float in [-1.0, 1.0]:
		_deco(Vector3(c.x + s * (size.x * 0.5 - 0.15), y + 0.4, c.z), Vector3(0.3, 0.8, size.y), wall)
		_deco(Vector3(c.x, y + 0.4, c.z + s * (size.y * 0.5 - 0.15)), Vector3(size.x, 0.8, 0.3), wall)
	_deco(Vector3(c.x + size.x * rng.randf_range(-0.25, 0.25), y + 1.5, c.z + size.y * rng.randf_range(-0.25, 0.25)), Vector3(4.5, 3.0, 3.6), wall.darkened(0.15))
	for i in rng.randi_range(1, 4):
		_deco(Vector3(c.x + size.x * rng.randf_range(-0.38, 0.38), y + 0.6, c.z + size.y * rng.randf_range(-0.38, 0.38)), Vector3(1.8, 1.2, 1.4), STEEL.lightened(0.3))

func _two(p: Vector3, role: StringName = &"street") -> void:
	_spot(p, 90, TALK[0], role)
	_spot(p + Vector3(1.4, 0, 0), 270, TALK[1], role)

func _alone(p: Vector3, deg: float, role: StringName = &"street") -> void:
	var what: Array = _pick([[["cell_phone_talk_01", "cell_phone_listen_01"], &"phone"], [["cell_phone_textmessage"], &"phone"],
		[["idle_waiting_01", "idle_look_around_01"], &""], [["drink_idle", "drink_drinking"], &"cup"], [["newspaper_hand_idle"], &"note"]])
	_spot(p, deg, what[0], role, {hold = what[1]})

func _parked(p: Vector3, deg := 0.0, model: StringName = &"") -> void:
	var weights := PackedFloat32Array()
	for k: Array in STREET:
		weights.append(k[1])
	var some: StringName = STREET[rng.rand_weighted(weights)][0]
	var paint: Color = _pick(PAINTS)
	_car(p, some if model == &"" else model, deg, paint)

# --- downtown ---------------------------------------------------------------------------------

func _tower() -> void:
	var near := 1.0 - clampf(Vector2(lot.x, lot.y).length() / 2.5, 0.0, 1.0)
	var h := snappedf(rng.randf_range(34.0, 62.0) + near * rng.randf_range(10.0, 55.0), 3.5)
	var glass := rng.randf() < 0.55
	var c := _tint(_pick(GLASSES), CURTAIN) if glass else _tint(_pick(CONCRETES), RIBBON if rng.randf() < 0.5 else GRID)
	var stone := _tint(_pick(CONCRETES), SHOPFRONT)
	var w := rng.randf_range(23.0, 30.0)
	var d := rng.randf_range(22.0, 28.0)
	Rooms.lobby(self, Vector3(0, 3.5, -2), Vector3(40, 7, 36), stone, 13.0, 8.0, 3.9, "ask at the desk", "RECEPTION")
	_roof_edge(Vector3(0, 7, -2), Vector2(40, 36), stone.darkened(0.2))
	match rng.randi() % 3:
		0:   # one clean shaft
			_wall(Vector3(0, 7 + h * 0.5, -3), Vector3(w, h, d), c)
			_roof_stuff(Vector3(0, 0, -3), Vector2(w, d), 7 + h, c.darkened(0.25))
		1:   # stepped
			_wall(Vector3(0, 7 + h * 0.3, -3), Vector3(w + 5, h * 0.6, d + 4), c)
			_wall(Vector3(0, 7 + h * 0.75, -3), Vector3(w - 3, h * 0.3, d - 3), c)
			_wall(Vector3(0, 7 + h * 0.95, -3), Vector3(w * 0.55, h * 0.1, d * 0.55), c)
			_deco(Vector3(0, 7 + h + 5, -3), Vector3(0.35, 10, 0.35), STEEL)
		2:   # two slabs, one taller
			_wall(Vector3(-w * 0.27, 7 + h * 0.5, -3), Vector3(w * 0.54, h, d), c)
			_wall(Vector3(w * 0.27, 7 + h * 0.39, -3), Vector3(w * 0.54, h * 0.78, d * 0.86), _tint(_pick(GLASSES), CURTAIN))
			_roof_stuff(Vector3(-w * 0.27, 0, -3), Vector2(w * 0.54, d), 7 + h, c.darkened(0.25))
	_lobby(_pick(FIRMS))
	for x: float in [-15.0, 15.0]:
		_box(Vector3(x, 0.35, 19), Vector3(4.5, 0.7, 1.6), stone.darkened(0.25))
		_tree(Vector3(x, 0.4, 19), 4.5, 1)
	_alone(Vector3(6.5, 0, 18.2), 20, &"business")
	if rng.randf() < 0.6:
		_two(Vector3(-7, 0, 19), &"business")

func _roof_edge(c: Vector3, size: Vector2, color: Color) -> void:
	_deco(c + Vector3(0, 0.15, 0), Vector3(size.x + 0.5, 0.5, size.y + 0.5), color)

func _lobby(text: String) -> void:
	_deco(Vector3(0, 4.2, 17.6), Vector3(10, 0.35, 3.2), STEEL)
	for x: float in [-4.6, 4.6]:
		_rod(Vector3(x, 2.1, 18.8), 0.1, 4.2, STEEL)
	_sign(text, Vector3(0, 5.4, 16.15), 1.5, Color(0.96, 0.95, 0.9))

func _office() -> void:
	var floors := rng.randi_range(5, 10)
	var h := floors * 3.5
	var c := _tint(_pick(CONCRETES + BRICKS), RIBBON if rng.randf() < 0.6 else GRID)
	var w := rng.randf_range(32.0, 40.0)
	Rooms.lobby(self, Vector3(0, h * 0.5, -4), Vector3(w, h, 30), c, 11.0, 7.0, 3.1, "ask at the desk", "RECEPTION")
	_roof_stuff(Vector3(0, 0, -4), Vector2(w, 30), h, c.darkened(0.2))
	for x: float in [-w * 0.5 + 0.3, w * 0.5 - 0.3]:
		_deco(Vector3(x, h * 0.5, 11.2), Vector3(0.7, h, 0.5), c.darkened(0.25))
	_deco(Vector3(0, 3.3, 12.2), Vector3(7, 0.25, 2.4), STEEL)
	_sign(_pick(FIRMS), Vector3(0, 4.3, 11.15), 0.9, Color(0.96, 0.95, 0.9))
	for x: float in [-13.0, -8.0, 8.0, 13.0]:
		_parked(Vector3(x, 0, 16.2), 180.0)
	_alone(Vector3(3.2, 0, 13.4), -20, &"business")

func _hotel() -> void:
	var c := _tint(Color(0.8, 0.72, 0.6), GRID)
	Rooms.lobby(self, Vector3(0, 2.5, -2), Vector3(40, 5, 36), _tint(Color(0.45, 0.3, 0.24), SHOPFRONT), 15.0, 9.0, 3.7, "ask at the hotel desk", "GRAND HOTEL")
	_use(Vector3(4.6, 0, 9.9), 180, "take a room ($60)", &"hotel", {near = 1.7})
	_wall(Vector3(0, 26, -5), Vector3(36, 42, 20), c)
	_roof_stuff(Vector3(0, 0, -5), Vector2(36, 20), 47, c.darkened(0.3))
	for f in 11:
		_deco(Vector3(0, 6.0 + f * 3.5, 5.6), Vector3(33, 0.18, 1.2), WHITE)
	_deco(Vector3(0, 4.3, 18.0), Vector3(9, 0.4, 4.0), Color(0.5, 0.1, 0.12))
	for x: float in [-4.0, 4.0]:
		_rod(Vector3(x, 2.1, 19.6), 0.09, 4.2, Color(0.8, 0.65, 0.3))
	_deco(Vector3(0, 0.06, 18.6), Vector3(3, 0.05, 5), Color(0.55, 0.08, 0.1))
	_sign("GRAND HOTEL", Vector3(0, 5.6, 16.15), 1.4, Color(1.0, 0.86, 0.5))
	_spot(Vector3(2.6, 0, 18.4), 0, ["idle_neutral_01", "idle_look_around_01"], &"business")
	_parked(Vector3(-10, 0, 19), 90.0, &"taxi")
	_two(Vector3(7, 0, 19.5))

func _city_hall() -> void:
	var c := Color(0.78, 0.74, 0.64, GRID)
	Rooms.lobby(self, Vector3(0, 9, -6), Vector3(42, 18, 24), c, 14.0, 7.0, 4.2, "ask at the desk", "CITY HALL")
	_wall(Vector3(0, 25, -6), Vector3(9, 14, 9), c)
	_cone(Vector3(0, 36, -6), Vector3(10, 8, 10), Color(0.25, 0.45, 0.4))
	_deco(Vector3(0, 27, -1.4), Vector3(4, 4, 0.2), WHITE)
	_deco(Vector3(0, 27.7, -1.25), Vector3(0.2, 1.6, 0.1), DARK)
	_deco(Vector3(0.5, 27, -1.25), Vector3(1.2, 0.2, 0.1), DARK)
	for i in 3:
		_box(Vector3(0, 0.1 + i * 0.16, 12.6 - i * 0.7), Vector3(22, 0.2 + i * 0.32, 0.7), c.darkened(0.1), false)
	for i in 6:
		_rod(Vector3(-9.5 + i * 3.8, 5, 8.6), 0.5, 10, c.lightened(0.15))
	_deco(Vector3(0, 10.6, 8.2), Vector3(23, 1.4, 3.4), c)
	_roof(Vector3(0, 12.8, 8.2), Vector3(23, 3.0, 3.4), c.darkened(0.08), &"z")
	_sign("CITY HALL", Vector3(0, 10.6, 9.95), 1.0, Color(0.25, 0.2, 0.15))
	for x: float in [-15.0, 15.0]:
		_rod(Vector3(x, 4.5, 16), 0.07, 9, STEEL)
		_deco(Vector3(x + 1.1, 8.2, 16), Vector3(2.1, 1.3, 0.04), Color(0.15, 0.3, 0.6))
		_tree(Vector3(x, 0, 12), 5.5)
	_two(Vector3(-4, 0, 17), &"business")
	_alone(Vector3(8, 0, 16.5), 0, &"business")
	_spot(Vector3(-11, 0, 14.5), 10, ["idle_neutral_01", "idle_look_around_01"], &"police")

func _plaza() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), Color(0.58, 0.55, 0.5), 0.05)
	for i in 4:
		_ground(Vector3(0, 0, -16.0 + i * 10.6), Vector2(43, 0.6), Color(0.42, 0.38, 0.34), 0.06)
	_rod(Vector3(0, 0.3, 0), 5.5, 0.6, Color(0.7, 0.68, 0.64))
	_rod(Vector3(0, 0.33, 0), 5.1, 0.6, Color(0.24, 0.48, 0.6), &"", false)
	_box(Vector3(0, 2.2, 0), Vector3(1.4, 4.4, 1.4), Color(0.55, 0.52, 0.48))
	_ball(Vector3(0, 5.6, 0), Vector3(2.6, 2.6, 2.6), Color(0.72, 0.52, 0.22))
	for e: Vector3 in [Vector3(0, 0, 9), Vector3(0, 0, -9)]:
		_bench(e, 180.0 if e.z > 0 else 0.0, [SIT, SIT] if e.z > 0 else [SIT])
	_bench(Vector3(9, 0, 0), 270, [SIT])
	_bench(Vector3(-9, 0, 0), 90, [SIT, SIT_WAIT])
	for x: float in [-17.0, 17.0]:
		for z: float in [-17.0, 0.0, 17.0]:
			_box(Vector3(x, 0.3, z), Vector3(2.4, 0.6, 2.4), Color(0.45, 0.42, 0.4))
			_tree(Vector3(x, 0.3, z), 5.2)
	_kiosk(Vector3(-10, 0, 14), "ICE CREAM", Color(0.8, 0.45, 0.5))
	_spot(Vector3(8, 0, 13), 200, ["take_picture", "idle_look_around_01"], &"street", {hold = &"phone"})
	_two(Vector3(5, 0, -14))

func _kiosk(p: Vector3, text: String, color: Color) -> void:
	_box(p + Vector3(0, 1.3, 0), Vector3(3.2, 2.6, 2.2), color)
	_deco(p + Vector3(0, 1.6, 1.12), Vector3(2.4, 1.1, 0.06), Color(0.15, 0.13, 0.12))
	_deco(p + Vector3(0, 2.7, 0.5), Vector3(3.8, 0.12, 3.6), WHITE)
	_sign(text, p + Vector3(0, 3.0, 1.6), 0.45, color.darkened(0.4))
	_spot(p + Vector3(0.4, 0, 2.3), 180, ["idle_waiting_01", "gestic_talk_neutral_02"])

func _library() -> void:
	var c := Color(0.7, 0.5, 0.38, GRID)
	Rooms.library(self, Vector3(0, 7, -5), Vector3(40, 14, 28), c)
	_roof_edge(Vector3(0, 14, -5), Vector2(40, 28), c.darkened(0.3))
	for i in 8:
		_deco(Vector3(-17.5 + i * 5, 7, 9.3), Vector3(0.8, 14, 0.6), c.lightened(0.15))
	_sign("LIBRARY", Vector3(0, 5.0, 9.7), 1.2, Color(1, 0.95, 0.85))
	_bench(Vector3(-9, 0, 14), 0, [["sit_chair_gestic_thoughtful"], SIT])
	_bench(Vector3(9, 0, 14), 0, [SIT])
	_spot(Vector3(3, 0, 12.5), 30, ["newspaper_hand_idle", "documents_idle"], &"street", {hold = &"note"})
	for x: float in [-17.0, 17.0]:
		_tree(Vector3(x, 0, 17), 6.5)

# --- shops and flats ----------------------------------------------------------------------------

func _shops() -> void:
	var n := rng.randi_range(2, 4)
	var w := 42.0 / n
	for i in n:
		var x := -21.0 + w * (i + 0.5)
		var h := rng.randi_range(2, 4) * 3.5 + 0.5
		var c := _tint(_pick(BRICKS + PLASTER), SHOPFRONT)
		var shell := [Vector3(x, h * 0.5, -3), Vector3(w - 0.1, h, 30), c]
		_roof_edge(Vector3(x, h, -3), Vector2(w - 0.4, 30), c.darkened(0.3))
		var trim: Color = _pick([RED.darkened(0.2), Color(0.12, 0.3, 0.2), Color(0.12, 0.2, 0.38), Color(0.5, 0.35, 0.12), Color(0.35, 0.14, 0.3), DARK])
		_deco(Vector3(x, 3.55, 12.15), Vector3(w - 0.6, 0.8, 0.25), trim)
		var shop: String = _pick(SHOP_NAMES)
		_sign(shop, Vector3(x, 3.55, 12.3), minf(0.55, w * 0.055), Color(1, 0.96, 0.86))
		var rw := minf(w - 1.4, 9.0)
		Rooms.shop(self, shell[0], shell[1], shell[2], x, rw, rw * 0.5 - 1.15, shop)
		if rng.randf() < 0.65:   # an awning in stripes
			var k := int(w / 1.6)
			for j in k:
				_deco(Vector3(x - w * 0.5 + (j + 0.5) * w / k, 3.0, 13.1), Vector3(w / k, 0.08, 1.8), trim.lightened(0.2) if j % 2 == 0 else WHITE)
		match rng.randi() % 4:
			0:
				for j in 3:
					_deco(Vector3(x - 2 + j * 1.3, 0.45, 13.4), Vector3(1.1, 0.5, 0.8), WOOD)
					_deco(Vector3(x - 2 + j * 1.3, 0.75, 13.4), Vector3(1.0, 0.16, 0.7), [Color(0.8, 0.2, 0.1), Color(0.9, 0.6, 0.1), Color(0.35, 0.6, 0.15)][j])
			1:
				_box(Vector3(x - 1.5, 0.35, 13.8), Vector3(1.6, 0.7, 0.6), trim.darkened(0.2), false)
				_ball(Vector3(x - 1.5, 0.85, 13.8), Vector3(1.5, 0.7, 0.7), LEAF)
		_alone(Vector3(x - w * 0.2, 0, 14.6), rng.randf_range(-40, 220))
	if rng.randf() < 0.5:
		_two(Vector3(rng.randf_range(-12, 10), 0, 17))
	for x: float in [-12.0, 12.0]:
		_tree(Vector3(x, 0, 19.5), rng.randf_range(4.5, 5.5), 1)

func _flats() -> void:
	var floors := rng.randi_range(4, 8)
	var home := lot == Vector4i(-3, 1, -1, 1)
	if home:
		floors = 5   # Flat stands on this roof
	var h := 4.0 + floors * 3.5
	var c := _tint(_pick(PLASTER + BRICKS), SHOPFRONT if district != HOMES else GRID)
	var w := rng.randf_range(34.0, 41.0)
	var walls := [Vector3(0, h * 0.5, -4), Vector3(w, h, 26)]
	if home:   # his house has a real staircase (Stairwell): the walls leave it room
		var a := Stairwell.LEFT
		var b := Stairwell.RIGHT
		walls = [Vector3((a - w * 0.5) * 0.5, h * 0.5, -4), Vector3(a + w * 0.5, h, 26)]
		_wall(Vector3((b + w * 0.5) * 0.5, h * 0.5, -4), Vector3(w * 0.5 - b, h, 26), c)
		_wall(Vector3((a + b) * 0.5, h * 0.5, (Stairwell.BACK - 17.0) * 0.5), Vector3(b - a, h, Stairwell.BACK + 17.0), c)
	else:
		_roof_stuff(Vector3(0, 0, -4), Vector2(w, 26), h, c.darkened(0.25))
	var cols := rng.randi_range(2, 4)
	for f in range(1, floors + 1):
		for i in cols:
			var x := (float(i) - (cols - 1) * 0.5) * w / cols
			_deco(Vector3(x, 0.4 + f * 3.5, 9.7), Vector3(4.2, 0.16, 1.5), c.darkened(0.3))
			_deco(Vector3(x, 0.95 + f * 3.5, 10.4), Vector3(4.2, 0.9, 0.07), c.lightened(0.2) if (f + i) % 3 != 0 else STEEL)
	if not home:
		_door(Vector3(0, 0, 9.05), WOOD.darkened(0.3), 1.8)
	if district != HOMES:
		_deco(Vector3(-w * 0.28, 3.5, 9.15), Vector3(w * 0.36, 0.8, 0.25), DARK)
		var shop: String = _pick(SHOP_NAMES)
		_sign(shop, Vector3(-w * 0.28, 3.5, 9.3), 0.5, Color(1, 0.96, 0.86))
		Rooms.shop(self, walls[0], walls[1], c, -w * 0.28, 8.4, 3.0, shop)
	else:
		_wall(walls[0], walls[1], c)
	for i in (0 if home else 2):   # water tanks and washing lines
		_rod(Vector3(w * (0.3 - 0.5 * i), h + 1.6, -8), 1.2, 2.4, WOOD.darkened(0.2), &"", false)
	_bench(Vector3(-6, 0, 13.6), 0, [SIT])
	for x: float in [-15.0, 0.0, 15.0]:
		_tree(Vector3(x + 3, 0, 17.5), rng.randf_range(5.0, 6.5))
	if rng.randf() < 0.7:
		_two(Vector3(4, 0, 13))
	_parked(Vector3(12, 0, 13.4), 90.0)

## The Velvet: a bar and a dance floor open to the street, with a small stage.
func _club() -> void:
	var plum := Color(0.2, 0.09, 0.2, BLANK)
	_wall(Vector3(0, 6, -13), Vector3(40, 12, 16), plum)
	_wall(Vector3(14, 6, 1), Vector3(12, 12, 12), plum)
	_open_hall(-5.5, 26.0, -5.0, 7.0, 4.2, Color(0.22, 0.1, 0.22), Color(0.13, 0.08, 0.15))
	_deco(Vector3(-5.5, 5.4, 7.6), Vector3(15, 2.0, 0.3), Color(0.1, 0.05, 0.1))
	_sign("THE VELVET", Vector3(-5.5, 5.4, 7.8), 1.5, Color(1.0, 0.35, 0.7))
	_sign("DANCE  *  DRINKS  *  FROM NOON", Vector3(-5.5, 4.55, 7.8), 0.36, Color(0.6, 0.9, 1.0))
	for i in 6:   # the floor lights up in squares
		for j in 4:
			var glow := Color.from_hsv(fposmod(0.78 + 0.07 * ((i * 5 + j * 3) % 5), 1.0), 0.65, 0.75 if (i + j) % 2 == 0 else 0.4)
			_ground(Vector3(-11.0 + i * 1.7, 0, -0.9 + j * 1.7), Vector2(1.6, 1.6), glow, 0.07)
	# the stage at the back, two dancers and the one at the desk
	_box(Vector3(-6.8, 0.3, -3.8), Vector3(12, 0.6, 2.2), Color(0.3, 0.12, 0.28))
	_box(Vector3(-6.8, 1.1, -3.3), Vector3(2.2, 1.0, 0.7), DARK)
	for x: float in [-13.2, -0.4]:
		_box(Vector3(x, 1.5, -4.2), Vector3(0.9, 1.8, 0.8), Color(0.08, 0.08, 0.09))
	for x: float in [-11.0, -2.6]:
		_deco(Vector3(x, 2.4, -4.8), Vector3(0.12, 3.4, 0.08), Color(1.0, 0.3, 0.75))
		_deco(Vector3(x + 1.2, 2.4, -4.8), Vector3(0.12, 3.4, 0.08), Color(0.3, 0.8, 1.0))
	_spot(Vector3(-6.8, 0.6, -4.2), 0, ["work_table", "dancing_neutral"], &"street")
	_spot(Vector3(-10.4, 0.6, -3.6), 0, ["dancing_cool", "dancing_neutral"], &"street")
	_spot(Vector3(-3.2, 0.6, -3.6), 0, ["dancing_neutral", "dancing_cool"], &"street")
	for row: Array in [[-10.6, 0.8, 40, "dancing_silly"], [-8.8, 3.2, 200, "dancing_cool"], [-7.4, 1.0, 300, "dancing_neutral"], [-4.6, 2.9, 120, "dancing_cool"]]:
		_spot(Vector3(row[0], 0, row[1]), row[2], [row[3], "dancing_neutral"])
	# the bar on the right
	_box(Vector3(3.6, 0.55, 1.0), Vector3(0.8, 1.1, 7.0), WOOD.darkened(0.25))
	_deco(Vector3(3.6, 1.12, 1.0), Vector3(0.95, 0.06, 7.2), Color(0.55, 0.2, 0.45))
	_deco(Vector3(6.9, 2.0, 1.0), Vector3(0.3, 1.6, 6.0), Color(0.16, 0.12, 0.2))
	for i in 14:
		_deco(Vector3(6.65, 1.75 + 0.6 * (i % 2), -1.7 + i * 0.4), Vector3(0.1, 0.3, 0.1), Color.from_hsv(fposmod(i * 0.21, 1.0), 0.6, 0.8))
	_spot(Vector3(5.0, 0, 0.6), 270, ["work_table", "gestic_talk_relaxed_01"], &"chef")
	_spot(Vector3(2.5, 0, 3.0), 90, ["drink_idle", "drink_drinking"], &"street", {hold = &"cup"})
	_spot(Vector3(2.5, 0, -1.2), 90, ["idle_waiting_01", "cell_phone_textmessage"])
	# the door, such as it is
	_spot(Vector3(8.6, 0, 9.4), 0, ["idle_neutral_01", "idle_look_around_01"], &"police")
	for x: float in [6.6, 10.6]:
		_rod(Vector3(x, 0.5, 10.4), 0.05, 1.0, Color(0.8, 0.65, 0.3))
	_deco(Vector3(8.6, 0.85, 10.4), Vector3(4.0, 0.07, 0.07), Color(0.6, 0.1, 0.2))
	_two(Vector3(12, 0, 14))
	_parked(Vector3(-14, 0, 13.4), 90.0)

func _cinema() -> void:
	Rooms.lobby(self, Vector3(0, 7, -4), Vector3(42, 14, 30), Color(0.5, 0.2, 0.22, BLANK), 12.0, 7.0, 3.6, "buy something at the counter", "CINEMA FOYER")
	_use(Vector3(4.2, 0, 6.6), 180, "see the film ($12)", &"cinema", {near = 1.7})
	_deco(Vector3(0, 5.2, 13.2), Vector3(24, 1.8, 4.0), Color(0.9, 0.85, 0.7))
	_deco(Vector3(0, 9.6, 11.6), Vector3(3.2, 9, 1.0), Color(0.75, 0.12, 0.14))
	_sign("ROXY", Vector3(0, 11.5, 12.2), 1.6, Color(1, 0.9, 0.5))
	_sign("TONIGHT:  THE DOOR", Vector3(0, 5.2, 15.25), 0.9, Color(0.15, 0.1, 0.1))
	for i in 4:
		_deco(Vector3(-16.5 + (i if i < 2 else i + 7) * 3.0, 2.2, 11.15), Vector3(2.0, 2.8, 0.1), [Color(0.2, 0.3, 0.5), Color(0.6, 0.3, 0.1), Color(0.15, 0.4, 0.35), Color(0.45, 0.15, 0.4)][i])
	for i in 4:
		_spot(Vector3(4 + i * 1.1, 0, 13.0), 270, [["idle_waiting_01"], ["cell_phone_textmessage"], ["idle_nervous_01", "idle_waiting_01"], ["idle_neutral_01"]][i])
	_two(Vector3(-8, 0, 17))

func _market() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), Color(0.5, 0.46, 0.4), 0.05)
	_wall(Vector3(0, 4, -17), Vector3(42, 8, 9), _tint(_pick(BRICKS), SHOPFRONT))
	_sign("MARKET HALL", Vector3(0, 6.2, -12.4), 1.2, Color(1, 0.95, 0.8))
	for i in 8:
		var p := Vector3(-15.0 + (i % 4) * 10.0, 0, -4.0 + (i / 4) * 11.0)
		var c: Color = [RED, Color(0.15, 0.4, 0.6), Color(0.85, 0.65, 0.15), Color(0.2, 0.5, 0.3)][(i + i / 4) % 4]
		_box(p + Vector3(0, 0.45, 0), Vector3(4.2, 0.9, 1.4), WOOD)
		for j in 4:
			_deco(p + Vector3(-1.5 + j, 0.98, 0), Vector3(0.85, 0.16, 1.1), [Color(0.8, 0.2, 0.1), Color(0.95, 0.65, 0.1), Color(0.4, 0.65, 0.2), Color(0.5, 0.2, 0.4)][(i + j) % 4])
		for x: float in [-2.1, 2.1]:
			_rod(p + Vector3(x, 1.25, 0.9), 0.04, 2.5, STEEL, &"", false)
			_rod(p + Vector3(x, 1.35, -0.9), 0.04, 2.7, STEEL, &"", false)
		_deco(p + Vector3(0, 2.6, 0), Vector3(4.8, 0.08, 2.6), c)
		if i % 2 == 0:
			_spot(p + Vector3(0, 0, -1.4), 0, ["work_table", "gestic_talk_relaxed_01"], &"chef" if i == 0 else &"street")
			_spot(p + Vector3(0.6, 0, 1.6), 180, ["gestic_talk_neutral_02", "idle_waiting_01"])
	_two(Vector3(-1, 0, 13))

func _parking() -> void:
	_ground(Vector3(0, 0, 0), Vector2(43, 43), Color(0.2, 0.2, 0.22), 0.05)
	for row in 3:
		var z := -15.0 + row * 14.0
		for i in 13:
			_ground(Vector3(-18 + i * 3.0, 0, z), Vector2(0.12, 5.0), WHITE, 0.06)
			if i < 12 and rng.randf() < 0.42:
				_parked(Vector3(-16.5 + i * 3.0, 0, z), 0.0 if rng.randf() < 0.5 else 180.0)
	_box(Vector3(19.5, 1.3, 19), Vector3(2.2, 2.6, 2.2), Color(0.85, 0.8, 0.3))
	_use(Vector3(17.5, 0, 19), 90, "help the attendant sort the tickets", &"act", {clip = "documents_check", secs = 8.0, hold = &"note", wage = 4, note = "Four dollars, and a boiled sweet"})
	_rod(Vector3(-20, 2.6, 20.5), 0.08, 5.2, STEEL)
	_deco(Vector3(-20, 5.4, 20.5), Vector3(1.6, 1.6, 0.14), Color(0.1, 0.25, 0.65))
	_sign("P", Vector3(-20, 5.4, 20.6), 1.3)
	_alone(Vector3(15, 0, 6), 100)

func _fuel() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), Color(0.34, 0.34, 0.35), 0.05)
	_wall(Vector3(0, 2.4, -14), Vector3(24, 4.8, 12), Color(0.85, 0.84, 0.8, SHOPFRONT))
	_deco(Vector3(0, 4.4, -7.9), Vector3(24.2, 0.9, 0.3), RED)
	_sign("SHOP  24h", Vector3(0, 4.4, -7.7), 0.7)
	_box(Vector3(0, 5.6, 5), Vector3(26, 0.8, 13), WHITE, false)
	_deco(Vector3(0, 5.6, 5), Vector3(26.2, 0.35, 13.2), RED)
	for x: float in [-9.0, 9.0]:
		_box(Vector3(x, 2.6, 5), Vector3(0.6, 5.2, 0.6), WHITE)
		_box(Vector3(x, 0.12, 5), Vector3(1.6, 0.24, 7), Color(0.6, 0.6, 0.58), false)
		for z: float in [3.0, 7.0]:
			_box(Vector3(x, 1.0, z), Vector3(0.8, 1.8, 0.6), RED)
			_deco(Vector3(x, 1.35, z), Vector3(0.84, 0.5, 0.4), DARK)
			_use(Vector3(x - 1.0, 0, z), 90, "fill up the car ($8)", &"fuel", {near = 1.6})
	_rod(Vector3(18, 3.6, 18), 0.15, 7.2, STEEL)
	_deco(Vector3(18, 7.4, 18), Vector3(3.2, 2.6, 0.3), RED)
	_sign("FUEL", Vector3(18, 7.4, 18.2), 1.2)
	_parked(Vector3(-6.2, 0, 5), 0.0)
	_parked(Vector3(11.8, 0, 5), 0.0)
	_spot(Vector3(-7.5, 0, 6.6), 300, ["idle_waiting_01", "idle_look_around_01"])
	_spot(Vector3(4, 0, -6.6), 0, ["drink_idle", "drink_drinking"], &"delivery", {hold = &"cup"})

func _fire_station() -> void:
	var c := Color(0.62, 0.2, 0.17, GRID)
	_wall(Vector3(0, 5.5, -5), Vector3(40, 11, 26), c)
	_wall(Vector3(15, 11, -10), Vector3(6, 22, 6), Color(0.62, 0.2, 0.17, BLANK))
	for i in 3:
		_deco(Vector3(-12 + i * 8.5, 2.3, 8.1), Vector3(6.4, 4.6, 0.2), Color(0.85, 0.84, 0.8))
		for j in 3:
			_deco(Vector3(-12 + i * 8.5, 1.2 + j * 1.2, 8.22), Vector3(6.0, 0.08, 0.06), STEEL)
	_sign("FIRE STATION", Vector3(-3.5, 6.0, 8.15), 1.2, Color(1, 0.95, 0.85))
	_parked(Vector3(-12, 0, 14), 0.0, &"truck")
	_two(Vector3(-2, 0, 12.5), &"builder")
	_use(Vector3(-9.8, 0, 13), 270, "help wash the fire engine", &"act", {clip = "work_mid", secs = 9.0, wage = 5, stat = &"body", gain = 3, note = "It shines. They let him sound the horn", sfx = &"car_horn"})
	_spot(Vector3(5, 0, 11.5), 0, ["drink_idle", "drink_drinking"], &"builder", {hold = &"cup"})

func _records() -> void:
	var c := Color(0.55, 0.52, 0.47, GRID)
	Rooms.lobby(self, Vector3(0, 8, -5), Vector3(40, 16, 28), c, 14.0, 7.0, 3.6, "ask at the desk", "RECORDS OFFICE")
	_roof_edge(Vector3(0, 16, -5), Vector2(40, 28), c.darkened(0.25))
	for i in 4:
		_rod(Vector3(-6 + i * 4, 3, 11), 0.4, 6, c.lightened(0.2))
	_deco(Vector3(0, 6.3, 10.4), Vector3(15, 0.8, 3.2), c.lightened(0.1))
	_sign("RECORDS OFFICE", Vector3(0, 6.35, 12.1), 0.7, Color(0.15, 0.12, 0.1))
	_bench(Vector3(11, 0, 13), 0, [SIT_WAIT, SIT_WAIT])
	_spot(Vector3(-9, 0, 13), 0, ["documents_check", "idle_nervous_01"], &"business", {hold = &"note"})
	for x: float in [-17.0, 17.0]:
		_tree(Vector3(x, 0, 16), 6.0)

# --- old town and homes ---------------------------------------------------------------------------

func _terrace() -> void:
	var n := rng.randi_range(4, 6)
	var w := 42.0 / n
	var roof: Color = _pick(SHINGLE)
	for i in n:
		var x := -21.0 + w * (i + 0.5)
		var h := 6.4 + rng.randi_range(0, 2) * 1.4
		var c := _tint(_pick(BRICKS if district == OLD_TOWN else PASTEL), COTTAGE)
		_wall(Vector3(x, h * 0.5, 2), Vector3(w - 0.05, h, 13), c)
		_roof(Vector3(x, h + 1.6, 2), Vector3(w - 0.05, 3.2, 14), roof.darkened(rng.randf() * 0.2), &"x")
		_deco(Vector3(x + w * 0.32, h + 3.2, -1), Vector3(0.7, 2.2, 0.7), BRICKS[2])
		_door(Vector3(x - w * 0.22, 0, 8.55), _pick([Color(0.5, 0.1, 0.1), Color(0.1, 0.25, 0.4), Color(0.12, 0.32, 0.2), DARK, Color(0.75, 0.6, 0.2)]), 1.0)
		_box(Vector3(x - w * 0.22, 0.12, 9.3), Vector3(1.6, 0.24, 1.0), Color(0.6, 0.58, 0.54), false)
		_hedge(Vector3(x - w * 0.02, 0, 13.4), Vector3(x + w * 0.46, 0, 13.4), 0.9)
		_ground(Vector3(x + w * 0.2, 0, 11.2), Vector2(w * 0.52, 4.0), GRASS, 0.04)
		if rng.randf() < 0.3:
			_spot(Vector3(x - w * 0.22, 0, 11.2), rng.randf_range(-30, 30), ["drink_idle", "idle_look_around_01"], &"street", {hold = &"cup"})
	_ground(Vector3(0, 0, -13), Vector2(43, 15), GRASS, 0.04)
	for i in 3:
		_tree(Vector3(-14.0 + i * 14 + rng.randf_range(-3, 3), 0, -14), rng.randf_range(5.0, 7.0))
	_two(Vector3(rng.randf_range(-15, 13), 0, 16.8))
	_tree(Vector3(18.5, 0, 18.5), 5.5)

func _house() -> void:
	_home(_tint(_pick(PASTEL), COTTAGE), lot == Vector4i(-1, -2, 1, 1))

func _yellow_house() -> void:
	_home(Color(0.93, 0.78, 0.3, COTTAGE), false)

func _home(c: Color, big: bool) -> void:
	var w := 17.0 if big else rng.randf_range(12.0, 15.5)
	var d := rng.randf_range(10.0, 12.0)
	var h := 6.2 if big or rng.randf() < 0.6 else 3.4
	var x := -street * 3.0
	var roof: Color = _pick(SHINGLE)
	_wall(Vector3(x, h * 0.5, -4), Vector3(w, h, d), c)
	_roof(Vector3(x, h + 1.7, -4), Vector3(w + 1.0, 3.4, d + 1.2), roof, &"x")
	_deco(Vector3(x + w * 0.3, h + 3.0, -6), Vector3(0.8, 2.8, 0.8), BRICKS[0])
	var front := -4 + d * 0.5
	# a porch with steps
	_box(Vector3(x, 0.1, front + 1.4), Vector3(6, 0.2, 2.8), WOOD.lightened(0.25), false)
	for s: float in [-2.8, 2.8]:
		_rod(Vector3(x + s, 1.4, front + 2.6), 0.08, 2.6, WHITE)
	_deco(Vector3(x, 2.75, front + 1.4), Vector3(6.4, 0.16, 3.2), roof)
	_use(Vector3(x, 0, front + 0.8), 180, "knock", &"knock", {near = 1.4, quiet = true})
	_deco(Vector3(x, 1.1, front + 0.05), Vector3(1.1, 2.2, 0.12), _pick([Color(0.5, 0.1, 0.1), Color(0.1, 0.25, 0.4), Color(0.12, 0.32, 0.2), WHITE]))
	# garage and drive on the street side
	var g := x + street * (w * 0.5 + 3.2)
	_wall(Vector3(g, 1.5, -5), Vector3(5.6, 3.0, 7.5), Color(c.r, c.g, c.b, BLANK))
	_deco(Vector3(g, 1.2, -1.2), Vector3(4.2, 2.4, 0.12), WHITE.darkened(0.1))
	_ground(Vector3(g, 0, 10.4), Vector2(4.4, 23), Color(0.42, 0.42, 0.42), 0.045)
	_ground(Vector3(x, 0, 12.2), Vector2(1.5, 19.6), PATH, 0.05)
	if rng.randf() < 0.75:
		_parked(Vector3(g, 0, 4 + rng.randf() * 4), 0.0 if rng.randf() < 0.6 else 180.0)
	# garden
	_hedge(Vector3(x - street * 1.4, 0, 21.4), Vector3(-street * 21.6, 0, 21.4))
	_hedge(Vector3(x + street * 1.4, 0, 21.4), Vector3(g - street * 2.8, 0, 21.4))
	_hedge(Vector3(-street * 21.6, 0, 21.4), Vector3(-street * 21.6, 0, -21.6), 1.4)
	for i in rng.randi_range(3, 5):
		var p := Vector3(rng.randf_range(-19, 19), 0, rng.randf_range(-20, -12)) if i < 3 else Vector3(-street * rng.randf_range(12, 18), 0, rng.randf_range(8, 18))
		_tree(p, rng.randf_range(4.0, 7.5), rng.randi() % 3)
	match rng.randi() % 4:
		0:   # a pool
			_ground(Vector3(-street * 13, 0, -15), Vector2(9, 5.6), WHITE, 0.07)
			_ground(Vector3(-street * 13, 0, -15), Vector2(8, 4.6), Color(0.2, 0.55, 0.68), 0.09)
			_use(Vector3(-street * 13, 0, -11.9), 180, "cool down at the pool", &"act", {clip = "crouch_idle", secs = 6.0, calm = 1.0, heal = 8, note = "Nobody saw him"})
		1:   # a swing
			for s: float in [-1.6, 1.6]:
				_rod(Vector3(-street * 14 + s, 1.2, 4), 0.05, 2.4, RED)
			_rod(Vector3(-street * 14, 2.4, 4), 0.05, 3.4, RED, &"x", false)
			_swing_seat(Vector3(-street * 14, 2.4, 4))
		2:   # a vegetable patch and somebody in it
			for i in 3:
				_box(Vector3(-street * (11 + i * 2.6), 0.12, 6), Vector3(1.8, 0.24, 5), WOOD.darkened(0.3), false)
				_deco(Vector3(-street * (11 + i * 2.6), 0.32, 6), Vector3(1.4, 0.2, 4.6), LEAF)
			_spot(Vector3(-street * 12.3, 0, 9.4), 180, ["crouch_idle", "work_mid"], &"gardener")
			_use(Vector3(-street * 14.9, 0, 9.4), 180, "help in the garden", &"act", {clip = "crouch_idle", secs = 7.0, calm = 1.5, heal = 10, note = "He gets a carrot for it"})
	if rng.randf() < 0.5:
		_alone(Vector3(x + 1.6, 0.0, front + 4.6), rng.randf_range(-40, 40))

func _garden() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), GRASS, 0.05)
	_ground(Vector3.ZERO, Vector2(43, 2.6), PATH, 0.06)
	_ground(Vector3.ZERO, Vector2(2.6, 43), PATH, 0.065)
	for i in 14:
		var p := Vector3(rng.randf_range(4, 19) * (1 if i % 2 == 0 else -1), 0, rng.randf_range(4, 19) * (1 if i % 4 < 2 else -1))
		_tree(p, rng.randf_range(5.0, 8.5), rng.randi() % 3)
	_rod(Vector3(0, 1.2, 0), 0.7, 2.4, Color(0.6, 0.58, 0.54))
	_ball(Vector3(0, 2.9, 0), Vector3(1.1, 1.3, 1.1), Color(0.6, 0.58, 0.54))
	_use(Vector3(0, 0, 1.8), 180, "read what's on the statue", &"act", {clip = "idle_look_around_01", secs = 5.0, calm = 0.5, note = "'To whoever it was'"})
	_bench(Vector3(3, 0, 6), 270, [SIT, SIT])
	_bench(Vector3(-3, 0, -8), 90, [SIT])
	_bench(Vector3(-3, 0, 10), 90, [["sit_chair_idle_relaxed_01"]])
	_two(Vector3(-1, 0, 16))

func _playground() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), GRASS, 0.05)
	_ground(Vector3(0, 0, 0), Vector2(26, 24), Color(0.72, 0.6, 0.4), 0.07)
	# climbing tower with a slide
	for x: float in [-6.0, -3.6]:
		for z: float in [-3.2, -0.8]:
			_rod(Vector3(x, 1.7, z), 0.08, 3.4, RED)
	_box(Vector3(-4.8, 1.6, -2), Vector3(2.6, 0.12, 2.6), Color(0.9, 0.7, 0.1))
	_roof(Vector3(-4.8, 3.9, -2), Vector3(3.0, 1.2, 3.0), Color(0.15, 0.35, 0.65))
	for i in 6:   # the ladder
		_rod(Vector3(-6.25, 0.25 + i * 0.27, -2), 0.03, 0.8, RED, &"z", false)
	for z: float in [-2.4, -1.6]:
		_rod(Vector3(-6.25, 0.9, z), 0.035, 1.8, RED, &"", false)
	for i in 26:
		_deco(Vector3(-3.4 + i * 0.125, 1.58 - i * 0.055, -2), Vector3(0.13, 0.1, 0.8), Color(0.9, 0.7, 0.1))
	for s: float in [-0.42, 0.42]:
		for i in 13:
			_deco(Vector3(-3.35 + i * 0.25, 1.68 - i * 0.11, -2 + s), Vector3(0.26, 0.2, 0.05), Color(0.8, 0.5, 0.1))
	for s: float in [3.0, 8.0]:
		_rod(Vector3(s, 1.3, 3), 0.07, 2.6, Color(0.15, 0.35, 0.65))
	_rod(Vector3(5.5, 2.6, 3), 0.06, 5.2, Color(0.15, 0.35, 0.65), &"x", false)
	for s: float in [4.4, 6.6]:
		_swing_seat(Vector3(s, 2.6, 3))
	_use(Vector3(-6.7, 0, -2), 90, "go down the slide", &"path", {near = 1.7, calm = 1.0, note = "Again?",
		path = [Vector3(-6.7, 0, -2), Vector3(-6.45, 1.7, -2), Vector3(-3.6, 1.66, -2), Vector3(-3.2, 1.08, -2), Vector3(-0.4, -0.22, -2), Vector3(0.6, 0, -2)],
		times = [1.5, 1.3, 0.7, 0.8, 0.9], clips = ["walk_neutral_01", "walk_neutral_01", "sit_chair_idle_relaxed_01", "sit_chair_idle_relaxed_01", "idle_neutral_01"]})
	_use(Vector3(3.7, 0, -6.2), 180, "sit on the see-saw", &"sit", {seat = Vector3(3.7, 0.02, -7), clips = SIT, near = 1.4})
	_box(Vector3(2, 0.45, -7), Vector3(4.2, 0.1, 0.35), RED, false)
	_box(Vector3(2, 0.2, -7), Vector3(0.4, 0.4, 0.4), STEEL, false)
	_bench(Vector3(0, 0, 14), 180, [SIT, ["sit_chair_idle_look_around"]])
	_bench(Vector3(-15, 0, 3), 90, [SIT])
	for p: Vector3 in [Vector3(-17, 0, 17), Vector3(17, 0, 17), Vector3(17, 0, -17), Vector3(-17, 0, -17), Vector3(0, 0, -18)]:
		_tree(p, 6.5, 0)
	_two(Vector3(8, 0, 14.5))

func _court() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), Color(0.3, 0.32, 0.33), 0.05)
	_ground(Vector3.ZERO, Vector2(30, 18), Color(0.2, 0.42, 0.36), 0.07)
	_ground(Vector3.ZERO, Vector2(0.15, 18), WHITE, 0.08)
	for s: float in [-1.0, 1.0]:
		_ground(Vector3(0, 0, s * 9), Vector2(30, 0.15), WHITE, 0.08)
		_ground(Vector3(s * 15, 0, 0), Vector2(0.15, 18), WHITE, 0.08)
		_ground(Vector3(s * 12, 0, 0), Vector2(6, 5), Color(0.5, 0.25, 0.18), 0.085)
		_rod(Vector3(s * 15.6, 1.7, 0), 0.1, 3.4, STEEL)
		_deco(Vector3(s * 15.0, 3.4, 0), Vector3(0.08, 1.1, 1.8), WHITE)
		_rod(Vector3(s * 14.6, 3.05, 0), 0.23, 0.04, Color(0.9, 0.4, 0.1), &"", false)
		for i in 8:
			_rod(Vector3(-17.5 + i * 5, 1.6, s * 13), 0.04, 3.2, STEEL)
		for y: float in [1.0, 2.1, 3.15]:
			_deco(Vector3(0, y, s * 13), Vector3(35, 0.05, 0.03), STEEL)
	_spot(Vector3(11, 0, 1), 90, ["idle_stretch_arms_01", "idle_shake_arms_01"], &"sport")
	_spot(Vector3(-4, 0, 4), 120, ["jumping_jack", "squat"], &"sport")
	_two(Vector3(2, 0, -5), &"sport")
	_bench(Vector3(0, 0, 10.6), 180, [SIT, SIT])

func _chapel() -> void:
	var c := Color(0.6, 0.57, 0.52, COTTAGE)
	_ground(Vector3.ZERO, Vector2(43, 43), GRASS.darkened(0.15), 0.05)
	_ground(Vector3(0, 0, 15), Vector2(3, 14), PATH, 0.06)
	_wall(Vector3(0, 4.5, -7), Vector3(13, 9, 22), c)
	_roof(Vector3(0, 12, -7), Vector3(14, 6, 23), Color(0.24, 0.26, 0.3), &"z")
	_wall(Vector3(0, 8, 6), Vector3(6.5, 16, 6), Color(0.6, 0.57, 0.52, BLANK))
	_cone(Vector3(0, 21, 6), Vector3(7.4, 10, 7.4), Color(0.24, 0.26, 0.3))
	_deco(Vector3(0, 27.2, 6), Vector3(0.15, 2.6, 0.15), DARK)
	_deco(Vector3(0, 27.6, 6), Vector3(1.2, 0.15, 0.15), DARK)
	_deco(Vector3(0, 1.7, 9.1), Vector3(2.4, 3.4, 0.2), WOOD.darkened(0.5))
	for i in 2:   # boarded up
		_deco(Vector3(0, 1.2 + i * 1.1, 9.25), Vector3(3.0, 0.3, 0.08), WOOD.lightened(0.1))
	_rod(Vector3(0, 11.5, 9.1), 1.1, 0.1, Color(0.35, 0.3, 0.45), &"z", false)
	for i in 10:
		_box(Vector3(-17.0 + (i % 3) * 3.4, 0.5, -14.0 + (i / 3) * 5.0), Vector3(0.8, 1.0, 0.18), Color(0.5, 0.5, 0.48))
	for p: Vector3 in [Vector3(-16, 0, 15), Vector3(16, 0, 15), Vector3(16, 0, -4), Vector3(16, 0, -16)]:
		_tree(p, 8.0, 2)
	_spot(Vector3(6, 0, 13), 160, ["idle_look_around_01", "idle_neutral_01"])
	_use(Vector3(-13.6, 0, -12.9), 180, "read the old gravestones", &"act", {clip = "crouch_idle", secs = 6.0, calm = 1.0, note = "'She laughed at everything', says one"})

func _cemetery() -> void:
	_ground(Vector3.ZERO, Vector2(43, 43), GRASS.darkened(0.25), 0.05)
	_ground(Vector3.ZERO, Vector2(3, 43), PATH.darkened(0.2), 0.06)
	for i in 40:
		var p := Vector3(3.6 + (i % 5) * 3.4, 0, -17.0 + (i / 10) * 7.6) * Vector3(1 if i % 10 < 5 else -1, 1, 1)
		var h := rng.randf_range(0.7, 1.4)
		_box(p + Vector3(0, h * 0.5, 0), Vector3(0.8, h, 0.2), Color(0.5, 0.5, 0.48).darkened(rng.randf() * 0.3))
		if rng.randf() < 0.3:
			_ball(p + Vector3(0, 0.15, 0.5), Vector3(0.5, 0.3, 0.4), _pick([Color(0.8, 0.2, 0.3), Color(0.9, 0.85, 0.8), Color(0.6, 0.35, 0.75)]))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 12.2, 0.6, 21.3), Vector3(18.5, 1.2, 0.4), Color(0.42, 0.4, 0.38))
		_box(Vector3(s * 2.6, 1.6, 21.3), Vector3(0.8, 3.2, 0.8), Color(0.42, 0.4, 0.38))
	_deco(Vector3(0, 3.5, 21.3), Vector3(6.2, 0.4, 0.3), DARK)
	for p: Vector3 in [Vector3(-19, 0, 17), Vector3(19, 0, 17), Vector3(-19, 0, -19), Vector3(19, 0, -19), Vector3(-2.8, 0, 6), Vector3(2.8, 0, -13)]:
		_tree(p, 8.5, 2)
	_bench(Vector3(-2.9, 0, 0), 90, [["sit_chair_gestic_thoughtful"]])
	_spot(Vector3(7.0, 0, -8.0), 180, ["idle_neutral_01", "idle_touch_face_01"])

# --- work -----------------------------------------------------------------------------------------

func _warehouse() -> void:
	var c := _tint(_pick([Color(0.5, 0.54, 0.56), Color(0.6, 0.45, 0.32), Color(0.35, 0.45, 0.5), Color(0.66, 0.64, 0.58)]), HALL)
	var h := rng.randf_range(8.0, 11.0)
	_wall(Vector3(0, h * 0.5, -6), Vector3(41, h, 28), c)
	if rng.randf() < 0.5:   # sawtooth roof
		for i in 4:
			_roof(Vector3(-15.4 + i * 10.25, h + 1.3, -6), Vector3(10.2, 2.6, 28), c.darkened(0.3), &"z")
	else:
		_roof(Vector3(0, h + 1.5, -6), Vector3(41.6, 3.0, 28.6), c.darkened(0.3), &"x")
	for i in 3:
		_deco(Vector3(-12 + i * 9, 2.2, 8.1), Vector3(5.2, 4.4, 0.2), STEEL.lightened(0.15 * (i % 2)))
		_box(Vector3(-12 + i * 9, 0.5, 9.2), Vector3(5.2, 1.0, 2.0), Color(0.5, 0.5, 0.48))
	_sign(_pick(TRADES), Vector3(0, h - 1.8, 8.15), 1.4, Color(0.96, 0.94, 0.88))
	_parked(Vector3(-3, 0, 14.4), 180.0, &"truck" if rng.randf() < 0.6 else &"van")
	_pallets(Vector3(13, 0, 13))
	_spot(Vector3(10.6, 0, 13), 90, ["work_mid", "work_table"], &"builder")
	_use(Vector3(11.7, 0, 11.3), 0, "help with the boxes", &"act", {clip = "work_mid", secs = 9.0, wage = 6, stat = &"body", gain = 3, note = "An honest hour's work"})
	_two(Vector3(-13, 0, 14), &"builder")

func _pallets(p: Vector3) -> void:
	for i in 5:
		var at_ := p + Vector3((i % 3) * 1.7, 0, (i / 3) * 1.6)
		var h := rng.randf_range(0.6, 1.6)
		_box(at_ + Vector3(0, h * 0.5 + 0.12, 0), Vector3(1.2, h, 1.1), WOOD.lightened(rng.randf() * 0.3))
		_deco(at_ + Vector3(0, 0.06, 0), Vector3(1.4, 0.12, 1.3), WOOD.darkened(0.2))

func _factory() -> void:
	var c := _tint(_pick(BRICKS), HALL)
	_wall(Vector3(-6, 6.5, -6), Vector3(29, 13, 28), c)
	for i in 3:
		_roof(Vector3(-15.6 + i * 9.6, 14.4, -6), Vector3(9.6, 2.8, 28), c.darkened(0.35), &"z")
	for i in 2:
		_rod(Vector3(13, 15, -14 + i * 8), 1.4, 30, c.darkened(0.1))
		_rod(Vector3(13, 28.6, -14 + i * 8), 1.46, 1.6, WHITE, &"", false)
	for i in 2:
		_rod(Vector3(14.5, 3.5, 3.5 + i * 8), 3.2, 7, Color(0.75, 0.76, 0.76))
		_deco(Vector3(11.2, 5, 3.5 + i * 8), Vector3(0.12, 4, 0.5), STEEL)
	_rod(Vector3(3, 9.4, 4), 0.35, 20, STEEL.lightened(0.2), &"x", false)
	_deco(Vector3(-6, 2.4, 8.1), Vector3(6, 4.8, 0.2), STEEL)
	_sign(_pick(TRADES), Vector3(-6, 10.6, 8.15), 1.6, Color(0.96, 0.94, 0.88))
	_parked(Vector3(-14, 0, 14), 90.0, &"van")
	_two(Vector3(-4, 0, 13), &"builder")
	_use(Vector3(-9.6, 0, 14), 270, "help unload the van", &"act", {clip = "work_table", secs = 9.0, wage = 6, stat = &"body", gain = 3, note = "An honest hour's work"})

func _yard() -> void:
	for i in 9:
		var p := Vector3(-14.0 + (i % 3) * 13.6, 1.3, -15.0 + (i / 3) * 8.0)
		for k in rng.randi_range(0, 3):
			var c: Color = _pick(BOXES)
			_box(p + Vector3(0, k * 2.6, 0), Vector3(12.2, 2.6, 2.5), c.darkened(rng.randf() * 0.2))
			for j in 7:
				_deco(p + Vector3(-5.4 + j * 1.8, k * 2.6, 1.27), Vector3(0.12, 2.3, 0.05), c.darkened(0.35))
	# a gantry crane over the stacks
	for x: float in [-20.5, 20.5]:
		for z: float in [-10.0, -2.0]:
			_box(Vector3(x, 6, z), Vector3(0.7, 12, 0.7), Color(0.9, 0.68, 0.1))
	_deco(Vector3(0, 12.3, -10), Vector3(43, 0.9, 0.8), Color(0.9, 0.68, 0.1))
	_deco(Vector3(0, 12.3, -2), Vector3(43, 0.9, 0.8), Color(0.9, 0.68, 0.1))
	_deco(Vector3(rng.randf_range(-12, 12), 11.4, -6), Vector3(2.6, 1.6, 9), STEEL)
	for i in 9:
		if i != 4:
			_box(Vector3(-20 + i * 5, 0.9, 21), Vector3(4.8, 1.8, 0.08), STEEL.lightened(0.15))
	_parked(Vector3(-8, 0, 13), 90.0, &"truck")
	_parked(Vector3(8, 0, 14), 90.0, &"pickup")
	_two(Vector3(1, 0, 11), &"builder")
	_use(Vector3(-2, 0, 13), 0, "count the containers for them", &"act", {clip = "documents_check", secs = 8.0, hold = &"note", wage = 5, note = "Seventeen. Or eighteen"})
	_spot(Vector3(14, 0, 9.6), 180, ["documents_check", "documents_note"], &"builder", {hold = &"note"})
