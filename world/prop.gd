class_name Prop
extends StaticBody3D
## A small world object with a stable id inside its cell (lamp post, bin...). Its visual is
## instance `mm_index` of the cell's prop MultiMesh, so a cell of props is one draw call.
## Gameplay calls destroy() / move_to() / set_opened(): they change the prop and record the
## change in WorldState. apply_*() only change the prop (WorldState uses them on reload).

signal state_changed(prop: Prop)

@export var prop_id := 0
@export var mm_index := 0
@export var tint := Color(0.5, 0.5, 0.5)
@export var lamp := false     ## drawn with the lamp mesh (its own MultiMesh)
var destroyed := false
var opened := false

func cell() -> Cell:
	return get_parent().get_parent() as Cell   # Cell/Props/<prop>

func destroy() -> void:
	if destroyed:
		return
	apply_destroyed()
	_world_state().record_destroyed(cell().cell, prop_id)
	state_changed.emit(self)

## Move within the cell (cell-space position, yaw in radians). A prop can't leave its cell yet.
func move_to(local_pos: Vector3, yaw: float) -> void:
	if destroyed:
		return
	apply_moved(local_pos, yaw)
	_world_state().record_moved(cell().cell, prop_id, local_pos, yaw)
	state_changed.emit(self)

func set_opened(open: bool) -> void:
	apply_opened(open)
	_world_state().record_opened(cell().cell, prop_id, open)
	state_changed.emit(self)

func apply_destroyed() -> void:
	destroyed = true
	collision_layer = 0
	_set_visual(Transform3D(Basis().scaled(Vector3.ZERO), position))

func apply_moved(local_pos: Vector3, yaw: float) -> void:
	position = local_pos
	rotation = Vector3(0, yaw, 0)
	reset_physics_interpolation()
	_set_visual(visual_transform())

func apply_opened(open: bool) -> void:
	opened = open   # no openable props in the M2 greybox; doors and crates use this in M3+

## Where the prop's MultiMesh instance goes: a unit mesh scaled to the prop, at the prop.
func visual_transform() -> Transform3D:
	if destroyed:
		return Transform3D(Basis().scaled(Vector3.ZERO), position)
	return Transform3D(Basis(Vector3.UP, rotation.y).scaled(size()), position)

## The prop's box size, from its collision shape (the visual is a unit box scaled to it).
func size() -> Vector3:
	var cs := get_child(0) as CollisionShape3D
	return (cs.shape as BoxShape3D).size if cs != null and cs.shape is BoxShape3D else Vector3.ONE

func _set_visual(xform: Transform3D) -> void:
	var c := cell()
	if c != null:
		c.set_instance_transform(mm_index, xform, lamp)

func _world_state() -> Node:
	return get_node("/root/WorldState")
