class_name Rain
extends Node3D
## Rain round the camera, with its sound. The drops are worked out in the shader (rain.gdshader): they
## stay in the world when the camera moves. A small map of what is overhead (one ray per place,
## a few in every frame) keeps it out from under roofs and gives the splashes their ground; under
## a roof it sounds duller. `still` = the drops hang in the air (the other side).

const DROPS := 2600
const SPLASHES := 420
const PLACES := 16              ## places of the roof map along each side ..
const PLACE := 1.75             ## .. m each (both also in rain.gdshader)
const RAYS := 26                ## a frame, at most
const AGAIN := 6                ## of them look again at what is known (cells load)
const NOTHING := -1000.0
const MASK := Layers.WORLD_STATIC | Layers.TERRAIN

var still := false
var strength := 1.0
var wind := 0.4
var covered := false            ## a roof over the camera
var _clock := 0.0
var _sound: AudioStreamPlayer
var _left := -1.0
var _drops: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _mat: Array[ShaderMaterial] = []
var _heights := PackedFloat32Array()
var _of: Array[Vector2i] = []   ## which place of the world each entry holds
var _img: Image
var _tex: ImageTexture
var _next := 0
var _dull: AudioEffectLowPassFilter

static func start(parent: Node) -> Rain:
	var r := Rain.new()
	parent.add_child(r)
	return r

func _ready() -> void:
	name = "Rain"
	_heights.resize(PLACES * PLACES)
	_heights.fill(NOTHING)
	_of.resize(PLACES * PLACES)
	_of.fill(Vector2i(1 << 20, 0))
	_img = Image.create_from_data(PLACES, PLACES, false, Image.FORMAT_RF, _heights.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	_drops = _many(DROPS, 0.0)
	_splashes = _many(SPLASHES, 1.0)
	_sound = AudioStreamPlayer.new()
	_sound.stream = _loop()
	_sound.volume_db = -40.0
	_sound.bus = _bus()
	add_child(_sound)
	if _sound.stream != null:
		_sound.play()
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_look_up(cam.global_position, PLACES * PLACES)

func _many(n: int, splash: float) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://world/rain.gdshader")
	m.set_shader_parameter(&"splash", splash)
	m.set_shader_parameter(&"roofs", _tex)
	q.material = m
	_mat.append(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-15, -13, -15), Vector3(30, 26, 30))
	add_child(mi)
	return mi

static func _loop() -> AudioStream:
	var s := load("res://assets/audio/sfx/rain_loop.wav") as AudioStreamWAV
	if s != null:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s

## Its own bus, so it can sound as it does under a roof.
func _bus() -> StringName:
	var i := AudioServer.get_bus_index(&"Rain")
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, "Rain")
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	_dull = AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
	_dull.cutoff_hz = 18000.0
	return &"Rain"

func freeze_drops() -> void:
	still = true
	_sound.stop()

func stop() -> void:
	still = false
	_left = 1.0

func _process(delta: float) -> void:
	if not still:
		_clock += delta
	if _left > 0.0:
		_left -= delta
		strength = minf(strength, maxf(_left, 0.0))
		if _left <= 0.0:
			queue_free()
			return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		global_position = cam.global_position
		_look_up(cam.global_position, RAYS)
		covered = over(cam.global_position) > cam.global_position.y + 0.3
	_drops.multimesh.visible_instance_count = int(DROPS * clampf(strength, 0.0, 1.0))
	_splashes.multimesh.visible_instance_count = 0 if still else int(SPLASHES * clampf(strength, 0.0, 1.0))
	for m in _mat:
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"slant", 0.05 + 0.24 * wind)
	var db := lerpf(-27.0, -9.0, clampf(strength, 0.0, 1.0)) - (7.0 if covered else 0.0)
	_sound.volume_db = lerpf(_sound.volume_db, db if _left < 0.0 else -50.0, minf(1.0, delta * 3.0))
	if _dull != null:
		_dull.cutoff_hz = lerpf(_dull.cutoff_hz, 900.0 if covered else 18000.0, minf(1.0, delta * 4.0))

# --- what is overhead -------------------------------------------------------------------------------

static func _place(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / PLACE), floori(p.z / PLACE))

static func _slot(c: Vector2i) -> int:
	return posmod(c.y, PLACES) * PLACES + posmod(c.x, PLACES)

## The highest thing at this place, as far as it is known (NOTHING if not).
func over(p: Vector3) -> float:
	var c := _place(p)
	var i := _slot(c)
	return _heights[i] if _of[i] == c else NOTHING

func _look_up(eye: Vector3, most: int) -> void:
	var space := get_world_3d().direct_space_state
	var c0 := _place(eye) - Vector2i(PLACES / 2, PLACES / 2)
	var changed := false
	var done := 0
	for k in PLACES * PLACES:
		var c := c0 + Vector2i(k % PLACES, k / PLACES)
		var i := _slot(c)
		if _of[i] != c:
			_of[i] = c
			_heights[i] = _ray(space, c, eye.y)
			changed = true
			done += 1
			if done >= most:
				break
	for k in mini(AGAIN, most - done):
		_next = (_next + 1) % (PLACES * PLACES)
		var c := c0 + Vector2i(_next % PLACES, _next / PLACES)
		var i := _slot(c)
		if _of[i] == c:
			var h := _ray(space, c, eye.y)
			changed = changed or h != _heights[i]
			_heights[i] = h
	if changed:
		_img.set_data(PLACES, PLACES, false, Image.FORMAT_RF, _heights.to_byte_array())
		_tex.update(_img)

func _ray(space: PhysicsDirectSpaceState3D, c: Vector2i, y: float) -> float:
	var p := Vector3((c.x + 0.5) * PLACE, y, (c.y + 0.5) * PLACE)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 220.0, p + Vector3.DOWN * 40.0, MASK))
	return hit.position.y if not hit.is_empty() else NOTHING

# --- lightning ----------------------------------------------------------------------------------------

## A bolt from the clouds to `foot`, far away; gone in a quarter of a second.
static func bolt(parent: Node, foot: Vector3, rng: RandomNumberGenerator) -> void:
	var im := ImmediateMesh.new()
	var side := (foot - parent.get_viewport().get_camera_3d().global_position).cross(Vector3.UP).normalized()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var x := 0.0
	for i in 15:
		var y := 430.0 * (1.0 - i / 14.0)
		x += rng.randf_range(-17.0, 17.0)
		var w := lerpf(2.6, 0.9, i / 14.0)
		im.surface_add_vertex(side * (x - w) + Vector3.UP * y)
		im.surface_add_vertex(side * (x + w) + Vector3.UP * y)
	im.surface_end()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(1.6, 1.7, 2.2)
	var mi := MeshInstance3D.new()
	mi.name = "Bolt"
	mi.mesh = im
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = foot
	var t := mi.create_tween()
	t.tween_property(m, "albedo_color:a", 0.0, 0.25)
	t.tween_callback(mi.queue_free)
