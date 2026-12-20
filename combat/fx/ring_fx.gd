class_name RingFx
extends Node3D
## A shockwave ring along the ground: a glowing band that races out to `radius` m and fades, with
## a flash. Frees itself.

const LIFE := 0.45

var radius := 6.0
var color := Color(0.6, 0.8, 1.0)
var _t := 0.0
var _ring := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()
var _light := OmniLight3D.new()

static func spawn(parent: Node, at: Vector3, r: float, c := Color(0.6, 0.8, 1.0)) -> RingFx:
	var fx := RingFx.new()
	fx.radius = r
	fx.color = c
	parent.add_child(fx)
	fx.global_position = at
	return fx

func _ready() -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.rings = 48
	t.ring_segments = 8
	_ring.mesh = t
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.albedo_color = color
	_ring.material_override = _mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.15
	add_child(_ring)
	_light.light_color = color
	_light.light_energy = 10.0
	_light.omni_range = radius * 1.5
	_light.position.y = 1.0
	add_child(_light)

func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / LIFE, 0.0, 1.0)
	var r := lerpf(0.3, radius, 1.0 - pow(1.0 - f, 2.0))
	_ring.scale = Vector3(r, lerpf(3.0, 1.0, f), r)
	_mat.albedo_color.a = 1.0 - f
	_light.light_energy = 10.0 * (1.0 - f)
	if _t >= LIFE:
		queue_free()
