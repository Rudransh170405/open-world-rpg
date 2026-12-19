extends SceneTree
## Builds the M1 1 × 1 km greybox from M1Layout. Reproducible (seeded).
## Run:  godot --headless --path . -s tools/greybox/build_m1_greybox.gd
## Writes: world/m1/terrain/*.res (Terrain3D regions) and world/m1/m1_greybox.tscn.

const TERRAIN_DIR := "res://world/m1/terrain"
const SCENE_PATH := "res://world/m1/m1_greybox.tscn"

const LAYER_WORLD_STATIC := 1   # layer 1
const LAYER_TERRAIN := 2        # layer 2

var _root: Node3D

func _init() -> void:
	_build.call_deferred()

func _build() -> void:
	_root = Node3D.new()
	_root.name = "World"
	root.add_child(_root)

	_add_environment()
	var terrain := await _add_terrain()
	var statics := _child(_root, Node3D.new(), "Static")
	_add_roads(statics)
	_add_buildings(statics)
	_add_course(statics)
	var markers := _child(_root, Node3D.new(), "Markers")
	var spawn := _child(markers, Marker3D.new(), "PlayerSpawn") as Marker3D
	spawn.position = M1Layout.PLAYER_SPAWN
	spawn.rotation_degrees.y = M1Layout.PLAYER_SPAWN_YAW_DEG
	var car := _child(markers, Marker3D.new(), "CarSpawn") as Marker3D
	car.position = M1Layout.CAR_SPAWN
	car.rotation_degrees.y = M1Layout.CAR_SPAWN_YAW_DEG
	_child(_root, Node3D.new(), "Actors")

	terrain.data.save_directory(TERRAIN_DIR)
	_own(_root, _root)
	var ps := PackedScene.new()
	var err := ps.pack(_root)
	if err == OK:
		err = ResourceSaver.save(ps, SCENE_PATH)
	print("greybox: regions=%d, statics=%d, save=%s" % [terrain.data.get_region_count(), statics.get_child_count(), error_string(err)])
	_root.free()
	quit(0 if err == OK else 1)

func _child(parent: Node, n: Node, n_name: String) -> Node:
	n.name = n_name
	parent.add_child(n)
	return n

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		# Terrain3D creates its own helper children at runtime; never save them.
		if c.scene_file_path.is_empty() and not c.is_class("Terrain3D"):
			_own(c, owner_node)

func _add_environment() -> void:
	var env_node := _child(_root, Node3D.new(), "Environment")
	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true          # D-08: distance fog, no GI
	env.fog_density = 0.0015
	env.fog_light_color = Color(0.62, 0.68, 0.75)
	env.fog_sky_affect = 0.3
	var we := _child(env_node, WorldEnvironment.new(), "WorldEnvironment") as WorldEnvironment
	we.environment = env
	var sun := _child(env_node, DirectionalLight3D.new(), "Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # DECISIONS §3
	sun.directional_shadow_max_distance = 80.0

func _add_terrain() -> Node3D:
	# Terrain3D needs a camera in the tree before it builds its data (see test_terrain3d.gd).
	var cam := Camera3D.new()
	cam.position = Vector3(0, 50, 0)
	root.add_child(cam)
	# Start from an empty data folder: loading old regions on top of the import crashes Terrain3D.
	var abs_dir := ProjectSettings.globalize_path(TERRAIN_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.name = "Terrain3D"
	t.data_directory = TERRAIN_DIR
	t.vertex_spacing = M1Layout.VERTEX_SPACING
	t.free_editor_textures = false
	_root.add_child(t)
	await process_frame
	# Collision settings only stick once Terrain3D is in the tree (setters before are ignored).
	t.collision_mode = 1            # DYNAMIC_GAME
	t.collision_layer = LAYER_TERRAIN
	t.collision_mask = 0
	t.set_camera(cam)

	var noise := M1Layout.make_noise()
	var img := Image.create_empty(M1Layout.TERRAIN_PIXELS, M1Layout.TERRAIN_PIXELS, false, Image.FORMAT_RF)
	for py in M1Layout.TERRAIN_PIXELS:
		for px in M1Layout.TERRAIN_PIXELS:
			var wx := M1Layout.TERRAIN_ORIGIN.x + px * M1Layout.VERTEX_SPACING
			var wz := M1Layout.TERRAIN_ORIGIN.z + py * M1Layout.VERTEX_SPACING
			img.set_pixel(px, py, Color(M1Layout.height_at(wx, wz, noise), 0, 0, 1))
	t.data.import_images([img, null, null], M1Layout.TERRAIN_ORIGIN, 0.0, 1.0)
	cam.free()
	return t

func _box(parent: Node, n_name: String, size: Vector3, xform: Transform3D, mat: Material, collide: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	if collide:
		var body := _child(parent, StaticBody3D.new(), n_name) as StaticBody3D
		body.transform = xform
		body.collision_layer = LAYER_WORLD_STATIC
		body.collision_mask = 0
		var mi := _child(body, MeshInstance3D.new(), "Mesh") as MeshInstance3D
		mi.mesh = mesh
		var cs := _child(body, CollisionShape3D.new(), "Shape") as CollisionShape3D
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
	else:
		var mi := _child(parent, MeshInstance3D.new(), n_name) as MeshInstance3D
		mi.mesh = mesh
		mi.transform = xform
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _add_roads(parent: Node) -> void:
	# Visual only: the car drives on the flat terrain collision underneath.
	var roads := _child(parent, Node3D.new(), "Roads")
	var asphalt := _mat(Color(0.18, 0.18, 0.2))
	var w := M1Layout.ROAD_WIDTH
	var hx := M1Layout.ROAD_HALF.x
	var hz := M1Layout.ROAD_HALF.y
	_box(roads, "RoadNorth", Vector3(2 * hx + w, 0.04, w), Transform3D(Basis(), Vector3(0, 0.02, -hz)), asphalt, false)
	_box(roads, "RoadSouth", Vector3(2 * hx + w, 0.04, w), Transform3D(Basis(), Vector3(0, 0.02, hz)), asphalt, false)
	_box(roads, "RoadWest", Vector3(w, 0.04, 2 * hz - w), Transform3D(Basis(), Vector3(-hx, 0.02, 0)), asphalt, false)
	_box(roads, "RoadEast", Vector3(w, 0.04, 2 * hz - w), Transform3D(Basis(), Vector3(hx, 0.02, 0)), asphalt, false)

func _add_buildings(parent: Node) -> void:
	var town := _child(parent, Node3D.new(), "Buildings")
	var rng := RandomNumberGenerator.new()
	rng.seed = M1Layout.SEED
	var mats := [_mat(Color(0.72, 0.70, 0.66)), _mat(Color(0.60, 0.63, 0.68)), _mat(Color(0.78, 0.74, 0.62))]
	var i := 0
	var x := -M1Layout.TOWN_HALF.x
	while x <= M1Layout.TOWN_HALF.x:
		var z := -M1Layout.TOWN_HALF.y
		while z <= M1Layout.TOWN_HALF.y:
			if rng.randf() < 0.8:
				var size := Vector3(rng.randf_range(14, 24), rng.randf_range(6, 30), rng.randf_range(14, 24))
				_box(town, "Building%03d" % i, size, Transform3D(Basis(), Vector3(x, size.y * 0.5, z)), mats[i % mats.size()], true)
				i += 1
			z += M1Layout.BLOCK_PITCH
		x += M1Layout.BLOCK_PITCH

func _add_course(parent: Node) -> void:
	var course := _child(parent, Node3D.new(), "TestCourse")
	var mat := _mat(Color(0.85, 0.45, 0.2))
	var o := M1Layout.COURSE_ORIGIN
	for k in M1Layout.STEP_HEIGHTS.size():
		var h: float = M1Layout.STEP_HEIGHTS[k]
		_box(course, "Step_%dcm" % int(h * 100), Vector3(4, h, 6), Transform3D(Basis(), o + Vector3(0, h * 0.5, k * 12.0)), mat, true)
	for k in M1Layout.RAMP_ANGLES.size():
		var a: float = M1Layout.RAMP_ANGLES[k]
		var start := o + Vector3(20, 0, k * 14.0)
		var length := M1Layout.RAMP_HEIGHT / tan(deg_to_rad(a))
		_wedge(course, "Ramp_%ddeg" % int(a), start, 4.0, length, M1Layout.RAMP_HEIGHT, mat)
		var top_size := Vector3(4, M1Layout.RAMP_HEIGHT, 4)
		_box(course, "RampTop_%ddeg" % int(a), top_size, Transform3D(Basis(), start + Vector3(0, top_size.y * 0.5, length + 2.0)), mat, true)

## Solid wedge: starts at ground level at `start`, rises along +z to `height` over `length`.
func _wedge(parent: Node, n_name: String, start: Vector3, width: float, length: float, height: float, mat: Material) -> void:
	var hw := width * 0.5
	var a := Vector3(-hw, 0, 0); var b := Vector3(hw, 0, 0)
	var c := Vector3(-hw, 0, length); var d := Vector3(hw, 0, length)
	var e := Vector3(-hw, height, length); var f := Vector3(hw, height, length)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a, b, c, d, e, f])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[a, e, b], [b, e, f], [a, c, e], [b, f, d], [c, d, e], [d, f, e], [a, b, c], [b, d, c]]:
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	var body := _child(parent, StaticBody3D.new(), n_name) as StaticBody3D
	body.position = start
	body.collision_layer = LAYER_WORLD_STATIC
	body.collision_mask = 0
	(_child(body, MeshInstance3D.new(), "Mesh") as MeshInstance3D).mesh = mesh
	(_child(body, CollisionShape3D.new(), "Shape") as CollisionShape3D).shape = shape
