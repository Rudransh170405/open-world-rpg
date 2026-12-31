extends SceneTree
## Draws the island for the map page (WorldMap) from the same plan the world is built from:
##   godot --headless --path . --script res://tools/world/build_map.gd
## -> assets/ui/map.webp, SIZE pixels for 6144 m, and map_city.webp, the city from above, a pixel a metre.

const SIZE := 1536
const OUT := "res://assets/ui/map.webp"
const FIELDS := [Color(0.52, 0.62, 0.36), Color(0.80, 0.70, 0.42), Color(0.56, 0.45, 0.34), Color(0.80, 0.77, 0.38), Color(0.55, 0.66, 0.40)]

func _initialize() -> void:
	Venues.baking = true   # with their walls
	Land.warm()
	Land.river()
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var m := 6144.0 / SIZE
	var g := WorkerThreadPool.add_group_task(func(y: int) -> void:
		for x in SIZE:
			img.set_pixel(x, y, _ground(-3072.0 + (x + 0.5) * m, -3072.0 + (y + 0.5) * m, m)), SIZE)
	WorkerThreadPool.wait_for_group_task_completion(g)
	for i in 12:   # the city's streets
		var a := -CityLayout.ROAD_EXTENT + i * CityLayout.ROAD_PITCH
		_line(img, PackedVector2Array([Vector2(a, -704), Vector2(a, 704)]), 11.0, Color(0.96, 0.94, 0.88))
		_line(img, PackedVector2Array([Vector2(-704, a), Vector2(704, a)]), 11.0, Color(0.96, 0.94, 0.88))
	for kind: int in [Land.TRACK, Land.LANE, Land.HIGHWAY]:
		for id: StringName in Land.ROADS:
			if Land.ROADS[id][0] == kind:
				var pts := Land.line(id)
				if Land.ROADS[id][1]:
					pts.append(pts[0])
				_line(img, pts, [26.0, 17.0, 11.0][kind], Color(0.32, 0.28, 0.24))
				_line(img, pts, [18.0, 10.0, 5.0][kind], [Color(0.98, 0.80, 0.42), Color(0.97, 0.95, 0.88), Color(0.80, 0.70, 0.55)][kind])
	for v in CityLots.everywhere():
		var p := v.at(Vector3.ZERO)
		if maxf(absf(p.x), absf(p.z)) > Land.EDGE:
			img.fill_rect(Rect2i(_px(Vector2(p.x, p.z)) - Vector2i(2, 2), Vector2i(4, 4)), Color(0.55, 0.36, 0.30))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := img.save_webp(OUT, true, 0.9)
	if err == OK:
		err = _city()
	print("result=%s" % ("ok" if err == OK else error_string(err)))
	quit(0 if err == OK else 1)

## Everything the city is made of, from above: the ground, the walls and what stands about.
func _city() -> Error:
	var c := CityLayout.MAP_AT
	var n := int(-c * 2.0)
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.70, 0.68, 0.65))
	var things: Array = []    # [top, rect, colour]
	for v: Venues in CityLots.everywhere():
		if maxf(absf(v.origin.x), absf(v.origin.z)) > -c:
			continue
		for b in v.buildings:
			things.append([b.centre.y + b.size.y * 0.5, Rect2(b.centre.x - b.size.x * 0.5, b.centre.z - b.size.z * 0.5, b.size.x, b.size.z), b.color, true])
		for sh in v.shapes:
			var box := Venues.bounds(sh)
			if box.size.x * box.size.z > 2.0:
				things.append([box.end.y, Rect2(box.position.x, box.position.z, box.size.x, box.size.z), sh.color, false])
		for t in v.trees:
			things.append([t.h, Rect2(t.pos.x - 2.0, t.pos.z - 2.0, 4, 4), Color(0.30, 0.46, 0.24), false])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for t: Array in things:
		var r: Rect2 = t[1]
		var at := Rect2i(Vector2i((r.position - Vector2(c, c)).round()), Vector2i(r.size.round()).max(Vector2i.ONE))
		var col: Color = (t[2] as Color).lerp(Color(0.72, 0.68, 0.63), 0.45 if t[3] else 0.25)
		if t[3]:   # a wall's shadow, so houses stand out from their yards
			img.fill_rect(Rect2i(at.position + Vector2i(2, 2), at.size), Color(0.42, 0.40, 0.38))
			img.fill_rect(at, col.darkened(0.25))
			at = at.grow(-1)
		if at.size.x > 0 and at.size.y > 0:
			img.fill_rect(at, col)
	var e := CityLayout.ROAD_EXTENT
	for wide: Array in [[14.0, Color(0.45, 0.42, 0.38)], [11.0, Color(0.96, 0.94, 0.88)]]:
		var w: float = wide[0]
		for a in CityLayout.road_lines():
			img.fill_rect(Rect2i(Vector2i(roundi(a - w * 0.5 - c), roundi(-e - w * 0.5 - c)), Vector2i(roundi(w), roundi(e * 2.0 + w))), wide[1])
			img.fill_rect(Rect2i(Vector2i(roundi(-e - w * 0.5 - c), roundi(a - w * 0.5 - c)), Vector2i(roundi(e * 2.0 + w), roundi(w))), wide[1])
	return img.save_webp("res://assets/ui/map_city.webp", true, 0.9)

func _px(p: Vector2) -> Vector2i:
	return Vector2i((p + Vector2(3072, 3072)) * SIZE / 6144.0)

func _line(img: Image, pts: PackedVector2Array, wide: float, col: Color) -> void:
	var r := maxi(1, roundi(wide * SIZE / 6144.0 * 0.5 + 0.2))
	for i in pts.size() - 1:
		var n := int(pts[i].distance_to(pts[i + 1]) / 2.0) + 1
		for k in n + 1:
			img.fill_rect(Rect2i(_px(pts[i].lerp(pts[i + 1], float(k) / n)) - Vector2i(r, r) / 2, Vector2i(r, r)), col)

func _ground(x: float, z: float, m: float) -> Color:
	var h := Land.natural(x, z)
	if h <= Land.WATER:
		return Color(0.55, 0.74, 0.80).lerp(Color(0.24, 0.45, 0.60), clampf((Land.WATER - h) / 11.0, 0.0, 1.0))
	if maxf(absf(x), absf(z)) < Land.EDGE:
		return Color(0.74, 0.72, 0.69)
	var c := Color(0.62, 0.70, 0.46)
	if h < Land.WATER + 1.6:
		c = Color(0.90, 0.84, 0.66)
	elif Land.farmed(x, z) > 0.5:
		c = FIELDS[Land.field(x, z)[0]]
	c = c.lerp(Color(0.34, 0.48, 0.31), Land.wood(x, z) * 0.85)
	c = c.lerp(Color(0.72, 0.70, 0.66), smoothstep(110.0, 210.0, h))
	var lit := 1.0 + (Land.natural(x + m, z + m) - h) / m * 0.55   # the light comes from the north-west
	return (c * clampf(lit, 0.6, 1.35)).clamp()
