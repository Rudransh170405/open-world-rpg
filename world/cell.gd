class_name Cell
extends Node3D
## Root of a streamed cell scene (world/cells/x_z/cell.scn). Buildings render as one merged mesh,
## props through one MultiMesh (built in _ready from the Prop nodes, one per loaded copy); every prop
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
	for p in find_children("*", "Prop", true, false):
		_props[(p as Prop).prop_id] = p
	_build_prop_visuals()
	var ws := get_node_or_null("/root/WorldState")
	if ws != null:
		applied_deltas = ws.apply_to(self)

func prop(prop_id: int) -> Prop:
	return _props.get(prop_id)

func prop_count() -> int:
	return _props.size()

## Build this copy's props MultiMesh from its Prop nodes (position, box size, tint). The saved
## MultiMesh holds no instances: a shared one would carry one copy's changes into another, and
## reading instance data back is renderer-dependent (the headless renderer keeps none).
func _build_prop_visuals() -> void:
	var mmi := get_node_or_null(prop_multimesh_path) as MultiMeshInstance3D
	if mmi == null or mmi.multimesh == null:
		return
	var src := mmi.multimesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = src.mesh
	mm.instance_count = _props.size()
	for p: Prop in _props.values():
		mm.set_instance_transform(p.mm_index, p.visual_transform())
		mm.set_instance_color(p.mm_index, p.tint)
	mmi.multimesh = mm

func set_instance_transform(index: int, xform: Transform3D) -> void:
	var mmi := get_node(prop_multimesh_path) as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(index, xform)
