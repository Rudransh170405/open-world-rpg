class_name CarModel
extends RefCounted
## Builds every car of the city from a few numbers: the look (one mesh with vertex colours, the
## same mesh with wheels for parked cars further off) and a drivable VehiclePawn made from
## sedan.tscn with its size, mass and engine changed. Cars point along +z; y = 0 is the axle-high
## body centre of sedan.tscn, the ground is GROUND below it.

const SEDAN := preload("res://actors/vehicle/sedan.tscn")
const GROUND := 0.66        ## m from the body centre down to the road
const GLASS := Color(0.07, 0.09, 0.12)
const TRIM := Color(0.06, 0.06, 0.07)
const LAMP := Color(1.0, 0.96, 0.82)
const TAIL := Color(0.75, 0.03, 0.03)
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
const PAINTS := [Color(0.75, 0.16, 0.12), Color(0.85, 0.86, 0.87), Color(0.1, 0.1, 0.12), Color(0.45, 0.47, 0.5), Color(0.12, 0.24, 0.5),
	Color(0.62, 0.64, 0.66), Color(0.1, 0.32, 0.26), Color(0.55, 0.42, 0.28), Color(0.5, 0.08, 0.12), Color(0.35, 0.5, 0.62)]
## What stands at the kerb: kind, weight.
const STREET := [[&"sedan", 5.0], [&"hatch", 5.0], [&"suv", 3.5], [&"van", 1.4], [&"pickup", 1.4], [&"sport", 0.7], [&"taxi", 1.0]]

static var _meshes := {}
static var _mat: StandardMaterial3D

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

static func mesh(kind: StringName, paint: Color, wheels: bool) -> ArrayMesh:
	var live: Dictionary = LIVERIES.get(kind, {})
	var body: Color = live.get("body", paint)
	var key := [kind, body, wheels]
	if _meshes.has(key):
		return _meshes[key]
	var s := spec(kind)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l: float = s.len * 0.5
	var w: float = s.wid * 0.5
	var c: Array = s.cab
	# the body: bumper to bumper
	_hull(st, [Vector2(-l + 0.08, -0.3), Vector2(-l, 0.0), Vector2(-l + 0.06, s.belt - 0.04), Vector2(c[0], s.belt), Vector2(c[3], s.belt),
			Vector2(l - 0.35, s.hood), Vector2(l - 0.04, s.hood - 0.14), Vector2(l, -0.05), Vector2(l - 0.1, -0.3)], w, s, body)
	# windows all round, a roof on top, the pillars between
	_hull(st, [Vector2(c[0], s.belt), Vector2(c[1], s.roof), Vector2(c[2], s.roof), Vector2(c[3], s.belt)], w * 0.985, s, GLASS)
	_hull(st, [Vector2(c[1] - 0.05, s.roof - 0.03), Vector2(c[1] + 0.05, s.roof + 0.04), Vector2(c[2] - 0.1, s.roof + 0.04), Vector2(c[2] + 0.08, s.roof - 0.03)], w, s, body)
	for z: float in ([(c[1] + c[2]) * 0.5 - 0.1] if not s.has("box") else []):
		_hull(st, [Vector2(z - 0.06, s.belt), Vector2(z - 0.06, s.roof), Vector2(z + 0.06, s.roof), Vector2(z + 0.06, s.belt)], w * 0.995, s, body)
	if s.has("box"):
		var b: Array = s.box
		var load_color := body if kind != &"truck" else Color(0.88, 0.88, 0.86)
		_box(st, Vector3(0, (b[2] - 0.1) * 0.5, (b[0] + b[1]) * 0.5), Vector3(s.wid - 0.04, b[2] + 0.1, b[1] - b[0]), load_color)
		_box(st, Vector3(0, b[2] * 0.5, b[0] - 0.01), Vector3(0.03, b[2] - 0.2, 0.03), TRIM)
	if s.has("bed"):
		var b: Array = s.bed
		_box(st, Vector3(0, s.belt + 0.005, (b[0] + b[1]) * 0.5), Vector3(s.wid - 0.35, 0.02, b[1] - b[0] - 0.1), TRIM)
		for x: float in [-1.0, 1.0]:
			_box(st, Vector3(x * (w - 0.08), s.belt + 0.1, (b[0] + b[1]) * 0.5), Vector3(0.12, 0.22, b[1] - b[0]), body)
		_box(st, Vector3(0, s.belt + 0.1, b[0]), Vector3(s.wid - 0.06, 0.22, 0.1), body)
	# sills, bumpers, lamps, plates, mirrors, handles
	_box(st, Vector3(0, -0.3, 0), Vector3(s.wid - 0.1, 0.14, s.len - 0.5), TRIM)
	for e: float in [-1.0, 1.0]:
		_box(st, Vector3(0, -0.2, e * (l - 0.02)), Vector3(s.wid - 0.12, 0.16, 0.1), TRIM)
		_box(st, Vector3(0, -0.02 if e > 0 else 0.08, e * (l + 0.005)), Vector3(0.5, 0.11, 0.02), Color(0.9, 0.9, 0.85))
		for x: float in [-1.0, 1.0]:
			_box(st, Vector3(x * (w - 0.24), s.hood - 0.17 if e > 0 else s.belt - 0.16, e * (l - 0.03)), Vector3(0.36, 0.13, 0.08), LAMP if e > 0 else TAIL)
	_box(st, Vector3(0, s.hood - 0.19, l - 0.02), Vector3(s.wid - 0.95, 0.12, 0.05), TRIM)
	for x: float in [-1.0, 1.0]:
		_box(st, Vector3(x * (w + 0.07), s.belt + 0.08, c[3] - 0.25), Vector3(0.16, 0.12, 0.09), body.darkened(0.3))
		_box(st, Vector3(x * (w + 0.004), s.belt - 0.12, (c[1] + c[2]) * 0.5 - 0.2), Vector3(0.02, 0.03, 0.16), HUB)
	if not live.is_empty():
		for x: float in [-1.0, 1.0]:
			_box(st, Vector3(x * w, 0.08, 0), Vector3(0.02, 0.16, s.len - 0.5), live.stripe)
	match kind:
		&"police":
			_box(st, Vector3(0.3, s.roof + 0.1, -0.3), Vector3(0.55, 0.12, 0.26), Color(0.05, 0.15, 0.9))
			_box(st, Vector3(-0.3, s.roof + 0.1, -0.3), Vector3(0.55, 0.12, 0.26), Color(0.85, 0.05, 0.05))
		&"ambulance":
			_box(st, Vector3(0, s.box[2] + 0.08, 0.6), Vector3(1.3, 0.14, 0.25), Color(0.05, 0.15, 0.9))
			for x: float in [-1.0, 1.0]:
				_box(st, Vector3(x * w, 0.85, -0.9), Vector3(0.02, 0.6, 0.2), live.stripe)
				_box(st, Vector3(x * w, 0.85, -0.9), Vector3(0.02, 0.2, 0.6), live.stripe)
		&"taxi":
			_box(st, Vector3(0, s.roof + 0.12, -0.3), Vector3(0.5, 0.16, 0.2), Color(1, 0.95, 0.75))
	if wheels:
		var tyre := _wheel()
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				st.append_from(tyre, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x * (w - 0.06), 0.35 - GROUND, z * axle(s))))
	var m := st.commit()
	m.surface_set_material(0, material())
	_meshes[key] = m
	return m

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.35
		_mat.metallic_specular = 0.6
	return _mat

static func _wheel() -> ArrayMesh:
	if _meshes.has(&"wheel"):
		return _meshes[&"wheel"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[0.35, 0.24, TRIM], [0.21, 0.26, HUB], [0.07, 0.28, TRIM]]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = part[0]; cyl.bottom_radius = part[0]; cyl.height = part[1]
		cyl.radial_segments = 14; cyl.rings = 0
		var a := cyl.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			st.set_color(part[2])
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][i])
	var m := st.commit()
	m.surface_set_material(0, material())
	_meshes[&"wheel"] = m
	return m

static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, color: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	var a := b.get_mesh_arrays()
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(color)
		st.set_normal(a[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + centre)

## A side view (z, y) drawn out to both sides, leaning in above the window line.
static func _hull(st: SurfaceTool, side: Array, half: float, s: Dictionary, color: Color) -> void:
	var pts := PackedVector2Array(side)
	var area := 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	if area < 0.0:
		pts.reverse()
	var lean := func(p: Vector2, x: float) -> Vector3:
		return Vector3(x * half * (1.0 - 0.2 * clampf((p.y - s.belt) / 0.6, 0.0, 1.0)), p.y, p.x)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
		var n := (b - a).cross(c - a).normalized()
		if n.dot(out) < 0.0:
			var t := b
			b = c
			c = t
			n = -n
		st.set_color(color)
		st.set_normal(n)
		for v: Vector3 in [a, c, b]:   # Godot's front faces are clockwise
			st.add_vertex(v)
	var idx := Geometry2D.triangulate_polygon(pts)
	for x: float in [-1.0, 1.0]:
		for i in range(0, idx.size(), 3):
			tri.call(lean.call(pts[idx[i]], x), lean.call(pts[idx[i + 1]], x), lean.call(pts[idx[i + 2]], x), Vector3(x, 0, 0))
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		var e := q - p
		var out := Vector3(0, -e.x, e.y)   # counter-clockwise: outside is to the right
		tri.call(lean.call(p, -1.0), lean.call(q, -1.0), lean.call(q, 1.0), out)
		tri.call(lean.call(p, -1.0), lean.call(q, 1.0), lean.call(p, 1.0), out)
