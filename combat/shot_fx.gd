class_name ShotFx
extends Node3D
## Placeholder shot visuals for one WeaponHolder (real VFX in M7): a short bright tracer from the
## muzzle to the hit, a muzzle-flash light and a small impact mark. No physics, nothing pooled
## beyond one of each, so it costs one draw for a few frames per shot.

const TRACER_TIME := 0.05
const IMPACT_TIME := 0.4

var _tracer: MeshInstance3D
var _impact: MeshInstance3D
var _flash: OmniLight3D
var _tracer_left := 0.0
var _impact_left := 0.0

func _ready() -> void:
	top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.45)
	var box := BoxMesh.new()
	box.size = Vector3(0.02, 0.02, 1.0)
	box.material = mat
	_tracer = MeshInstance3D.new()
	_tracer.mesh = box
	_tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracer.visible = false
	add_child(_tracer)
	var imat := StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.albedo_color = Color(0.15, 0.13, 0.12)
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = imat
	_impact = MeshInstance3D.new()
	_impact.mesh = dot
	_impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_impact.visible = false
	add_child(_impact)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.5)
	_flash.light_energy = 3.0
	_flash.omni_range = 4.0
	_flash.visible = false
	add_child(_flash)

func bind(holder: WeaponHolder) -> void:
	holder.fired.connect(_on_fired)

func _on_fired(muzzle: Vector3, end: Vector3, hit: Dictionary) -> void:
	var len := muzzle.distance_to(end)
	if len > 0.05:
		_tracer.global_transform = Transform3D(Basis.looking_at(end - muzzle), (muzzle + end) * 0.5)
		_tracer.scale = Vector3(1, 1, len)
		_tracer.visible = true
		_tracer_left = TRACER_TIME
	_flash.global_position = muzzle
	_flash.visible = true
	if not hit.is_empty():
		_impact.global_position = end
		_impact.visible = true
		_impact_left = IMPACT_TIME

func _process(delta: float) -> void:
	if _tracer_left > 0.0:
		_tracer_left -= delta
		if _tracer_left <= 0.0:
			_tracer.visible = false
			_flash.visible = false
	if _impact_left > 0.0:
		_impact_left -= delta
		if _impact_left <= 0.0:
			_impact.visible = false
