class_name Rain
extends GPUParticles3D
## Rain round the camera, with its sound. `still` = the drops hang in the air (the other side).

var still := false
var _sound: AudioStreamPlayer
var _left := -1.0

static func start(parent: Node) -> Rain:
	var r := Rain.new()
	parent.add_child(r)
	return r

func _ready() -> void:
	name = "Rain"
	amount = 900
	lifetime = 0.75
	preprocess = 0.75
	local_coords = false
	visibility_aabb = AABB(Vector3(-14, -12, -14), Vector3(28, 24, 28))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11, 0.5, 11)
	pm.direction = Vector3(0.08, -1, 0)
	pm.spread = 1.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	process_material = pm
	var q := BoxMesh.new()
	q.size = Vector3(0.012, 0.42, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.95, 0.34)
	q.material = m
	draw_pass_1 = q
	_sound = AudioStreamPlayer.new()
	_sound.stream = VehicleAudio.looped("rain_loop")
	_sound.volume_db = -13.0
	add_child(_sound)
	if _sound.stream != null:
		_sound.play()

func freeze_drops() -> void:
	still = true
	speed_scale = 0.0
	_sound.stop()

func stop() -> void:
	emitting = false
	_left = 1.0

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and not still:
		global_position = cam.global_position + Vector3.UP * 6.0 - cam.global_basis.z * 4.0
	if _left > 0.0:
		_left -= delta
		_sound.volume_db -= 30.0 * delta
		if _left <= 0.0:
			queue_free()
