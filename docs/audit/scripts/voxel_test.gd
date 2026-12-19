extends SceneTree
# Custom Godot+Voxel build: generate voxel terrain, dig with VoxelTool, check mesh blocks and editing work.
func _initialize() -> void:
	for c in ["VoxelTerrain","VoxelLodTerrain","VoxelGeneratorFlat","VoxelMesherTransvoxel","VoxelViewer"]:
		print(c, ": ", ClassDB.class_exists(c))
	var t = ClassDB.instantiate("VoxelTerrain")
	var gen = ClassDB.instantiate("VoxelGeneratorFlat"); gen.set("channel", 1); gen.set("height", 0.0)
	t.set("generator", gen); t.set("mesher", ClassDB.instantiate("VoxelMesherTransvoxel"))
	t.set("max_view_distance", 64)
	root.add_child(t)
	var v = ClassDB.instantiate("VoxelViewer"); root.add_child(v)
	var t0 := Time.get_ticks_msec()
	for i in 300:
		await process_frame
	var vt = t.call("get_voxel_tool")
	vt.set("channel", 1)
	var before: float = vt.call("get_voxel_f", Vector3i(2, -2, 2))
	vt.set("mode", 1)  # MODE_REMOVE
	vt.call("do_sphere", Vector3(2, -2, 2), 3.0)
	var after: float = vt.call("get_voxel_f", Vector3i(2, -2, 2))
	print("sdf below surface before dig %.2f (<0 solid), after %.2f (>0 air), %d ms" % [before, after, Time.get_ticks_msec() - t0])
	quit(0 if before < 0 and after > 0 else 1)
