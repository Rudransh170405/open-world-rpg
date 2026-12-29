class_name PlantKit
extends RefCounted
## Builds the trees, bushes and rocks (Cell.TREES), each 1 m high, and the simple forms of them that
## are seen from afar (Cell.FAR). Seeded, so they come out the same every time.

const SHEET := {&"oak": Vector2(0, 0), &"birch": Vector2(0.5, 0), &"fir": Vector2(0, 0.5), &"bark": Vector2(0.5, 0.5)}

var st: SurfaceTool
var rng := RandomNumberGenerator.new()
var mid := Vector3.ZERO      ## the crown's middle, for its light
var low := 0.0
var high := 1.0

static func build_all() -> void:
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://world/land/materials/foliage.gdshader")
	leaves.set_shader_parameter("sheet", load("res://assets/plants/trees.webp"))
	BuildKit.save(leaves, "res://world/land/materials/foliage.tres")
	leaves = ResourceLoader.load("res://world/land/materials/foliage.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = load("res://assets/ground/rock.webp")
	stone.normal_enabled = true
	stone.normal_texture = load("res://assets/ground/rock_n.webp")
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.28
	stone.roughness = 0.9
	BuildKit.save(stone, "res://world/land/materials/stone.tres")
	stone = ResourceLoader.load("res://world/land/materials/stone.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	for i in Cell.TREES.size():
		var k := PlantKit.new()
		k.rng.seed = 77 + i
		_keep(k._near(i), stone if i >= Cell.ROCKS else leaves, Cell.TREES[i])
		if Cell.FAR[i] != "":
			var f := PlantKit.new()
			f.rng.seed = 177 + i
			_keep(f._far(i), leaves, Cell.FAR[i])

static func _keep(s: SurfaceTool, m: Material, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	s.index()
	var mesh := s.commit()
	mesh.surface_set_material(0, m)
	BuildKit.save(mesh, path)

func _near(i: int) -> SurfaceTool:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match i:
		0: _broad(&"oak", Vector3(0, 0.64, 0), Vector3(0.36, 0.31, 0.36), 17, 0.40, 0.026, 0.42)
		1: _broad(&"birch", Vector3(0, 0.66, 0), Vector3(0.22, 0.32, 0.22), 14, 0.30, 0.016, 0.5)
		2: _broad(&"birch", Vector3(0, 0.54, 0), Vector3(0.085, 0.42, 0.085), 14, 0.20, 0.018, 0.4)
		3: _fir()
		4:   # a bush
			mid = Vector3(0, 0.35, 0)
			high = 0.9
			for k in 7:
				var a := k * 2.4
				_cluster(&"oak", Vector3(cos(a) * 0.36 * sqrt(k / 7.0), 0.42 + 0.16 * sin(k * 1.9), sin(a) * 0.36 * sqrt(k / 7.0)), 0.8, 0.35)
		_: _rock(i)
	return st

## Seen from more than a hundred metres: two crossed pictures of it.
func _far(i: int) -> SurfaceTool:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	mid = Vector3(0, 0.55, 0)
	for k in 2:
		var side := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
		match i:
			3: _quad(&"fir", Vector3(0, 0.5, 0), side * 0.36, Vector3.UP * 0.5, 0.3)
			4: _quad(&"oak", Vector3(0, 0.42, 0), side * 0.62, Vector3.UP * 0.5, 0.3)
			_:
				var w: float = [0.44, 0.31, 0.15][i]
				_quad(&"oak" if i == 0 else &"birch", Vector3(0, 0.62, 0), side * w, Vector3.UP * 0.40, 0.3)
				_quad(&"bark", Vector3(0, 0.14, 0), side * 0.02, Vector3.UP * 0.16, 0.0)
	return st

func _v(p: Vector3, uv: Vector2, at: StringName, sway: float, n: Vector3) -> void:
	var open := clampf(0.25 + 0.75 * (p.y - low) / maxf(high - low, 0.01), 0.0, 1.0) * clampf(0.45 + (p - mid).length() * 1.9, 0.0, 1.0)
	st.set_color(Color(sway, open if at != &"bark" else 0.55, 0))
	st.set_uv(SHEET[at] + Vector2(0.004, 0.004) + uv * 0.492)
	st.set_normal(n)
	st.add_vertex(p)

func _quad(at: StringName, c: Vector3, side: Vector3, up: Vector3, sway: float) -> void:
	var p := [c - side - up, c + side - up, c + side + up, c - side + up]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for j: int in [0, 2, 1, 0, 3, 2]:
		var n: Vector3 = (p[j] - mid + Vector3(0, 0.12, 0)).normalized()
		_v(p[j], uv[j], at, sway, n)

## Three leaf sprays through one point, turned at random.
func _cluster(at: StringName, c: Vector3, size: float, sway: float) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
	for k in 3:
		var q := b * Basis(Vector3.UP, k * PI / 3.0) * Basis(Vector3.RIGHT, 0.35 * (k - 1))
		_quad(at, c, q.x * size * 0.5, q.y * size * 0.5, sway)

func _limb(a: Vector3, b: Vector3, r0: float, r1: float, sides := 6, sway := 0.0) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(d)
	for i in sides:
		var u0 := float(i) / sides
		var u1 := float(i + 1) / sides
		var n0 := x * cos(u0 * TAU) + z * sin(u0 * TAU)
		var n1 := x * cos(u1 * TAU) + z * sin(u1 * TAU)
		var long := a.distance_to(b)
		for v: Array in [[a + n0 * r0, Vector2(u0, 1), n0, 0.0], [a + n1 * r0, Vector2(u1, 1), n1, 0.0], [b + n1 * r1, Vector2(u1, 1 - long), n1, sway],
				[a + n0 * r0, Vector2(u0, 1), n0, 0.0], [b + n1 * r1, Vector2(u1, 1 - long), n1, sway], [b + n0 * r1, Vector2(u0, 1 - long), n0, sway]]:
			_v(v[0], Vector2(v[1].x, clampf(v[1].y, 0, 1)), &"bark", 0.0, v[2])

func _broad(leaf: StringName, c: Vector3, r: Vector3, count: int, size: float, thick: float, fork: float) -> void:
	mid = c - Vector3(0, r.y * 0.3, 0)
	low = c.y - r.y
	high = c.y + r.y
	_limb(Vector3(0, -0.02, 0), Vector3(0.004, fork, 0.003), thick, thick * 0.7, 7)
	_limb(Vector3(0.004, fork, 0.003), c + Vector3(0, r.y * 0.4, 0), thick * 0.7, thick * 0.2, 5)
	for i in count:   # spread evenly over the crown (a Fibonacci ball), some inside
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var a := i * 2.399963
		var deep := 0.62 + 0.38 * float(i % 3 != 0)
		var p := c + Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * r * deep * rng.randf_range(0.72, 0.9)
		if i % 4 == 0 and r.x > 0.15:
			_limb(Vector3(0.004, fork * rng.randf_range(0.8, 1.05), 0.003), p, thick * 0.4, thick * 0.12, 4)
		_cluster(leaf, p, size * rng.randf_range(0.85, 1.12), 0.35 + 0.4 * p.y)

func _fir() -> void:
	low = 0.05
	high = 1.0
	mid = Vector3(0, 0.3, 0)
	_limb(Vector3(0, -0.02, 0), Vector3(0, 0.95, 0), 0.02, 0.003, 6)
	for k in 3:   # the outline
		var side := Vector3(1, 0, 0).rotated(Vector3.UP, k * PI / 3.0)
		_quad(&"fir", Vector3(0, 0.53, 0), side * 0.31, Vector3.UP * 0.47, 0.3)
	for t in 5:   # branches lying in rings
		var y := 0.16 + t * 0.15
		var w := 0.27 * (1.0 - y) + 0.03
		for k in 5:
			var d := Vector3(1, 0, 0).rotated(Vector3.UP, k * TAU / 5.0 + t * 0.7)
			var side := Vector3(-d.z, 0, d.x)
			var c := Vector3(0, y, 0) + d * w * 0.55 - Vector3(0, w * 0.22, 0)
			_quad(&"fir", c, side * w * 0.42, -(d * w * 0.55 - Vector3(0, w * 0.25, 0)), 0.45)

## A boulder: a ball with flats and dents, about 1 m across.
func _rock(i: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = 40 + i
	n.frequency = 0.9
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 7
	var a := ball.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var squash := Vector3(1.0, 0.72, 0.86) if i % 2 == 0 else Vector3(0.8, 1.0, 0.95)
	for k in v.size():
		var p := v[k]
		p *= 1.0 + 0.55 * n.get_noise_3dv(p * 1.6) + 0.2 * n.get_noise_3dv(p * 5.0)
		p.y = maxf(p.y, -0.32)
		v[k] = p * squash
	for k in range(0, a[Mesh.ARRAY_INDEX].size(), 3):
		var t := [v[a[Mesh.ARRAY_INDEX][k]], v[a[Mesh.ARRAY_INDEX][k + 1]], v[a[Mesh.ARRAY_INDEX][k + 2]]]
		var nr: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
		if nr.length_squared() < 1e-9:
			continue
		for q: Vector3 in t:
			st.set_normal(nr.normalized())
			st.add_vertex(q)
