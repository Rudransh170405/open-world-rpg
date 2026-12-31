extends SceneTree
## Pictures of the land without the game round it (fast): the world, streamed round a camera.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/dev/land_shots.gd -- DIR NAME X Z UP YAW PITCH [MOOD] ...
## UP = metres above the ground, YAW 0 = north, 90 = east. Groups of 6, or 7 with a mood
## or an hour and a weather: @21.5,storm (the streets are wet then; @21.5,wet = after the rain).

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var world := (load("res://world/city/city_core.tscn") as PackedScene).instantiate()
	if OS.get_environment("FLAT") == "1":
		# The software Vulkan driver (llvmpipe) crashes in Terrain3D's shader: to see the city with
		# the real renderers (--rendering-method mobile / forward_plus) a plain floor stands in.
		world.get_node("Terrain3D").free()
		var floor_ := MeshInstance3D.new()
		floor_.mesh = PlaneMesh.new()
		(floor_.mesh as PlaneMesh).size = Vector2(1500, 1500)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.2, 0.2)
		m.roughness = 0.85
		floor_.material_override = m
		world.add_child(floor_)
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 65
	cam.far = 6000
	world.add_child(cam)
	cam.make_current()
	var terrain := world.get_node_or_null("Terrain3D")
	if terrain != null:
		terrain.set_camera(cam)
	var streamer := world.get_node("WorldStreamer") as WorldStreamer
	var light := Daylight.new()
	root.add_child(light)
	light.setup(world)
	light.player = cam
	if OS.get_environment("PICTURE") != "":
		Settings.get_value("picture")
		Settings.values.picture = int(OS.get_environment("PICTURE"))
		Graphics.apply(root, light.env, light.sun)
	for i in 5:
		await process_frame
	var k := 1
	while k + 5 < a.size():
		var x := float(a[k + 1])
		var z := float(a[k + 2])
		var y: float = terrain.data.get_height(Vector3(x, 0, z)) if terrain != null else 0.0
		cam.position = Vector3(x, (0.0 if is_nan(y) else maxf(y, Land.WATER)) + float(a[k + 3]), z)
		cam.rotation = Vector3(deg_to_rad(float(a[k + 5])), deg_to_rad(-float(a[k + 4])), 0)
		if k + 6 < a.size() and Daylight.MOODS.has(a[k + 6]):
			light.set_mood(a[k + 6], 0.01)
		elif k + 6 < a.size() and a[k + 6].begins_with("@"):
			var w := a[k + 6].substr(1).split(",")
			if light.weather == null:
				light.weather = Weather.new()
				light.weather.focus = cam
				light.weather.light = light
				light.weather.ground = terrain
				root.add_child(light.weather)
			var sky := StringName("cloudy" if w[1] == "wet" else w[1])
			light.weather.forced = sky
			for key: String in light.weather.now:
				light.weather.now[key] = Weather.KINDS[sky][key]
			light.weather.wet = 1.0 if w[1] in ["wet", "drizzle", "rain", "storm"] else 0.0
			light.go_to(float(w[0]), 0.01)
		streamer.focus = cam
		streamer.prime()
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, a[k]])
		print("shot ", a[k], " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		k += 7 if k + 6 < a.size() and (Daylight.MOODS.has(a[k + 6]) or a[k + 6].begins_with("@")) else 6
	quit()
