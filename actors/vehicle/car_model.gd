class_name CarModel
extends RefCounted
## Builds every car of the city from a few numbers: the look (a skin over cross-sections, painted by
## car.gdshader; the same with fewer triangles and its wheels on for cars further off) and a drivable VehiclePawn made from
## sedan.tscn with its size, mass and engine changed. Cars point along +z; y = 0 is the axle-high
## body centre of sedan.tscn, the ground is GROUND below it.

const SEDAN := preload("res://actors/vehicle/sedan.tscn")
const SHADER := preload("res://actors/vehicle/car.gdshader")
const GROUND := 0.66        ## m from the body centre down to the road
const TRIM := Color(0.06, 0.06, 0.07)
const HUB := Color(0.6, 0.61, 0.63)

## len, wid, hood and belt (y of the bonnet and of the window line), roof, cab (z of the rear
## window's foot and top, the windscreen's top and foot), mass, engine (N per wheel), top (m/s).
const KINDS := {
	&"sedan": {len = 4.5, wid = 1.8, hood = 0.27, belt = 0.36, roof = 0.85, cab = [-1.6, -1.0, 0.3, 1.1]},
	&"hatch": {len = 3.9, wid = 1.72, hood = 0.3, belt = 0.4, roof = 0.92, cab = [-1.85, -1.55, 0.25, 1.05], mass = 1000.0},
	&"suv": {len = 4.6, wid = 1.92, hood = 0.44, belt = 0.52, roof = 1.15, cab = [-2.2, -1.95, 0.3, 1.0], mass = 1800.0, engine = 6000.0, top = 42.0},
	&"sport": {len = 4.3, wid = 1.88, hood = 0.14, belt = 0.24, roof = 0.62, cab = [-1.7, -0.75, 0.05, 1.0], mass = 1100.0, engine = 6500.0, top = 60.0},
	&"van": {len = 5.1, wid = 1.98, hood = 0.42, belt = 0.55, roof = 1.5, cab = [0.55, 0.6, 1.35, 2.0], box = [-2.5, 0.75, 1.55], mass = 2000.0, engine = 5600.0, top = 38.0},
	&"pickup": {len = 5.1, wid = 1.92, hood = 0.42, belt = 0.5, roof = 1.08, cab = [-0.7, -0.5, 0.55, 1.25], bed = [-2.45, -0.75], mass = 1700.0, engine = 6000.0, top = 42.0},
	&"truck": {len = 6.8, wid = 2.3, hood = 0.75, belt = 0.8, roof = 1.75, cab = [1.5, 1.55, 2.7, 3.2], box = [-3.35, 1.35, 2.35], mass = 4200.0, engine = 11000.0, top = 30.0},
}
## Liveries: a kind in fixed colours.
const LIVERIES := {
	&"police": {kind = &"sedan", body = Color(0.92, 0.93, 0.95), stripe = Color(0.08, 0.18, 0.5), engine = 6500.0, top = 55.0},
	&"ambulance": {kind = &"van", body = Color(0.94, 0.94, 0.93), stripe = Color(0.78, 0.08, 0.08)},
	&"taxi": {kind = &"sedan", body = Color(0.95, 0.72, 0.08), stripe = Color(0.08, 0.08, 0.08)},
}
static var _meshes := {}
static var _mats := {}

static func spec(kind: StringName) -> Dictionary:
	return KINDS[LIVERIES[kind].kind if LIVERIES.has(kind) else kind]

## A drivable car, ready to be added to the world.
static func make(kind: StringName, paint := Color(0.75, 0.16, 0.12)) -> VehiclePawn:
	var s := spec(kind)
	var car := SEDAN.instantiate() as VehiclePawn
	car.kind = kind
	var d := car.def.duplicate() as VehicleDef
	var live: Dictionary = LIVERIES.get(kind, {})
	d.mass = s.get("mass", d.mass)
	d.engine_force = live.get("engine", s.get("engine", d.engine_force))
	d.top_speed = live.get("top", s.get("top", d.top_speed))
	d.brake_force *= d.mass / 1200.0
	d.handbrake_force *= d.mass / 1200.0
	d.suspension_max_force *= maxf(d.mass / 1200.0, 1.0)
	car.def = d
	var shape := car.get_node(^"Shape") as CollisionShape3D
	var box := BoxShape3D.new()
	box.size = Vector3(s.wid, 0.8, s.len - 0.1)
	shape.shape = box
	var top := CollisionShape3D.new()   # the cabin (and the load): something to stand on
	top.name = "Cabin2"
	var back: float = s.box[0] if s.has("box") else s.cab[0]
	var high: float = s.box[2] if s.has("box") else s.roof
	var tb := BoxShape3D.new()
	tb.size = Vector3(s.wid - 0.3, high - 0.3, s.cab[2] - back)
	top.shape = tb
	top.position = Vector3(0, 0.3 + tb.size.y * 0.5, (s.cab[2] + back) * 0.5)
	car.add_child(top)
	(car.get_node(^"Body") as MeshInstance3D).mesh = mesh(kind, paint, false)
	var far := car.get_node(^"Cabin") as MeshInstance3D   # the same car with its wheels on, one draw call
	far.name = "Far"
	far.transform = Transform3D.IDENTITY
	far.mesh = mesh(kind, paint, true)
	far.visible = false
	for n: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var w := car.get_node(n) as Node3D
		w.position = Vector3(signf(w.position.x) * (s.wid * 0.5 - 0.06), w.position.y, signf(w.position.z) * axle(s))
		(w.get_node(^"Mesh") as MeshInstance3D).mesh = _wheel()
	var side: float = s.wid * 0.5 + 0.8
	var door: float = s.cab[2] - 0.35
	(car.get_node(^"Seat") as Node3D).position.z = door - 0.2
	(car.get_node(^"ExitDriver") as Node3D).position = Vector3(side, -0.45, door)
	(car.get_node(^"ExitPassenger") as Node3D).position = Vector3(-side, -0.45, door)
	(car.get_node(^"ExitRoof") as Node3D).position = Vector3(0, high + 0.15, (s.cab[2] + back) * 0.5)
	var reach := BoxShape3D.new()
	reach.size = Vector3(s.wid + 2.7, 2.0, s.len + 1.8)
	(car.get_node(^"Interact/Shape") as CollisionShape3D).shape = reach
	return car

static func axle(s: Dictionary) -> float:
	return s.len * 0.5 - 0.82

## What a place on a car is made of (COLOR.a in car.gdshader).
enum Part { BODY, CABIN, TRIM, ALLOY, TYRE, BEACON, PANEL }
const ARCH := 0.415         ## m, radius of the wheel arches
const HUB_Y := 0.35 - GROUND

## `wheels`: the car in one piece for further off: fewer triangles, its wheels on.
static func mesh(kind: StringName, paint: Color, wheels: bool) -> ArrayMesh:
	var live: Dictionary = LIVERIES.get(kind, {})
	var body: Color = live.get("body", paint)
	var key := [kind, body, wheels]
	if _meshes.has(key):
		return _meshes[key]
	var s := spec(kind)
	var l: float = s.len * 0.5
	var w: float = s.wid * 0.5
	var c: Array = s.cab
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(shell, s, body, wheels)
	_cabin(shell, s, body, wheels)
	if s.has("box"):
		var b: Array = s.box
		var load_color := body if kind != &"truck" else Color(0.88, 0.88, 0.86)
		_load(shell, w - 0.02, float(s.belt) - 0.12, b[2], b[0], b[1], load_color)
	shell.generate_normals()
	shell.index()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# what is dark behind the wheels and under the car
	_box(st, Vector3(0, (s.hood - 0.45) * 0.5, 0), Vector3(s.wid - 0.56, s.hood + 0.05, s.len - 0.5), TRIM, Part.TRIM)
	if s.has("box"):
		_box(st, Vector3(0, s.box[2] * 0.5, s.box[0] - 0.004), Vector3(0.02, s.box[2] - 0.2, 0.02), TRIM, Part.TRIM)
	if s.has("bed"):
		var b: Array = s.bed
		_box(st, Vector3(0, s.belt + 0.045, (b[0] + b[1]) * 0.5), Vector3(s.wid - 0.35, 0.02, b[1] - b[0] - 0.1), TRIM, Part.TRIM)
		for x: float in [-1.0, 1.0]:
			_box(st, Vector3(x * (w - 0.1), s.belt + 0.1, (b[0] + b[1]) * 0.5), Vector3(0.1, 0.22, b[1] - b[0]), body, Part.PANEL)
		_box(st, Vector3(0, s.belt + 0.1, b[0] + 0.02), Vector3(s.wid - 0.16, 0.22, 0.08), body, Part.PANEL)
	for e: float in [-1.0, 1.0]:   # plates
		_box(st, Vector3(0, -0.03 if e > 0 else 0.06, e * (l + 0.004)), Vector3(0.5, 0.11, 0.02), Color(0.9, 0.9, 0.85), Part.TRIM)
	for x: float in [-1.0, 1.0]:
		_box(st, Vector3(x * (w + 0.0), s.belt + 0.03, c[3] - 0.27), Vector3(0.16, 0.03, 0.05), TRIM, Part.TRIM)
		_mirror(st, Vector3(x * (w + 0.1), s.belt + 0.1, c[3] - 0.27), body)
		var knobs: Array = [_doors(s)[1] + 0.12] + ([_doors(s)[0] + 0.12] if _doors(s)[0] < 50.0 else [])
		for z: float in knobs:
			_box(st, Vector3(x * (w - 0.012), s.belt - 0.09, z), Vector3(0.035, 0.028, 0.17), body, Part.PANEL)
	match kind:
		&"police":
			_box(st, Vector3(0, s.roof + 0.05, -0.3), Vector3(1.1, 0.04, 0.2), TRIM, Part.TRIM)
			_box(st, Vector3(0.3, s.roof + 0.11, -0.3), Vector3(0.5, 0.1, 0.24), Color(0.05, 0.15, 0.9), Part.BEACON)
			_box(st, Vector3(-0.3, s.roof + 0.11, -0.3), Vector3(0.5, 0.1, 0.24), Color(0.85, 0.05, 0.05), Part.BEACON)
		&"ambulance":
			_box(st, Vector3(0, s.box[2] + 0.06, 0.45), Vector3(1.3, 0.12, 0.25), Color(0.05, 0.15, 0.9), Part.BEACON)
			for x: float in [-1.0, 1.0]:
				_box(st, Vector3(x * (w - 0.01), 1.0, -0.9), Vector3(0.02, 0.6, 0.2), live.stripe, Part.PANEL)
				_box(st, Vector3(x * (w - 0.01), 1.0, -0.9), Vector3(0.02, 0.2, 0.6), live.stripe, Part.PANEL)
		&"taxi":
			_box(st, Vector3(0, s.roof + 0.12, -0.3), Vector3(0.5, 0.14, 0.18), Color(1, 0.9, 0.6), Part.BEACON)
	st.index()
	var whole := SurfaceTool.new()   # (one with indices takes no more loose triangles)
	whole.begin(Mesh.PRIMITIVE_TRIANGLES)
	whole.append_from(shell.commit(), 0, Transform3D.IDENTITY)
	whole.append_from(st.commit(), 0, Transform3D.IDENTITY)
	if wheels:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				whole.append_from(_wheel(true), 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x * (w - 0.06), HUB_Y, z * axle(s))))
	var m := whole.commit()
	m.surface_set_material(0, material(kind))
	_meshes[key] = m
	return m

## z of the door edges: behind the back door (100 = it has none), between the doors, before the front door.
static func _doors(s: Dictionary) -> Array:
	var c: Array = s.cab
	var front: float = c[3] - 0.22
	var long: float = c[2] - c[1]
	if s.has("box") or s.has("bed") or s == KINDS[&"sport"]:
		return [100.0, maxf(front - 1.1, c[0] + 0.12), front]
	var mid: float = (c[1] + c[2]) * 0.5 - (0.1 if long < 1.6 else 0.25)
	return [maxf(mid - 0.95, float(c[0]) + 0.15), mid, front]

static func material(kind: StringName) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var s := spec(kind)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var d := _doors(s)
	m.set_shader_parameter(&"cab", Vector4(s.cab[0], s.cab[1], s.cab[2], s.cab[3]))
	m.set_shader_parameter(&"size", Vector4(s.len * 0.5, s.wid * 0.5, s.belt, s.roof))
	m.set_shader_parameter(&"hood", s.hood)
	m.set_shader_parameter(&"seams", Vector3(d[0], d[1], d[2]))
	var col: Color = LIVERIES[kind].stripe if LIVERIES.has(kind) else Color(0, 0, 0, 0)
	m.set_shader_parameter(&"stripe", col)
	_mats[kind] = m
	return m

## The lower body: cross-sections from bumper to bumper, rounded over the shoulders and at the
## corners, cut out over the wheels.
static func _body(st: SurfaceTool, s: Dictionary, col: Color, rough: bool) -> void:
	var l: float = s.len * 0.5
	var w: float = s.wid * 0.5
	var c: Array = s.cab
	var top := PackedVector2Array([Vector2(-l, -0.02), Vector2(-l + 0.03, s.belt - 0.12), Vector2(-l + 0.1, s.belt - 0.03), Vector2(c[0], s.belt),
			Vector2(c[3], s.belt), Vector2(l - 0.4, s.hood), Vector2(l - 0.13, s.hood - 0.05), Vector2(l - 0.03, s.hood - 0.16), Vector2(l, -0.05)])
	if c[0] < -l + 0.2:
		top.remove_at(2)
	var zs: Array[float] = []
	for p in top:
		zs.append(p.x)
	var n := int(s.len / (0.55 if rough else 0.22))
	for i in n:
		zs.append(-l + (i + 0.5) * s.len / n)
	for e: float in [-1.0, 1.0]:
		for i in 5 if rough else 11:
			zs.append(e * axle(s) + ARCH * cos(PI * i / (4.0 if rough else 10.0)))
	zs.sort()
	var rows: Array[PackedVector3Array] = []
	var last := -INF
	for z in zs:
		if z - last < 0.012:
			continue
		last = z
		var t := (_along(top, z - 0.06) + 2.0 * _along(top, z) + _along(top, z + 0.06)) * 0.25 if absf(z) < l - 0.2 else _along(top, z)
		var low := -0.3 + 0.1 * smoothstep(l - 0.5, l, absf(z))
		for e: float in [-1.0, 1.0]:
			var d := absf(z - e * axle(s))
			if d < ARCH:
				low = maxf(low, HUB_Y + sqrt(ARCH * ARCH - d * d))
		var half := w * (1.0 - 0.07 * smoothstep(l - 1.0, l, absf(z)))
		var high := maxf(t, low + 0.05)
		var row := PackedVector3Array()
		var y := low
		# [how far in from the side, the height it would like]
		for p: Array in [[0.24, low], [0.015, low], [0.0, low + 0.03], [0.0, minf(0.02, high - 0.12)], [0.02, high - 0.09], [0.05, high - 0.035], [0.12, high - 0.004], [half * 0.5, high + 0.022], [half, high + 0.03]]:
			y = clampf(maxf(y, p[1]), low, high + 0.03)
			var x: float = half - p[0]
			var bow := 0.15 * pow(x / w, 3.0) * smoothstep(l - 0.7, l, absf(z))
			row.append(Vector3(x, y, z - signf(z) * bow))
		rows.append(row)
	_loft(st, rows, col, [Part.TRIM])
	for e in 2:   # the bumpers close it
		var row: PackedVector3Array = rows[0 if e == 0 else rows.size() - 1]
		var mid := Vector3(0, (row[1].y + row[8].y) * 0.5, row[8].z)
		st.set_smooth_group(20 + e)
		for i in range(1, 8):
			for x: float in [-1.0, 1.0]:
				_face(st, row[i] * Vector3(x, 1, 1), row[i + 1] * Vector3(x, 1, 1), mid, Vector3(0, 0, -1 if e == 0 else 1), col, Part.BODY)
		for x: float in [-1.0, 1.0]:
			_face(st, row[1] * Vector3(x, 1, 1), Vector3(0, row[1].y, mid.z), mid, Vector3(0, 0, -1 if e == 0 else 1), col, Part.BODY)

## Windows and roof.
static func _cabin(st: SurfaceTool, s: Dictionary, col: Color, rough: bool) -> void:
	var c: Array = s.cab
	var top := PackedVector2Array([Vector2(c[0], s.belt), Vector2(c[1], s.roof), Vector2(c[2], s.roof), Vector2(c[3], s.belt)])
	var rows: Array[PackedVector3Array] = []
	var zs: Array[float] = []
	for k in 3:
		var n := maxi(1, int((c[k + 1] - c[k]) / (0.5 if rough else 0.14)))
		for i in n:
			zs.append(lerpf(c[k], c[k + 1], float(i) / n))
	zs.append(c[3])
	for z in zs:
		var h := _along(top, z)
		if z > c[1] and z < c[2]:
			h += 0.035 * (1.0 - pow((z - (c[1] + c[2]) * 0.5) / ((c[2] - c[1]) * 0.5), 2.0))
		var row := PackedVector3Array()
		for p: Array in [[0.0, s.belt - 0.04], [0.0, lerpf(s.belt, h, 0.5)], [0.0, h - 0.07], [0.02, h - 0.025], [0.075, h + 0.002], [0.4, h + 0.018], [2.0, h + 0.025]]:
			var y: float = maxf(p[1], s.belt - 0.04)
			var half: float = s.wid * 0.5 * 0.965 * (1.0 - 0.2 * clampf((y - s.belt) / 0.6, 0.0, 1.0))
			row.append(Vector3(maxf(half - p[0], 0.0), y, z))
		rows.append(row)
	_loft(st, rows, col, [Part.CABIN], Part.CABIN)

## A load space with rounded edges.
static func _load(st: SurfaceTool, w: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for k: Array in [[z0, 0.06], [z0 + 0.02, 0.02], [z0 + 0.07, 0.0], [z0 + 0.11, 0.0], [z1 - 0.11, 0.0], [z1 - 0.07, 0.0], [z1 - 0.02, 0.02], [z1, 0.06]]:
		var i: float = k[1]
		rows.append(PackedVector3Array([Vector3(w - i, y0, k[0]), Vector3(w - i, y1 - 0.16, k[0]), Vector3(w - i, y1 - 0.12, k[0]), Vector3(w - 0.025 - i, y1 - 0.04 - i * 0.5, k[0]), Vector3(w - 0.09 - i, y1 - i, k[0]), Vector3(w - 0.13 - i, y1 - i, k[0]), Vector3(0, y1 - i, k[0])]))
	_loft(st, rows, col, [Part.PANEL], Part.PANEL)
	for e in 2:
		var row := rows[0 if e == 0 else rows.size() - 1]
		st.set_smooth_group(24 + e)
		var foot := Vector3(0, y0, row[0].z)
		for i in 6:
			for x: float in [-1.0, 1.0]:
				_face(st, row[i] * Vector3(x, 1, 1), row[i + 1] * Vector3(x, 1, 1), foot, Vector3(0, 0, -1 if e == 0 else 1), col, Part.PANEL)

static func _along(line: PackedVector2Array, z: float) -> float:
	for i in line.size() - 1:
		if z <= line[i + 1].x:
			return lerpf(line[i].y, line[i + 1].y, clampf(inverse_lerp(line[i].x, line[i + 1].x, z), 0.0, 1.0))
	return line[line.size() - 1].y

## Skin over the cross-sections (each from the side to the middle, for x > 0), both halves.
## `parts`: what the first strips are made of; the rest is `rest`.
static func _loft(st: SurfaceTool, rows: Array[PackedVector3Array], col: Color, parts: Array, rest := Part.BODY) -> void:
	for r in rows.size() - 1:
		var a := rows[r]
		var b := rows[r + 1]
		for i in a.size() - 1:
			var part: int = parts[i] if i < parts.size() else rest
			st.set_smooth_group(1 if part != Part.TRIM else 2)
			for x: float in [-1.0, 1.0]:
				var m := Vector3(x, 1, 1)
				var out := Vector3(0, a[i].y - (0.0 if part != Part.TRIM else 9.0), a[i].z)
				out = (a[i] + b[i + 1]) * 0.5 * m - Vector3(0, minf(a[i].y, a[0].y) - 0.2, (a[i].z + b[i].z) * 0.5) if part != Part.TRIM else Vector3.DOWN
				var q := TRIM if part == Part.TRIM else col
				_face(st, a[i] * m, b[i] * m, b[i + 1] * m, out, q, part)
				_face(st, a[i] * m, b[i + 1] * m, a[i + 1] * m, out, q, part)

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3, col: Color, part: int) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	st.set_color(Color(col, part * 0.1))
	for v: Vector3 in ([a, c, b] if n.dot(out) > 0.0 else [a, b, c]):   # Godot's front faces are clockwise
		st.add_vertex(v)

static func _mirror(st: SurfaceTool, at: Vector3, col: Color) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	_put(st, ball, Transform3D(Basis.from_scale(Vector3(0.19, 0.14, 0.12)), at), col, Part.PANEL)

## Lying on its side: the axle is y. A tyre with a rounded shoulder, a rim with five double spokes.
static func _wheel(simple := false) -> ArrayMesh:
	var key := &"wheel_far" if simple else &"wheel"
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12 if simple else 26
	var turn := func(line: Array, col: Color, part: int, group: int) -> void:
		st.set_smooth_group(group)
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			for k in line.size() - 1:
				var p: Vector2 = line[k]
				var q: Vector2 = line[k + 1]
				var pa := Vector3(cos(a) * p.x, p.y, sin(a) * p.x)
				var pb := Vector3(cos(b) * p.x, p.y, sin(b) * p.x)
				var qa := Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
				var qb := Vector3(cos(b) * q.x, q.y, sin(b) * q.x)
				var d := (q - p).orthogonal()   # the outside is to the left of the line
				var out := Vector3(cos(a) * -d.x, -d.y, sin(a) * -d.x)
				_face(st, pa, pb, qb, out, col, part)
				_face(st, pa, qb, qa, out, col, part)
	turn.call([Vector2(0.245, -0.105), Vector2(0.325, -0.115), Vector2(0.35, -0.085), Vector2(0.35, 0.085), Vector2(0.325, 0.115), Vector2(0.245, 0.105)], TRIM, Part.TYRE, 1)
	for e: float in [-1.0, 1.0]:
		var line: Array = [Vector2(0.0, 0.03), Vector2(0.215, 0.03), Vector2(0.225, 0.11), Vector2(0.25, 0.108)]
		if e > 0:
			line = line.map(func(p: Vector2) -> Vector2: return Vector2(p.x, p.y))
			line.reverse()
		else:
			line = line.map(func(p: Vector2) -> Vector2: return Vector2(p.x, -p.y))
		if simple:
			turn.call(line, HUB.darkened(0.45), Part.ALLOY, 3 + int(e))
			continue
		turn.call(line.slice(0, 2) if e > 0 else line.slice(2, 4), HUB, Part.ALLOY, 3 + int(e))
		turn.call(line.slice(1, 4) if e > 0 else line.slice(0, 3), Color(0.12, 0.12, 0.13), Part.ALLOY, 8 + int(e))
	st.generate_normals()
	st.index()
	var m := st.commit()
	if not simple:
		var full := SurfaceTool.new()
		full.begin(Mesh.PRIMITIVE_TRIANGLES)
		for e: float in [-1.0, 1.0]:
			for i in 5:
				for k: float in [-0.13, 0.13]:
					var a := TAU * i / 5.0 + k
					var spoke := BoxMesh.new()
					spoke.size = Vector3(0.2, 0.03, 0.03)
					_put(full, spoke, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, e * 0.12), Vector3(cos(a) * 0.125, e * 0.082, sin(a) * 0.125)), HUB, Part.ALLOY)
			var cap := CylinderMesh.new()
			cap.top_radius = 0.045
			cap.bottom_radius = 0.045
			cap.height = 0.05
			cap.radial_segments = 10
			cap.rings = 0
			_put(full, cap, Transform3D(Basis.IDENTITY, Vector3(0, e * 0.075, 0)), HUB.darkened(0.3), Part.ALLOY)
		full.index()
		var both := SurfaceTool.new()
		both.begin(Mesh.PRIMITIVE_TRIANGLES)
		both.append_from(m, 0, Transform3D.IDENTITY)
		both.append_from(full.commit(), 0, Transform3D.IDENTITY)
		m = both.commit()
	m.surface_set_material(0, material(&"sedan"))
	_meshes[key] = m
	return m

static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, color: Color, part: int) -> void:
	var b := BoxMesh.new()
	b.size = size
	_put(st, b, Transform3D(Basis.IDENTITY, centre), color, part)

static func _put(st: SurfaceTool, m: PrimitiveMesh, xf: Transform3D, color: Color, part: int) -> void:
	var a := m.get_mesh_arrays()
	var nb := xf.basis.inverse().transposed()
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(Color(color, part * 0.1))
		st.set_normal((nb * (a[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
		st.add_vertex(xf * (a[Mesh.ARRAY_VERTEX][i] as Vector3))
