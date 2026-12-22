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
## Trees, one entry per kind (TREES): their MultiMesh buffers (12 floats each, cell space). As data,
## because a MultiMesh saved by the headless renderer comes back empty.
@export var trees: Array[PackedFloat32Array] = []

const TREES := ["res://world/city/meshes/tree_round.res", "res://world/city/meshes/tree_street.res", "res://world/city/meshes/tree_cypress.res"]
const TREE_RANGE := 420.0   ## m from the cell's middle

const GLOW := preload("res://world/city/materials/lamp_glow.gdshader")
const LAMP_OUT := 1.5       ## m from the post to the lamp's head, along the post's +z
static var _glow_mesh: ArrayMesh

var _heads := PackedVector3Array()
var _props := {}   # prop_id -> Prop
var applied_deltas := 0

func _ready() -> void:
	for p in find_children("*", "Prop", true, false):
		_props[(p as Prop).prop_id] = p
	_build_prop_visuals()
	_build_trees()
	_build_glow()
	add_to_group(&"cells")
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
	var lamps := get_node_or_null(^"Props/Lamps") as MultiMeshInstance3D
	for which in [mmi, lamps]:
		if which == null:
			continue
		var mine := _props.values().filter(func(p: Prop) -> bool: return p.lamp == (which == lamps))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = which.multimesh.mesh
		mm.instance_count = mine.size()
		for p: Prop in mine:
			mm.set_instance_transform(p.mm_index, p.visual_transform())
			mm.set_instance_color(p.mm_index, p.tint)
		which.multimesh = mm

## Where this cell's street lamps hang (world space).
func lamp_heads() -> PackedVector3Array:
	return global_transform * _heads

## The lamps' light after dark: a pool on the ground and a halo, one draw call for the cell.
func _build_glow() -> void:
	var mine := _props.values().filter(func(p: Prop) -> bool: return p.lamp and not p.destroyed)
	if mine.is_empty() or DisplayServer.get_name() == "headless":
		return
	if _glow_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for halo: float in [0.0, 1.0]:
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_uv(k)
				st.set_uv2(Vector2(halo, 0))
				st.add_vertex(Vector3((k.x - 0.5) * 15.0, 0.19 if halo < 0.5 else 4.86, LAMP_OUT + (k.y - 0.5) * 15.0))
		_glow_mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = GLOW
		_glow_mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _glow_mesh
	mm.instance_count = mine.size()
	for i in mine.size():
		var p: Prop = mine[i]
		var foot := p.transform.translated_local(Vector3.DOWN * p.size().y * 0.5)
		mm.set_instance_transform(i, foot)
		_heads.append(foot * Vector3(0, 4.86, LAMP_OUT))
	var node := MultiMeshInstance3D.new()
	node.name = "Glow"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 260.0
	add_child(node)

func _build_trees() -> void:
	for i in trees.size():
		if trees[i].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = load(TREES[i])
		mm.instance_count = trees[i].size() / 12
		mm.buffer = trees[i]
		var node := MultiMeshInstance3D.new()
		node.name = "Trees%d" % i
		node.multimesh = mm
		node.visibility_range_end = TREE_RANGE
		add_child(node)

func set_instance_transform(index: int, xform: Transform3D, lamp := false) -> void:
	var mmi := get_node(^"Props/Lamps" if lamp else prop_multimesh_path) as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(index, xform)
