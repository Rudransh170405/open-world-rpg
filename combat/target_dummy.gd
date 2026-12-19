class_name TargetDummy
extends StaticBody3D
## A practice target: a post with a body and a head hurtbox. Falls flat when killed and stands
## back up after `reset_time`. Placed near the city spawn for trying the guns (M3 step 2).

@export var reset_time := 3.0

const WOBBLE_STIFF := 120.0   ## spring (1/s²)
const WOBBLE_DAMP := 9.0      ## 1/s
const WOBBLE_MAX := 0.7       ## rad
const FLASH_TIME := 0.08

var health: HealthComponent
var _down_left := -1.0
var _visual: Node3D
var _tilt := Vector2.ZERO      ## (about x, about z) radians
var _tilt_v := Vector2.ZERO
var _mats: Array[StandardMaterial3D] = []
var _colors: Array[Color] = []
var _flash_left := 0.0

func _init() -> void:
	collision_layer = Layers.WORLD_DYNAMIC
	collision_mask = 0

func _ready() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	health.max_health = 100.0
	add_child(health)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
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
	if mat not in _mats:
		_mats.append(mat)
		_colors.append(mat.albedo_color)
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

## Tip away from the hit (spring back), flash white.
func _on_damaged(e: DamageEvent, dealt: float) -> void:
	var push := e.impulse
	if push.length_squared() < 0.0001:
		push = (global_position - e.hit_point)
	push.y = 0.0
	var local := global_basis.inverse() * push.normalized()
	var kick := clampf(0.06 * e.impulse.length() + 0.01 * dealt, 0.05, 1.2) * 6.0
	# pushed along +z tips about +x, along +x tips about -z
	_tilt_v += Vector2(local.z, -local.x) * kick
	_flash_left = FLASH_TIME
	for m in _mats:
		m.albedo_color = Color.WHITE

func _on_died(_e: DamageEvent) -> void:
	_tilt = Vector2.ZERO
	_tilt_v = Vector2.ZERO
	_visual.rotation = Vector3(-PI * 0.5, 0, 0)   # falls backwards
	_visual.position.y = 0.15
	_down_left = reset_time

func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			for i in _mats.size():
				_mats[i].albedo_color = _colors[i]

func _physics_process(delta: float) -> void:
	if _down_left >= 0.0:
		_down_left -= delta
		if _down_left <= 0.0:
			_down_left = -1.0
			_visual.rotation = Vector3.ZERO
			_visual.position.y = 0.0
			health.reset()
		return
	if _tilt.length_squared() > 0.000001 or _tilt_v.length_squared() > 0.000001:
		_tilt_v += (-WOBBLE_STIFF * _tilt - WOBBLE_DAMP * _tilt_v) * delta
		_tilt += _tilt_v * delta
		_tilt = _tilt.limit_length(WOBBLE_MAX)
		_visual.rotation = Vector3(_tilt.x, 0, _tilt.y)
