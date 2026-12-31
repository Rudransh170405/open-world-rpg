class_name StrikeMark
extends Node3D
## Where a boss is about to hit: a shape on the ground that fills up, and when it is full, the blow
## lands there. Red: no guard helps, get out of it (or roll through). Gold: it can be blocked, and
## blocked at the last moment it is thrown back (CharacterPawn.parried).

signal struck

enum Shape { CIRCLE, LINE, CONE, WAVE }

const RED := Color(1.0, 0.13, 0.12)
const GOLD := Color(1.0, 0.72, 0.18)
const JUMP := 0.55             ## m off the ground: over a wave or a low blow
const WAVE_SPEED := 9.5        ## m/s

static var _shader: Shader

var shape := Shape.CIRCLE
var radius := 3.0              ## m; the length of a line, the reach of a cone or wave
var width := 2.2               ## m, a line's
var angle := 100.0             ## degrees, a cone's
var secs := 1.0
var damage := 20.0
var push := 7.0
var gold := false
var low := false               ## a jump clears it
var by: CharacterPawn
var prey: CharacterPawn
var follow := 0.0              ## the part of the time it still runs after him
var _t := 0.0
var _hit := false
var _mat: ShaderMaterial
var _mesh: MeshInstance3D

## `with` = values for the variables above.
static func put(parent: Node, s: Shape, at: Vector3, yaw: float, boss: CharacterPawn, him: CharacterPawn, with := {}) -> StrikeMark:
	var m := StrikeMark.new()
	m.shape = s
	m.by = boss
	m.prey = him
	for k: String in with:
		m.set(k, with[k])
	m.add_to_group(&"boss_things")
	parent.add_child(m)
	m.global_position = Vector3(at.x, at.y + 0.07, at.z)
	m.rotation.y = yaw
	return m

func _ready() -> void:
	if _shader == null:
		_shader = load("res://combat/boss/strike_mark.gdshader")
	_mesh = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(width, radius) if shape == Shape.LINE else Vector2.ONE * radius * 2.0
	if shape == Shape.LINE:
		p.center_offset = Vector3(0, 0, -radius * 0.5)
	_mesh.mesh = p
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter(&"kind", int(shape))
	_mat.set_shader_parameter(&"tint", GOLD if gold else RED)
	_mat.set_shader_parameter(&"half_angle", deg_to_rad(angle * 0.5))
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

func _physics_process(delta: float) -> void:
	_t += delta
	if shape == Shape.WAVE:
		_wave(delta)
		return
	if follow > 0.0 and _t < secs * follow and is_instance_valid(prey):
		var to := prey.global_position
		global_position = Vector3(to.x, global_position.y, to.z)
	_mat.set_shader_parameter(&"fill", clampf(_t / secs, 0.0, 1.0))
	if _t < secs:
		return
	if _reaches(prey):
		deal(prey, self)
	struck.emit()
	queue_free()

## A ring that runs outward over the ground: jump it.
func _wave(_delta: float) -> void:
	var r := _t * WAVE_SPEED
	_mat.set_shader_parameter(&"fill", r / radius)
	if not _hit and is_instance_valid(prey):
		var d := _flat(prey.global_position - global_position).length()
		if absf(d - r) < 0.45 and prey.global_position.y - global_position.y < JUMP:
			_hit = true
			deal(prey, self)
	if r > radius:
		queue_free()

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _reaches(p: CharacterPawn) -> bool:
	if not is_instance_valid(p):
		return false
	var up := p.global_position.y - global_position.y
	if up > (JUMP if low else 4.0):
		return false
	var at := _flat(to_local(p.global_position))
	const BODY := 0.25
	match shape:
		Shape.CIRCLE:
			return at.length() < radius + BODY
		Shape.LINE:
			return absf(at.x) < width * 0.5 + BODY and at.z < BODY and at.z > -radius - BODY
		Shape.CONE:
			return at.length() < radius + BODY and (at.length() < 0.8 or absf(Vector3.FORWARD.signed_angle_to(at.normalized(), Vector3.UP)) < deg_to_rad(angle * 0.5))
	return false

## The blow itself, for marks, orbs and beams alike (`o` has damage, push, gold and by).
## After one of them has got through, the next does nothing for MERCY s: a fan of lights or
## two marks on one spot are one mistake, not four.
const MERCY := 0.45

static func deal(p: CharacterPawn, o: Node3D) -> float:
	if not is_instance_valid(p) or p.health == null or p.health.dead:
		return 0.0
	if Engine.get_physics_frames() < int(p.get_meta(&"mercy", 0)):
		return 0.0
	var boss: CharacterPawn = o.get("by") if is_instance_valid(o.get("by")) else null
	var from := boss.global_position if boss != null and boss.global_position.distance_to(p.global_position) > 0.3 else o.global_position
	var dir := _flat(p.global_position - from).normalized()
	var e := DamageEvent.make(o.get("damage"), DamageEvent.Type.EXPLOSION, boss, p.global_position + Vector3.UP * 1.1, dir * 4.0)
	e.unblockable = not bool(o.get("gold"))
	var dealt := p.health.apply_damage(e)
	if dealt > 0.0:
		p.set_meta(&"mercy", Engine.get_physics_frames() + int(MERCY * Engine.physics_ticks_per_second))
	if dealt > 0.0 and p.motor != null and float(o.get("push")) > 0.0:
		p.motor.burst(dir * float(o.get("push")), 0.25)
	return dealt
