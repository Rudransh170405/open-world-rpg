class_name RoadMap
extends RefCounted
## The roads of the whole island as one net (the city's streets and the country roads of Land), and
## the way along them from anywhere to anywhere. Points are x and z in metres.

const EVERY := 5               ## of the country roads' points (4 m apart) one in so many is a node
const JOIN := 14.0             ## m: a road's end this near to another road meets it
## How long a metre counts: he is led over the main roads, not down farm tracks.
const COUNTS := {Land.HIGHWAY: 1.0, Land.LANE: 1.25, Land.TRACK: 1.8}
const STREET := 1.2

static var _net: AStar2D
static var _edges := PackedInt32Array()      ## pairs of nodes
static var _ends := PackedVector2Array()     ## the same, as points

static func net() -> AStar2D:
	if _net == null:
		_build()
	return _net

static func _link(a: int, b: int) -> void:
	if a == b or _net.are_points_connected(a, b):
		return
	_net.connect_points(a, b)
	_edges.append_array([a, b])
	_ends.append_array([_net.get_point_position(a), _net.get_point_position(b)])

static func _build() -> void:
	_net = AStar2D.new()
	var lines := CityLayout.road_lines()
	var n := lines.size()
	for i in n:
		for k in n:
			_net.add_point(i * n + k, Vector2(lines[i], lines[k]), STREET)
	for i in n:
		for k in n:
			if i + 1 < n:
				_link(i * n + k, (i + 1) * n + k)
			if k + 1 < n:
				_link(i * n + k, i * n + k + 1)
	# where the country roads meet: [road, point, other road, its point], other road &"" = the city
	var meets: Array = []
	var stops := {}
	for id: StringName in Land.ROADS:
		stops[id] = {}
	for id: StringName in Land.ROADS:
		if Land.ROADS[id][1]:
			continue
		var l := Land.line(id)
		for end: int in [0, l.size() - 1]:
			for i in n * n:
				if _net.get_point_position(i).distance_to(l[end]) < JOIN:
					meets.append([id, end, &"", i])
					stops[id][end] = true
			for o: StringName in Land.ROADS:   # every road that comes by here (three can meet)
				if o == id:
					continue
				var ol := Land.line(o)
				var best := 0
				for i in ol.size():
					if ol[i].distance_squared_to(l[end]) < ol[best].distance_squared_to(l[end]):
						best = i
				if ol[best].distance_to(l[end]) < JOIN:
					meets.append([id, end, o, best])
					stops[id][end] = true
					stops[o][best] = true
	var node := {}    # road -> {point: node}
	for id: StringName in Land.ROADS:
		var l := Land.line(id)
		var first := -1
		var last := -1
		node[id] = {}
		for i in l.size():
			if i % EVERY != 0 and i != l.size() - 1 and not stops[id].has(i):
				continue
			var p := _net.get_available_point_id()
			_net.add_point(p, l[i], COUNTS[Land.ROADS[id][0]])
			node[id][i] = p
			if last >= 0:
				_link(last, p)
			else:
				first = p
			last = p
		if Land.ROADS[id][1]:
			_link(last, first)
	for m: Array in meets:
		_link(node[m[0]][m[1]], m[3] if m[2] == &"" else node[m[2]][m[3]])

## The nearest point on a road: [the point, the edge it lies on].
static func nearest(p: Vector2) -> Array:
	net()
	var best := Vector2.INF
	var best_d := INF
	var edge := -1
	for i in _edges.size() / 2:
		var q := Geometry2D.get_closest_point_to_segment(p, _ends[i * 2], _ends[i * 2 + 1])
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = q
			edge = i
	return [best, edge]

## The way from `a` to `b`: to the nearest road, along the roads, and from there to `b`.
static func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := nearest(a)
	var to := nearest(b)
	var pa: Vector2 = from[0]
	var pb: Vector2 = to[0]
	var straight := a.distance_to(b)
	if straight < a.distance_to(pa) + b.distance_to(pb):   # nearer across than by any road
		return PackedVector2Array([a, b])
	var out := PackedVector2Array([a])
	var ids: Array[int] = []
	for e: Array in [from, to]:
		var id := _net.get_available_point_id()
		_net.add_point(id, e[0])
		for k in 2:
			_net.connect_points(id, _edges[int(e[1]) * 2 + k])
		ids.append(id)
	if from[1] == to[1]:
		_net.connect_points(ids[0], ids[1])
	out.append_array(_fewer_turns(_net.get_point_path(ids[0], ids[1])))
	for id in ids:
		_net.remove_point(id)
	out.append(b)
	return _tidy(out)

## Through the city every way without a detour is equally long: he takes the one with a single corner,
## not a staircase.
static func _fewer_turns(l: PackedVector2Array) -> PackedVector2Array:
	var first := -1
	var last := -1
	for i in l.size():
		if _is_crossing(l[i]):
			first = i if first < 0 else first
			last = i
	if last - first < 2:
		return l
	for i in range(first, last + 1):
		if not _is_crossing(l[i]):   # out of the city and in again
			return l
	var a := l[first]
	var b := l[last]
	var best := l
	var best_n := _bends(l)
	for corner: Vector2 in [Vector2(a.x, b.y), Vector2(b.x, a.y)]:
		var way := l.slice(0, first + 1)
		if corner != a and corner != b:
			way.append(corner)
		way.append_array(l.slice(last))
		var n := _bends(way)
		if n < best_n:
			best_n = n
			best = way
	return best

static func _is_crossing(p: Vector2) -> bool:
	return maxf(absf(p.x), absf(p.y)) < CityLayout.ROAD_EXTENT + 0.1 and fposmod(p.x - CityLayout.ROAD_OFFSET, CityLayout.ROAD_PITCH) < 0.01 \
			and fposmod(p.y - CityLayout.ROAD_OFFSET, CityLayout.ROAD_PITCH) < 0.01

static func _bends(l: PackedVector2Array) -> int:
	var n := 0
	for i in range(1, l.size() - 1):
		var a := l[i] - l[i - 1]
		var b := l[i + 1] - l[i]
		if a.length() > 0.5 and b.length() > 0.5 and absf(a.angle_to(b)) > 0.6:
			n += 1 if absf(a.angle_to(b)) < 2.5 else 5   # (never back the way he came)
	return n

## Without points on top of each other.
static func _tidy(l: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([l[0]])
	for p in l:
		if p.distance_to(out[-1]) > 0.5:
			out.append(p)
	return out

static func length(l: PackedVector2Array) -> float:
	var d := 0.0
	for i in l.size() - 1:
		d += l[i].distance_to(l[i + 1])
	return d
