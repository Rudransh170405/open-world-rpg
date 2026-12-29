class_name Water
extends MeshInstance3D
## The sheet of water round the island (Land.WATER): it goes where the camera goes, fine near him
## and coarse far out, so the sea reaches the horizon with few triangles.

const REACH := 6000.0

func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _sheet()
	custom_aabb = AABB(Vector3(-REACH, -2, -REACH), Vector3(REACH * 2, 4, REACH * 2))
	position.y = Land.WATER

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		global_position = Vector3(snappedf(cam.global_position.x, 8.0), Land.WATER, snappedf(cam.global_position.z, 8.0))

## Is there water at p, and how high does he stand in it? The ground is asked from the terrain.
static func depth(terrain: Node3D, p: Vector3) -> float:
	if maxf(absf(p.x), absf(p.z)) < Land.CITY:
		return 0.0
	var ground: float = terrain.data.get_height(p) if maxf(absf(p.x), absf(p.z)) < 3070.0 else -12.0
	return Land.WATER - ground if not is_nan(ground) else 9.0

func _sheet() -> ArrayMesh:
	var lines: Array[float] = []
	var x := 0.0
	var step := 8.0
	while x < REACH:
		lines.append(x)
		if x >= 160.0:
			step *= 1.5
		x += step
	lines.append(REACH)
	var all: Array[float] = []
	for i in range(lines.size() - 1, 0, -1):
		all.append(-lines[i])
	all.append_array(lines)
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := all.size()
	for z in all:
		for q in all:
			v.append(Vector3(q, 0, z))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	var normals := PackedVector3Array()
	normals.resize(v.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
