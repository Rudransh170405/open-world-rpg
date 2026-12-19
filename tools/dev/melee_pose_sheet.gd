extends SceneTree
## Renders every melee move at its hit frame from the side, against a second character standing
## at the move's contact distance, for a visual check of the keyframed clips (M3 step 2c).
## Writes <prefix>_<move>.png. Run (cloud: software GL under xvfb):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 640x480 -s tools/dev/melee_pose_sheet.gd -- /tmp/moves
## Untyped on purpose (a `-s` script compiles before autoloads exist).

const MODEL := "res://assets/characters/quaternius/casual_male.gltf"
const STYLE := "res://combat/moves/brawler_style.tres"
const LIB := "res://actors/character/anims/melee_anims.tres"

func _init() -> void:
	_go.call_deferred()

func _shot(path: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/moves"
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.75)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.4, 0.35)
	ground.material_override = gm
	world.add_child(ground)
	var lib = load(LIB)
	var attacker: Node3D = (load(MODEL) as PackedScene).instantiate()
	world.add_child(attacker)
	var ap: AnimationPlayer = attacker.get_node("AnimationPlayer")
	ap.add_animation_library(&"melee", lib)
	var target: Node3D = (load(MODEL) as PackedScene).instantiate()
	world.add_child(target)
	target.rotation.y = PI   # faces the attacker (models face +Z)
	(target.get_node("AnimationPlayer") as AnimationPlayer).play("Idle")
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	var style = load(STYLE)
	for m in style.all_moves():
		target.position = Vector3(0, 0, m.contact)
		cam.position = Vector3(4.2, 1.1, m.contact * 0.5)
		cam.look_at(Vector3(0, 0.8, m.contact * 0.5))
		ap.play("melee/" + m.anim)
		var t: float = (m.hit_start + m.hit_end) * 0.5 * m.speed
		ap.seek(t, true)
		ap.pause()
		await _shot("%s_%s.png" % [out, m.id])
	print("pose sheet: %d moves -> %s_*.png" % [style.all_moves().size(), out])
	quit()
