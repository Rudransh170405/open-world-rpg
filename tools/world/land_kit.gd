class_name LandKit
extends RefCounted
## Pieces of the land the builders share: the ground with its surfaces, and the water.

## Order = the numbers in the control map (build_land.gd): surface, size of one tile (m), detiling, tint.
const SURFACES := [["paving", 4.0, false, Color.WHITE], ["meadow", 3.2, true, Color(0.76, 0.74, 0.66)], ["woods", 3.6, true, Color(0.85, 0.85, 0.8)], ["rock", 7.0, true, Color(0.95, 0.93, 0.9)],
	["sand", 4.5, true, Color(0.84, 0.82, 0.78)], ["earth", 5.0, false, Color(0.9, 0.88, 0.85)], ["wheat", 3.4, false, Color(0.82, 0.8, 0.72)], ["rape", 3.6, true, Color(0.66, 0.62, 0.5)]]

static func add_ground(tree: SceneTree, parent: Node, dir: String) -> Node3D:
	var cam := Camera3D.new()   # Terrain3D wants a camera before it builds its data
	tree.root.add_child(cam)
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.name = "Terrain3D"
	t.vertex_spacing = Land.STEP
	t.data_directory = dir
	t.free_editor_textures = false
	parent.add_child(t)
	await tree.process_frame
	t.collision_mode = 1            # DYNAMIC_GAME; only sticks once in the tree
	t.collision_layer = Layers.TERRAIN
	t.collision_mask = 0
	t.set_camera(cam)
	for i in SURFACES.size():
		var s: Array = SURFACES[i]
		var a: Resource = ClassDB.instantiate("Terrain3DTextureAsset")
		a.name = s[0]
		a.albedo_texture = load("res://assets/ground/%s.webp" % s[0])
		a.normal_texture = load("res://assets/ground/%s_n.webp" % s[0])
		a.albedo_color = s[3]
		a.uv_scale = 1.0 / s[1]
		if s[2]:
			a.detiling_rotation = 0.14
			a.detiling_shift = 0.12
		t.assets.set_texture_asset(i, a)
	t.material.set_shader_param(&"blend_sharpness", 0.0)
	t.material.world_background = 0   # nothing beyond the island: there is the sea
	cam.free()
	return t

static func add_water(parent: Node) -> void:
	var w := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://world/land/materials/water.gdshader")
	m.set_shader_parameter("shore", load("res://world/land/shore.res"))
	m.set_shader_parameter("waves", load("res://assets/ground/waves_n.webp"))
	w.material_override = m
	BuildKit.child(parent, w, "Water").set_script(Water)
