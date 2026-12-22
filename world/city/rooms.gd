class_name Rooms
extends RefCounted
## Ground-floor rooms he can walk into straight from the pavement: shops, lobbies, the library, the
## foyer of the cinema, the police desk. A room is cut out of the front of a building: the building
## becomes a top, a back and two sides (cut), the room gets its own floor, walls and furniture
## (baked with the rest), and what can be done in it is written down in Venues.uses.

const HIGH := 3.2                ## m, the ceiling of a shop
const DOOR := 1.7                ## m, the width of the way in
const TABLES := ["BAKERY", "NOODLES", "PIZZA", "TEA HOUSE", "FISH & CHIPS", "KEBAB", "SWEETS", "WINE"]   ## a table to eat at

## The wall `centre`/`size` of lot `v` with a room behind its front: `rx` the middle of the room
## (x), `rw` wide, `rd` deep, `h` high; the way in is `door` m right of the middle.
static func cut(v: Venues, centre: Vector3, size: Vector3, color: Color, rx: float, rw: float, rd: float, h: float, door: float, inside: Color) -> void:
	var front := centre.z + size.z * 0.5
	var left := centre.x - size.x * 0.5
	var right := centre.x + size.x * 0.5
	var top := centre.y + size.y * 0.5
	v._wall(Vector3(centre.x, (h + top) * 0.5, centre.z), Vector3(size.x, top - h, size.z), color)
	v._wall(Vector3(centre.x, h * 0.5, centre.z - rd * 0.5), Vector3(size.x, h, size.z - rd), color)
	v._wall(Vector3((left + rx - rw * 0.5) * 0.5, h * 0.5, front - rd * 0.5), Vector3(rx - rw * 0.5 - left, h, rd), color)
	v._wall(Vector3((right + rx + rw * 0.5) * 0.5, h * 0.5, front - rd * 0.5), Vector3(right - rx - rw * 0.5, h, rd), color)
	# the inside: floor, ceiling, three walls
	var mid := front - rd * 0.5
	v._ground(Vector3(rx, 0, mid), Vector2(rw, rd), inside.darkened(0.45), 0.06)
	v._box(Vector3(rx, h - 0.03, mid), Vector3(rw, 0.05, rd), inside.lightened(0.3), false)
	v._box(Vector3(rx, h * 0.5, front - rd + 0.03), Vector3(rw, h, 0.05), inside, false)
	for s: float in [-1.0, 1.0]:
		v._box(Vector3(rx + s * (rw * 0.5 - 0.03), h * 0.5, mid), Vector3(0.05, h, rd), inside.darkened(0.08), false)
	# the shop window: sills with thin posts, and the way in between them
	var a := rx - rw * 0.5
	var b := rx + rw * 0.5
	var d0 := rx + door - DOOR * 0.5
	var d1 := rx + door + DOOR * 0.5
	var frame := color.darkened(0.5)
	frame.a = 1.0
	for w: Array in [[a, d0], [d1, b]]:
		var long: float = w[1] - w[0]
		if long < 0.15:
			continue
		v._box(Vector3((w[0] + w[1]) * 0.5, 0.28, front - 0.12), Vector3(long, 0.56, 0.22), frame)
		var n := maxi(1, int(long / 2.2))
		for i in n + 1:
			v._box(Vector3(w[0] + 0.04 + (long - 0.08) * i / n, h * 0.5, front - 0.12), Vector3(0.08, h, 0.1), frame, i == 0 or i == n)
	v._box(Vector3(rx, h - 0.12, front - 0.12), Vector3(rw, 0.24, 0.14), frame, false)
	v.rooms.append({pos = v.at(Vector3(rx, h - 0.5, mid)), size = Vector2(rw, rd)})

## A shop: counter and shopkeeper at the back, shelves along the walls, now and then a table.
static func shop(v: Venues, centre: Vector3, size: Vector3, color: Color, rx: float, rw: float, door: float, name: String) -> void:
	var rd := 6.0
	var front := centre.z + size.z * 0.5
	var pick := absi(hash(name))
	var inside := Color.from_hsv(fposmod(pick * 0.137, 1.0), 0.22, 0.72)
	cut(v, centre, size, color, rx, rw, rd, HIGH, door, inside)
	var back := front - rd
	var wood := Venues.WOOD.lightened(0.1 * (pick % 3))
	var goods := func(i: int) -> Color: return Color.from_hsv(fposmod((pick % 97) * 0.031 + i * (0.06 + 0.05 * (pick % 4)), 1.0), 0.6, 0.55 + 0.1 * (i % 4))
	# behind the counter
	var cw := minf(3.4, rw - 2.0)
	v._box(Vector3(rx, 0.5, back + 1.9), Vector3(cw, 1.0, 0.6), wood)
	v._box(Vector3(rx, 1.02, back + 1.9), Vector3(cw + 0.12, 0.05, 0.72), wood.darkened(0.35), false)
	v._box(Vector3(rx + cw * 0.36, 1.16, back + 1.9), Vector3(0.36, 0.26, 0.34), Venues.DARK, false)
	v._spot(Vector3(rx, 0, back + 1.15), 0, ["idle_neutral_01", "work_table", "idle_look_around_01"], &"street", {keeper = true})
	v._block(Vector3(rx, 1.4, back + 0.2), Vector3(rw - 0.8, 2.8, 0.34))
	for row in 3:
		var y := 1.25 + row * 0.55
		v._box(Vector3(rx, y, back + 0.2), Vector3(rw - 0.8, 0.05, 0.3), wood, false)
		for i in int((rw - 1.0) / 0.55):
			var tall := 0.18 + 0.2 * fposmod(sin(i * 12.9 + row * 78.2 + pick % 50) * 43.7, 1.0)
			v._box(Vector3(rx - rw * 0.5 + 0.75 + i * 0.55, y + 0.03 + tall * 0.5, back + 0.2), Vector3(0.34, tall, 0.2), goods.call(i + row * 3), false)
	# the wall on the far side from the door
	var side := -signf(door) if door != 0.0 else -1.0
	var sx := rx + side * (rw * 0.5 - 0.3)
	v._box(Vector3(sx, 0.8, front - 2.6), Vector3(0.45, 1.6, 2.6), wood)
	for i in 8:
		v._box(Vector3(sx - side * 0.24, 0.45 + 0.6 * (i % 2), front - 3.6 + (i / 2) * 0.66), Vector3(0.1, 0.4, 0.5), goods.call(i + 5), false)
	var text := "%s: buy something" % name.capitalize()
	var more := {menu = name, near = 1.9}
	if name in TABLES and rw > 6.5:
		var t := Vector3(rx + side * (rw * 0.5 - 2.2), 0, front - 1.7)
		v._rod(t + Vector3(0, 0.72, 0), 0.42, 0.04, Venues.WHITE)
		v._rod(t + Vector3(0, 0.36, 0), 0.04, 0.72, Venues.STEEL, &"", false)
		for e: float in [-1.0, 1.0]:
			v._chair(t + Vector3(0.75 * e, 0, 0), -90 * e)
		var way := t + Vector3(0, 0, -0.85)
		more.merge({way = [Vector3(rx, 0, back + 3.0), way, way + Vector3(-side * 0.8, 0, 0)], table_seat = t + Vector3(-side * 0.75, 0, 0), plate = t + Vector3(-side * 0.2, 0.745, 0), table_yaw = v.yaw(90 * side)})
	v._use(Vector3(rx, 0, back + 2.75), 180, text, &"order", more)

## A lobby: a desk with somebody behind it, seats, plants. What is said at the desk is up to `v`.
static func lobby(v: Venues, centre: Vector3, size: Vector3, color: Color, rw: float, rd: float, h: float, text: String, menu: String, role := &"business", rx := 0.0) -> void:
	var front := centre.z + size.z * 0.5
	var inside := Color(0.74, 0.71, 0.65)
	cut(v, centre, size, color, rx, rw, rd, h, 0.0, inside)
	var back := front - rd
	v._box(Vector3(rx, 0.55, back + 2.0), Vector3(3.6, 1.1, 0.7), Venues.WOOD.darkened(0.2))
	v._box(Vector3(rx, 1.12, back + 2.0), Vector3(3.8, 0.05, 0.85), inside.darkened(0.5), false)
	v._box(Vector3(rx - 0.9, 1.35, back + 2.0), Vector3(0.55, 0.36, 0.05), Venues.DARK, false)
	v._box(Vector3(rx, h * 0.62, back + 0.08), Vector3(4.6, 1.1, 0.08), inside.darkened(0.6), false)
	v._spot(Vector3(rx, 0, back + 1.25), 0, ["idle_neutral_01", "work_table", "documents_check"], role, {keeper = true})
	for s: float in [-1.0, 1.0]:
		var x := rx + s * (rw * 0.5 - 0.7)
		v._bench(Vector3(x, 0, back + rd * 0.55), 90 if s < 0.0 else 270, [])
		v._rod(Vector3(x, 0.25, front - 1.1), 0.25, 0.5, Venues.DARK)
		v._ball(Vector3(x, 1.0, front - 1.1), Vector3(0.8, 1.2, 0.8), Venues.LEAF)
	v._use(Vector3(rx, 0, back + 2.95), 180, text, &"order", {menu = menu, near = 1.9})

## Rows of books and a table to read at.
static func library(v: Venues, centre: Vector3, size: Vector3, color: Color) -> void:
	var front := centre.z + size.z * 0.5
	var rw := 17.0
	var rd := 9.0
	cut(v, centre, size, color, 0.0, rw, rd, 4.4, 0.0, Color(0.7, 0.62, 0.5))
	var back := front - rd
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var c := Vector3(s * (3.4 + k * 2.2), 0, back + 2.6)
			v._box(c + Vector3(0, 1.1, 0), Vector3(0.5, 2.2, 3.4), Venues.WOOD.darkened(0.2))
			for i in 16:
				for e: float in [-1.0, 1.0]:
					v._box(c + Vector3(e * 0.26, 0.45 + 0.5 * (i % 4), -1.25 + (i / 4) * 0.83), Vector3(0.05, 0.36, 0.72), Color.from_hsv(fposmod(i * 0.23 + k * 0.1, 1.0), 0.5, 0.42), false)
		var t := Vector3(s * 4.6, 0, front - 2.2)
		v._box(t + Vector3(0, 0.72, 0), Vector3(2.4, 0.06, 0.9), Venues.WOOD)
		v._box(t + Vector3(0, 0.36, 0), Vector3(1.8, 0.7, 0.08), Venues.WOOD.darkened(0.3), false)
		v._chair(t + Vector3(0, 0, -0.75), 0)
		if s > 0.0:
			v._spot(t + Vector3(0, 0, -0.75), 0, Venues.SIT_TABLE)
	v._box(Vector3(0, 0.55, back + 1.8), Vector3(3.0, 1.1, 0.7), Venues.WOOD)
	v._spot(Vector3(0, 0, back + 1.1), 0, ["idle_neutral_01", "documents_check"], &"business", {keeper = true})
	v._use(Vector3(-4.6, 0, front - 3.7), 0, "sit down and read a book", &"sit", {seat = Vector3(-4.6, 0, front - 2.95), clips = Venues.SIT_TABLE, stat = &"spirit", near = 1.6})
	v._use(Vector3(0, 0, back + 2.8), 180, "ask for a book", &"act", {clip = "newspaper_hand_idle", secs = 9.0, hold = &"paper", turn = PI, calm = 2.0, stat = &"spirit", gain = 6, note = "An hour goes by"})
