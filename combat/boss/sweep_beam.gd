class_name SweepBeam
extends Node3D
## A beam that a boss turns round himself at the height of the knees: first a thin line shows where
## it starts, then it burns. Jump it, roll through it, or have something solid in between.

const REACH := 22.0
const HEIGHT := 0.75

var from_yaw := 0.0
var turn := PI                 ## rad, + = to the left
var warn := 0.8
var secs := 1.6
var damage := 22.0
var push := 5.0
var gold := false
var by: CharacterPawn
var prey: CharacterPawn
var color := Color(1.0, 0.2, 0.15)
var _t := 0.0
var _hit := false
var _mesh := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()

static func start(parent: Node, boss: CharacterPawn, him: CharacterPawn, with := {}) -> SweepBeam:
	var b := SweepBeam.new()
	b.by = boss
	b.prey = him
	for k: String in with:
		b.set(k, with[k])
	b.add_to_group(&"boss_things")
	parent.add_child(b)
	return b

func _ready() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	_mesh.mesh = c
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(by) or by.health.dead or _t > warn + secs:
		queue_free()
		return
	var f := clampf((_t - warn) / secs, 0.0, 1.0)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, from_yaw + turn * f)
	var from := by.global_position + Vector3.UP * HEIGHT + dir * 0.4
	var far := REACH
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * REACH, Layers.WORLD_STATIC | Layers.TERRAIN | Layers.VEHICLE))
	if not hit.is_empty():
		far = from.distance_to(hit.position)
	var live := _t >= warn
	var thick := (0.13 + 0.03 * sin(_t * 60.0)) if live else 0.02
	_mat.albedo_color = Color(color.lerp(Color.WHITE, 0.35), 0.95) if live else Color(color, 0.7)
	global_transform = Transform3D(Basis(dir.cross(Vector3.UP) * thick, dir * far, Vector3.UP * thick), from + dir * far * 0.5)
	if not live or _hit or not is_instance_valid(prey):
		return
	var to := StrikeMark._flat(prey.global_position - from)
	var along := to.dot(dir)
	if along > 0.0 and along < far and (to - dir * along).length() < 0.5 and prey.global_position.y < from.y and prey.global_position.y + 1.8 > from.y:
		if StrikeMark.deal(prey, self) > 0.0 or prey.dodging():
			_hit = true
