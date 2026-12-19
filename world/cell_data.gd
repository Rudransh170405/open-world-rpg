class_name CellData
extends Resource
## Per-cell data baked by tools/world/build_city_core.gd (Architecture §3.13: cell_data.tres).

@export var cell := Vector2i.ZERO
@export var car_spawns: PackedVector3Array = PackedVector3Array()    # road centre points
@export var walk_spawns: PackedVector3Array = PackedVector3Array()   # sidewalk points
@export var prop_ids: PackedInt32Array = PackedInt32Array()
@export var building_count := 0
@export var content_hash := 0        # same seed -> same hash (builder determinism check)
