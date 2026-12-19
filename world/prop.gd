class_name Prop
extends StaticBody3D
## A small world object with a stable id inside its cell (lamp post, bin...). Its visual is
## instance `mm_index` of the cell's prop MultiMesh, so a cell of props is one draw call.

signal destroyed_changed(prop: Prop)

@export var prop_id := 0
@export var mm_index := 0
var destroyed := false

func destroy() -> void:
	var c := get_parent().get_parent() as Cell   # Cell/Props/<prop>
	if c != null:
		c.set_prop_destroyed(prop_id)
		destroyed_changed.emit(self)
