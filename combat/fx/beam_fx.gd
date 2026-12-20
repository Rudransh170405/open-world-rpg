class_name BeamFx
extends Node3D
## A straight glowing beam (laser eyes, the energy blast): a bright core inside a softer glow,
## from `from` to `to`, that flares and fades over `life` s. Frees itself.

var from := Vector3.ZERO
var to := Vector3.FORWARD
var radius := 0.05
var color := Color(1, 0.2, 0.1)
var life := 0.3
var _t := 0.0
var _core := MeshInstance3D.new()
var _glow := MeshInstance3D.new()
var _core_mat := StandardMaterial3D.new()
var _glow_mat := StandardMaterial3D.new()
var _light := OmniLight3D.new()

static func spawn(parent: Node, p_from: Vector3, p_to: Vector3, p_radius: float, p_color: Color, p_life := 0.3) -> BeamFx:
	var b := BeamFx.new()
	b.from = p_from
	b.to = p_to
	b.radius = p_radius
	b.color = p_color
	b.life = p_life
	parent.add_child(b)
	return b

func _ready() -> void:
	var length := maxf(from.distance_to(to), 0.01)
	var dir := (to - from) / length
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	# the cylinder runs along its local Y
	var x := up.cross(dir).normalized()
	var z := x.cross(dir).normalized()
	global_transform = Transform3D(Basis(x, dir, z), (from + to) * 0.5)
	for pair: Array in [[_core, _core_mat, 0.45, Color(1, 1, 1).lerp(color, 0.25)], [_glow, _glow_mat, 1.0, color]]:
		var mi: MeshInstance3D = pair[0]
		var mat: StandardMaterial3D = pair[1]
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius * pair[2]
		cyl.bottom_radius = radius * pair[2]
		cyl.height = length
		cyl.radial_segments = 10
		cyl.rings = 1
		mi.mesh = cyl
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = pair[3]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_light.light_color = color
	_light.light_energy = 6.0
	_light.omni_range = 3.0 + radius * 10.0
	add_child(_light)
	_light.global_position = to

func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / life, 0.0, 1.0)
	var k := 1.0 - f * f
	var w := lerpf(1.25, 0.3, f)
	_core.scale = Vector3(w, 1, w)
	_glow.scale = Vector3(w, 1, w)
	_core_mat.albedo_color.a = k
	_glow_mat.albedo_color.a = 0.55 * k
	_light.light_energy = 6.0 * k
	if _t >= life:
		queue_free()
