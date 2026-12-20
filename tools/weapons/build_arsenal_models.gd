extends SceneTree
## Builds the arsenal's weapon models as generated meshes (no downloads, no licence needed):
##   assets/weapons/arsenal/sword.tscn, great_sword.tscn, shield.tscn
## Swords: origin at the middle of the grip, blade along +X, edge up/down (+Y), flat faces ±Z.
## Shield: origin at the arm strap, face toward +Z (away from the arm), up +Y.
## godot --headless --path . -s tools/weapons/build_arsenal_models.gd

const OUT := "res://assets/weapons/arsenal/"

func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

var STEEL := _mat(Color(0.82, 0.84, 0.88), 0.6, 0.3)
var DARK_STEEL := _mat(Color(0.4, 0.41, 0.45), 0.6, 0.4)
var GOLD := _mat(Color(0.86, 0.66, 0.3), 0.6, 0.35)
var LEATHER := _mat(Color(0.2, 0.11, 0.06), 0.0, 0.8)
var WOOD := _mat(Color(0.42, 0.26, 0.14), 0.0, 0.7)
var RED := _mat(Color(0.45, 0.06, 0.05), 0.0, 0.6)

func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var v := [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
		Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]
	var faces := [[0, 1, 2, 3, Vector3(0, 0, -1)], [5, 4, 7, 6, Vector3(0, 0, 1)], [4, 0, 3, 7, Vector3(-1, 0, 0)],
		[1, 5, 6, 2, Vector3(1, 0, 0)], [3, 2, 6, 7, Vector3(0, 1, 0)], [4, 5, 1, 0, Vector3(0, -1, 0)]]
	for f: Array in faces:
		var p := [c + (v[f[0]] as Vector3) * h, c + (v[f[1]] as Vector3) * h, c + (v[f[2]] as Vector3) * h, c + (v[f[3]] as Vector3) * h]
		st.set_normal(f[4])
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(p[i])

## A cylinder along +X from x0 to x1 (radius r0 -> r1).
func _cyl(st: SurfaceTool, x0: float, x1: float, r0: float, r1: float, sides := 12) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var n0 := Vector3(0, cos(a0), sin(a0))
		var n1 := Vector3(0, cos(a1), sin(a1))
		var q := [Vector3(x0, 0, 0) + n0 * r0, Vector3(x1, 0, 0) + n0 * r1, Vector3(x1, 0, 0) + n1 * r1, Vector3(x0, 0, 0) + n1 * r0]
		var ns := [n0, n0, n1, n1]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(ns[k])
			st.add_vertex(q[k])

## A double-edged blade along +X from x0 (width w) to a point at x1, with a central ridge.
func _blade(st: SurfaceTool, x0: float, x1: float, w: float, t: float) -> void:
	var tip := x1 - w * 1.6
	var steps := 8
	for side: float in [1.0, -1.0]:          # +Z face, -Z face
		for edge: float in [1.0, -1.0]:      # upper and lower half
			for i in steps:
				var a := lerpf(x0, tip, float(i) / steps)
				var b := lerpf(x0, tip, float(i + 1) / steps)
				var wa := w * 0.5 * lerpf(1.0, 0.82, float(i) / steps)
				var wb := w * 0.5 * lerpf(1.0, 0.82, float(i + 1) / steps)
				var ridge_a := Vector3(a, 0, side * t * 0.5)
				var ridge_b := Vector3(b, 0, side * t * 0.5)
				var edge_a := Vector3(a, edge * wa, 0)
				var edge_b := Vector3(b, edge * wb, 0)
				var n := Vector3(0, edge * t * 0.5, side * wa).normalized()
				var tri := [ridge_a, edge_a, edge_b, ridge_a, edge_b, ridge_b]
				if edge * side < 0.0:
					tri = [ridge_a, edge_b, edge_a, ridge_a, ridge_b, edge_b]
				for p: Vector3 in tri:
					st.set_normal(n)
					st.add_vertex(p)
			# the point
			var wl := w * 0.5 * 0.82
			var tri2 := [Vector3(tip, 0, side * t * 0.5), Vector3(tip, edge * wl, 0), Vector3(x1, 0, 0)]
			if edge * side < 0.0:
				tri2 = [tri2[0], tri2[2], tri2[1]]
			for p: Vector3 in tri2:
				st.set_normal(Vector3(0.3, edge * 0.3, side).normalized())
				st.add_vertex(p)

func _part(root: Node3D, name: String, mat: Material, build: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	build.call(st)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	mi.material_override = mat
	root.add_child(mi)
	mi.owner = root

func _save(root: Node3D, file: String) -> void:
	var ps := PackedScene.new()
	ps.pack(root)
	var e := ResourceSaver.save(ps, OUT + file)
	print("%s: %s" % [file, error_string(e)])
	root.free()

func _sword(file: String, grip: float, blade: float, width: float, guard: float, two_handed: bool) -> void:
	var root := Node3D.new()
	root.name = file.get_basename().to_pascal_case()
	var g0 := -grip * 0.5
	var g1 := grip * 0.5
	_part(root, "Grip", LEATHER, func(st: SurfaceTool) -> void: _cyl(st, g0, g1, 0.016, 0.015))
	_part(root, "Pommel", GOLD, func(st: SurfaceTool) -> void:
		_cyl(st, g0 - 0.035, g0 - 0.005, 0.022, 0.026)
		_cyl(st, g0 - 0.005, g0, 0.026, 0.016))
	_part(root, "Guard", GOLD, func(st: SurfaceTool) -> void:
		_box(st, Vector3(g1 + 0.012, 0, 0), Vector3(0.024, guard, 0.03))
		_cyl(st, g1, g1 + 0.03, 0.02, 0.018))
	_part(root, "Blade", STEEL, func(st: SurfaceTool) -> void: _blade(st, g1 + 0.024, g1 + 0.024 + blade, width, width * 0.2))
	if two_handed:
		_part(root, "Ricasso", DARK_STEEL, func(st: SurfaceTool) -> void: _box(st, Vector3(g1 + 0.08, 0, 0), Vector3(0.1, width * 0.7, width * 0.22)))
	_save(root, file)

func _shield() -> void:
	var root := Node3D.new()
	root.name = "Shield"
	var r := 0.3
	var depth := 0.06
	_part(root, "Face", WOOD, func(st: SurfaceTool) -> void:
		var rings := 6
		var sides := 28
		for j in rings:
			var ra := r * j / rings
			var rb := r * (j + 1) / rings
			var za := depth * (1.0 - pow(float(j) / rings, 2.0))
			var zb := depth * (1.0 - pow(float(j + 1) / rings, 2.0))
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var p := [Vector3(cos(a0) * ra, sin(a0) * ra, za), Vector3(cos(a0) * rb, sin(a0) * rb, zb),
					Vector3(cos(a1) * rb, sin(a1) * rb, zb), Vector3(cos(a1) * ra, sin(a1) * ra, za)]
				for k: int in [0, 2, 1, 0, 3, 2]:
					var q: Vector3 = p[k]
					st.set_normal(Vector3(q.x * 0.3, q.y * 0.3, 1.0).normalized())
					st.add_vertex(q)
		# back
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			for q: Vector3 in [Vector3.ZERO, Vector3(cos(a0) * r, sin(a0) * r, 0), Vector3(cos(a1) * r, sin(a1) * r, 0)]:
				st.set_normal(Vector3(0, 0, -1))
				st.add_vertex(q))
	_part(root, "Rim", DARK_STEEL, func(st: SurfaceTool) -> void:
		var sides := 40
		var rings := [[r - 0.012, 0.012], [r + 0.012, 0.012], [r + 0.012, -0.012], [r - 0.012, -0.012]]
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			for j in 4:
				var p0: Array = rings[j]
				var p1: Array = rings[(j + 1) % 4]
				var q := [Vector3(cos(a0) * p0[0], sin(a0) * p0[0], p0[1]), Vector3(cos(a0) * p1[0], sin(a0) * p1[0], p1[1]),
					Vector3(cos(a1) * p1[0], sin(a1) * p1[0], p1[1]), Vector3(cos(a1) * p0[0], sin(a1) * p0[0], p0[1])]
				var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
				var n: Vector3 = (mid - Vector3(cos((a0 + a1) * 0.5) * r, sin((a0 + a1) * 0.5) * r, 0)).normalized()
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(n)
					st.add_vertex(q[k]))
	_part(root, "Boss", STEEL, func(st: SurfaceTool) -> void:
		var sides := 16
		var rings := 4
		for j in rings:
			var ta := PI * 0.5 * j / rings
			var tb := PI * 0.5 * (j + 1) / rings
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var br := 0.07
				var p := [Vector3(cos(a0) * cos(ta), sin(a0) * cos(ta), sin(ta)) * br, Vector3(cos(a0) * cos(tb), sin(a0) * cos(tb), sin(tb)) * br,
					Vector3(cos(a1) * cos(tb), sin(a1) * cos(tb), sin(tb)) * br, Vector3(cos(a1) * cos(ta), sin(a1) * cos(ta), sin(ta)) * br]
				for k: int in [0, 2, 1, 0, 3, 2]:
					var q: Vector3 = p[k]
					st.set_normal(q.normalized())
					st.add_vertex(q + Vector3(0, 0, depth - 0.01)))
	_part(root, "Band", RED, func(st: SurfaceTool) -> void:
		_box(st, Vector3(0, 0, depth * 0.75), Vector3(r * 1.7, 0.05, 0.012)))
	_part(root, "Strap", LEATHER, func(st: SurfaceTool) -> void:
		_box(st, Vector3(0, 0, -0.03), Vector3(0.05, 0.22, 0.02)))
	_save(root, "shield.tscn")

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_sword("sword.tscn", 0.17, 0.78, 0.048, 0.2, false)
	_sword("great_sword.tscn", 0.3, 1.15, 0.062, 0.3, true)
	_shield()
	quit()
