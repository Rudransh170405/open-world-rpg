class_name Greenery
extends Node3D
## Grass, flowers, corn and reeds that stand up, round the camera only. The ground's surface
## (Terrain3D's control map) says what grows; tiles of 16 m are filled one per frame as he goes.

const TILE := 16.0
const REACH := 3              ## tiles each way
const STEP := 0.74            ## m between tufts at full density
enum { GRASS, FLOWERS, CORN, REEDS }

var terrain: Node3D
var focus: Callable
var density := 1.0: set = _set_density    ## 0 = none (Settings)
var _tiles := {}              ## Vector2i -> MultiMeshInstance3D
var _free: Array[MultiMeshInstance3D] = []
var _mesh: ArrayMesh
var _mat: ShaderMaterial
var _at := Vector2i(1 << 20, 0)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://world/land/materials/tufts.gdshader")
	_mat.set_shader_parameter("sheet", load("res://assets/plants/tufts.webp"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var s := Vector3(0.5, 0, 0).rotated(Vector3.UP, k * PI * 0.5 + 0.3)
		for q: Array in [[-s, Vector2(0, 1)], [s + Vector3.UP, Vector2(1, 0)], [s, Vector2(1, 1)], [-s, Vector2(0, 1)], [-s + Vector3.UP, Vector2(0, 0)], [s + Vector3.UP, Vector2(1, 0)]]:
			st.set_uv(q[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	_mesh = st.commit()
	_mesh.surface_set_material(0, _mat)

func _set_density(d: float) -> void:
	density = d
	for t: MultiMeshInstance3D in _tiles.values():
		t.queue_free()
	_tiles.clear()

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or density <= 0.0:
		return
	var p := cam.global_position
	var me := focus.call() as Node3D
	if me != null:
		_mat.set_shader_parameter("walker", me.global_position)
	if maxf(absf(p.x), absf(p.z)) < Land.EDGE - TILE * REACH and _tiles.is_empty():
		return
	var c := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	for k: Vector2i in _tiles.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > REACH:
			_tiles[k].visible = false
			_free.append(_tiles[k])
			_tiles.erase(k)
	var best := Vector2i.ZERO
	var near := INF
	for dz in range(-REACH, REACH + 1):
		for dx in range(-REACH, REACH + 1):
			var k := c + Vector2i(dx, dz)
			var d := Vector2(dx, dz).length_squared()
			if d < near and not _tiles.has(k):
				near = d
				best = k
	if near < INF:
		_fill(best)

func _fill(k: Vector2i) -> void:
	var node: MultiMeshInstance3D = _free.pop_back() if not _free.is_empty() else null
	if node == null:
		node = MultiMeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_custom_data = true
		node.multimesh.mesh = _mesh
		node.visibility_range_end = TILE * REACH + 4.0
		add_child(node)
	_tiles[k] = node
	var o := Vector3(k.x * TILE, 0, k.y * TILE)
	node.position = o
	var rows := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var n := int(TILE / STEP * sqrt(density))
	var step := TILE / n
	var data: Object = terrain.data
	if maxf(absf(o.x), absf(o.z)) < 3050.0 and maxf(absf(o.x + TILE * 0.5), absf(o.z + TILE * 0.5)) > Land.EDGE - TILE:
		for iz in n:
			for ix in n:
				var x := (ix + rng.randf()) * step
				var z := (iz + rng.randf()) * step
				var a := rng.randf()
				var size := rng.randf()
				var turn := rng.randf() * TAU
				var at := o + Vector3(x, 0, z)
				var s: Vector3 = data.get_texture_id(at)
				var kind := GRASS
				var tall := 0.0
				var base := int(s.x)
				if s.z > 0.5:
					base = int(s.y)
				match base:
					1:   # MEADOW
						kind = FLOWERS if a < 0.07 else GRASS
						tall = 0.28 + 0.34 * size
					2:   # WOODS
						tall = 0.3 + 0.3 * size if a < 0.22 else 0.0
					6:   # WHEAT
						kind = CORN
						tall = 0.75 + 0.25 * size
					7:   # RAPE
						kind = FLOWERS
						tall = 0.65 + 0.3 * size
					4:   # SAND: reeds by the water
						kind = REEDS
						tall = 0.9 + 0.8 * size if a < 0.05 else 0.0
				if tall <= 0.0 or data.get_control_navigation(at):   # a road, a floor, a house (build_land)
					continue
				var y: float = data.get_height(at)
				if is_nan(y) or y < Land.WATER + (0.15 if kind == REEDS else 0.5) or kind == REEDS and y > Land.WATER + 0.9:
					continue
				var w := tall * (1.25 if kind != REEDS else 0.6)
				var cs := cos(turn) * w
				var sn := sin(turn) * w
				rows.append_array([cs, 0, sn, x, 0, tall, 0, y - 0.03, -sn, 0, cs, z, kind, size, 1.0 if base == 2 else 0.0, 0])
	node.visible = not rows.is_empty()
	node.multimesh.instance_count = 0
	node.multimesh.instance_count = rows.size() / 16
	if not rows.is_empty():
		node.multimesh.buffer = rows
