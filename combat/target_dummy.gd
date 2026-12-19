class_name TargetDummy
extends StaticBody3D
## A practice target: a post with a body and a head hurtbox. Falls flat when killed and stands
## back up after `reset_time`. Placed near the city spawn for trying the guns (M3 step 2).

@export var reset_time := 3.0

var health: HealthComponent
var _down_left := -1.0
var _visual: Node3D

func _init() -> void:
	collision_layer = Layers.WORLD_DYNAMIC
	collision_mask = 0

func _ready() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	health.max_health = 100.0
	add_child(health)
	health.died.connect(_on_died)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.55, 0.2)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.9, 0.85, 0.75)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_add_part(Vector3(0, 0.45, 0), Vector3(0.12, 0.9, 0.12), mat, null)            # post
	_add_part(Vector3(0, 1.25, 0), Vector3(0.45, 0.7, 0.25), mat, Hurtbox.Part.TORSO)
	_add_part(Vector3(0, 1.75, 0), Vector3(0.26, 0.28, 0.26), head_mat, Hurtbox.Part.HEAD)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 1.9, 0.12)   # the post: bullets meet the hurtboxes in front of it
	col.shape = box
	col.position = Vector3(0, 0.95, 0)
	add_child(col)

func _add_part(pos: Vector3, size: Vector3, mat: Material, part: Variant) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_visual.add_child(mi)
	if part == null:
		return
	var hb := Hurtbox.new()
	hb.part = part
	hb.health = health
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	hb.add_child(cs)
	hb.position = pos
	_visual.add_child(hb)

func _on_died(_e: DamageEvent) -> void:
	_visual.rotation.x = -PI * 0.5   # falls backwards
	_visual.position.y = 0.15
	_down_left = reset_time

func _physics_process(delta: float) -> void:
	if _down_left < 0.0:
		return
	_down_left -= delta
	if _down_left <= 0.0:
		_down_left = -1.0
		_visual.rotation.x = 0.0
		_visual.position.y = 0.0
		health.reset()
