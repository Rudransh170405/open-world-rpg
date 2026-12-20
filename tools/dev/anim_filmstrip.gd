extends SceneTree
## Renders a filmstrip (grid of frames) of avatar clips, for checking animation in the cloud.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 320x320 \
##   -s tools/dev/anim_filmstrip.gd -- <out.png> <lib/clip> [frames=12] [from=0] [to=len] [side|front]

const BODY := "res://assets/characters/avatar/avatar.fbx"
const LIBS := {"loco": "res://actors/character/anims/loco_anims.res",
	"mocap": "res://actors/character/anims/mocap_anims.res",
	"melee": "res://actors/character/anims/melee_anims.res",
	"avatar": "res://actors/character/anims/avatar_anims.res"}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var clip := args[1]
	var frames := int(args[2]) if args.size() > 2 else 12
	var model: Node3D = (load(BODY) as PackedScene).instantiate()
	root.add_child(model)
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.root_node = ap.get_path_to(model)
	for k: String in LIBS:
		if ResourceLoader.exists(LIBS[k]):
			ap.add_animation_library(k, load(LIBS[k]))
	var anim := ap.get_animation(clip)
	var from := float(args[3]) if args.size() > 3 else 0.0
	var to := float(args[4]) if args.size() > 4 and float(args[4]) > 0.0 else anim.length
	var view := args[5] if args.size() > 5 else "side"
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); floor_mesh.mesh = pm
	root.add_child(floor_mesh)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 50
	var l := DirectionalLight3D.new(); root.add_child(l); l.rotation_degrees = Vector3(-50, 35, 0)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.27, 0.32)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	ap.play(clip)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var tiles: Array[Image] = []
	for i in frames:
		var t := lerpf(from, to, float(i) / maxf(frames - 1, 1))
		ap.seek(t, true)
		await process_frame
		var hips := sk.global_transform * sk.get_bone_global_pose(0).origin
		var c := Vector3(hips.x, 0.9, hips.z)
		cam.global_position = c + (Vector3(3.2, 0.3, 0) if view == "side" else Vector3(0, 0.3, 3.2))
		cam.look_at(c)
		await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		tiles.append(img)
	var w := tiles[0].get_width()
	var h := tiles[0].get_height()
	var cols := mini(frames, 6)
	var rows := ceili(frames / float(cols))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(out)
	print("filmstrip ", clip, " ", from, "-", to, " -> ", out)
	quit()
