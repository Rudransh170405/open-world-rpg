class_name Crack
extends Node3D
## A crack in the world: a jagged tear standing in the air, black inside, burning violet at the
## edges, that pulses, throws sparks and hums. Shades come out of it; sealed, it folds up.

var size := 1.0
var _edge: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0
var _closing := false
var _hum: AudioStreamPlayer3D

static func open_at(parent: Node, at: Vector3, s := 1.0) -> Crack:
	var c := Crack.new()
	c.size = s
	c.name = "Crack"
	parent.add_child(c)
	c.global_position = at
	return c

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 13.0 + global_position.z)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	const N := 11
	for i in N:
		var k := float(i) / (N - 1)
		var w := 0.62 * sin(PI * k) + 0.02
		var x := 0.24 * sin(k * 9.0) + rng.randf_range(-0.12, 0.12) * sin(PI * k)
		var y := 0.15 + 3.4 * k
		left.append(Vector3(x - w, y, 0))
		right.append(Vector3(x + w, y + rng.randf_range(-0.08, 0.08), 0))
	_edge = StandardMaterial3D.new()
	_edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_edge.albedo_color = Color(0.9, 0.35, 1.0)
	_edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.02, 0.0, 0.04)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	for turn: float in [0.0, 0.9]:   # two sheets, so it is seen from every side
		_sheet(left, right, black, turn)
		_sheet(_out(left, -1.0), left, _edge, turn)
		_sheet(right, _out(right, 1.0), _edge, turn)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.75, 0.3, 1.0)
	_light.omni_range = 11.0
	_light.position = Vector3(0, 1.7, 0.4)
	add_child(_light)
	scale = Vector3(0.05, 0.05, 0.05)
	create_tween().tween_property(self, "scale", Vector3.ONE * size, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = VehicleAudio.looped("crack_loop")
	_hum.unit_size = 5.0
	_hum.max_distance = 60.0
	_hum.volume_db = -6.0
	add_child(_hum)
	if _hum.stream != null:
		_hum.play()
	Sfx.play(self, "crack_open", global_position + Vector3.UP * 1.6)

## The burning rim: the outline pushed outward, wider in the middle.
func _out(side: PackedVector3Array, way: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in side.size():
		o.append(side[i] + Vector3(way * (0.03 + 0.11 * sin(PI * i / (side.size() - 1.0))), 0, 0))
	return o

func _sheet(l: PackedVector3Array, r: PackedVector3Array, mat: Material, turn: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in l.size():
		st.add_vertex(l[i])
		st.add_vertex(r[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _process(delta: float) -> void:
	_t += delta
	var p := 0.7 + 0.3 * sin(_t * 5.0) + 0.15 * sin(_t * 17.0)
	_edge.albedo_color = Color(0.75, 0.25, 0.95) * p + Color(0.15, 0, 0.1)
	_light.light_energy = 2.2 * p
	rotation.y += delta * 0.12

func close() -> void:
	if _closing:
		return
	_closing = true
	Sfx.play(get_parent(), "crack_close", global_position + Vector3.UP * 1.6)
	RingFx.spawn(get_parent(), global_position + Vector3.UP * 0.2, 7.0, Color(0.8, 0.4, 1.0))
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.02, 1.3, 0.02) * size, 0.6).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(queue_free)
