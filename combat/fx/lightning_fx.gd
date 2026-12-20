class_name LightningFx
extends Node3D
## A lightning bolt from `from` to `to` (Architecture §3.7 effects): a jagged, branching ribbon
## re-drawn every flicker, additive and unshaded so it glows, a flash light at the strike point and
## a fade. Two crossed ribbons so it reads from any side. Frees itself.

const FLICKER := 0.045      ## s between re-draws of the jag
const SEGMENT := 0.35       ## m per jag

var from := Vector3.ZERO
var to := Vector3.ZERO
var color := Color(0.6, 0.8, 1.0)
var width := 0.06
var life := 0.35
var branches := 3
var _t := 0.0
var _next := 0.0
var _mesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _light := OmniLight3D.new()
var _rng := RandomNumberGenerator.new()

## Spawns a bolt under `parent` (world space points). Returns it.
static func strike(parent: Node, p_from: Vector3, p_to: Vector3, p_color := Color(0.6, 0.8, 1.0),
		p_width := 0.06, p_life := 0.35, p_branches := 3) -> LightningFx:
	var fx := LightningFx.new()
	fx.from = p_from
	fx.to = p_to
	fx.color = p_color
	fx.width = p_width
	fx.life = p_life
	fx.branches = p_branches
	parent.add_child(fx)
	return fx

## A bolt from the sky onto `point` with a bigger flash (the area cast).
static func from_sky(parent: Node, point: Vector3, p_color := Color(0.7, 0.85, 1.0)) -> LightningFx:
	var top := point + Vector3(randf_range(-3, 3), 28.0, randf_range(-3, 3))
	var fx := strike(parent, top, point, p_color, 0.16, 0.6, 6)
	fx._light.omni_range = 18.0
	fx._light.light_energy = 14.0
	return fx

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = false
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_light.light_color = color
	_light.omni_range = 7.0
	_light.light_energy = 6.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = to + Vector3.UP * 0.3
	_draw()

func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	var k := 1.0 - _t / life
	_light.light_energy *= 0.86
	_next -= delta
	if _next <= 0.0:
		_next = FLICKER
		_draw(k)

func _path(a: Vector3, b: Vector3, jag: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n := maxi(2, int(a.distance_to(b) / SEGMENT))
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := dir.cross(side).normalized()
	for i in n + 1:
		var f := float(i) / n
		var p := a.lerp(b, f)
		if i > 0 and i < n:
			var amp := jag * sin(PI * f)
			p += side * _rng.randf_range(-amp, amp) + up * _rng.randf_range(-amp, amp)
		pts.append(p)
	return pts

func _ribbon(pts: PackedVector3Array, w: float, c: Color) -> void:
	for axis in 2:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var o := d.cross(Vector3.UP if axis == 0 else Vector3.RIGHT).normalized() * w
			if o.length_squared() < 0.000001:
				o = d.cross(Vector3.FORWARD).normalized() * w
			_mesh.surface_set_color(c)
			_mesh.surface_add_vertex(pts[i] - o)
			_mesh.surface_set_color(c)
			_mesh.surface_add_vertex(pts[i] + o)
		_mesh.surface_end()

func _draw(k := 1.0) -> void:
	_mesh.clear_surfaces()
	var length := from.distance_to(to)
	var main := _path(from, to, clampf(length * 0.08, 0.1, 2.0))
	var glow := Color(color.r, color.g, color.b, 0.35 * k)
	var core := Color(1, 1, 1, 0.95 * k)
	_ribbon(main, width * 3.0, glow)
	_ribbon(main, width, core)
	for b in branches:
		var i := _rng.randi_range(1, maxi(1, main.size() - 2))
		var start := main[i]
		var away := (to - from).normalized().rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2))
		var end := start + (away + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.6, 0.2), 0)).normalized() * length * _rng.randf_range(0.1, 0.25)
		var bp := _path(start, end, length * 0.03)
		_ribbon(bp, width * 1.5, Color(glow.r, glow.g, glow.b, glow.a * 0.7))
		_ribbon(bp, width * 0.45, Color(1, 1, 1, core.a * 0.7))
