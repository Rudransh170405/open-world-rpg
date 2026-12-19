extends Node3D
const FX := ["res://effects/samples/Laser01.efkefc", "res://effects/samples/Particles.efkefc", "res://effects/samples/Plane.efkefc"]
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; add_child(env)
	var cam := Camera3D.new(); cam.position = Vector3(0, 4, 22); add_child(cam); cam.look_at(Vector3(0, 2, 0)); cam.current = true
	for i in FX.size():
		var em: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
		em.set("effect", load(FX[i])); em.position = Vector3((i - 1) * 9, 0, 0)
		add_child(em); em.call("play")
