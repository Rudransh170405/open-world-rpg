class_name CharacterMotor
extends Node
## Turns a PawnIntent into CharacterBody3D motion (Architecture §3.2).
## States: GROUNDED, AIRBORNE, FLYING and SWIMMING (landing is an event, not a state). Handles slopes, step-up,
## coyote time, jump buffer and variable jump height. Never reads input, never touches animation.

signal jumped
signal landed(fall_speed: float)
signal took_off                    ## flight started
signal flight_ended(touched_down: bool)
signal dived_in(speed: float)     ## fell or walked into deep water

enum State { GROUNDED, AIRBORNE, FLYING, SWIMMING }

const SWIM_SPEED := 2.0         ## m/s
const SWIM_FAST := 4.2          ## m/s with sprint held
const SWIM_DEEP := 1.3          ## m of water in which he no longer stands
const TREAD := 1.42             ## m his feet hang below the surface, treading water
const STROKE := 0.92            ## ... and swimming, lying flat
const DIVE := 3.2               ## ... and with crouch held
const HAUL_UP := 3.7            ## m above the water he can still pull himself out onto
const HAUL_TIME := 1.1

## How many metres of water stand over the ground at a point (Countryside sets it).
static var water: Callable

const FLY_SPEED := 14.0         ## m/s cruising
const FLY_BOOST := 36.0         ## m/s with sprint held
const FLY_CLIMB := 9.0          ## m/s up (jump held) or down (crouch held)
const FLY_ACCEL := 28.0         ## m/s²
const FLY_BOOST_ACCEL := 45.0
const FLY_LAUNCH := 12.0        ## m/s up at take-off
const FLY_LAUNCH_TIME := 0.6    ## s rising before the controls take over (and before a touch-down counts)
const FLY_CEILING := 400.0      ## m above the ground he took off from

@export var def: CharacterMovementDef

var state := State.GROUNDED
var body: CharacterBody3D
var _coyote := 0.0
var _buffer := 0.0
var _rising_from_jump := false
var _radius := 0.35
var stepped_up := false   # true on the tick a step-up happened (debug/tests)
var crouched := false     ## capsule lowered, slow (set_crouched)
var strafing := false      ## locked on to somebody: steps round him, facing him
var guarding := false     ## set by the pawn each tick while the guard is up: guard speeds
var _burst := Vector3.ZERO     ## forced horizontal velocity (a dodge), for _burst_left s
var _burst_left := 0.0
var _shape: CollisionShape3D
var _stand_height := 1.9
var _stand_y := 0.95
var _launch_left := 0.0
var _fly_floor := 0.0
var _haul_from := Vector3.INF
var _haul_to := Vector3.INF
var _haul := 0.0
var from_flight := false        ## dropped out of flight and not landed yet (a hero landing)

func _ready() -> void:
	body = get_parent() as CharacterBody3D
	assert(body != null, "CharacterMotor must be a child of a CharacterBody3D")
	if def == null:
		def = CharacterMovementDef.new()
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			_shape = c
			_shape.shape = _shape.shape.duplicate()   # crouching changes it: not shared with others
			var cap := _shape.shape as CapsuleShape3D
			_radius = cap.radius
			_stand_height = cap.height
			_stand_y = _shape.position.y
	body.floor_max_angle = deg_to_rad(def.max_slope_deg)
	body.floor_snap_length = def.floor_snap
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = true
	body.floor_constant_speed = true

## Crouch or stand up. Standing up fails (returns false) under something low.
func set_crouched(on: bool) -> bool:
	if on == crouched or _shape == null:
		return true
	var cap := _shape.shape as CapsuleShape3D
	if not on:
		var lift := Vector3.UP * (_stand_height - def.crouch_height)
		if body.test_move(body.global_transform, lift):
			return false
	crouched = on
	cap.height = def.crouch_height if on else _stand_height
	_shape.position.y = cap.height * 0.5
	return true

## Moves the body at `velocity` (horizontal) for `time` s whatever the intent says (a dodge).
func burst(velocity: Vector3, time: float) -> void:
	_burst = Vector3(velocity.x, 0, velocity.z)
	_burst_left = time

## Thrown by a force (a shockwave, telekinesis): leaves the ground at `velocity` and is carried
## along it for `time` s whatever the intent says.
func shove(velocity: Vector3, time := 0.35) -> void:
	burst(velocity, time)
	body.velocity.y = maxf(velocity.y, body.velocity.y)

func bursting() -> bool:
	return _burst_left > 0.0

## Horizontal speed in m/s (for animation and the HUD).
func horizontal_speed() -> float:
	return Vector2(body.velocity.x, body.velocity.z).length()

## Still inside coyote time (just walked off a ledge: a jump now is a normal jump).
func coyote() -> bool:
	return _coyote > 0.0

func flying() -> bool:
	return state == State.FLYING

## Takes off (from the ground or in the air).
func start_flight() -> void:
	if state == State.FLYING:
		return
	if crouched:
		set_crouched(false)
	state = State.FLYING
	_launch_left = FLY_LAUNCH_TIME
	_fly_floor = body.global_position.y
	_burst_left = 0.0
	from_flight = false
	body.velocity.y = maxf(body.velocity.y, FLY_LAUNCH)
	took_off.emit()

## Stops flying: he drops (and lands like a superhero, see from_flight).
func stop_flight() -> void:
	if state != State.FLYING:
		return
	state = State.AIRBORNE
	from_flight = true
	flight_ended.emit(false)

func _tick_flight(delta: float, intent: PawnIntent) -> void:
	_launch_left = maxf(_launch_left - delta, 0.0)
	var move := intent.move
	var amount := minf(move.length(), 1.0)
	var speed := FLY_BOOST if intent.sprint else FLY_SPEED
	var wanted := move.normalized() * speed * amount if amount > 0.001 else Vector3.ZERO
	if intent.jump_held:
		wanted.y = maxf(wanted.y, FLY_CLIMB)
	elif intent.fly_down:
		wanted.y = minf(wanted.y, -FLY_CLIMB)
	if body.global_position.y > _fly_floor + FLY_CEILING:
		wanted.y = minf(wanted.y, 0.0)
	var v := body.velocity
	if _launch_left > 0.0:
		wanted.y = maxf(wanted.y, FLY_LAUNCH * _launch_left / FLY_LAUNCH_TIME)
	v = v.move_toward(wanted, (FLY_BOOST_ACCEL if intent.sprint else FLY_ACCEL) * delta)
	if _burst_left > 0.0:   # a shove still throws him about
		_burst_left -= delta
		v.x = _burst.x
		v.z = _burst.z
	body.velocity = v
	body.move_and_slide()
	var face := Vector3(intent.face_direction.x, 0.0, intent.face_direction.z)
	var flat := Vector3(v.x, 0, v.z)
	if face.length_squared() > 0.0001:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-def.aim_turn_rate * delta))
	elif flat.length() > 1.0:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-def.turn_rate * delta))
	# flying down into the ground: touch down
	if _launch_left <= 0.0 and body.is_on_floor() and v.y <= 0.5:
		state = State.GROUNDED
		body.velocity = Vector3(v.x * 0.3, 0, v.z * 0.3)
		from_flight = true
		flight_ended.emit(true)
		landed.emit(-v.y)
		from_flight = false

func swimming() -> bool:
	return state == State.SWIMMING

## m of water where the body is, 0 when its feet are above the surface.
func _wet() -> float:
	if not water.is_valid() or body.global_position.y > Land.WATER - STROKE:
		return 0.0
	return water.call(body.global_position)

## A ledge (quay, jetty, boat, bank) in front of him that he could pull himself onto, or INF.
func way_out(dir: Vector3) -> Vector3:
	dir = Vector3(dir.x, 0, dir.z).normalized()
	var at := body.global_position
	for far: float in [0.6, 1.0, 1.5]:
		var p := at + dir * far
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, Land.WATER + HAUL_UP, p.z), Vector3(p.x, Land.WATER - 0.4, p.z), body.collision_mask, [body.get_rid()])
		var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7 or hit.position.y < Land.WATER - 0.35:
			continue
		var top: Vector3 = hit.position + Vector3.UP * 0.05
		if not body.test_move(Transform3D(body.global_basis, top), Vector3.UP * 0.02):
			return top
	return Vector3.INF

func _tick_swim(delta: float, intent: PawnIntent) -> void:
	if _haul_to != Vector3.INF:   # up first, then onto it
		_haul += delta / HAUL_TIME
		var k := minf(_haul, 1.0)
		var up := smoothstep(0.0, 0.7, k)
		var on := smoothstep(0.55, 1.0, k)
		body.global_position = Vector3(lerpf(_haul_from.x, _haul_to.x, on), lerpf(_haul_from.y, _haul_to.y, up), lerpf(_haul_from.z, _haul_to.z, on))
		body.velocity = Vector3.ZERO
		if k >= 1.0:
			_haul_to = Vector3.INF
			state = State.GROUNDED
		return
	var move := Vector3(intent.move.x, 0, intent.move.z)
	var amount := minf(move.length(), 1.0)
	var top := (SWIM_FAST if intent.sprint else SWIM_SPEED) * amount
	var v := body.velocity
	var flat := Vector3(v.x, 0, v.z).move_toward(move.normalized() * top if amount > 0.05 else Vector3.ZERO, 5.0 * delta)
	if _burst_left > 0.0:
		_burst_left -= delta
		flat = _burst * 0.5
	var hang := DIVE if intent.fly_down else (STROKE if flat.length() > 0.8 else TREAD)
	var want := clampf((Land.WATER - hang - body.global_position.y) * 2.6, -2.4, 2.6)
	v = Vector3(flat.x, move_toward(v.y, want, 16.0 * delta), flat.z)
	if intent.jump_pressed:
		var ledge := way_out(move if amount > 0.2 else -body.global_basis.z)
		if ledge != Vector3.INF:
			_haul_from = body.global_position
			_haul_to = ledge
			_haul = 0.0
			return
	body.velocity = v
	body.move_and_slide()
	if flat.length() > 0.4:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-4.0 * delta))
	if water.call(body.global_position) < SWIM_DEEP - 0.15:   # his feet find the ground
		state = State.GROUNDED if body.is_on_floor() else State.AIRBORNE

func tick(delta: float, intent: PawnIntent) -> void:
	if state != State.SWIMMING and _wet() > SWIM_DEEP:
		var fell := -body.velocity.y
		if state == State.FLYING:
			flight_ended.emit(true)
		if crouched:
			set_crouched(false)
		state = State.SWIMMING
		from_flight = false
		dived_in.emit(fell)
	if state == State.SWIMMING:
		_tick_swim(delta, intent)
		return
	if state == State.FLYING:
		_tick_flight(delta, intent)
		return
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
		if intent.pace > 0.0 and not intent.sprint:
			target_speed = minf(target_speed, intent.pace)
		if intent.strafe and not intent.sprint:
			target_speed = minf(target_speed, def.guard_run_speed)
		if intent.aim:
			target_speed = minf(target_speed, def.aim_speed)
		if guarding:
			target_speed = def.guard_run_speed if intent.sprint else def.guard_speed
		if crouched:
			target_speed = def.crouch_speed
	var wanted := move.normalized() * target_speed if amount > 0.001 else Vector3.ZERO
	var horizontal := Vector3(body.velocity.x, 0, body.velocity.z)
	var rate := def.ground_accel if amount > 0.001 else def.ground_decel
	if not on_floor:
		rate = def.air_accel
	horizontal = horizontal.move_toward(wanted, rate * delta)
	if _burst_left > 0.0:
		_burst_left -= delta
		horizontal = _burst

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
		from_flight = false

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
