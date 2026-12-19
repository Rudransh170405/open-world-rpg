class_name Cell
extends Node3D
## Root of a streamed cell scene (world/cells/x_z/cell.scn). Buildings render as one merged mesh,
## props through one MultiMesh (copied in _ready, so every loaded copy has its own); every prop
## also has its own StaticBody3D (Prop) so it can change state. On entering the tree the cell
## re-applies the player's changes stored in WorldState.

@export var cell := Vector2i.ZERO
@export var prop_multimesh_path: NodePath = ^"Props/Visual"
## Occluder boxes (cell space), as data. The WorldStreamer places pooled OccluderInstance3Ds on
## them: creating and freeing occluders leaks inside Godot 4.8's raycast occlusion culler (about
## 170 bytes each, docs/M2_METRICS.md) and isn't thread-safe from the instantiate worker.
@export var occluder_centres := PackedVector3Array()
@export var occluder_sizes := PackedVector3Array()

var _props := {}   # prop_id -> Prop
var applied_deltas := 0

func _ready() -> void:
	_own_multimesh()
	for p in find_children("*", "Prop", true, false):
		_props[(p as Prop).prop_id] = p
	var ws := get_node_or_null("/root/WorldState")
	if ws != null:
		applied_deltas = ws.apply_to(self)

func prop(prop_id: int) -> Prop:
	return _props.get(prop_id)

func prop_count() -> int:
	return _props.size()

## The PackedScene's MultiMesh is shared by every instance while the scene stays cached, so
## prop changes in one copy would show in another. Give this copy its own. (resource_local_to_scene
## can't be used: its duplicate fails on the headless renderer, which keeps no buffer.)
func _own_multimesh() -> void:
	var mmi := get_node_or_null(prop_multimesh_path) as MultiMeshInstance3D
	if mmi == null or mmi.multimesh == null:
		return
	var src := mmi.multimesh
	var mm := MultiMesh.new()
	mm.transform_format = src.transform_format
	mm.use_colors = src.use_colors
	mm.use_custom_data = src.use_custom_data
	mm.mesh = src.mesh
	mm.instance_count = src.instance_count
	var buf := src.buffer
	if not buf.is_empty() and buf.size() == mm.buffer.size():
		mm.buffer = buf
	mmi.multimesh = mm

func set_instance_transform(index: int, xform: Transform3D) -> void:
	var mmi := get_node(prop_multimesh_path) as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(index, xform)
