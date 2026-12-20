class_name Burst
extends Node3D
## A fire burst (a bomb going off): an expanding glowing ball that fades, a flash light, and a
## few sparks thrown out. Frees itself.

const LIFE := 0.7

var radius := 3.0
var tint := Color(1, 1, 1)   ## multiplies the fire colours (blue for an energy blast)
var _t := 0.0
var _ball := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()
var _light := OmniLight3D.new()

static func spawn(parent: Node, at: Vector3, r: float, p_tint := Color(1, 1, 1)) -> Burst:
	var b := Burst.new()
	b.radius = r
	b.tint = p_tint
	parent.add_child(b)
	b.global_position = at
	return b

func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	_ball.mesh = sphere
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.albedo_color = Color(1.0, 0.55, 0.15, 0.9)
	_ball.material_override = _mat
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball)
	_light.light_color = Color(1.0, 0.6, 0.25) * tint
	_light.light_energy = 12.0
	_light.omni_range = radius * 4.0
	add_child(_light)
	_ball.scale = Vector3.ONE * 0.1

func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / LIFE, 0.0, 1.0)
	_ball.scale = Vector3.ONE * lerpf(0.2, radius, 1.0 - pow(1.0 - f, 3.0))
	var c := Color(1.0, lerpf(0.75, 0.2, f), lerpf(0.3, 0.05, f)) if tint == Color(1, 1, 1) else tint.lerp(tint.darkened(0.6), f)
	c.a = 0.9 * (1.0 - f)
	_mat.albedo_color = c
	_light.light_energy = 12.0 * (1.0 - f)
	if _t >= LIFE:
		queue_free()
