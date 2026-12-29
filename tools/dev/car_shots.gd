extends SceneTree
## Pictures of the cars for looking at (needs a display):
##   godot --path . --rendering-method gl_compatibility --script res://tools/dev/car_shots.gd -- OUT.png [dusk]

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1500, 1000)
	var world := (load("res://world/city/city_core.tscn") as PackedScene).instantiate()
	for n: String in ["Terrain3D", "Water", "WorldStreamer"]:
		var x := world.get_node_or_null(n)
		if x != null:
			x.free()
	root.add_child(world)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.2)
	floor_.material_override = fm
	root.add_child(floor_)
	var kinds: Array = CarModel.KINDS.keys() + CarModel.LIVERIES.keys()
	var paints := [Color(0.6, 0.05, 0.04), Color(0.05, 0.12, 0.35), Color(0.5, 0.52, 0.55), Color(0.85, 0.85, 0.83), Color(0.03, 0.03, 0.035)]
	for i in kinds.size():
		for k in 2:
			for far in 2:
				var m := MeshInstance3D.new()
				m.mesh = CarModel.mesh(kinds[i], paints[i % 5], true if far == 1 else false)
				root.add_child(m)
				m.position = Vector3((i % 5) * 3.6 - 7.2 + (0.0 if far == 0 else 60.0), CarModel.GROUND, (i / 5) * 9.0 + k * 60.0)
				m.rotation.y = 0.5 if k == 0 else PI + 0.5
				if args.has("dusk"):
					m.set_instance_shader_parameter(&"lit", 1.0)
				if far == 0:
					var s := CarModel.spec(kinds[i])
					for x: float in [-1.0, 1.0]:
						for z: float in [-1.0, 1.0]:
							var w := MeshInstance3D.new()
							w.mesh = CarModel._wheel()
							m.add_child(w)
							w.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x * (s.wid * 0.5 - 0.06), CarModel.HUB_Y, z * CarModel.axle(s)))
	if args.has("dusk"):
		RenderingServer.global_shader_parameter_set(&"lamps", 1.0)
	print("tris near %d far %d wheel %d" % [CarModel.mesh(&"sedan", paints[0], false).get_faces().size() / 3, CarModel.mesh(&"sedan", paints[0], true).get_faces().size() / 3, CarModel._wheel().get_faces().size() / 3])
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.current = true
	var out := Image.create_empty(1500, 2000, false, Image.FORMAT_RGB8)
	for k in 2:
		cam.look_at_from_position(Vector3(0, 6.5, 24 + k * 60.0), Vector3(0, 0, 5 + k * 60.0))
		for i in 6:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(1500, 1000)
		out.blit_rect(img, Rect2i(0, 0, 1500, 1000), Vector2i(0, k * 1000))
	out.save_png(args[0])
	quit()
