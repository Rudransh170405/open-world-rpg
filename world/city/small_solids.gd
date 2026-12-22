class_name SmallSolids
extends StaticBody3D
## Chairs, plants, bicycles: things nobody walks through, but which don't push the camera about
## (it only minds Layers.WORLD_STATIC). For what isn't baked into the city's cells.

func _init() -> void:
	name = "Small"
	collision_layer = Layers.WORLD_DYNAMIC
	collision_mask = 0

func add(centre: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = centre
	add_child(cs)
