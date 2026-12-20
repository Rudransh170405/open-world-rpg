class_name ThrowableProp
extends RigidBody3D
## A crate, barrel or tyre he can pick up (E) and throw (attack) at enemies (owner, 2026-12-20).
## While held it is frozen and follows his hands (Carry); thrown, it flies as a rigid body and
## hurts and knocks back every enemy it passes through, once each, while it is still fast.

enum Kind { CRATE, BARREL, TYRE }

const HIT_SPEED := 5.0       ## m/s: slower than this it no longer hurts
const FLIGHT_TIME := 3.0     ## s after the throw it can hurt
const DAMAGE := 32.0         ## at THROW_SPEED (a knock-down for a Shade)
const THROW_SPEED := 20.0

@export var kind := Kind.CRATE
var size := 0.7              ## m: the longest side (hold height, hit radius)
var thrower: WeaponHolder
var _flight := -1.0
var _hit: Array = []
var _shape: CollisionShape3D
var _mesh: MeshInstance3D

func _init() -> void:
	collision_layer = Layers.WORLD_DYNAMIC | Layers.INTERACTABLE
	collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	continuous_cd = true
	can_sleep = true

func _ready() -> void:
	add_to_group(&"throwable")
	_shape = CollisionShape3D.new()
	_mesh = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	match kind:
		Kind.CRATE:
			size = 0.7
			mass = 12.0
			var b := BoxShape3D.new(); b.size = Vector3.ONE * size; _shape.shape = b
			var m := BoxMesh.new(); m.size = Vector3.ONE * size; _mesh.mesh = m
			mat.albedo_color = Color(0.6, 0.43, 0.24)
			_crate_edges(mat.albedo_color.darkened(0.4))
		Kind.BARREL:
			size = 0.9
			mass = 18.0
			var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 0.9; _shape.shape = c
			var m := CylinderMesh.new(); m.top_radius = 0.3; m.bottom_radius = 0.3; m.height = 0.9; _mesh.mesh = m
			mat.albedo_color = Color(0.15, 0.32, 0.6)
			mat.metallic = 0.5
			mat.roughness = 0.45
			for y in [-0.3, 0.3]:
				var ring := MeshInstance3D.new()
				var rm := CylinderMesh.new(); rm.top_radius = 0.31; rm.bottom_radius = 0.31; rm.height = 0.05
				ring.mesh = rm
				var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.1, 0.1, 0.12); rmat.metallic = 0.7
				ring.material_override = rmat
				ring.position.y = y
				add_child(ring)
		Kind.TYRE:
			size = 0.75
			mass = 9.0
			var c2 := CylinderShape3D.new(); c2.radius = 0.37; c2.height = 0.25; _shape.shape = c2
			var t := TorusMesh.new(); t.inner_radius = 0.2; t.outer_radius = 0.37; _mesh.mesh = t
			mat.albedo_color = Color(0.06, 0.06, 0.06)
			mat.roughness = 0.95
	_mesh.material_override = mat
	add_child(_shape)
	add_child(_mesh)

func _crate_edges(col: Color) -> void:
	var em := StandardMaterial3D.new()
	em.albedo_color = col
	var e := size * 0.1
	for a in 3:
		for s1 in [-1, 1]:
			for s2 in [-1, 1]:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				var sz := Vector3.ONE * e
				sz[a] = size + 0.01
				bm.size = sz
				mi.mesh = bm
				mi.material_override = em
				var p := Vector3.ZERO
				p[(a + 1) % 3] = s1 * (size * 0.5 - e * 0.4)
				p[(a + 2) % 3] = s2 * (size * 0.5 - e * 0.4)
				mi.position = p
				add_child(mi)

## Held: frozen, no collisions (it rides above his head).
func hold() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_flight = -1.0

## Let go with `velocity`; from now until it slows down it hurts the thrower's enemies.
func throw(velocity: Vector3, by: WeaponHolder) -> void:
	collision_layer = Layers.WORLD_DYNAMIC | Layers.INTERACTABLE
	collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	freeze = false
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-4, 4), randf_range(-2, 2), randf_range(-4, 4))
	thrower = by
	_hit.clear()
	_flight = 0.0

## Put down in front of him.
func drop(at: Vector3) -> void:
	global_position = at
	collision_layer = Layers.WORLD_DYNAMIC | Layers.INTERACTABLE
	collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	freeze = false
	linear_velocity = Vector3.ZERO
	_flight = -1.0

func flying() -> bool:
	return _flight >= 0.0

func _physics_process(delta: float) -> void:
	if _flight < 0.0:
		return
	_flight += delta
	var speed := linear_velocity.length()
	if _flight > FLIGHT_TIME or (speed < HIT_SPEED and _flight > 0.15) or thrower == null or not is_instance_valid(thrower):
		_flight = -1.0
		return
	if speed < HIT_SPEED:
		return
	for hb in thrower.hurtboxes_near(global_position, size * 0.5 + 0.45):
		if hb.health == null or hb.health in _hit or hb.health.actor() == thrower.pawn():
			continue
		_hit.append(hb.health)
		var push := linear_velocity.normalized() * mass * 0.8
		thrower.projectile_hit(hb, DAMAGE * clampf(speed / THROW_SPEED, 0.5, 1.3), push, null)
		if thrower.effects:
			Sfx.play(self, &"punch_hit", global_position, 2.0)
		linear_velocity *= 0.45   # it loses most of its speed on the body
