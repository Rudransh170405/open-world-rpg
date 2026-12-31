class_name VehiclePawn
extends VehicleBody3D
## A drivable car (Architecture §3.5, D-05). A controller possesses it and writes `intent`
## (throttle, brake, steer, handbrake). Drives along its local +z.
## The driver is a passenger: hidden, collision off, carried at the Seat marker.

signal horn
signal camera_reset_requested
signal ran_over(victim: Node, speed: float)   ## somebody was hit at `speed` (m/s)

const KILL_SPEED := 6.0        ## m/s (about 22 km/h): nobody ordinary survives this
const HIT_SPEED := 1.5         ## below it people are only pushed aside
const HIT_GAP := 0.7           ## s before the same person can be hit again
const TOUGH := 200.0           ## more health than this (bosses): hurt, not killed outright
const SMASH_SPEED := 7.0       ## m/s: lamp posts and bins give way

@export var def: VehicleDef

var intent := PawnIntent.new()
var controller: Node = null
var driver: Node3D = null
var _steer := 0.0
var _wheels: Array[VehicleWheel3D] = []
var audio: VehicleAudio
var kind := &"sedan"
var cruise := -1.0             ## m/s while Traffic drives it, below 0 = nobody does
var _hit_at := {}              # instance id -> s since start, who was hit when
var _clock := 0.0
var _sweep := BoxShape3D.new()
var _lit := false
var _braking := false
var _beam: SpotLight3D

func _ready() -> void:
	add_to_group(&"vehicles")
	if def == null:
		def = VehicleDef.new()
	mass = def.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = def.centre_of_mass
	collision_layer = Layers.VEHICLE
	# People don't stop a car: it goes on and hit_people() deals with them. (They do collide with
	# it: their own mask has the vehicle layer.)
	collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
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
			w.wheel_friction_slip = def.handbrake_rear_slip if intent.handbrake else def.friction_slip * grip()

	if intent.horn_pressed:
		horn.emit()   # VehicleAudio plays it
	if intent.camera_reset_pressed:
		camera_reset_requested.emit()
	intent.clear_edges()

	show_lights(braking > def.coast_brake or intent.handbrake)
	hit_people(delta, linear_velocity)
	if driver != null:
		driver.global_transform = ($Seat as Node3D).global_transform

## How well the tyres hold: a wet road is slippery.
static func grip() -> float:
	return 1.0 - 0.24 * Weather.wet_now

func lit() -> bool:
	return _lit

func half_length() -> float:
	return (($Shape as CollisionShape3D).shape as BoxShape3D).size.z * 0.5

## Lamps for whoever drives (they come on after dark by themselves), brake lights; the player's own
## car really lights the road.
func show_lights(braking: bool) -> void:
	var on := controller != null or cruise >= 0.0
	if on != _lit or braking != _braking:
		_lit = on
		_braking = braking
		for n: NodePath in [^"Body", ^"Far"]:
			var m := get_node_or_null(n) as MeshInstance3D
			if m != null:
				m.set_instance_shader_parameter(&"lit", 1.0 if on else 0.0)
				m.set_instance_shader_parameter(&"stop", 1.0 if on and braking else 0.0)
	var beam := controller != null and not controller is Pursuit and Daylight.lamps_now > 0.2
	if beam and _beam == null:
		_beam = SpotLight3D.new()
		_beam.light_color = Color(1.0, 0.95, 0.84)
		_beam.light_energy = 5.0
		_beam.light_specular = 0.3
		_beam.spot_range = 38.0
		_beam.spot_angle = 34.0
		_beam.spot_attenuation = 0.8
		_beam.position = Vector3(0, 0.25, (($Shape as CollisionShape3D).shape as BoxShape3D).size.z * 0.5 + 0.1)
		_beam.rotation = Vector3(deg_to_rad(-5.0), PI, 0)
		add_child(_beam)
	if _beam != null:
		_beam.visible = beam

## Stands parked: `far` cars are frozen, drawn in one piece and cost next to nothing.
func set_parked(far: bool) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = far
	set_physics_process(not far)
	audio.set_physics_process(not far)
	if has_node(^"Far"):
		(get_node(^"Far") as Node3D).visible = far
		(get_node(^"Body") as Node3D).visible = not far
		for w in _wheels:
			w.visible = not far

## Traffic: near ones have their own turning wheels, far ones are one piece. `by` = m rolled.
func show_wheels(near: bool, by: float) -> void:
	show_lights(_braking)
	var far := get_node(^"Far") as Node3D
	if far.visible == near:
		far.visible = not near
		(get_node(^"Body") as Node3D).visible = near
		for w in _wheels:
			w.visible = near
			w.position.y = def.wheel_radius - CarModel.GROUND
	if near:
		for w in _wheels:
			(w.get_node(^"Mesh") as Node3D).rotate_x(by / def.wheel_radius)

## Whoever is in the way is thrown off the car: dead at any real speed, hurt at a crawl. The car
## barely slows. Lamp posts and bins break off.
func hit_people(delta: float, v: Vector3) -> void:
	_clock += delta
	var flat := Vector3(v.x, 0, v.z)
	if flat.length() < HIT_SPEED:
		return
	var size := ((get_node(^"Shape") as CollisionShape3D).shape as BoxShape3D).size
	_sweep.size = Vector3(size.x + 0.15, 1.7, size.z + 0.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sweep
	q.transform = Transform3D(global_basis.orthonormalized(), global_position + Vector3.UP * 0.35 + v * delta * 1.5)
	q.collision_mask = Layers.PLAYER | Layers.NPC | Layers.WORLD_DYNAMIC
	q.exclude = [get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var who := hit.collider as Node3D
		if who is Prop:
			if flat.length() > SMASH_SPEED:
				(who as Prop).destroy()
				linear_velocity *= 0.95
				Sfx.play(self, "car_crash", who.global_position, -8.0, 0.2)
			continue
		var health := who.get(&"health") as HealthComponent
		if who == driver or controller is Pursuit and who.is_in_group(&"hunters") or health == null or health.dead or _clock - float(_hit_at.get(who.get_instance_id(), -INF)) < HIT_GAP:
			continue
		var to := who.global_position - global_position
		to.y = 0.0
		if flat.dot(to) < 0.0 and to.length() > size.x:   # behind: he walked into the tail
			continue
		_hit_at[who.get_instance_id()] = _clock
		_run_over(who, health, flat, to)

func _run_over(who: Node3D, health: HealthComponent, flat: Vector3, to: Vector3) -> void:
	var speed := flat.length()
	var dir := flat / speed
	var amount := speed * 6.0
	if speed >= KILL_SPEED:
		amount = 5000.0 if health.max_health <= TOUGH else speed * 12.0
	if driver == null and who.is_in_group(&"player"):   # traffic hurts him, it doesn't end him
		amount = speed * 3.0
	var at := who.global_position + Vector3.UP
	health.apply_damage(DamageEvent.make(amount, DamageEvent.Type.VEHICLE, driver, at, dir * mass * 0.1))
	Sfx.play(self, "car_hit_body", at, clampf(speed - 12.0, -8.0, 4.0), 0.1)
	linear_velocity -= dir * speed * (0.03 if speed >= KILL_SPEED else 0.1)
	var p := who as CharacterPawn
	if p != null:
		var aside := dir.cross(Vector3.UP)
		aside *= 1.0 if aside.dot(to) >= 0.0 else -1.0
		if health.dead:
			p.bystander = false
			if not p.is_in_group(&"player"):   # a body: no longer in anybody's way
				p.collision_layer = 0
				p.collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN
			var over := dir * minf(speed * 0.9, 15.0) + aside * 1.5 + Vector3.UP * clampf(speed * 0.3, 1.5, 6.0)
			if not p.fall(over, at + Vector3.DOWN * 0.5):
				p.motor.shove(over, 0.55)
		elif speed > 3.0 and p.fall(aside * maxf(speed * 0.5, 2.5) + dir * speed * 0.7 + Vector3.UP * 1.5, at + Vector3.DOWN * 0.5):
			pass
		elif not p.pinned:
			p.motor.shove(aside * maxf(speed * 0.6, 4.0) + dir * speed * 0.5 + Vector3.UP * 1.5, 0.35)
	ran_over.emit(who, speed)

## World positions where a driver may get out, in order of preference.
func exit_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for n in ["ExitDriver", "ExitPassenger", "ExitRoof"]:
		pts.append((get_node(n) as Node3D).global_position)
	return pts
