class_name Places
extends RefCounted
## Named places of the city for the story and the jobs: a venue (kind, which one from west to
## east) and a point in its own frame (Venues), or a street corner (Sidewalks node).

const AT := {
	&"station": [&"police", 0, Vector3(2.5, 0, 13), "the police station"],
	&"station_yard": [&"police", 0, Vector3(4, 0, 17), "the station yard"],
	&"site": [&"site", 0, Vector3(-4, 0, 8), "the Dekker building site"],
	&"site_pit": [&"site", 0, Vector3(6, 0, 6), "the foundation pit"],
	&"hospital": [&"hospital", 0, Vector3(-1, 0, 17), "the City Hospital"],
	&"ambulance": [&"hospital", 0, Vector3(18, 0, 17), "the ambulance bay"],
	&"school": [&"school", 0, Vector3(5, 0, 14), "the City School"],
	&"school_yard": [&"school", 0, Vector3(-3, 0, 16), "the school yard"],
	&"cafe": [&"cafe", 0, Vector3(0, 0, 11), "Café Rosa"],
	&"park": [&"park", 0, Vector3(2, 0, 20), "City Park"],
	&"fountain": [&"park", 0, Vector3(4, 0, 9), "the fountain"],
	&"park_edge": [&"park", 0, Vector3(-32, 0, -30), "the far end of the park"],
	&"lawn": [&"park", 0, Vector3(-22, 0, 14), "the park lawn"],
	&"gym": [&"park", 0, Vector3(16, 0, 36), "the open gym"],
	&"stage": [&"park", 0, Vector3(-24, 0, -11), "the dancers' lawn"],
	&"clinic": [&"hospital", 1, Vector3(-1, 0, 17), "the Meridian Clinic"],
	&"clinic_back": [&"hospital", 1, Vector3(22, 0, 18), "the clinic's delivery bay"],
	&"tower": [&"site", 1, Vector3(-4, 0, 8), "Meridian Tower"],
	&"tower_pit": [&"site", 1, Vector3(6, 0, 6), "the pit under Meridian Tower"],
	&"harbour_school": [&"school", 1, Vector3(5, 0, 14), "Harbour School"],
	&"old_park": [&"park", 1, Vector3(3, 0, 20), "the Old Park"],
	&"old_fountain": [&"park", 1, Vector3(4, 0, 9), "the dry fountain"],
	&"old_trees": [&"park", 1, Vector3(-30, 0, -28), "the old trees"],
	&"east_station": [&"police", 1, Vector3(2.5, 0, 13), "the East Station"],
	&"east_cafe": [&"cafe", 1, Vector3(0, 0, 11), "the Harbour Café"],
	&"night_cafe": [&"cafe", 2, Vector3(0, 0, 11), "the Night Café"],
	&"last_cafe": [&"cafe", 3, Vector3(0, 0, 11), "the Last Stop Café"],
	&"flat": [Flat.ORIGIN, 0.0, "your flat"],
	&"flat_door": [Flat.ORIGIN + Vector3(3.0, 0, -2.5), 0.0, "the door"],
	&"harbour_stop": [Vector3(587.0, 0, 140.0), PI * 0.5, "Harbour Street"],
	&"harbour_far": [Vector4i(5, 0, -1, -1), "the voices"],
	&"market": [&"lot", Vector4i(-3, 0, -1, 1), Vector3(0, 0, 15.5), "the market"],
	&"club": [&"lot", Vector4i(-2, 1, 1, -1), Vector3(-6, 0, 10.5), "the Velvet"],
	&"home": [&"lot", Vector4i(-3, 1, -1, 1), Vector3(7.6, 0, 11.6), "your house"],
	&"adler": [Vector4i(-1, -2, 1, 1), "the Adlers' house"],
	&"hedda": [Vector4i(-2, -4, 1, -1), "Hedda's corner"],
	&"lena_house": [Vector4i(1, 3, -1, -1), "the yellow house"],
	&"corner_north": [Vector4i(-3, -3, 1, 1), "the north crossing"],
	&"corner_mid": [Vector4i(0, 0, -1, -1), "the middle of the city"],
	&"corner_south": [Vector4i(-1, 4, 1, 1), "the south crossing"],
	&"corner_east": [Vector4i(4, 0, -1, 1), "the east end"],
	&"corner_far": [Vector4i(4, -4, 1, -1), "the far corner"],
	&"corner_west": [Vector4i(-5, -2, 1, 1), "the west crossing"],
	&"records": [Vector4i(0, -3, 1, 1), "the records office"],
	&"church": [Vector4i(2, -2, -1, 1), "the shut chapel"],
	&"cemetery": [Vector4i(3, 4, -1, -1), "the cemetery gate"],
	&"village": [&"land", Vector3(-1764, 0, 71), 0.0, "Saltmere"],
	&"old_harbour": [&"land", Vector3(1462, 0, 75), -PI * 0.5, "the old harbour"],
	&"beach": [&"land", Vector3(835, 0, 2532), PI, "the beach"],
	&"farm": [&"land", Vector3(-385, 0, 1126), 0.0, "Miller's Farm"],
	&"lake": [&"land", Vector3(-1420, 0, 646), PI * 0.5, "the lake"],
	&"viewpoint": [&"land", Vector3(-115, 0, -2115), PI, "Kestrel Point"],
}

static func has(id: StringName) -> bool:
	return AT.has(id)

static func shown(id: StringName) -> String:
	return AT[id][-1] if AT.has(id) else String(id)

static func pos(id: StringName) -> Vector3:
	var a: Array = AT[id]
	if a[0] is Vector4i:
		return Sidewalks.pos(a[0])
	if a[0] is Vector3:
		return a[0]
	if a[0] == &"lot":
		return _lot(a[1], a[2])
	if a[0] == &"land":
		return a[1] + Vector3.UP * (Land.level({&"old_harbour": &"harbour", &"farm": &"farm_a", &"lake": &"camp"}.get(id, id)) + 0.1)
	return _venue(a[0], a[1]).at(a[2])

## Which way somebody there looks (away from the building, to the street).
static func yaw(id: StringName) -> float:
	var a: Array = AT[id]
	if a[0] is Vector4i:
		var n: Vector4i = a[0]
		return atan2(-float(n.z), -float(n.w))
	if a[0] is Vector3:
		return a[1]
	if a[0] == &"land":
		return a[2]
	if a[0] == &"lot":
		return atan2(0.0, -float((a[1] as Vector4i).w))
	return _venue(a[0], a[1]).yaw(0)

## A point in the frame of a lot (CityLots).
static func _lot(l: Vector4i, p: Vector3) -> Vector3:
	var f := float(l.w)
	return Vector3(l.x * CityLayout.ROAD_PITCH + l.z * CityLayout.LOT_OFFSET + p.x * f, p.y, l.y * CityLayout.ROAD_PITCH + l.w * CityLayout.LOT_OFFSET + p.z * f)

## How close is there.
static func near(id: StringName) -> float:
	return 1.3 if id == &"flat_door" else (3.0 if id == &"home" else 7.0)

static func _venue(kind: StringName, nth: int) -> Venues:
	var i := 0
	for v in Venues.all():
		if v.kind == kind:
			if i == nth:
				return v
			i += 1
	return null

## The walk from `a` to `b` along the pavements: its corners, then `b` itself.
static func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var from := Sidewalks.nearest(a)
	var to := Sidewalks.nearest(b)
	var came := {from: from}
	var open: Array[Vector4i] = [from]
	while not open.is_empty() and not came.has(to):
		var n: Vector4i = open.pop_front()
		for m in Sidewalks.neighbours(n):
			if not came.has(m):
				came[m] = n
				open.append(m)
	var out := PackedVector3Array([b])
	var n := to
	while came.has(n):
		out.insert(0, Sidewalks.pos(n))
		if n == from:
			break
		n = came[n]
	return out

static func distance(a: StringName, b: StringName) -> float:
	var p := route(pos(a), pos(b))
	var d := pos(a).distance_to(p[0])
	for i in p.size() - 1:
		d += p[i].distance_to(p[i + 1])
	return d
