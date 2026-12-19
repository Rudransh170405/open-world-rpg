extends SceneTree
func _initialize() -> void:
	for c in ["EffekseerEmitter3D", "EffekseerEffect", "EffekseerSystem"]:
		print(c, " registered: ", ClassDB.class_exists(c))
	var eff: Resource = load("res://effects/ef_fire01.efkefc")
	print("effect loaded: ", eff != null, " class=", eff.get_class() if eff else "")
	var em: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
	em.set("effect", eff)
	root.add_child(em)
	em.call("play")
	var seen := false
	for i in 30:
		await process_frame
		if em.call("is_playing"): seen = true
	print("emitter reported playing during 30 frames: ", seen)
	quit(0 if eff != null and seen else 1)
