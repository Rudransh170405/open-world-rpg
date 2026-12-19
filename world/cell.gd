class_name Cell
extends Node3D
## Root of a streamed cell scene (world/cells/x_z/cell.scn). Buildings and props render through
## one MultiMesh each; every prop also has its own StaticBody3D (Prop) so it can change state.
## WorldState deltas are applied after the cell is added (M2 step 4).

@export var cell := Vector2i.ZERO
@export var prop_multimesh_path: NodePath = ^"Props/Visual"

var _props := {}   # prop_id -> Prop

func _ready() -> void:
	for p in find_children("*", "Prop", true, false):
		_props[(p as Prop).prop_id] = p

func prop(prop_id: int) -> Prop:
	return _props.get(prop_id)

func prop_count() -> int:
	return _props.size()

## Hide a prop's MultiMesh instance and turn off its collision. Used by Prop.destroy() and
## by WorldState when a destroyed prop's cell loads again.
func set_prop_destroyed(prop_id: int) -> void:
	var p := prop(prop_id)
	if p == null or p.destroyed:
		return
	p.destroyed = true
	p.collision_layer = 0
	var mmi := get_node(prop_multimesh_path) as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(p.mm_index, Transform3D(Basis().scaled(Vector3.ZERO), p.position))
