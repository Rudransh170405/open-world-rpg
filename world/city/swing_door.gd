class_name SwingDoor
extends Node3D
## A door on a hinge: it swings away from him as he walks up to it and falls shut behind him.
## Its place is the middle of the doorway, on the floor; it closes the way along its own z.

const REACH := 1.55              ## m from the middle at which it opens
const SIZE := Vector3(0.96, 2.08, 0.06)

var color := Color(0.35, 0.12, 0.1)
var open := 0.0                  ## 0 shut, 1 (or -1) wide open to one side
var _hinge: Node3D
var _shape: CollisionShape3D
var _hold := 0.0
var _side := 1.0
var _was := false

func _ready() -> void:
	_hinge = Node3D.new()
	_hinge.position.x = -SIZE.x * 0.5
	add_child(_hinge)
	_leaf(SIZE, Vector3(SIZE.x * 0.5, SIZE.y * 0.5, 0), color)
	for y: float in [0.55, 1.5]:
		for s: float in [-1.0, 1.0]:
			_leaf(Vector3(0.66, 0.72, 0.02), Vector3(SIZE.x * 0.5, y, s * 0.035), color.lightened(0.09))
	for s: float in [-1.0, 1.0]:
		_leaf(Vector3(0.05, 0.05, 0.07), Vector3(SIZE.x - 0.1, 1.02, s * 0.06), Color(0.8, 0.7, 0.35))
	var body := StaticBody3D.new()
	body.add_to_group(&"doors")
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = SIZE
	_shape.shape = b
	_shape.position.y = SIZE.y * 0.5
	body.add_child(_shape)
	add_child(body)

func _leaf(size: Vector3, at: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	b.material = m
	mi.mesh = b
	mi.position = at
	mi.visibility_range_end = 80.0
	_hinge.add_child(mi)

func _physics_process(delta: float) -> void:
	var near := false
	for n in get_tree().get_nodes_in_group(&"player"):
		var p := to_local((n as Node3D).global_position)
		if absf(p.y) < 1.6 and Vector2(p.x, p.z).length() < REACH:
			near = true
			if open == 0.0:
				_side = 1.0 if p.z > 0.0 else -1.0
	_hold = 1.0 if near else maxf(0.0, _hold - delta)
	if near and not _was:
		Sfx.play(self, &"car_door", global_position + Vector3.UP, -16.0, 0.1)
	_was = near or _hold > 0.0
	open = move_toward(open, 1.0 if _hold > 0.0 else 0.0, delta * (2.6 if _hold > 0.0 else 1.7))
	_hinge.rotation.y = _side * deg_to_rad(98.0) * smoothstep(0.0, 1.0, open)
	_shape.disabled = open > 0.1
