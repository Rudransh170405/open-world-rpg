class_name PastimePlaces
extends RefCounted
## Where in the city something can be done, and what: worked out once from the same plans the city
## is built from (Venues, CityLots), so every park, café, shop, bench and bus stop has it.
## An entry: {pos, yaw, text, do, near} and what that pastime needs (Pastimes explains them).

const MENUS := "res://data/city/menus.txt"
const CELL := 32.0

static var _grid := {}
static var _menus := {}
static var clubs: Array[Vector3] = []

## Everything within `r` metres of p (r up to CELL).
static func near(p: Vector3, r: float) -> Array[Dictionary]:
	if _grid.is_empty():
		_build()
	var out: Array[Dictionary] = []
	var c := _cell(p)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for e: Dictionary in _grid.get(c + Vector2i(x, z), []):
				if e.pos.distance_to(p) < r:
					out.append(e)
	return out

static func all() -> Array[Dictionary]:
	if _grid.is_empty():
		_build()
	var out: Array[Dictionary] = []
	for a: Array in _grid.values():
		out.append_array(a)
	return out

## NAME -> {told, things: [{what, price, how, fx}]}
static func menus() -> Dictionary:
	if _menus.is_empty():
		var at := ""
		for l in FileAccess.get_file_as_string(MENUS).split("\n"):
			var s := l.strip_edges()
			if s == "" or s.begins_with("#"):
				continue
			var w := Array(s.trim_prefix("- ").split("|")).map(func(t: String) -> String: return t.strip_edges())
			if s.begins_with("- "):
				_menus[at].things.append({what = w[0], price = int(w[1]), how = StringName(w[2]), fx = w[3] if w.size() > 3 else ""})
			else:
				at = w[0]
				_menus[at] = {told = w[1], things = []}
	return _menus

static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

static func _put(e: Dictionary) -> void:
	var c := _cell(e.pos)
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append(e)

static func _add(v: Venues, p: Vector3, deg: float, text: String, what: StringName, more := {}) -> void:
	var e := {pos = v.at(p), yaw = v.yaw(deg), text = text, do = what, near = 1.8}
	for k: String in more:
		var x: Variant = more[k]
		e[k] = v.at(x) if x is Vector3 else (x.map(func(q: Vector3) -> Vector3: return v.at(q)) if x is Array and not x.is_empty() and x[0] is Vector3 else x)
	_put(e)

static func _build() -> void:
	for v in CityLots.everywhere():
		for s: Dictionary in v.seats:
			var f := Vector3.FORWARD.rotated(Vector3.UP, s.yaw)
			_put({pos = s.pos + f * 0.55, seat = s.pos, yaw = s.yaw, text = "sit down", do = &"sit", near = 1.3, quiet = true, clips = Venues.SIT})
		for l: Dictionary in v.labels:
			if menus().has(l.text) and v.kind in [&"shops", &"flats"]:
				var out := Vector3.FORWARD.rotated(Vector3.UP, l.yaw)
				_put({pos = Vector3(l.pos.x, 0, l.pos.z) + out * 1.1, yaw = l.yaw + PI, text = "%s: look inside" % String(l.text).capitalize(), do = &"order", menu = l.text, near = 2.6})
		for b: Dictionary in v.stops:
			_put({pos = b.pos, yaw = b.yaw, text = "wait for the bus", do = &"ride", near = 1.7})
		match v.kind:
			&"park": _park(v)
			&"cafe": _cafe(v)
			&"hospital": _add(v, Vector3(-9.7, 0, 6.6), 180, "ask the nurse for help", &"order", {menu = "HOSPITAL"})
			&"school":
				_hoop(v, Vector3(18.8, 3.0, 14), Vector3(14.4, 0, 14), 90)
				_add(v, Vector3(-6.9, 0, 2.6), 180, "sit in on the lesson", &"sit", {seat = Vector3(-7.6, 0, 2.6), clips = Venues.SIT_TABLE, stat = &"spirit"})
			&"court":
				for s: float in [-1.0, 1.0]:
					_hoop(v, Vector3(s * 14.6, 3.05, 0), Vector3(s * 10.2, 0, 0), 90 * s)
			&"club": _club(v)
			&"plaza":
				_coin(v, 6.2)
				_add(v, Vector3(-10.7, 0, 15.9), 180, "buy an ice cream", &"order", {menu = "ICE CREAM"})
			&"market": _market(v)
			&"fuel": _add(v, Vector3(2, 0, -7.0), 180, "the night shop: look inside", &"order", {menu = "SHOP 24H"})
			&"cinema": _add(v, Vector3(0, 0, 12.4), 180, "go to the pictures ($12)", &"cinema", {near = 2.6})
			&"hotel": _add(v, Vector3(0, 0, 16.9), 180, "take a room ($60)", &"hotel", {near = 2.4})
			&"library": _add(v, Vector3(-1.2, 0, 10.4), 180, "borrow a book and read", &"act", {clip = "newspaper_hand_idle", secs = 9.0, hold = &"paper", turn = PI, calm = 2.0, stat = &"spirit", gain = 6, note = "An hour goes by"})
			&"chapel": _add(v, Vector3(0, 0, 10.2), 180, "light a candle", &"act", {clip = "crouch_idle", secs = 6.0, prop = &"candle", calm = 3.0, note = "For somebody"})
			&"cemetery":
				for x: float in [3.6, -10.4]:
					_add(v, Vector3(x, 0, -0.6), 180, "stand here a while", &"act", {clip = "idle_neutral_01", secs = 7.0, calm = 2.0, note = "You read the name out"})

static func _hoop(v: Venues, ring: Vector3, stand: Vector3, deg: float) -> void:
	_add(v, stand, deg, "throw a few hoops", &"hoop", {ring = ring, near = 2.6, stat = &"body"})

static func _coin(v: Venues, r: float) -> void:
	for a in 4:
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, a * PI * 0.5 + PI * 0.25)
		_add(v, d * r, rad_to_deg(atan2(-d.x, -d.z)), "throw a coin in ($1)", &"act", {clip = "wave_01", secs = 2.6, price = 1, calm = 1.0, prop = &"coin", near = 1.6, note = "You don't tell anybody what you wished for"})

static func _club(v: Venues) -> void:
	clubs.append(v.at(Vector3(-5.5, 0, 1)))
	_add(v, Vector3(-5.8, 0.07, 0.0), 180, "dance", &"flow", {clips = Pastimes.DANCES, near = 3.4, look = &"dance", calm = 1.0})
	_add(v, Vector3(2.7, 0, 0.9), 90, "order a drink", &"order", {menu = "BAR", near = 1.6})

static func _market(v: Venues) -> void:
	for i in 8:
		var p := Vector3(-15.0 + (i % 4) * 10.0, 0, -4.0 + (i / 4) * 11.0)
		var m: String = ["FRUIT STALL", "ODDS AND ENDS", "HOT FOOD STALL", "CHEESE STALL"][(i + i / 4) % 4]
		_add(v, p + Vector3(-0.7, 0, 1.4), 180, "%s: have a look" % m.capitalize(), &"order", {menu = m})

static func _cafe(v: Venues) -> void:
	_add(v, Vector3(-1.6, 0, -1.5), 180, "order something", &"order", {menu = "CAFE", near = 2.4,
		way = [Vector3(-1.7, 0, 1.6), Vector3(-1.7, 0, 14.0), Vector3(-0.9, 0, 14.35)], table_seat = Vector3(-0.85, 0, 15), plate = Vector3(-0.27, 0.745, 15), table_yaw = v.yaw(90)})

static func _park(v: Venues) -> void:
	_coin(v, 4.6)
	var o := Vector3(26, 0, 27)
	_add(v, o + Vector3(-8, 0.08, -6.0), 0, "do pull-ups", &"reps", {clip = "pullup", secs = 1.9, bar = o + Vector3(-8, 2.27, -6.0), stat = &"body", unit = "pull-up"})
	_add(v, o + Vector3(-2, 0.08, -6), 0, "do dips", &"reps", {clip = "", secs = 1.5, dips = o + Vector3(-2, 1.17, -6), stat = &"body", unit = "dip", near = 1.4})
	_add(v, o + Vector3(4, 0.08, -8.2), 0, "do push-ups", &"reps", {clip = "pushup", secs = 1.5, stat = &"body", unit = "push-up"})
	_add(v, o + Vector3(7.4, 0.08, -8.2), 0, "do squats", &"reps", {clip = "squat", secs = 1.8, stat = &"body", unit = "squat"})
	_add(v, o + Vector3(10.8, 0.08, -8.2), 0, "do jumping jacks", &"reps", {clip = "jumping_jack", secs = 0.0, stat = &"body", unit = "jumping jack"})
	_add(v, o + Vector3(8, 0.08, 1.6), 0, "lift the barbell", &"reps", {clip = "squat", secs = 2.4, barbell = true, stat = &"fury", unit = "lift", gain = 2})
	_add(v, o + Vector3(11.6, 0.08, 3), 90, "curl the dumb-bells", &"reps", {clip = "", secs = 1.4, curls = true, stat = &"fury", unit = "curl"})
	_add(v, o + Vector3(-8.3, 0.08, 4.85), 180, "hit the bag", &"flow", {clips = ["avatar/Boxing"], hit = true, stat = &"fury", near = 1.6})
	_add(v, Vector3(-16.5, 0, 22), 0, "join the tai chi", &"flow", {clips = ["mocap/TaiChi_Open", "mocap/TaiChi_Push", "mocap/TaiChi_Close"], stat = &"spirit", calm = 1.0, near = 3.0})
	_add(v, Vector3(-17.4, 0, -22), 0, "join the dancers", &"flow", {clips = Pastimes.DANCES, look = &"dance", near = 3.4, calm = 1.0})
