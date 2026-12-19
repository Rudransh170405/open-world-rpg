extends SceneTree
# VehicleBody3D under Jolt: 4 wheels on a flat floor, apply engine force, check it drives forward and stays upright.
func _initialize() -> void:
	print("engine: ", ProjectSettings.get_setting("physics/3d/physics_engine"))
	var floor := StaticBody3D.new(); var fc := CollisionShape3D.new(); var fb := BoxShape3D.new()
	fb.size = Vector3(400, 1, 400); fc.shape = fb; floor.add_child(fc); floor.position.y = -0.5; root.add_child(floor)
	var car := VehicleBody3D.new(); car.mass = 1200
	var cs := CollisionShape3D.new(); var cb := BoxShape3D.new(); cb.size = Vector3(1.8, 0.8, 4.2); cs.shape = cb; car.add_child(cs)
	for p in [Vector3(-0.85, -0.2, 1.4), Vector3(0.85, -0.2, 1.4), Vector3(-0.85, -0.2, -1.4), Vector3(0.85, -0.2, -1.4)]:
		var w := VehicleWheel3D.new(); w.position = p; w.wheel_radius = 0.35; w.suspension_travel = 0.2
		w.suspension_stiffness = 40; w.wheel_friction_slip = 2.5; w.use_as_traction = p.z < 0; w.use_as_steering = p.z > 0
		w.damping_compression = 0.9; w.damping_relaxation = 1.2; w.suspension_max_force = 12000
		car.add_child(w)
	car.position = Vector3(0, 1.2, 0); root.add_child(car)
	for i in 60: await physics_frame
	var rest_y := car.position.y
	car.engine_force = 3000
	for i in 300: await physics_frame
	var speed := car.linear_velocity.length() * 3.6
	var up := car.global_transform.basis.y.dot(Vector3.UP)
	print("rest height %.2f m, after 5 s: z=%.1f m, speed %.0f km/h, upright dot %.3f" % [rest_y, car.position.z, speed, up])
	quit(0 if car.position.z > 20 and up > 0.95 else 1)
