class_name Look
extends RefCounted
## What Cole wears and how his hair is cut: every piece he can buy, and how it is put on his body.
## The avatar's own clothes are the ones he starts with; other shirts, trousers and hair are the same
## pieces in another cloth, shoes, glasses and the scarf are made here.

const CLOTH := preload("res://actors/character/cloth.gdshader")
const HAIR := preload("res://actors/character/hair.gdshader")
const SLOTS := [&"top", &"bottom", &"shoes", &"hair", &"cut", &"glasses", &"scarf"]
const SHOWN := {&"top": "shirt", &"bottom": "trousers", &"shoes": "shoes", &"hair": "colour of his hair", &"cut": "haircut", &"glasses": "glasses", &"scarf": "scarf"}
## slot -> id -> what it is called and looks like. The first is what he has from the beginning.
const ALL := {
	&"top": {
		&"own": {name = "the old light blue one"},
		&"white": {name = "a white one", color = Color(0.9, 0.9, 0.88)},
		&"black": {name = "a black one", color = Color(0.06, 0.06, 0.07)},
		&"wine": {name = "a dark red one", color = Color(0.4, 0.06, 0.09)},
		&"stripes": {name = "navy, with stripes", color = Color(0.88, 0.87, 0.83), second = Color(0.07, 0.1, 0.24), weave = 1},
		&"check": {name = "a checked one", color = Color(0.5, 0.1, 0.08), second = Color(0.08, 0.07, 0.07), weave = 2},
		&"green": {name = "olive green", color = Color(0.26, 0.29, 0.15)},
	},
	&"bottom": {
		&"own": {name = "the black shorts"},
		&"sand": {name = "sand-coloured shorts", color = Color(0.62, 0.53, 0.38)},
		&"blue": {name = "blue shorts", color = Color(0.13, 0.2, 0.38)},
		&"grey": {name = "grey shorts", color = Color(0.33, 0.34, 0.36)},
	},
	&"shoes": {
		&"own": {name = "the sandals"},
		&"white": {name = "white running shoes", color = Color(0.86, 0.86, 0.84), second = Color(0.7, 0.12, 0.1), sole = Color(0.93, 0.93, 0.9), high = 0.095},
		&"black": {name = "black running shoes", color = Color(0.05, 0.05, 0.06), second = Color(0.75, 0.75, 0.72), sole = Color(0.85, 0.85, 0.82), high = 0.095},
		&"boots": {name = "brown boots", color = Color(0.27, 0.15, 0.08), second = Color(0.16, 0.09, 0.05), sole = Color(0.06, 0.05, 0.05), high = 0.17},
	},
	&"hair": {
		&"own": {name = "his own red"},
		&"black": {name = "black", color = Color(0.045, 0.04, 0.04)},
		&"brown": {name = "dark brown", color = Color(0.17, 0.09, 0.05)},
		&"blond": {name = "blond", color = Color(0.72, 0.52, 0.27)},
		&"blue": {name = "blue, for a bet", color = Color(0.07, 0.2, 0.5)},
	},
	&"cut": {
		&"own": {name = "as it grows"},
		&"short": {name = "short", cut = 0.62},
	},
	&"glasses": {&"own": {name = "none"}, &"dark": {name = "the dark glasses"}},
	&"scarf": {&"own": {name = "none"}, &"red": {name = "the warm red scarf", color = Color(0.5, 0.08, 0.07)}, &"grey": {name = "the grey scarf", color = Color(0.35, 0.36, 0.38)}},
}
## The avatar's red in the hair shader, for a haircut in his own colour.
const RED := Color(0.24, 0.105, 0.055)
const PIECES := {&"top": "outfit_top", &"bottom": "outfit_bottom"}
const LEVEL := {&"top": 0.62, &"bottom": 0.012}

static func has(slot: StringName, id: StringName) -> bool:
	return ALL.has(slot) and ALL[slot].has(id)

static func worn(wear: Dictionary, slot: StringName) -> StringName:
	var id := StringName(wear.get(String(slot), "own"))
	return id if has(slot, id) else &"own"

## Dresses him as `wear` says ({"top": "white", ...}; what is missing is his own).
static func put_on(p: CharacterPawn, wear: Dictionary) -> void:
	var sk := p.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for slot: StringName in PIECES:
		var piece := sk.find_child(PIECES[slot], true, false) as MeshInstance3D
		piece.material_override = _cloth(piece, ALL[slot][worn(wear, slot)], LEVEL[slot])
	var hair := sk.find_child("haircut", true, false) as MeshInstance3D
	hair.material_override = _hair(hair, ALL[&"hair"][worn(wear, &"hair")], ALL[&"cut"][worn(wear, &"cut")])
	for n: String in ["LookShoes", "LookGlasses", "LookScarf"]:
		var old := sk.get_node_or_null(n)
		if old != null:
			sk.remove_child(old)
			old.queue_free()
	var shoes: Dictionary = ALL[&"shoes"][worn(wear, &"shoes")]
	(sk.find_child("outfit_shoes", true, false) as MeshInstance3D).visible = not shoes.has("color")
	if shoes.has("color"):
		_shoes(sk, shoes)
	if worn(wear, &"glasses") != &"own":
		_glasses(sk)
	if worn(wear, &"scarf") != &"own":
		_scarf(sk, ALL[&"scarf"][worn(wear, &"scarf")].color)

static func _cloth(piece: MeshInstance3D, d: Dictionary, level: float) -> Material:
	if not d.has("color"):
		return null
	var was := piece.mesh.surface_get_material(0) as BaseMaterial3D
	var m := ShaderMaterial.new()
	m.shader = CLOTH
	m.set_shader_parameter(&"cloth", was.albedo_texture)
	m.set_shader_parameter(&"bumps", was.normal_texture)
	m.set_shader_parameter(&"tint", d.color)
	m.set_shader_parameter(&"second", d.get("second", d.color))
	m.set_shader_parameter(&"weave", d.get("weave", 0))
	m.set_shader_parameter(&"level", level)
	return m

static func _hair(piece: MeshInstance3D, dye: Dictionary, cut: Dictionary) -> Material:
	if not dye.has("color") and not cut.has("cut"):
		return null
	var was := piece.mesh.surface_get_material(0) as BaseMaterial3D
	var m := ShaderMaterial.new()
	m.shader = HAIR
	m.set_shader_parameter(&"strands", was.albedo_texture)
	m.set_shader_parameter(&"bumps", was.normal_texture)
	m.set_shader_parameter(&"tint", dye.get("color", RED))
	m.set_shader_parameter(&"cut", cut.get("cut", 1.1))
	return m

# --- shoes ------------------------------------------------------------------------------------------

## The left foot of the avatar at rest, measured: z, its middle (x), half its width, top of the foot.
const FOOT := [[-0.118, 0.137, 0.018, 0.075], [-0.105, 0.137, 0.033, 0.11], [-0.08, 0.137, 0.041, 0.125], [-0.04, 0.146, 0.05, 0.135], [0.0, 0.167, 0.056, 0.128], [0.04, 0.19, 0.058, 0.094],
	[0.08, 0.193, 0.059, 0.07], [0.12, 0.196, 0.049, 0.054], [0.155, 0.186, 0.034, 0.042], [0.178, 0.181, 0.014, 0.03]]
const ROUND := 12

static func _shoes(sk: Skeleton3D, d: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := Skin.new()
	for b: String in ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase", "LeftLeg", "RightLeg"]:
		skin.add_named_bind(b, sk.get_bone_global_rest(sk.find_bone(b)).affine_inverse())
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		_loft(st, sg, s * 2, d.sole, 0.0125, 0.0, 0.032, d)
		_loft(st, sg, s * 2, d.color, 0.007, 0.026, 1.0, d)
		_shaft(st, sg, s, d)
	st.generate_normals()
	st.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.75
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "LookShoes"
	mi.mesh = st.commit()
	mi.material_override = mat
	sk.add_child(mi)
	mi.skin = skin
	mi.skeleton = NodePath("..")

## A skin over the foot's cross-sections from height `low` up to `high` or the instep.
static func _loft(st: SurfaceTool, sg: float, bone: int, c: Color, room: float, low: float, high: float, d: Dictionary) -> void:
	var rows: Array = []
	for f: Array in FOOT:
		var row: Array[Vector3] = []
		var top := minf(float(f[3]) + 0.014, high)
		for i in ROUND + 1:
			var a := PI * i / ROUND
			var x := cos(a) * (float(f[2]) + room)
			row.append(Vector3(sg * (float(f[1]) + x), low + (top - low) * pow(maxf(sin(a), 0.0), 0.55 if low > 0.0 else 0.2), float(f[0]) + signf(f[0]) * (room - 0.007) * (1.0 if absf(f[0]) > 0.1 else 0.0)))
		rows.append(row)
	for j in rows.size() - 1:
		for i in ROUND:
			var stripe: bool = low > 0.0 and (j == 5 and i in [1, 2, 9, 10] or j == 3 and i in [4, 5, 6, 7] or j == 4 and i in [5, 6])   # at the sides, and the laces
			for q: Array in [[j, i], [j + 1, i], [j + 1, i + 1], [j, i], [j + 1, i + 1], [j, i + 1]]:
				_vertex(st, rows[q[0]][q[1]], bone, d.second if stripe else c)
	for end in [0, rows.size() - 1]:
		var mid: Vector3 = (rows[end][0] + rows[end][ROUND]) * 0.5
		for i in ROUND:
			for v: Vector3 in [mid, rows[end][i], rows[end][i + 1]]:
				_vertex(st, v, bone, c)
	for j in rows.size() - 1:   # underneath
		for v: Vector3 in [rows[j][0], rows[j + 1][0], rows[j + 1][ROUND], rows[j][0], rows[j + 1][ROUND], rows[j][ROUND]]:
			_vertex(st, v, bone, c)

static func _vertex(st: SurfaceTool, v: Vector3, bone: int, c: Color) -> void:
	var toe := smoothstep(0.03, 0.075, v.z)
	st.set_color(c)
	st.set_bones(PackedInt32Array([bone, bone + 1, 0, 0]))
	st.set_weights(PackedFloat32Array([1.0 - toe, toe, 0.0, 0.0]))
	st.add_vertex(v)

## Round the ankle.
static func _shaft(st: SurfaceTool, sg: float, side: int, d: Dictionary) -> void:
	var y1: float = d.high + 0.035
	var ring := func(y: float, r: float, i: int) -> Vector3:
		var a := TAU * i / 16.0
		return Vector3(sg * (0.139 + 0.006 * (y - 0.1) / 0.1) + cos(a) * r, y, -0.052 + sin(a) * r * 1.18)
	for i in 16:
		var a: Vector3 = ring.call(0.07, 0.05, i)
		var b: Vector3 = ring.call(0.07, 0.05, i + 1)
		var e: Vector3 = ring.call(y1, 0.052, i)
		var f: Vector3 = ring.call(y1, 0.052, i + 1)
		for v: Vector3 in [a, b, f, a, f, e]:
			var up := smoothstep(0.09, 0.16, v.y)
			st.set_color(d.color)
			st.set_bones(PackedInt32Array([side * 2, 4 + side, 0, 0]))
			st.set_weights(PackedFloat32Array([1.0 - up, up, 0.0, 0.0]))
			st.add_vertex(v)

# --- glasses and scarf --------------------------------------------------------------------------------

## A holder on `bone` whose children are placed in the frame of the body at rest.
static func _on(sk: Skeleton3D, bone: String, name: String) -> Node3D:
	var att := BoneAttachment3D.new()
	att.name = name
	att.bone_name = bone
	sk.add_child(att)
	var n := Node3D.new()
	n.transform = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse()
	att.add_child(n)
	return n

static func _glasses(sk: Skeleton3D) -> void:
	var n := _on(sk, "Head", "LookGlasses")
	var black := Color(0.02, 0.02, 0.025)
	for s: float in [-1.0, 1.0]:
		var lens := Activity.ball(0.5, black)
		(lens.mesh as SphereMesh).material.roughness = 0.08
		lens.scale = Vector3(0.05, 0.04, 0.012)
		lens.position = Vector3(s * 0.034, 1.789, 0.119)
		lens.rotation = Vector3(0.1, s * 0.22, s * -0.06)
		n.add_child(lens)
		var from := Vector3(s * 0.057, 1.797, 0.112)
		var to := Vector3(s * 0.0885, 1.795, 0.0)
		var arm := Activity.box(Vector3(0.004, 0.007, from.distance_to(to)), black)
		arm.position = (from + to) * 0.5
		arm.basis = Basis.looking_at(to - from)
		n.add_child(arm)
	var bridge := Activity.box(Vector3(0.024, 0.005, 0.005), black)
	bridge.position = Vector3(0, 1.796, 0.123)
	n.add_child(bridge)

static func _scarf(sk: Skeleton3D, c: Color) -> void:
	var n := _on(sk, "Neck", "LookScarf")
	for i in 2:
		var t := TorusMesh.new()
		t.inner_radius = 0.062
		t.outer_radius = 0.118
		t.rings = 24
		t.ring_segments = 8
		var mi := Activity.part(t, c.darkened(0.12 * i))
		mi.position = Vector3(0, 1.605 + 0.026 * i, -0.022 + 0.012 * i)
		mi.rotation = Vector3(0.3 - 0.12 * i, 0, 0.06 - 0.12 * i)
		mi.scale = Vector3(1.04, 0.95, 1.0)
		n.add_child(mi)
	for i in 2:   # the ends, over his chest
		var e := Activity.box(Vector3(0.075, 0.26 - 0.05 * i, 0.018), c.darkened(0.1 * i))
		e.position = Vector3(0.04 - 0.06 * i, 1.45 + 0.02 * i, 0.128 + 0.012 * i)
		e.rotation = Vector3(-0.2, 0, 0.12 - 0.26 * i)
		n.add_child(e)
