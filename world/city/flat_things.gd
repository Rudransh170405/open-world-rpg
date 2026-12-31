class_name FlatThings
extends Node3D
## Everything Cole has brought home, where it stands in the flat (Flat's own frame), and the plant
## by the window. OwnLife says what there is.

const BIG := ["player", "armchair", "lamp", "guitar"]    ## is brought by a van
const PAINTS := {&"white": ["white", Color(0.86, 0.85, 0.81)], &"blue": ["blue", Color(0.36, 0.5, 0.62)], &"ochre": ["yellow", Color(0.8, 0.63, 0.3)]}
const SMALL := ["robot", "radio", "watch", "harmonica", "glove", "torch", "sea"]   ## on the shelf over the bed
const PLANT := Vector3(2.75, 0.9, 3.42)
const WOOD := Color(0.4, 0.26, 0.16)
const BRASS := Color(0.75, 0.58, 0.28)
const SEEN := 45.0

var turning := false              ## a record is on
var _all := {}                    ## id -> Node3D
var _disc: Node3D
var _arm: Node3D
var _leaves: Node3D

func _ready() -> void:
	_wardrobe()
	_stove()
	var shelf := _new("shelf")
	_box(shelf, Vector3(-4.36, 1.42, -1.7), Vector3(0.24, 0.035, 2.0), WOOD)
	var pot := _new("plant")
	_put(pot, Activity.rod(0.075, 0.105, 0.2, Color(0.66, 0.34, 0.22)), PLANT + Vector3(0, 0.1, 0))
	_put(pot, Activity.rod(0.09, 0.09, 0.01, Color(0.16, 0.1, 0.06)), PLANT + Vector3(0, 0.196, 0))
	_leaves = Node3D.new()
	_leaves.position = PLANT + Vector3(0, 0.2, 0)
	pot.add_child(_leaves)
	plant_size(0.15)

func _process(delta: float) -> void:
	if _disc != null and turning:
		_disc.rotate_y(-3.5 * delta)
	if _arm != null:
		_arm.rotation.y = move_toward(_arm.rotation.y, 0.55 if turning else 0.0, delta * 1.2)

func has(id: String) -> bool:
	return _all.has(id)

func show_all(own: Dictionary, album: bool) -> void:
	var want: Array = own.keys().filter(func(k: String) -> bool: return k in BIG or k in SMALL or k in ["kite", "dance"] or k.begins_with("paint_"))
	if album:
		want.append("page")
	for id: String in _all.keys():
		if id not in ["wardrobe", "stove", "shelf", "plant"] and id not in want:
			(_all[id] as Node).queue_free()
			_all.erase(id)
	for id: String in want:
		if not _all.has(id):
			_make(id)

func paint_walls(id: StringName) -> void:
	var c: Color = PAINTS[id][1] if PAINTS.has(id) else Flat.PAPER
	roll(c, c, Vector3.ZERO, 0.0)

## While he paints: `reach` m round the point `at` are done.
func roll(was: Color, fresh: Color, at: Vector3, reach: float) -> void:
	var w := (get_parent() as Flat).walls
	w.set_shader_parameter(&"was", was)
	w.set_shader_parameter(&"fresh", fresh)
	w.set_shader_parameter(&"centre", at)
	w.set_shader_parameter(&"reach", reach)

## 0 = a brown stick, 1 = a green bush.
func plant_size(k: float) -> void:
	if _leaves == null:
		return
	for n in _leaves.get_children():
		n.queue_free()
	var green := Color(0.42, 0.36, 0.14).lerp(Color(0.16, 0.42, 0.13), smoothstep(0.1, 0.45, k))
	var tall := 0.16 + 0.4 * k
	var stem := Activity.rod(0.008, 0.006, tall, green.darkened(0.35))
	stem.position.y = tall * 0.5
	_leaves.add_child(stem)
	var n_ := 4 + int(18 * k)
	for i in n_:
		var up := 0.25 + 0.75 * (i + 1.0) / n_
		var long := 0.09 + 0.09 * k * (1.2 - 0.6 * up)
		var leaf := Activity.ball(0.5, green.lightened(0.12 * (i % 3)))
		leaf.scale = Vector3(0.045 + 0.02 * k, 0.012, long)
		var turn := Node3D.new()
		turn.position.y = tall * up
		turn.rotation = Vector3(0, i * 2.4, 0)
		leaf.position = Vector3(0, long * 0.12 * (2.0 * k - 1.0), long * 0.48)
		leaf.rotation.x = lerpf(0.9, -0.35, k)
		turn.add_child(leaf)
		_leaves.add_child(turn)

# --- building -----------------------------------------------------------------------------------------

func _new(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id.capitalize().replace(" ", "")
	add_child(n)
	_all[id] = n
	return n

func _put(n: Node3D, m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	m.position = at
	m.rotation = turn
	m.visibility_range_end = SEEN
	n.add_child(m)
	return m

func _box(n: Node3D, at: Vector3, size: Vector3, c: Color, metal := 0.0) -> MeshInstance3D:
	return _put(n, Activity.box(size, c, metal), at)

func _solid(n: Node3D, at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	n.add_child(b)

func _wardrobe() -> void:
	var n := _new("wardrobe")
	var at := Vector3(0.9, 1.0, -3.24)
	_box(n, at, Vector3(1.1, 2.0, 0.5), WOOD)
	_solid(n, at, Vector3(1.1, 2.0, 0.5))
	_box(n, at + Vector3(-0.27, 0, 0.255), Vector3(0.5, 1.9, 0.02), WOOD.lightened(0.12))
	_box(n, at + Vector3(0.27, 0, 0.255), Vector3(0.5, 1.9, 0.02), WOOD.lightened(0.12))
	_box(n, at + Vector3(0.27, 0.15, 0.268), Vector3(0.36, 1.4, 0.008), Color(0.75, 0.8, 0.82), 0.95)   # a mirror
	_box(n, at + Vector3(-0.05, 0, 0.275), Vector3(0.02, 0.14, 0.02), BRASS, 0.8)

func _stove() -> void:
	var n := _new("stove")
	_box(n, Vector3(4.08, 0.952, -0.35), Vector3(0.56, 0.02, 0.6), Color(0.07, 0.07, 0.08), 0.4)
	for z: float in [-0.5, -0.2]:
		_put(n, Activity.rod(0.1, 0.1, 0.012, Color(0.16, 0.15, 0.15), 0.6), Vector3(4.05, 0.966, z))

func _make(id: String) -> void:
	var n := _new(id)
	if id in SMALL:
		n.position = Vector3(-4.35, 1.44, -2.5 + 0.27 * SMALL.find(id))
		_small(n, id)
		return
	match id:
		"armchair":
			var c := Color(0.55, 0.3, 0.16)
			var o := Vector3(-3.6, 0, 2.3)
			_box(n, o + Vector3(0.08, 0.26, 0), Vector3(0.72, 0.36, 0.56), c)
			_box(n, o + Vector3(0.1, 0.42, 0), Vector3(0.66, 0.08, 0.54), c.lightened(0.12))
			_box(n, o + Vector3(-0.32, 0.62, 0), Vector3(0.2, 0.86, 0.86), c)
			for s: float in [-1.0, 1.0]:
				_box(n, o + Vector3(0.06, 0.38, s * 0.37), Vector3(0.74, 0.5, 0.18), c.darkened(0.08))
				_put(n, Activity.rod(0.09, 0.09, 0.74, c.darkened(0.08)), o + Vector3(0.06, 0.63, s * 0.37), Vector3(0, 0, PI * 0.5))
				_solid(n, o + Vector3(0.06, 0.36, s * 0.38), Vector3(0.74, 0.72, 0.17))
				for x: float in [-0.3, 0.36]:
					_put(n, Activity.rod(0.025, 0.02, 0.09, WOOD), o + Vector3(x, 0.045, s * 0.36))
			_box(n, o + Vector3(-0.15, 0.62, 0.06), Vector3(0.12, 0.34, 0.36), Color(0.75, 0.62, 0.3)).rotation.z = 0.25   # a cushion
			_solid(n, o + Vector3(-0.32, 0.52, 0), Vector3(0.2, 1.04, 0.86))
			_solid(n, o + Vector3(0.08, 0.23, 0), Vector3(0.7, 0.46, 0.56))
		"lamp":
			var o := Vector3(-4.12, 0, 1.55)
			_put(n, Activity.rod(0.15, 0.14, 0.03, BRASS, 0.7), o + Vector3(0, 0.015, 0))
			_put(n, Activity.rod(0.012, 0.012, 1.45, BRASS, 0.7), o + Vector3(0, 0.75, 0))
			var shade := Activity.rod(0.2, 0.12, 0.26, Color(0.95, 0.78, 0.42))
			var m := shade.mesh.surface_get_material(0) as StandardMaterial3D
			m.emission_enabled = true
			m.emission = Color(1.0, 0.72, 0.35)
			m.emission_energy_multiplier = 0.9
			_put(n, shade, o + Vector3(0, 1.55, 0))
			_solid(n, o + Vector3(0, 0.8, 0), Vector3(0.24, 1.6, 0.24))
			var l := OmniLight3D.new()
			l.position = o + Vector3(0.1, 1.5, 0)
			l.omni_range = 4.0
			l.light_energy = 0.8
			l.light_color = Color(1.0, 0.76, 0.45)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 25.0
			l.distance_fade_length = 10.0
			n.add_child(l)
		"player":
			var o := Vector3(-4.17, 0, 0.55)
			_box(n, o + Vector3(0, 0.38, 0), Vector3(0.5, 0.76, 0.95), WOOD)
			_solid(n, o + Vector3(0, 0.42, 0), Vector3(0.5, 0.84, 0.95))
			_box(n, o + Vector3(0.252, 0.36, 0), Vector3(0.01, 0.5, 0.8), Color(0.08, 0.06, 0.05))
			for i in 12:   # the records that aren't his came with it, empty sleeves
				_box(n, o + Vector3(0.245, 0.3, -0.34 + i * 0.058), Vector3(0.03, 0.31, 0.012), Color.from_hsv(fposmod(i * 0.37, 1.0), 0.45, 0.6))
			_box(n, o + Vector3(0, 0.81, 0), Vector3(0.42, 0.1, 0.5), Color(0.5, 0.2, 0.14))
			_disc = _put(n, Activity.rod(0.15, 0.15, 0.008, Color(0.03, 0.03, 0.035)), o + Vector3(0.0, 0.868, 0.05))
			(_disc as MeshInstance3D).mesh.surface_get_material(0).roughness = 0.25
			_put(_disc, Activity.rod(0.05, 0.05, 0.009, Color(0.85, 0.6, 0.2)), Vector3(0, 0.001, 0))
			_put(_disc, Activity.box(Vector3(0.05, 0.002, 0.012), Color(0.2, 0.12, 0.1)), Vector3(0.025, 0.0065, 0))
			_arm = Node3D.new()
			_arm.position = o + Vector3(-0.13, 0.885, -0.19)
			n.add_child(_arm)
			_put(_arm, Activity.box(Vector3(0.2, 0.01, 0.012), Color(0.8, 0.8, 0.82), 0.9), Vector3(0.1, 0, 0))
			for s: float in [-1.0, 1.0]:
				_box(n, o + Vector3(0.02, 0.9, s * 0.37), Vector3(0.24, 0.28, 0.18), WOOD.darkened(0.3))
				_put(n, Activity.rod(0.065, 0.065, 0.01, Color(0.05, 0.05, 0.05)), o + Vector3(0.143, 0.88, s * 0.37), Vector3(0, 0, PI * 0.5))
		"dance":
			_box(n, Vector3(-4.0, 0.52, 1.08), Vector3(0.31, 0.31, 0.012), Color(0.85, 0.25, 0.5)).rotation.x = -0.18
			_box(n, Vector3(-4.0, 0.52, 1.09), Vector3(0.16, 0.16, 0.012), Color(0.98, 0.85, 0.25)).rotation = Vector3(-0.18, 0, 0.6)
			n.position.y = -0.36
		"guitar":
			var g := guitar()
			g.name = "Guitar"
			n.add_child(g)
			g.transform = Transform3D(Basis(Vector3(0.0, 0.985, 0.17), Vector3(1, 0, 0), Vector3(0, 0.17, -0.985)), Vector3(-2.35, 0.25, 3.1))
			_solid(n, Vector3(-2.35, 0.45, 3.14), Vector3(0.34, 0.9, 0.2))
		"kite":
			var k := _box(n, Vector3(-4.46, 1.95, 0.55), Vector3(0.012, 0.6, 0.6), Color(0.82, 0.2, 0.16))
			k.rotation.x = PI * 0.25
			_box(n, Vector3(-4.45, 1.95, 0.55), Vector3(0.012, 0.86, 0.02), Color(0.9, 0.8, 0.5))
			_box(n, Vector3(-4.45, 1.95, 0.55), Vector3(0.012, 0.02, 0.86), Color(0.9, 0.8, 0.5))
			for i in 4:
				_box(n, Vector3(-4.45, 1.48 - i * 0.08, 0.58 + 0.03 * (i % 2)), Vector3(0.01, 0.03, 0.09), [Color(0.95, 0.8, 0.2), Color(0.2, 0.5, 0.8)][i % 2])
		"page":   # "Our Neighbours", out of the paper
			_box(n, Vector3(-4.46, 1.62, 2.3), Vector3(0.02, 0.62, 0.84), WOOD.darkened(0.3))
			_box(n, Vector3(-4.447, 1.62, 2.3), Vector3(0.01, 0.56, 0.78), Color(0.88, 0.86, 0.79))
			for i in 7:
				_box(n, Vector3(-4.44, 1.68 - 0.19 * (i / 4), 2.02 + 0.187 * (i % 4)), Vector3(0.006, 0.15, 0.16), Color(0.3, 0.34, 0.26).lightened(0.09 * (i % 3)))
			var l := Label3D.new()
			l.text = "OUR NEIGHBOURS"
			l.font_size = 48
			l.pixel_size = 0.0013
			l.modulate = Color(0.1, 0.1, 0.1)
			l.outline_size = 0
			l.position = Vector3(-4.435, 1.83, 2.3)
			l.rotation.y = PI * 0.5
			l.visibility_range_end = SEEN
			n.add_child(l)
		_:
			if id.begins_with("paint_"):
				var i := PAINTS.keys().find(StringName(id.trim_prefix("paint_")))
				var o := Vector3(4.2, 0, 2.05 + 0.33 * i)
				_put(n, Activity.rod(0.13, 0.13, 0.27, Color(0.68, 0.69, 0.71), 0.7), o + Vector3(0, 0.135, 0))
				_put(n, Activity.rod(0.132, 0.132, 0.1, PAINTS.values()[i][1]), o + Vector3(0, 0.14, 0))

func _small(n: Node3D, id: String) -> void:
	match id:
		"robot":
			var c := Color(0.62, 0.66, 0.7)
			_box(n, Vector3(0, 0.12, 0), Vector3(0.07, 0.09, 0.1), c, 0.6)
			_box(n, Vector3(0, 0.2, 0), Vector3(0.06, 0.055, 0.065), Color(0.75, 0.25, 0.18), 0.4)
			for s: float in [-1.0, 1.0]:
				_box(n, Vector3(0, 0.035, s * 0.027), Vector3(0.055, 0.075, 0.035), c.darkened(0.2), 0.6)
				_box(n, Vector3(0.005, 0.12, s * 0.063), Vector3(0.03, 0.085, 0.022), Color(0.75, 0.25, 0.18), 0.4)
				_put(n, Activity.ball(0.009, Color(1, 0.85, 0.3)), Vector3(0.031, 0.205, s * 0.016))
		"radio":
			_box(n, Vector3(0, 0.075, 0), Vector3(0.1, 0.15, 0.23), Color(0.55, 0.32, 0.18))
			_box(n, Vector3(0.051, 0.08, -0.035), Vector3(0.004, 0.11, 0.13), Color(0.82, 0.74, 0.55))
			_put(n, Activity.rod(0.022, 0.022, 0.012, BRASS, 0.8), Vector3(0.055, 0.075, 0.075), Vector3(0, 0, PI * 0.5))
			_put(n, Activity.rod(0.002, 0.002, 0.24, Color(0.8, 0.8, 0.82), 0.9), Vector3(-0.03, 0.25, 0.08), Vector3(0.3, 0, 0))
		"watch":
			_put(n, Activity.rod(0.032, 0.032, 0.012, BRASS, 0.8), Vector3(0.0, 0.04, 0), Vector3(0, 0, PI * 0.5 - 0.3))
			_put(n, Activity.rod(0.026, 0.026, 0.013, Color(0.95, 0.94, 0.88)), Vector3(0.001, 0.04, 0), Vector3(0, 0, PI * 0.5 - 0.3))
			_box(n, Vector3(-0.03, 0.01, 0), Vector3(0.05, 0.02, 0.05), WOOD)
		"harmonica":
			_box(n, Vector3(0.02, 0.014, 0), Vector3(0.028, 0.022, 0.13), Color(0.8, 0.81, 0.83), 0.9)
			_box(n, Vector3(0.035, 0.014, 0), Vector3(0.003, 0.01, 0.12), Color(0.1, 0.1, 0.1))
		"glove":
			_box(n, Vector3(0.02, 0.016, 0), Vector3(0.1, 0.03, 0.08), Color(0.35, 0.16, 0.1))
			for i in 4:
				_box(n, Vector3(0.095, 0.014, -0.03 + 0.02 * i), Vector3(0.06, 0.02, 0.016), Color(0.35, 0.16, 0.1))
		"torch":
			_put(n, Activity.rod(0.018, 0.018, 0.14, Color(0.1, 0.1, 0.11), 0.5), Vector3(0.02, 0.02, 0), Vector3(PI * 0.5, 0, 0))
			_put(n, Activity.rod(0.02, 0.03, 0.05, Color(0.7, 0.12, 0.1)), Vector3(0.02, 0.03, 0.09), Vector3(PI * 0.5, 0, 0))
		"sea":
			_box(n, Vector3(0, 0.035, 0), Vector3(0.018, 0.07, 0.11), Color(0.2, 0.45, 0.6))
			_box(n, Vector3(0.01, 0.04, 0), Vector3(0.002, 0.03, 0.09), Color(0.95, 0.95, 0.9))

## Neck along +x, strings towards +z, the middle of the body at the origin.
static func guitar() -> Node3D:
	var n := Node3D.new()
	var c := Color(0.72, 0.42, 0.16)
	for b: Array in [[-0.1, 0.2, 0.0], [0.13, 0.15, 0.0]]:
		var rim := Activity.rod(b[1], b[1], 0.095, c.darkened(0.45))
		rim.position.x = b[0]
		rim.rotation.x = PI * 0.5
		n.add_child(rim)
		var top := Activity.rod(b[1] - 0.008, b[1] - 0.008, 0.1, c)
		top.position.x = b[0]
		top.rotation.x = PI * 0.5
		n.add_child(top)
	var hole := Activity.rod(0.05, 0.05, 0.102, Color(0.06, 0.04, 0.03))
	hole.position.x = 0.06
	hole.rotation.x = PI * 0.5
	n.add_child(hole)
	for q: Array in [[Vector3(0.48, 0, 0.045), Vector3(0.46, 0.05, 0.03), Color(0.2, 0.11, 0.07)], [Vector3(0.77, 0, 0.04), Vector3(0.14, 0.075, 0.022), Color(0.3, 0.17, 0.09)],
			[Vector3(-0.17, 0, 0.055), Vector3(0.03, 0.12, 0.012), Color(0.15, 0.09, 0.06)]]:
		var b := Activity.box(q[1], q[2])
		b.position = q[0]
		n.add_child(b)
	for i in 6:
		var s := Activity.box(Vector3(0.88, 0.0016, 0.0016), Color(0.85, 0.83, 0.75), 0.8)
		s.position = Vector3(0.27, -0.018 + 0.0072 * i, 0.066)
		n.add_child(s)
	return n
