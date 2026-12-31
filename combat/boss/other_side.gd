class_name OtherSide
extends Node3D
## The other side of a crack, round a boss fight: the same city, but it has come loose. Pieces of
## street hang in the air with their lamps still on, houses stand on their heads, a tram goes round
## and never arrives, and every clock says 18:41. Only to look at, all of it out of reach; built
## once out of a few multimeshes, so it costs next to nothing.

const SLABS := 26
const HOUSES := 22

var _slabs: Array = []          ## [node, start, speed]
var _tram: Node3D
var _t := 0.0
var _hang: Node3D
var _drop := 0.0

## The one there is, or a new one round `at`.
static func round_him(parent: Node, at: Vector3) -> OtherSide:
	var o := parent.get_tree().get_first_node_in_group(&"other_side") as OtherSide
	if o != null and not o.is_queued_for_deletion():
		return o
	o = OtherSide.new()
	parent.add_child(o)
	o.global_position = at
	return o

func _ready() -> void:
	add_to_group(&"other_side")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1841
	_hang = Node3D.new()
	add_child(_hang)
	_houses(rng)
	for i in SLABS:
		var s := _slab(rng, i)
		var a := i * TAU / SLABS * 3.0 + rng.randf() * 0.5
		var far := rng.randf_range(17.0, 46.0)
		var at := Vector3(cos(a) * far, rng.randf_range(4.0, 26.0), sin(a) * far)
		_hang.add_child(s)
		s.position = at
		s.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		_slabs.append([s, at, rng.randf_range(0.2, 0.5)])
	_clocks()
	_tram = _make_tram()
	add_child(_tram)
	scale = Vector3.ONE * 0.6
	create_tween().tween_property(self, "scale", Vector3.ONE, 2.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	_t += delta
	for s: Array in _slabs:
		(s[0] as Node3D).position.y = s[1].y + sin(_t * s[2] + s[1].x) * 0.9
	_hang.rotation.y += delta * 0.008
	var a := _t * 0.13
	_tram.position = Vector3(cos(a) * 34.0, 13.0 + sin(_t * 0.4) * 1.2, sin(a) * 34.0)
	_tram.rotation = Vector3(0.0, -a, 0.12 * sin(_t * 0.5))

## The street gives way: more of it goes up into the sky.
func break_away() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 14:
		var s := _slab(rng, i)
		var a := i * TAU / 14.0
		var at := Vector3(cos(a) * 15.5, -1.2, sin(a) * 15.5)
		add_child(s)
		s.position = at
		s.rotation = Vector3(rng.randf_range(-0.3, 0.3), -a, 0)
		var goal := at + Vector3(0, rng.randf_range(6.0, 15.0), 0) + Vector3(cos(a), 0, sin(a)) * 3.0
		var tw := s.create_tween()
		tw.tween_property(s, "position", goal, rng.randf_range(3.0, 6.0)).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: _slabs.append([s, goal, 0.35]))

func _slab(rng: RandomNumberGenerator, i: int) -> Node3D:
	var n := Node3D.new()
	var size := Vector3(rng.randf_range(3.0, 7.5), rng.randf_range(0.5, 1.1), rng.randf_range(3.0, 7.0))
	n.add_child(BossArena._box(size, Color(0.34, 0.31, 0.36)))
	var kerb := BossArena._box(Vector3(size.x, 0.12, 0.3), Color(0.45, 0.43, 0.47))
	kerb.position = Vector3(0, size.y * 0.5 + 0.06, size.z * 0.5 - 0.3)
	n.add_child(kerb)
	var under := BossArena._round(0.2, size.y * 2.5, minf(size.x, size.z) * 0.42, Color(0.27, 0.2, 0.22))
	under.position.y = -size.y * 1.6
	n.add_child(under)
	if i % 3 == 0:   # a lamp that still burns
		var post := BossArena._round(0.06, 4.0, 0.05, Color(0.1, 0.1, 0.11))
		post.position = Vector3(size.x * 0.3, 2.2, 0)
		n.add_child(post)
		var bulb := BossArena._box(Vector3(0.5, 0.16, 0.25), Color(1.0, 0.85, 0.55), 3.0)
		bulb.position = Vector3(size.x * 0.3 - 0.2, 4.2, 0)
		n.add_child(bulb)
	elif i % 3 == 1:   # a door with nothing behind it
		var d := BossArena._box(Vector3(1.0, 2.1, 0.1), [Color(0.55, 0.12, 0.12), Color(0.14, 0.3, 0.5), Color(0.2, 0.4, 0.22)][i % 9 / 3])
		d.position = Vector3(0, size.y * 0.5 + 1.05, 0)
		n.add_child(d)
		var f := BossArena._box(Vector3(1.2, 2.25, 0.06), Color(0.95, 0.8, 0.5), 1.6)
		f.position = Vector3(0, size.y * 0.5 + 1.1, -0.05)
		n.add_child(f)
	for c in n.get_children():   # too far up for their shadows to be missed
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## Houses hanging head down from the sky, with light in their windows.
func _houses(rng: RandomNumberGenerator) -> void:
	var wall := MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	wall.use_colors = true
	var bm := BoxMesh.new()
	wall.mesh = bm
	wall.instance_count = HOUSES
	var win := MultiMesh.new()
	win.transform_format = MultiMesh.TRANSFORM_3D
	win.mesh = BoxMesh.new()
	win.instance_count = HOUSES * 5
	for i in HOUSES:
		var a := i * TAU / HOUSES + rng.randf() * 0.15
		var far := rng.randf_range(48.0, 80.0)
		var size := Vector3(rng.randf_range(9.0, 15.0), rng.randf_range(16.0, 34.0), rng.randf_range(9.0, 14.0))
		var b := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		var at := Vector3(cos(a) * far, 52.0 - size.y * 0.5 + rng.randf_range(0.0, 10.0), sin(a) * far)
		wall.set_instance_transform(i, Transform3D(b.scaled_local(size), at))
		wall.set_instance_color(i, Color(0.36, 0.28, 0.4).lightened(rng.randf() * 0.15))
		for k in 5:
			win.set_instance_transform(i * 5 + k, Transform3D(b.scaled_local(Vector3(size.x * 0.8, 0.8, size.z + 0.3) if k % 2 == 0 else Vector3(size.x + 0.3, 0.8, size.z * 0.8)), at + b * Vector3(0, size.y * (0.36 - 0.18 * k), 0)))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(1.0, 0.72, 0.45)
	for q: Array in [[wall, m], [win, wm]]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = q[0]
		mi.material_override = q[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hang.add_child(mi)

## 18:41, wherever he looks.
func _clocks() -> void:
	for i in 5:
		var c := Node3D.new()
		var face := BossArena._round(2.4, 0.2, 2.4, Color(0.95, 0.9, 0.8))
		(face.material_override as StandardMaterial3D).emission_enabled = true
		(face.material_override as StandardMaterial3D).emission = Color(0.9, 0.8, 0.6)
		face.rotation.x = PI * 0.5
		c.add_child(face)
		for h: Array in [[1.2, 0.16, (18.0 + 41.0 / 60.0) / 12.0 * TAU], [1.9, 0.09, 41.0 / 60.0 * TAU]]:
			var hand := BossArena._box(Vector3(h[1], h[0], 0.06), Color(0.05, 0.04, 0.06))
			hand.rotation.z = -h[2]
			hand.position = Vector3(sin(h[2]), cos(h[2]), 0) * h[0] * 0.5 + Vector3(0, 0, 0.14)
			c.add_child(hand)
		_hang.add_child(c)
		var a := i * TAU / 5.0 + 0.3
		c.position = Vector3(cos(a) * 30.0, 12.0 + 3.5 * (i % 3), sin(a) * 30.0)
		c.look_at_from_position(c.position, c.position * 2.0 - Vector3(0, c.position.y, 0), Vector3.UP)   # its face to the middle

func _make_tram() -> Node3D:
	var n := Node3D.new()
	n.add_child(BossArena._box(Vector3(2.4, 2.6, 11.0), Color(0.72, 0.16, 0.12)))
	var w := BossArena._box(Vector3(2.45, 0.9, 10.0), Color(1.0, 0.85, 0.55), 1.8)
	w.position.y = 0.45
	n.add_child(w)
	var r := BossArena._box(Vector3(2.0, 0.3, 10.0), Color(0.9, 0.88, 0.8))
	r.position.y = 1.4
	n.add_child(r)
	return n
