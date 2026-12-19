extends SceneTree
## Renders combat views to PNGs (M3): the over-the-shoulder aim view at the practice targets with
## the pistol and the rifle (one with a shot in flight), and a close side view of the gun in the
## hand. Same setup as city_screenshots.gd:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 -s tools/dev/combat_screenshots.gd -- /tmp/combat
## Writes <prefix>_aim_pistol.png, _fire_rifle.png, _hand_pistol.png, _hand_rifle.png.
## Untyped on purpose: a `-s` script compiles before autoloads exist, so it must not name classes
## whose scripts use them (Events) at compile time.

func _init() -> void:
	_go.call_deferred()

func _shot(path: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)

func _equip(main: Node, id: StringName) -> void:
	var w = main.player.weapons
	for i in w.weapons.size():
		if w.weapons[i].id == id:
			w.equip(i)

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://combat"
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	main.world_name = "city"
	root.add_child(main)
	for i in 30:
		await process_frame
	var target: Node3D = main.targets[1]
	var to: Vector3 = target.global_position - (main.player as Node3D).global_position
	main.rig.yaw = atan2(-to.x, -to.z)
	main.rig.pitch = deg_to_rad(-3.0)
	_equip(main, &"pistol")
	Input.action_press("aim")
	for i in 40:
		await process_frame
	await _shot(out + "_aim_pistol.png")

	_equip(main, &"rifle")
	for i in 20:
		await process_frame
	Input.action_press("fire")
	for i in 8:
		await physics_frame
	await _shot(out + "_fire_rifle.png")
	Input.action_release("fire")

	# side views of the hand (separate camera, the player keeps aiming)
	var cam := Camera3D.new()
	cam.fov = 40.0
	main.add_child(cam)
	for id: StringName in [&"pistol", &"rifle"]:
		_equip(main, id)
		for i in 20:
			await process_frame
		var p: Node3D = main.player
		var fwd := -p.global_basis.z
		var right := p.global_basis.x
		cam.global_position = p.global_position + Vector3.UP * 1.3 + right * 2.2 + fwd * 0.6
		cam.look_at(p.global_position + Vector3.UP * 1.05 + fwd * 0.5)
		cam.current = true
		await _shot(out + "_hand_%s.png" % id)
	Input.action_release("aim")
	print("screenshots: %s_{aim_pistol,fire_rifle,hand_pistol,hand_rifle}.png" % out)
	quit()
