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
## Trees, bushes and stones: MultiMesh buffers (12 floats each, cell space), one entry per quarter
## of the cell and kind: quarter * TREES.size() + kind. As data, because a MultiMesh saved by the
## headless renderer comes back empty.
@export var trees: Array[PackedFloat32Array] = []
## The trunks out in the country by 16 m square (cell space): x, y, z, radius each. Trunks makes the
## ones near him solid; a wood has too many for a body each.
@export var trunks := {}

const M := "res://world/land/meshes/"
const TREES := [M + "broad.res", M + "slim.res", M + "narrow.res", M + "fir.res", M + "bush.res", M + "rock_a.res", M + "rock_b.res"]
const FAR := [M + "broad_far.res", M + "slim_far.res", M + "narrow_far.res", M + "fir_far.res", M + "bush_far.res", "", ""]
const ROCKS := 5            ## from here on it is stones
const NEAR := 130.0         ## m from a quarter's middle: whole trees; further away two crossed pictures
const TREE_RANGE := 900.0

const GLOW := preload("res://world/city/materials/lamp_glow.gdshader")
const LAMP_OUT := 1.5       ## m from the post to the lamp's head, along the post's +z
static var _glow_mesh: ArrayMesh

var _heads := PackedVector3Array()
var _props := {}   # prop_id -> Prop
var applied_deltas := 0

var _prepared := false

## Everything that can be done before the cell is in the tree. The WorldStreamer calls it on the
## worker thread that builds the cell, so that the frame which adds the cell has little left to do.
func prepare() -> void:
	if _prepared:
		return
	_prepared = true
	for p in find_children("*", "Prop", true, false):
		_props[(p as Prop).prop_id] = p
	_build_prop_visuals()
	_build_trees()
	_build_glow()

func _ready() -> void:
	prepare()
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

static func _make_glow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for halo: float in [0.0, 1.0]:
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(k)
			st.set_uv2(Vector2(halo, 0))
			st.add_vertex(Vector3((k.x - 0.5) * 15.0, 0.19 if halo < 0.5 else 4.86, LAMP_OUT + (k.y - 0.5) * 15.0))
	var m := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	m.surface_set_material(0, mat)
	return m

## The lamps' light after dark: a pool on the ground and a halo, one draw call for the cell.
func _build_glow() -> void:
	var mine := _props.values().filter(func(p: Prop) -> bool: return p.lamp and not p.destroyed)
	if mine.is_empty() or DisplayServer.get_name() == "headless":
		return
	if _glow_mesh == null:
		_glow_mesh = _make_glow()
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
		var kind := i % TREES.size()
		var near := _stand(trees[i], TREES[kind], "Trees%d" % i)
		near.visibility_range_end = NEAR
		near.visibility_range_end_margin = 6.0
		if FAR[kind] == "":
			near.visibility_range_end = 260.0
			continue
		var far := _stand(trees[i], FAR[kind], "Far%d" % i)
		far.visibility_range_begin = NEAR
		far.visibility_range_begin_margin = 6.0
		far.visibility_range_end = TREE_RANGE
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _stand(buffer: PackedFloat32Array, mesh: String, called: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = called
	node.multimesh = many(buffer, mesh)
	add_child(node)
	return node

static var _meshes := {}

static func _mesh(path: String) -> Mesh:
	if not _meshes.has(path):
		_meshes[path] = load(path)
	return _meshes[path]

## Loads what all cells share, before several threads ask for it.
static func warm() -> void:
	for path: String in TREES + FAR:
		if path != "":
			_mesh(path)
	if _glow_mesh == null and DisplayServer.get_name() != "headless":
		_glow_mesh = _make_glow()

static func many(buffer: PackedFloat32Array, mesh: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh(mesh)
	mm.instance_count = buffer.size() / 12
	mm.buffer = buffer
	return mm

func set_instance_transform(index: int, xform: Transform3D, lamp := false) -> void:
	var mmi := get_node(^"Props/Lamps" if lamp else prop_multimesh_path) as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(index, xform)
