extends SceneTree
# Drop a RigidBody3D box onto a static floor; check it lands and which physics server runs.
func _initialize() -> void:
	print("SETTING physics/3d/physics_engine = ", ProjectSettings.get_setting("physics/3d/physics_engine"))
	print("ClassDB has JoltPhysicsServer3D: ", ClassDB.class_exists("JoltPhysicsServer3D"))
	print("PhysicsServer3D singleton class: ", PhysicsServer3D.get_class())
	var floor := StaticBody3D.new()
	var fs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(20, 1, 20); fs.shape = bs
	floor.add_child(fs); root.add_child(floor)
	var box := RigidBody3D.new()
	var cs := CollisionShape3D.new(); var b2 := BoxShape3D.new(); cs.shape = b2
	box.add_child(cs); box.position = Vector3(0, 5, 0); root.add_child(box)
	for i in 180:
		await physics_frame
	var y := box.position.y
	print("box y after 3 s: %.3f (expected ~1.0)" % y, " sleeping=", box.sleeping)
	quit(0 if absf(y - 1.0) < 0.05 else 1)
