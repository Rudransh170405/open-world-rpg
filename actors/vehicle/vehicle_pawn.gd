class_name VehiclePawn
extends VehicleBody3D
## A drivable car (Architecture §3.5, D-05). A controller possesses it and writes `intent`
## (throttle, brake, steer, handbrake). Drives along its local +z.
## The driver is a passenger: hidden, collision off, carried at the Seat marker.

signal horn
signal camera_reset_requested

@export var def: VehicleDef

var intent := PawnIntent.new()
var controller: Node = null
var driver: Node3D = null
var _steer := 0.0
var _wheels: Array[VehicleWheel3D] = []
var audio: VehicleAudio

func _ready() -> void:
	if def == null:
		def = VehicleDef.new()
	mass = def.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = def.centre_of_mass
	collision_layer = Layers.VEHICLE
	collision_mask = Layers.SOLID | Layers.PLAYER
	audio = VehicleAudio.new()
	audio.name = "Audio"
	add_child(audio)
	for c in get_children():
		if c is VehicleWheel3D:
			var w := c as VehicleWheel3D
			w.wheel_radius = def.wheel_radius
			w.wheel_friction_slip = def.friction_slip
			w.suspension_travel = def.suspension_travel
			w.suspension_stiffness = def.suspension_stiffness
			w.suspension_max_force = def.suspension_max_force
			w.damping_compression = def.damping_compression
			w.damping_relaxation = def.damping_relaxation
			_wheels.append(w)

func possess(by: Node) -> void:
	controller = by

func release() -> void:
	controller = null
	intent = PawnIntent.new()

## Signed speed along the car's forward axis, m/s.
func forward_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func _physics_process(delta: float) -> void:
	var v := forward_speed()
	var throttle := clampf(intent.throttle, 0.0, 1.0)
	var brake_in := clampf(intent.brake, 0.0, 1.0)
	var force := 0.0
	var braking := 0.0
	if throttle > 0.0:
		if v < -0.5:
			braking = def.brake_force * throttle          # moving backwards: throttle brakes first
		else:
			force = def.engine_force * throttle * clampf(1.0 - pow(v / def.top_speed, 2.0), 0.0, 1.0)
	if brake_in > 0.0:
		if v > 0.5:
			braking = maxf(braking, def.brake_force * brake_in)
		else:
			force = -def.reverse_force * brake_in * clampf(1.0 - pow(-v / def.reverse_top_speed, 2.0), 0.0, 1.0)
	if throttle == 0.0 and brake_in == 0.0:
		braking = def.coast_brake
	engine_force = force
	brake = braking

	# Speed-sensitive steering, rate-limited so keyboard steering isn't twitchy.
	var t := clampf(absf(v) / def.top_speed, 0.0, 1.0)
	var max_steer := deg_to_rad(lerpf(def.max_steer_deg, def.high_speed_steer_deg, t))
	var wanted := clampf(intent.steer, -1.0, 1.0) * max_steer
	_steer = move_toward(_steer, wanted, def.steer_rate * delta)
	steering = _steer

	for w in _wheels:
		if not w.use_as_steering:   # rear axle
			w.brake = def.handbrake_force if intent.handbrake else 0.0
			w.wheel_friction_slip = def.handbrake_rear_slip if intent.handbrake else def.friction_slip

	if intent.horn_pressed:
		horn.emit()   # VehicleAudio plays it
	if intent.camera_reset_pressed:
		camera_reset_requested.emit()
	intent.clear_edges()

	if driver != null:
		driver.global_transform = ($Seat as Node3D).global_transform

## World positions where a driver may get out, in order of preference.
func exit_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for n in ["ExitDriver", "ExitPassenger", "ExitRoof"]:
		pts.append((get_node(n) as Node3D).global_position)
	return pts
