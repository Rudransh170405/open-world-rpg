class_name Spraying
extends Activity
## A new colour for his car: along the side of it with a spray gun, a stretch at a time.

const STRETCHES := 5

var gun: Node3D
var mist: CPUParticles3D
var car: VehiclePawn
var _k := -1.0
var _step := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _yaw := 0.0
var _done := false

func start() -> void:
	car = now.car
	_yaw = now.yaw
	anim.play("idle_neutral_01", -1.0, 0.3)
	gun = Node3D.new()
	gun.add_child(box(Vector3(0.03, 0.05, 0.15), Color(0.7, 0.71, 0.73), 0.8))
	var grip := box(Vector3(0.026, 0.11, 0.035), Color(0.1, 0.1, 0.11))
	grip.position = Vector3(0, -0.06, 0.05)
	gun.add_child(grip)
	var cup := rod(0.04, 0.035, 0.09, now.color)
	cup.position = Vector3(0, 0.07, 0.01)
	gun.add_child(cup)
	mist = CPUParticles3D.new()
	mist.emitting = false
	mist.amount = 26
	mist.lifetime = 0.3
	mist.local_coords = false
	mist.direction = Vector3.FORWARD
	mist.spread = 11.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 1.8
	mist.initial_velocity_max = 2.4
	mist.scale_amount_min = 0.4
	mist.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.09
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(now.color, 0.22)
	q.material = m
	mist.mesh = q
	mist.position.z = -0.09
	gun.add_child(mist)
	put(gun)
	pose.palm = &"in"
	pose.grip = 1.0
	_coat(0.0)

func steps_away() -> bool:
	return _k < 0.0 and _step < 0.0

func hint() -> String:
	return "E   spray      %d of %d" % [life.count, STRETCHES]

func press() -> void:
	if _k < 0.0 and _step < 0.0 and life.count < STRETCHES:
		_k = 0.0
		sound(&"roller", gun.global_position, -4.0, 0.2)

## The new colour from the back up to `k` of the car.
func _coat(k: float) -> void:
	if not is_instance_valid(car):
		return
	var l: float = CarModel.spec(car.kind).len * 0.5 + 0.1
	var c: Color = now.color
	var b := car.get_node(^"Body") as MeshInstance3D
	b.set_instance_shader_parameter(&"coat_new", Vector4(c.r, c.g, c.b, 1.0 if k > 0.0 else 0.0))
	b.set_instance_shader_parameter(&"coat_to", lerpf(-l, l, k))

func frame(delta: float) -> void:
	t += delta
	if not is_instance_valid(car):
		life.quit()
		return
	if _step >= 0.0:   # on to the next stretch
		_step += delta / 0.75
		var way := _to - _from
		var along := atan2(-way.x, -way.z)
		him.global_position = _from.lerp(_to, clampf(_step, 0.0, 1.0))
		him.rotation.y = lerp_angle(him.rotation.y, along if _step < 0.75 else _yaw, 1.0 - exp(-14.0 * delta))
		if _step >= 1.0:
			_step = -1.0
			anim.play("idle_neutral_01", -1.0, 0.25)
	else:
		him.rotation.y = lerp_angle(him.rotation.y, _yaw, 1.0 - exp(-12.0 * delta))
	var sweep := 0.0
	if _k >= 0.0:
		_k += delta / 1.5
		sweep = clampf(_k, 0.0, 1.0)
		_coat((life.count + sweep) / STRETCHES)
		if _k >= 1.0:
			_k = -1.0
			life.count += 1
			life._sweat(0.6)
			if life.count >= STRETCHES:
				_done = true
				life.home.garage.painted(car, now.color)
				life._soothe(2.0)
				life.tell(&"spray")
				life.leave()
				return
			_step = 0.0
			_from = him.global_position
			_to = Garage.beside(car, now.side, -1.0 + 2.0 * life.count / (STRETCHES - 1.0))
			_to.y = _from.y
			anim.play("walk_neutral_01" if anim.has("walk_neutral_01") else "idle_neutral_01", -1.0, 0.15)
	mist.emitting = _k >= 0.0
	var up := 0.5 + 0.5 * sin(sweep * TAU * 2.0)
	var hand := by(0.12 + 0.22 * sin(sweep * TAU), lerpf(0.55, 1.15, up) if _k >= 0.0 else 0.95, 0.3)
	pose.one("Right", hand, 0.4 if _step >= 0.0 else 1.0)
	pose.lean = 0.2 * (1.0 - up) if _k >= 0.0 else 0.0
	gun.global_transform = Transform3D(Basis(Vector3.UP, him.rotation.y), hand + Vector3.UP * 0.05 - him.global_basis.z * 0.05)

func finish() -> void:
	_coat(0.0)   # half a new colour comes off with a cloth
