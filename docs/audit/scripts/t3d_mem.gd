extends SceneTree
# Measure Terrain3D static RAM per km² by importing a 2048x2048 heightmap at region_size 1024, vertex_spacing 1.
func _initialize() -> void:
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.region_size = 1024
	t.collision_mode = 0
	root.add_child(t)
	await process_frame
	var img := Image.create_empty(2048, 2048, false, Image.FORMAT_RF)
	img.fill(Color(5, 0, 0, 1))
	await process_frame
	var before := Performance.get_monitor(Performance.MEMORY_STATIC)
	var tex_before := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	t.data.import_images([img, null, null], Vector3(0, 0, 0), 0.0, 1.0)
	for i in 5: await process_frame
	var d := (Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0
	var dt := (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - tex_before) / 1048576.0
	print("regions: %d, area: %.2f km^2" % [t.data.get_region_count(), 2.048 * 2.048])
	print("static RAM delta: %.1f MiB  (%.1f MiB per km^2)" % [d, d / (2.048 * 2.048)])
	print("texture mem delta (dummy renderer headless, may be 0): %.1f MiB" % dt)
	quit()
