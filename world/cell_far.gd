class_name CellFar
extends Node3D
## A cell seen from afar (cell_hlod.scn): plain buildings and roads, and its woods as pictures.
## Always in memory, so what it draws goes away in the haze.

const RANGE := 1700.0

@export var trees: Array[PackedFloat32Array] = []   ## broad-leaved, firs: MultiMesh buffers

func _ready() -> void:
	for i in trees.size():
		if trees[i].is_empty():
			continue
		var node := MultiMeshInstance3D.new()
		node.multimesh = Cell.many(trees[i], Cell.FAR[0 if i == 0 else 3])
		node.visibility_range_end = RANGE
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	for m in get_children():
		if m is MeshInstance3D and (absf(position.x + 128.0) > 900.0 or absf(position.z + 128.0) > 900.0):
			m.visibility_range_end = 2600.0
