extends SceneTree
## Builds the arsenal's weapon models as generated meshes (no downloads, no licence needed):
##   assets/weapons/arsenal/sword.tscn, great_sword.tscn, shield.tscn, katana.tscn, knife.tscn,
##   hammer.tscn, bow.tscn, arrow.tscn, bomb.tscn
## Katana, knife, hammer: like the swords (grip at the origin, along +X). Bow: grip at the origin,
## limbs along ±X, string on the -Y side. Arrow: along +X, tip at +X. Bomb: a ball at the origin.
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
var BLACK := _mat(Color(0.05, 0.05, 0.06), 0.0, 0.7)
var STRING := _mat(Color(0.9, 0.88, 0.8), 0.0, 0.9)
var FEATHER := _mat(Color(0.75, 0.12, 0.1), 0.0, 0.8)
var BOMB := _mat(Color(0.12, 0.13, 0.15), 0.4, 0.5)

## A ball of radius r at c.
func _ball(st: SurfaceTool, c: Vector3, r: float, rings := 8, sides := 14) -> void:
	for j in rings:
		var ta := PI * (float(j) / rings - 0.5)
		var tb := PI * (float(j + 1) / rings - 0.5)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var p := [Vector3(cos(a0) * cos(ta), sin(ta), sin(a0) * cos(ta)), Vector3(cos(a0) * cos(tb), sin(tb), sin(a0) * cos(tb)),
				Vector3(cos(a1) * cos(tb), sin(tb), sin(a1) * cos(tb)), Vector3(cos(a1) * cos(ta), sin(ta), sin(a1) * cos(ta))]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var q: Vector3 = p[k]
				st.set_normal(q)
				st.add_vertex(c + q * r)

## A tube through points (radius r).
func _tube(st: SurfaceTool, pts: Array, r: float, sides := 8) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var u := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized()
		var v := d.cross(u)
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var n0 := u * cos(a0) + v * sin(a0)
			var n1 := u * cos(a1) + v * sin(a1)
			var q := [a + n0 * r, b + n0 * r, b + n1 * r, a + n1 * r]
			var ns := [n0, n0, n1, n1]
			for m: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(ns[m])
				st.add_vertex(q[m])

func _katana() -> void:
	var root := Node3D.new()
	root.name = "Katana"
	_part(root, "Grip", BLACK, func(st: SurfaceTool) -> void: _cyl(st, -0.13, 0.13, 0.016, 0.015))
	_part(root, "Tsuba", GOLD, func(st: SurfaceTool) -> void: _cyl(st, 0.13, 0.14, 0.045, 0.045, 20))
	_part(root, "Blade", STEEL, func(st: SurfaceTool) -> void: _blade(st, 0.14, 0.14 + 0.72, 0.032, 0.008))
	_save(root, "katana.tscn")

func _knife() -> void:
	var root := Node3D.new()
	root.name = "Knife"
	_part(root, "Grip", BLACK, func(st: SurfaceTool) -> void: _cyl(st, -0.055, 0.055, 0.015, 0.014))
	_part(root, "Guard", DARK_STEEL, func(st: SurfaceTool) -> void: _box(st, Vector3(0.06, 0, 0), Vector3(0.01, 0.05, 0.02)))
	_part(root, "Blade", STEEL, func(st: SurfaceTool) -> void: _blade(st, 0.065, 0.065 + 0.19, 0.03, 0.006))
	_save(root, "knife.tscn")

func _hammer() -> void:
	var root := Node3D.new()
	root.name = "Hammer"
	_part(root, "Handle", WOOD, func(st: SurfaceTool) -> void: _cyl(st, -0.3, 0.55, 0.018, 0.02))
	_part(root, "Wrap", LEATHER, func(st: SurfaceTool) -> void: _cyl(st, -0.3, 0.05, 0.021, 0.021))
	_part(root, "Head", DARK_STEEL, func(st: SurfaceTool) -> void:
		_box(st, Vector3(0.62, 0, 0), Vector3(0.16, 0.3, 0.16))
		_box(st, Vector3(0.62, 0, 0), Vector3(0.18, 0.06, 0.18)))
	_part(root, "Bands", GOLD, func(st: SurfaceTool) -> void:
		_box(st, Vector3(0.62, 0.13, 0), Vector3(0.17, 0.02, 0.17))
		_box(st, Vector3(0.62, -0.13, 0), Vector3(0.17, 0.02, 0.17)))
	_save(root, "hammer.tscn")

func _bow() -> void:
	var root := Node3D.new()
	root.name = "Bow"
	var limb := []
	for i in 13:   # a recurve: out along ±X, bending toward +Y at the tips
		var f := float(i - 6) / 6.0
		limb.append(Vector3(f * 0.68, 0.12 * f * f - 0.03 * pow(f, 4.0) * 2.0, 0))
	_part(root, "Limbs", WOOD, func(st: SurfaceTool) -> void: _tube(st, limb, 0.014))
	_part(root, "Grip", LEATHER, func(st: SurfaceTool) -> void: _cyl(st, -0.06, 0.06, 0.02, 0.02))
	var tips: Array = [limb[0], limb[12]]
	_part(root, "String", STRING, func(st: SurfaceTool) -> void: _tube(st, tips, 0.002, 4))
	_save(root, "bow.tscn")

func _arrow() -> void:
	var root := Node3D.new()
	root.name = "Arrow"
	_part(root, "Shaft", WOOD, func(st: SurfaceTool) -> void: _cyl(st, -0.65, 0.0, 0.005, 0.005, 6))
	_part(root, "Head", DARK_STEEL, func(st: SurfaceTool) -> void: _cyl(st, 0.0, 0.06, 0.012, 0.0, 6))
	_part(root, "Fletching", FEATHER, func(st: SurfaceTool) -> void:
		_box(st, Vector3(-0.58, 0.015, 0), Vector3(0.1, 0.03, 0.002))
		_box(st, Vector3(-0.58, -0.015, 0), Vector3(0.1, 0.03, 0.002)))
	_save(root, "arrow.tscn")

func _bomb() -> void:
	var root := Node3D.new()
	root.name = "Bomb"
	_part(root, "Ball", BOMB, func(st: SurfaceTool) -> void: _ball(st, Vector3.ZERO, 0.06))
	_part(root, "Cap", DARK_STEEL, func(st: SurfaceTool) -> void: _cyl(st, 0.05, 0.075, 0.018, 0.018))
	_part(root, "Fuse", STRING, func(st: SurfaceTool) -> void: _tube(st, [Vector3(0.075, 0, 0), Vector3(0.09, 0.01, 0), Vector3(0.1, 0.025, 0)], 0.003, 4))
	_save(root, "bomb.tscn")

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
	_katana()
	_knife()
	_hammer()
	_bow()
	_arrow()
	_bomb()
	quit()
