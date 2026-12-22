class_name TramStop
extends StaticBody3D
## Otto Falk's tram stop on Harbour Street, with the little roof. Whole on the ordinary day; after
## it, what the crack left of it: a barrier, candles and photographs.

const AT := Vector3(584.3, 0.0, 140.0)

var broken := false: set = _set_broken
var _root: Node3D

func _ready() -> void:
	name = "TramStop"
	position = AT
	collision_layer = Layers.WORLD_STATIC
	collision_mask = 0
	if _root == null:
		_build()

func _set_broken(on: bool) -> void:
	if broken == on and _root != null:
		return
	broken = on
	if is_inside_tree():
		_build()

func _build() -> void:
	if _root != null:
		_root.queue_free()
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	_root = Node3D.new()
	add_child(_root)
	var green := Color(0.13, 0.3, 0.26)
	var wood := Color(0.5, 0.33, 0.2)
	if not broken:
		for z: float in [-2.3, 0.0, 2.3]:
			_box(Vector3(0, 1.25, z), Vector3(0.12, 2.5, 0.12), green)
		_box(Vector3(0.1, 2.56, 0), Vector3(2.3, 0.1, 5.6), green, true, 0.09)
		_box(Vector3(0.1, 2.68, 0), Vector3(1.5, 0.12, 5.0), green.lightened(0.12), false, 0.09)
		_box(Vector3(0, 2.3, 0), Vector3(0.1, 0.4, 3.6), Color(0.93, 0.9, 0.8), false)
		_sign("HARBOUR STREET", Vector3(0.07, 2.3, 0), PI * 0.5)
		_sign("HARBOUR STREET", Vector3(-0.07, 2.3, 0), -PI * 0.5)
		_box(Vector3(0, 0.45, 1.15), Vector3(0.45, 0.07, 1.9), wood)
		_box(Vector3(0, 0.22, 1.15), Vector3(0.08, 0.4, 1.5), green, false)
	else:
		_box(Vector3(0, 0.5, -2.3), Vector3(0.12, 1.0, 0.12), green, true, 0.25)
		_box(Vector3(0.1, 0.8, 2.3), Vector3(0.12, 1.6, 0.12), green, true, -0.2)
		_box(Vector3(0.5, 0.35, 0.2), Vector3(1.9, 0.1, 3.6), green, true, 0.35)
		for z: float in [-3.4, 3.4]:
			_box(Vector3(0, 0.9, z), Vector3(1.6, 0.22, 0.06), Color(0.9, 0.35, 0.1))
			for x: float in [-0.7, 0.7]:
				_box(Vector3(x, 0.45, z), Vector3(0.06, 0.9, 0.06), Color(0.7, 0.7, 0.7), false)
		for i in 11:   # one for each of them
			var p := Vector3(1.75 + 0.18 * (i % 3), 0.0, -1.6 + i * 0.32)
			_box(p + Vector3(0, 0.07, 0), Vector3(0.07, 0.14, 0.07), Color(0.95, 0.93, 0.85), false)
			_box(p + Vector3(0, 0.17, 0), Vector3(0.03, 0.06, 0.03), Color(1.0, 0.75, 0.3), false, 0.0, true)
			if i % 2 == 0:
				_box(p + Vector3(-0.2, 0.13, 0), Vector3(0.02, 0.24, 0.18), Color.from_hsv(0.07, 0.15 + 0.02 * i, 0.85), false, 0.3)

func _box(c: Vector3, size: Vector3, color: Color, solid := true, tilt := 0.0, glow := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.material = mat
	mi.mesh = b
	mi.position = c
	mi.rotation.z = tilt
	mi.visibility_range_end = 170.0
	_root.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		cs.position = c
		cs.rotation.z = tilt
		add_child(cs)

func _sign(t: String, at: Vector3, yaw: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = 0.0042
	l.modulate = Color(0.1, 0.15, 0.13)
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 60.0
	_root.add_child(l)
