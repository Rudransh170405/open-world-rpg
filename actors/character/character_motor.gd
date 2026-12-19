class_name CharacterMotor
extends Node
## Turns a PawnIntent into CharacterBody3D motion (Architecture §3.2).
## States: GROUNDED and AIRBORNE (landing is an event, not a state). Handles slopes, step-up,
## coyote time, jump buffer and variable jump height. Never reads input, never touches animation.

signal jumped
signal landed(fall_speed: float)

enum State { GROUNDED, AIRBORNE }

@export var def: CharacterMovementDef

var state := State.GROUNDED
var body: CharacterBody3D
var _coyote := 0.0
var _buffer := 0.0
var _rising_from_jump := false
var _radius := 0.35
var stepped_up := false   # true on the tick a step-up happened (debug/tests)

func _ready() -> void:
	body = get_parent() as CharacterBody3D
	assert(body != null, "CharacterMotor must be a child of a CharacterBody3D")
	if def == null:
		def = CharacterMovementDef.new()
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			_radius = ((c as CollisionShape3D).shape as CapsuleShape3D).radius
	body.floor_max_angle = deg_to_rad(def.max_slope_deg)
	body.floor_snap_length = def.floor_snap
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = true
	body.floor_constant_speed = true

## Horizontal speed in m/s (for animation and the HUD).
func horizontal_speed() -> float:
	return Vector2(body.velocity.x, body.velocity.z).length()

func tick(delta: float, intent: PawnIntent) -> void:
	var on_floor := body.is_on_floor()
	_coyote = def.coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	_buffer = def.jump_buffer if intent.jump_pressed else maxf(_buffer - delta, 0.0)

	# Horizontal: accelerate toward the wanted velocity.
	var move := intent.move
	move.y = 0.0
	var amount := minf(move.length(), 1.0)
	var target_speed := 0.0
	if amount > 0.001:
		if intent.sprint:
			target_speed = def.sprint_speed
		elif amount < def.walk_threshold:
			target_speed = def.walk_speed
		else:
			target_speed = def.run_speed
		if intent.aim:
			target_speed = minf(target_speed, def.aim_speed)
	var wanted := move.normalized() * target_speed if amount > 0.001 else Vector3.ZERO
	var horizontal := Vector3(body.velocity.x, 0, body.velocity.z)
	var rate := def.ground_accel if amount > 0.001 else def.ground_decel
	if not on_floor:
		rate = def.air_accel
	horizontal = horizontal.move_toward(wanted, rate * delta)

	# Vertical: gravity, jump (buffer + coyote), variable height.
	var vy := body.velocity.y
	if on_floor and vy <= 0.0:
		vy = 0.0
		_rising_from_jump = false
	else:
		vy = maxf(vy - def.gravity * delta, -def.max_fall_speed)
	if _buffer > 0.0 and _coyote > 0.0:
		vy = def.jump_velocity()
		_buffer = 0.0
		_coyote = 0.0
		_rising_from_jump = true
		jumped.emit()
	if _rising_from_jump and not intent.jump_held and vy > 0.0:
		vy *= def.jump_cut
		_rising_from_jump = false

	body.velocity = Vector3(horizontal.x, vy, horizontal.z)
	stepped_up = on_floor and vy <= 0.0 and _try_step_up(horizontal * delta)
	var fall_speed := -body.velocity.y
	body.move_and_slide()

	# Face the aim direction when a controller asks for it, else the move direction.
	var face := Vector3(intent.face_direction.x, 0.0, intent.face_direction.z)
	if face.length_squared() > 0.0001:
		var yaw := atan2(-face.x, -face.z)
		body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-def.aim_turn_rate * delta))
	elif amount > 0.001:
		var yaw := atan2(-move.x, -move.z)
		body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-def.turn_rate * delta))

	var was := state
	state = State.GROUNDED if body.is_on_floor() else State.AIRBORNE
	if was == State.AIRBORNE and state == State.GROUNDED:
		landed.emit(fall_speed)

## Climb a ledge up to step_height: blocked ahead by something steep -> probe the top one capsule
## radius ahead with a ray -> lift the body by exactly the ledge height. move_and_slide then
## carries it forward onto the top (no horizontal teleport, so no visible pop).
func _try_step_up(motion: Vector3) -> bool:
	if motion.length() < 0.0005:
		return false
	var xf := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(xf, motion, hit):
		return false
	var max_cos := cos(deg_to_rad(def.max_slope_deg))
	if hit.get_normal().y >= max_cos:
		return false   # a walkable slope: move_and_slide handles it
	var up := Vector3.UP * (def.step_height + 0.02)
	if body.test_move(xf, up):
		_dbg("blocked up")
		return false
	var reach := motion.normalized() * (_radius + 0.1)
	if body.test_move(xf.translated(up), reach):
		_dbg("blocked forward (too high or a wall)")
		return false
	var p := xf.origin + reach
	var q := PhysicsRayQueryParameters3D.create(p + up, p - Vector3.UP * 0.05, body.collision_mask, [body.get_rid()])
	var top := body.get_world_3d().direct_space_state.intersect_ray(q)
	if top.is_empty():
		_dbg("no top found")
		return false
	var rise: float = (top.position as Vector3).y - xf.origin.y
	if rise < 0.01 or rise > def.step_height or (top.normal as Vector3).y < max_cos:
		_dbg("rejected rise %.3f normal %s" % [rise, top.normal])
		return false
	body.global_position.y += rise + 0.01
	return true

var debug_steps := false
func _dbg(msg: String) -> void:
	if debug_steps:
		print("step-up: ", msg)
