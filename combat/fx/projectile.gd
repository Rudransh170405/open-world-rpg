class_name Projectile
extends Node3D
## A thrown or shot thing (Architecture §3.7): an arrow flies nearly straight and sticks where it
## hits; a bomb arcs and blows up on impact (or when its fuse runs out), hitting everyone within
## its blast radius, with a fire or lightning burst. A ray each tick from the last position to the
## new one finds what it hits, so fast arrows don't pass through thin things. The holder that
## launched it deals the damage (WeaponHolder.projectile_hit), so the hit counts as its own.

const MASK := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE | Layers.HURTBOX

var holder: WeaponHolder
var velocity := Vector3.ZERO
var gravity := 9.8
var damage := 10.0
var impulse := 4.0
var move: MeleeMove
var blast := 0.0              ## m: > 0 makes it a bomb
var element := &"fire"        ## bomb burst: fire or lightning
var fuse := 3.0               ## s before a bomb goes off by itself
var life := 6.0
var exclude: Array[RID] = []
var stuck := false
var _t := 0.0

## Launches `scene` from `from` with `vel` under `parent`.
static func launch(parent: Node, scene: PackedScene, from: Vector3, vel: Vector3, by: WeaponHolder) -> Projectile:
	var p := Projectile.new()
	p.holder = by
	p.velocity = vel
	if scene != null:
		p.add_child(scene.instantiate())
	parent.add_child(p)
	p.global_position = from
	p._face()
	return p

func _face() -> void:
	if velocity.length_squared() > 0.01:
		var d := velocity.normalized()   # the models point along +X
		var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD
		var y := (up - d * up.dot(d)).normalized()
		global_basis = Basis(d, y, d.cross(y))

func _physics_process(delta: float) -> void:
	_t += delta
	if stuck:
		if _t > life:
			queue_free()
		return
	if blast > 0.0 and _t >= fuse:
		_explode(global_position)
		return
	velocity += Vector3.DOWN * gravity * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK, exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		if blast <= 0.0:
			_face()
		else:
			rotate_object_local(Vector3.FORWARD, 8.0 * delta)   # a tumbling bomb
		if _t > life:
			queue_free()
		return
	var at: Vector3 = hit.position
	if blast > 0.0:
		_explode(at)
		return
	global_position = at
	stuck = true
	_t = 0.0
	if hit.collider is Hurtbox and holder != null and is_instance_valid(holder):
		holder.projectile_hit(hit.collider as Hurtbox, damage, velocity.normalized() * impulse, move)
		var hb := hit.collider as Hurtbox
		var keep := global_transform
		get_parent().remove_child(self)
		hb.add_child(self)
		global_transform = keep
	elif hit.collider is RigidBody3D:
		(hit.collider as RigidBody3D).apply_impulse(velocity.normalized() * impulse, at - (hit.collider as RigidBody3D).global_position)
	_sound(&"arrow_hit", at)

func _explode(at: Vector3) -> void:
	if holder != null and is_instance_valid(holder):
		for hb in holder.hurtboxes_near(at, blast):
			var d := hb.global_position.distance_to(at)
			var k := lerpf(1.0, 0.35, clampf(d / blast, 0.0, 1.0))
			var push := (hb.global_position - at)
			push.y = 0.5
			holder.projectile_hit(hb, damage * k, push.normalized() * impulse * k, move)
	var world := get_parent()
	if element == &"lightning":
		LightningFx.from_sky(world, at)
		_sound(&"thunder_strike", at, 3.0)
	else:
		Burst.spawn(world, at, blast)
	_sound(&"explosion", at, 3.0)
	queue_free()

func _sound(s: StringName, at: Vector3, volume := 0.0) -> void:
	if holder != null and is_instance_valid(holder) and holder.effects and is_inside_tree():
		Sfx.play(get_parent(), s, at, volume)
