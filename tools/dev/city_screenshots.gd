extends SceneTree
## Renders three views of the city (spawn, street, aerial) to PNGs, so visual changes can be
## checked without the editor. In the cloud container (no GPU) run it under xvfb with Mesa's
## software OpenGL; on the laptop it runs directly:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 -s tools/dev/city_screenshots.gd -- /tmp/city
## Writes /tmp/city_spawn.png, /tmp/city_street.png, /tmp/city_aerial.png.

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://city"
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	main.world_name = "city"
	root.add_child(main)
	for i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "_spawn.png")
	var cam := Camera3D.new()
	cam.far = 2000.0
	main.add_child(cam)
	cam.current = true
	var views := {"street": [Vector3(-100, 2.5, 70), Vector3(300, 10, 64)],
			"aerial": [Vector3(-500, 160, 500), Vector3.ZERO]}
	for k: String in views:
		var at: Vector3 = views[k][0]
		main.player.teleport(Vector3(at.x, 0.1, at.z), 0.0)
		main.streamer.prime()
		for i in 30:
			await process_frame
		cam.global_position = at
		cam.look_at(views[k][1])
		for i in 3:
			await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out + "_" + k + ".png")
	print("screenshots: %s_{spawn,street,aerial}.png" % out)
	quit()
