extends SceneTree
## Renders what combat looks like while playing (M3), driving the game only through input actions
## (the same path as the keyboard) and the normal player camera:
##   walk    fists, walking toward the practice targets, no aiming (no crosshair)
##   punch_1..3  frames of a punch at a dummy, then hook_1..2 of the combo finisher
##   aim     pistol aimed (Q) at a dummy
##   strafe  aiming while walking right (legs run sideways, chest on the aim)
##   rifle   rifle fire while aiming
## Run (cloud: software GL under xvfb; laptop: directly):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 -s tools/dev/combat_screenshots.gd -- /tmp/combat
## Untyped on purpose: a `-s` script compiles before autoloads exist, so it must not name classes
## whose scripts use them (Events) at compile time.

var main: Node

func _init() -> void:
	_go.call_deferred()

func _shot(path: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)

func _select(id: StringName) -> void:
	var w = main.player.weapons
	while w.current().id != id:
		await _tap("weapon_next")
		await _frames(3)

## Wait until the current swing has run `t` seconds of game time.
func _until_swing(t: float) -> void:
	var w = main.player.weapons
	for i in 400:
		if not w.is_swinging() or w._swing_t >= t:
			return
		await process_frame

func _side_view(cam: Camera3D, target: Node3D) -> void:
	var p: Node3D = main.player
	var mid: Vector3 = (p.global_position + target.global_position) * 0.5
	var across: Vector3 = (target.global_position - p.global_position).cross(Vector3.UP).normalized()
	cam.global_position = mid + across * 3.2 + Vector3.UP * 1.3
	cam.look_at(mid + Vector3.UP * 0.9)
	cam.current = true

func _face(target: Node3D) -> void:
	var p: Node3D = main.player
	var to: Vector3 = target.global_position - p.global_position
	main.rig.yaw = atan2(-to.x, -to.z)
	main.rig.pitch = deg_to_rad(-12.0)

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://combat"
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.world_name = "city"
	root.add_child(main)
	await _frames(30)
	var target: Node3D = main.targets[0]
	_face(target)
	# walk toward the first dummy with fists, not aiming
	Input.action_press("move_forward")
	await _frames(25)
	await _shot(out + "_walk.png")
	# stand 1.8 m from the dummy, facing it, then punch: the swing steps in by itself
	Input.action_release("move_forward")
	var p: Node3D = main.player
	var back: Vector3 = (p.global_position - target.global_position)
	back.y = 0.0
	back = back.normalized()
	p.teleport(target.global_position + back * 1.8 + Vector3.UP * 0.05, atan2(back.x, back.z))
	_face(target)
	await _frames(10)
	# Software rendering is a few FPS, so slow game time to catch the swing mid-motion, and add a
	# side camera (the player's view only sees the back during a punch).
	var side := Camera3D.new()
	side.fov = 45.0
	main.add_child(side)
	var t_scale := 0.12
	Engine.time_scale = t_scale
	await _tap("fire")
	for k in 3:
		await _until_swing(0.12 + 0.12 * k)
		print("punch %d: distance %.2f m, swinging %s, lunging %s" % [k, (target.global_position - main.player.global_position).length(), main.player.weapons.is_swinging(), main.player.weapons.lunging()])
		await _shot(out + "_punch_%d.png" % (k + 1))
		_side_view(side, target)
		await _shot(out + "_punch_side_%d.png" % (k + 1))
		main.rig.camera.current = true
	Engine.time_scale = 1.0
	await _frames(5)
	await _tap("fire")
	await _frames(12)
	Engine.time_scale = t_scale
	await _tap("fire")   # third press: the hook
	for k in 2:
		await _until_swing(0.15 + 0.12 * k)
		Engine.time_scale = t_scale   # a landed hit's hit-stop resets time scale when it ends
		_side_view(side, target)
		await _shot(out + "_hook_side_%d.png" % (k + 1))
		main.rig.camera.current = true
	Engine.time_scale = 1.0
	# step back and aim the pistol
	await _frames(60)
	await _select(&"pistol")
	var far_target: Node3D = main.targets[2]
	_face(far_target)
	Input.action_press("aim")
	await _frames(40)
	await _shot(out + "_aim.png")
	Input.action_press("move_right")
	await _frames(40)
	await _shot(out + "_strafe.png")
	Input.action_release("move_right")
	await _select(&"rifle")
	_face(far_target)
	await _frames(20)
	Input.action_press("fire")
	await _frames(9)
	print("rifle shots=%d ammo=%d time_scale=%.2f aiming=%s cooldown_ok reloading=%s" % [main.player.weapons.shots, main.player.weapons.ammo(), Engine.time_scale, main.player.weapons.aiming, main.player.weapons.is_reloading()])
	await _shot(out + "_rifle.png")
	Input.action_release("fire")
	Input.action_release("aim")
	print("screenshots: %s_{walk,punch_1..3,punch_side_1..3,hook_side_1..2,aim,strafe,rifle}.png" % out)
	quit()
