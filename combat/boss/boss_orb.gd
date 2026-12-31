class_name BossOrb
extends Node3D
## A ball of light a boss sends after him. It turns a little toward him, bursts on walls, and can be
## blocked. Blocked at the last moment it flies back to the one who sent it.

const RADIUS := 0.28

var velocity := Vector3.ZERO
var turn := 0.5                ## rad/s it bends toward him
var damage := 14.0
var push := 3.0
var gold := true
var color := Color(1.0, 0.72, 0.18)
var by: CharacterPawn
var prey: CharacterPawn
var back := false
var life := 5.0

static func send(parent: Node, from: Vector3, vel: Vector3, boss: CharacterPawn, him: CharacterPawn, dmg: float, col: Color) -> BossOrb:
	var o := BossOrb.new()
	o.velocity = vel
	o.by = boss
	o.prey = him
	o.damage = dmg
	o.color = col
	o.add_to_group(&"boss_things")
	parent.add_child(o)
	o.global_position = from
	return o

func _ready() -> void:
	for k: float in [1.0, 2.1]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = RADIUS * k
		s.height = RADIUS * k * 2.0
		s.radial_segments = 14
		s.rings = 7
		mi.mesh = s
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color.lerp(Color.WHITE, 0.55) if k == 1.0 else Color(color, 0.35)
		if k > 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _physics_process(delta: float) -> void:
	life -= delta
	var goal := by if back else prey
	if life <= 0.0 or not is_instance_valid(goal) or goal.health.dead:
		_gone()
		return
	var chest := goal.global_position + Vector3.UP * (1.1 if not back else 1.1 * goal_size(goal))
	var to := chest - global_position
	var bend := turn * (12.0 if back else 1.0) * delta
	var dir := velocity.normalized()
	var off := dir.angle_to(to.normalized())
	if off > 0.001 and off < PI - 0.01:
		dir = dir.slerp(to.normalized(), minf(bend / off, 1.0))
	velocity = dir * velocity.length()
	var next := global_position + velocity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next, Layers.WORLD_STATIC | Layers.TERRAIN | Layers.VEHICLE))
	if not hit.is_empty():
		_gone()
		return
	global_position = next
	if Vector2(to.x, to.z).length() < 0.62 * (goal_size(goal) if back else 1.0) and absf(to.y) < 1.1 * (goal_size(goal) if back else 1.0):
		_arrive(goal)

static func goal_size(p: CharacterPawn) -> float:
	return float(p.get_meta(&"size", 1.0))

func _arrive(p: CharacterPawn) -> void:
	if back:
		var b := p.get_node_or_null(^"Brain")
		p.health.apply_damage(DamageEvent.make(damage * 1.5, DamageEvent.Type.EXPLOSION, prey, global_position))
		if b is BossFighter:
			(b as BossFighter).shake(damage * 1.5)
		_gone()
		return
	if p.dodging():   # it goes past him
		return
	var perfect := p.guard_is_fresh() and p.guards_against(global_position)
	StrikeMark.deal(p, self)
	if perfect and is_instance_valid(by):
		back = true
		life = 3.0
		velocity = -velocity * 1.8
		return
	_gone()

func _gone() -> void:
	Burst.spawn(get_parent(), global_position, 0.8, color)
	queue_free()
