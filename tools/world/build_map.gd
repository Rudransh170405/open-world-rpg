extends SceneTree
## Draws the island for the map page (WorldMap) from the same plan the world is built from:
##   godot --headless --path . --script res://tools/world/build_map.gd
## -> assets/ui/map.webp, SIZE pixels for 6144 m.

const SIZE := 1536
const OUT := "res://assets/ui/map.webp"
const FIELDS := [Color(0.52, 0.62, 0.36), Color(0.80, 0.70, 0.42), Color(0.56, 0.45, 0.34), Color(0.80, 0.77, 0.38), Color(0.55, 0.66, 0.40)]

func _initialize() -> void:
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
	print("result=%s" % ("ok" if err == OK else error_string(err)))
	quit(0 if err == OK else 1)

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
