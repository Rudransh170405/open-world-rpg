class_name BuildKit
extends RefCounted
## Shared pieces for the offline world builders (SceneTree scripts in tools/): environment,
## Terrain3D import, merged box meshes, deterministic resource uids.

static func child(parent: Node, n: Node, n_name: String) -> Node:
	n.name = n_name
	parent.add_child(n)
	return n

## Set owner on everything below `n` so it is packed; skip Terrain3D's runtime children.
static func own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		if c.scene_file_path.is_empty() and not c.is_class("Terrain3D"):
			own(c, owner_node)

static func add_environment(parent: Node) -> void:
	var env_node := child(parent, Node3D.new(), "Environment")
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://world/city/materials/sky.gdshader")
	sm.set_shader_parameter("clouds", load("res://assets/ground/clouds.png"))
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL   # a change of mood is spread over some frames
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true          # D-08: distance fog, no GI; hides the HLOD ring's far edge
	env.fog_density = 0.00045
	env.fog_aerial_perspective = 0.5
	env.fog_light_color = Color(0.62, 0.68, 0.75)
	env.fog_sky_affect = 0.0
	(child(env_node, WorldEnvironment.new(), "WorldEnvironment") as WorldEnvironment).environment = env
	var sun := child(env_node, DirectionalLight3D.new(), "Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.25
	sun.light_angular_distance = 0.5
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # DECISIONS §3
	sun.directional_shadow_max_distance = 110.0

## Imports a heightmap into a new Terrain3D under `parent`, saving regions to `dir` (emptied first:
## loading old regions on top of an import crashes Terrain3D). `height` is Callable(x, z) -> float.
static func add_terrain(tree: SceneTree, parent: Node, dir: String, pixels: int, spacing: float,
		origin: Vector3, height: Callable) -> Node3D:
	var cam := Camera3D.new()   # Terrain3D wants a camera before it builds its data
	cam.position = Vector3(0, 50, 0)
	tree.root.add_child(cam)
	var abs_dir := ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.name = "Terrain3D"
	t.data_directory = dir
	t.vertex_spacing = spacing
	t.free_editor_textures = false
	parent.add_child(t)
	await tree.process_frame
	t.collision_mode = 1            # DYNAMIC_GAME; only sticks once in the tree
	t.collision_layer = Layers.TERRAIN
	t.collision_mask = 0
	t.set_camera(cam)
	var img := Image.create_empty(pixels, pixels, false, Image.FORMAT_RF)
	for py in pixels:
		for px in pixels:
			img.set_pixel(px, py, Color(height.call(origin.x + px * spacing, origin.z + py * spacing), 0, 0, 1))
	t.data.import_images([img, null, null], origin, 0.0, 1.0)
	cam.free()
	return t

## Bakes ready height and control maps into Terrain3D regions in `dir` (emptied first).
static func bake_terrain(tree: SceneTree, dir: String, spacing: float, origin: Vector3, heights: Image, control: Image) -> Node3D:
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	var abs_dir := ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.name = "Terrain3D"
	t.data_directory = dir
	t.vertex_spacing = spacing
	t.free_editor_textures = false
	tree.root.add_child(t)
	await tree.process_frame
	t.set_camera(cam)
	t.data.import_images([heights, control, null], origin, 0.0, 1.0)
	cam.free()
	return t

static func vertex_color_material(shadows := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # palette colours are authored in sRGB; linear washes them out
	m.roughness = 0.9
	if not shadows:
		m.disable_receive_shadows = true
	return m

## Appends an axis-aligned box (centre, size) with a flat colour. `bottom` = emit the bottom face.
static func add_box(st: SurfaceTool, centre: Vector3, size: Vector3, color: Color, bottom := false, roof := Color(0, 0, 0, 0)) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.UP, Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3.FORWARD, Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3.BACK, Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3.LEFT, Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3.RIGHT, Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
	]
	if bottom:
		faces.append([Vector3.DOWN, Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)])
	for f in faces:
		st.set_color(roof if f[0] == Vector3.UP and roof.a > 0.0 else color)
		st.set_normal(f[0])
		var q: Array[Vector3] = []
		for k in range(1, 5):
			q.append(centre + (f[k] as Vector3) * h)
		# Two triangles, clockwise when seen from outside (Godot front faces).
		for idx in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(q[idx])

## A deterministic resource uid from a path, so rebuilt files are byte-identical.
static func stable_uid(path: String) -> int:
	var a := path.hash() & 0x7fffffff
	var b := (path + "#uid").hash() & 0x7fffffff
	return (a << 31) | b

## Give every built-in sub-resource under `n` a fixed scene id (visit order), so packed scenes
## don't get random ids like "BoxShape3D_x7k2q" and rebuilds stay byte-identical.
static func stamp_ids(n: Node) -> void:
	var seen := {}
	var counter := [0]
	_stamp_node(n, seen, counter)

static func _stamp_node(n: Node, seen: Dictionary, counter: Array) -> void:
	_stamp_object(n, seen, counter)
	for c in n.get_children():
		_stamp_node(c, seen, counter)

static func _stamp_object(o: Object, seen: Dictionary, counter: Array) -> void:
	for prop in o.get_property_list():
		if prop.usage & PROPERTY_USAGE_STORAGE:
			_stamp_value(o.get(prop.name), seen, counter)

static func _stamp_value(v: Variant, seen: Dictionary, counter: Array) -> void:
	if v is Resource:
		var r := v as Resource
		if seen.has(r) or r is Script:
			return
		seen[r] = true
		if r.resource_path.is_empty() or r.resource_path.contains("::"):
			r.resource_scene_unique_id = "r%d" % counter[0]
			counter[0] += 1
			_stamp_object(r, seen, counter)
	elif v is Array:
		for e in v:
			_stamp_value(e, seen, counter)
	elif v is Dictionary:
		for k in v:
			_stamp_value(v[k], seen, counter)

## Packs `root_node` and saves it to `path` (.tscn or .scn) byte-identically across rebuilds.
## Godot 4.8 gives each packed node a random unique_id that script can't set, so the scene goes
## out as text first, the ids are replaced with ones derived from the node path, and the
## result is loaded back and saved in its final format.
static func save_scene(root_node: Node, path: String) -> Error:
	own(root_node, root_node)
	stamp_ids(root_node)
	var ps := PackedScene.new()
	var err := ps.pack(root_node)
	if err != OK:
		return err
	var tmp := path.get_basename() + ".build_tmp.tscn"
	err = ResourceSaver.save(ps, tmp)
	if err != OK:
		return err
	var name_re := RegEx.create_from_string("name=\"([^\"]*)\"")
	var parent_re := RegEx.create_from_string("parent=\"([^\"]*)\"")
	var id_re := RegEx.create_from_string("unique_id=\\d+")
	var lines := FileAccess.get_file_as_string(tmp).split("\n")
	var used := {}
	for i in lines.size():
		var line := lines[i]
		if not line.begins_with("[node ") or id_re.search(line) == null:
			continue
		var pm := parent_re.search(line)
		var node_path := (pm.get_string(1) if pm else "") + "/" + name_re.search(line).get_string(1)
		var id := (node_path.hash() & 0x3fffffff) + 1
		while used.has(id):
			id += 1
		used[id] = true
		lines[i] = id_re.sub(line, "unique_id=%d" % id)
	var out := "\n".join(lines)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(out)
	f.close()
	var fixed := ResourceLoader.load(tmp, "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	if fixed == null:
		return ERR_FILE_CORRUPT
	return save(fixed, path)

static func save(res: Resource, path: String) -> Error:
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS if path.ends_with(".scn") or path.ends_with(".res") else 0)
	if err == OK:
		err = ResourceSaver.set_uid(path, stable_uid(path))
	return err
