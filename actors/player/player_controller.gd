class_name PlayerController
extends Node
## Reads InputContexts and writes a PawnIntent into the possessed pawn every physics tick
## (Architecture §3.2). On foot, movement is camera-relative (`view` = CameraRig pivot).
## Entering a vehicle swaps possession: the character becomes a hidden passenger.

signal possessed(pawn: Node)

const ENTER_RADIUS := 2.0

var pawn: Node = null
## Node whose global yaw defines "forward" for on-foot movement.
var view: Node3D = null
## The camera rig: aim ray source and aim camera switch (null in tests without a camera).
var rig: CameraRig = null
## The on-foot body, kept while driving.
var character: CharacterPawn = null
var vehicle: VehiclePawn = null
var _saved_layers := Vector2i.ZERO
var _f7_was := false
var lock: LockOn = null         ## the enemy he has picked (tap Tab)
var walking := false            ## N: walk instead of jog
var pace := 0.0                 ## somebody holds his hand: this slow (m/s)

const WALK_PACE := 1.7
const BUFFER := 0.32

func possess(new_pawn: Node) -> void:
	if pawn != null and pawn.has_method("release"):
		pawn.release()
	pawn = new_pawn
	if pawn is CharacterPawn:
		character = pawn
		if lock == null or lock.pawn != character:
			lock = LockOn.new(character)
		if character.weapons != null:
			character.weapons.buffer = BUFFER
		var w := character.weapons
		if w != null and not w.recoil.is_connected(_on_recoil):
			w.recoil.connect(_on_recoil)
	if pawn != null and pawn.has_method("possess"):
		pawn.possess(self)
	possessed.emit(pawn)

func _physics_process(delta: float) -> void:
	if pawn == null:
		return
	var intent: PawnIntent = pawn.intent
	match InputContexts.current():
		InputContexts.Context.ON_FOOT:
			var stick := InputContexts.move_vector()          # x = right, y = back
			var yaw := view.global_rotation.y if view != null else 0.0
			intent.move = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
			if character != null and character.motor.flying() and view != null:
				# flying: forward is where the camera looks, up or down included
				var b := view.global_basis
				intent.move = (b.x * stick.x + b.z * stick.y).limit_length(1.0)
			intent.fly_pressed = intent.fly_pressed or Input.is_action_just_pressed("fly")
			intent.focus_pressed = intent.focus_pressed or Input.is_action_just_pressed("focus")
			intent.rift_blink = intent.rift_blink or Input.is_action_just_pressed("rift_blink")
			intent.rift_swap = intent.rift_swap or Input.is_action_just_pressed("rift_swap")
			intent.rift_slow = Input.is_action_pressed("rift_slow")
			intent.ultimate_pressed = intent.ultimate_pressed or Input.is_action_just_pressed("ultimate")
			intent.fly_down = Input.is_action_pressed("crouch")
			intent.sprint = Input.is_action_pressed("sprint")
			intent.jump_pressed = intent.jump_pressed or Input.is_action_just_pressed("jump")
			intent.jump_held = Input.is_action_pressed("jump")
			intent.interact_pressed = intent.interact_pressed or Input.is_action_just_pressed("interact")
			# Rift mode (hold Caps Lock): right click selects, left click swaps, no attack or aim
			var rift_mode := Input.is_action_pressed("rift_slow")
			intent.aim = Input.is_action_pressed("aim") and not rift_mode
			# The Witcher 3: Shift + left click is the strong attack (our heavy string)
			var strong := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.is_physical_key_pressed(KEY_SHIFT) \
					and Input.is_action_just_pressed("fire")
			if rift_mode:
				if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.is_action_just_pressed("fire"):
					intent.rift_confirm = true
				if Input.is_action_just_pressed("aim") and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
					intent.rift_select = true
			elif strong:
				intent.kick_pressed = true
			else:
				intent.fire_pressed = intent.fire_pressed or Input.is_action_just_pressed("fire")
			intent.fire_held = Input.is_action_pressed("fire") and not rift_mode
			intent.cast_pressed = intent.cast_pressed or Input.is_action_just_pressed("cast_power")
			intent.taunt_pressed = intent.taunt_pressed or Input.is_action_just_pressed("taunt")
			intent.power_next = intent.power_next or Input.is_action_just_pressed("power_next")
			intent.kick_pressed = intent.kick_pressed or Input.is_action_just_pressed("kick")
			intent.block = Input.is_action_pressed("block")
			intent.dodge_pressed = intent.dodge_pressed or Input.is_action_just_pressed("dodge")
			intent.crouch_pressed = intent.crouch_pressed or Input.is_action_just_pressed("crouch")
			for i in 5:
				if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
					intent.select_weapon = i
			# the wheel (and D-pad) switch weapons; while aiming bare-handed they pick the power
			var picks_power := intent.aim and character != null and character.powers != null and character.powers.bare_hands()
			if Input.is_action_just_pressed("weapon_next"):
				if picks_power:
					intent.power_next = true
				else:
					intent.switch_weapon = 1
			elif Input.is_action_just_pressed("weapon_prev"):
				if picks_power:
					intent.power_prev = true
				else:
					intent.switch_weapon = -1
			# debug clip browser, read directly like the F3 overlay (not a player control)
			var f7 := Input.is_physical_key_pressed(KEY_F7)
			intent.browse_clip_pressed = intent.browse_clip_pressed or (f7 and not _f7_was)
			_f7_was = f7
			if Input.is_action_just_pressed("walk"):
				walking = not walking
			intent.pace = pace if pace > 0.0 else (WALK_PACE if walking else 0.0)
			_tick_lock(delta, intent)
			update_aim(intent)
			_face_lock(intent)
			if Input.is_action_just_pressed("enter_exit_vehicle"):
				try_enter_vehicle()
		InputContexts.Context.VEHICLE:
			intent.throttle = Input.get_action_strength("accelerate")
			intent.brake = Input.get_action_strength("brake_reverse")
			# VehicleBody3D: positive steering turns toward the car's left.
			intent.steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
			intent.handbrake = Input.is_action_pressed("handbrake")
			intent.horn_pressed = intent.horn_pressed or Input.is_action_just_pressed("horn")
			intent.camera_reset_pressed = intent.camera_reset_pressed or Input.is_action_just_pressed("camera_reset")
			if Input.is_action_just_pressed("enter_exit_vehicle"):
				try_exit_vehicle()

## Aim ray from the camera through the screen centre, started level with the character so it
## can't hit things between the camera and the player; the body faces it while the gun is up.
## Also swaps the camera between orbit and over-the-shoulder.
func update_aim(intent: PawnIntent) -> void:
	if character == null:
		return
	var w := character.weapons
	if rig != null:
		var cam := rig.camera
		var dir := -cam.global_basis.z
		var origin := cam.global_position
		var ahead := (character.eye_position() - origin).dot(dir)
		intent.aim_origin = origin + dir * maxf(ahead, 0.0)
		intent.aim_direction = dir
		var gun_aim := intent.aim and ((w != null and w.aim_move() != null) or _carrying())
		var locked := lock != null and lock.on()
		var want := rig.behaviour_named("AimShoulder" if gun_aim and not locked else ("LockFollow" if locked else "OrbitFollow"))
		if want is LockFollow:
			(want as LockFollow).lock = lock
		if want != null and rig.behaviour != want and rig.target == character and not (rig.behaviour is TalkShot or rig.behaviour is SkyFlight):   # a scene or the work of his hands has the camera
			rig.set_behaviour(want)
	# Turn to the camera only with a gun up; punches pick their own direction (WeaponHolder).
	var face := (intent.aim and _carrying()) or w != null and ((intent.aim and w.aim_move() != null) or \
			(w.current() != null and not w.current().is_melee() and (intent.aim or w.gun_raised())))
	intent.face_direction = intent.aim_direction if face else Vector3.ZERO

func _tick_lock(delta: float, _intent: PawnIntent) -> void:
	if lock == null:
		return
	if character.health != null and character.health.dead:
		lock.drop()
	lock.tick(delta)
	if character.weapons != null:
		character.weapons.lock_target = lock.target if lock.on() else null

## Tap Tab: takes the enemy in the middle of the picture, or lets him go.
func toggle_lock() -> void:
	if lock != null and character != null and vehicle == null:
		lock.toggle(-view.global_basis.z.slide(Vector3.UP).normalized() if view != null else -character.global_basis.z)

## Locked on: he faces him, and what he aims goes there.
func _face_lock(intent: PawnIntent) -> void:
	intent.strafe = lock != null and lock.on() and not character.motor.flying()
	if lock == null or not lock.on():
		return
	if not intent.sprint and not character.motor.flying() or intent.aim:
		intent.face_direction = lock.dir()
	if intent.aim_origin != Vector3.ZERO or rig != null:
		intent.aim_direction = (lock.point() - intent.aim_origin).normalized()

func _carrying() -> bool:
	return character != null and character.carry != null and character.carry.holding()

func _on_recoil(pitch_deg: float, yaw_deg: float) -> void:
	if rig != null and rig.target == character:
		rig.pitch += deg_to_rad(pitch_deg)
		rig.yaw += deg_to_rad(yaw_deg)

## Nearest vehicle whose Interact area is within ENTER_RADIUS of the character, or null.
func find_vehicle() -> VehiclePawn:
	if character == null:
		return null
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = ENTER_RADIUS
	q.shape = sphere
	q.transform = Transform3D(Basis(), character.global_position + Vector3.UP)
	q.collision_mask = Layers.INTERACTABLE
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var best: VehiclePawn = null
	var best_d := INF
	for hit in character.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var v := (hit.collider as Node).get_parent() as VehiclePawn
		if v != null and v.driver == null and v.cruise < Traffic.TAKE_SPEED:
			var d := v.global_position.distance_to(character.global_position)
			if d < best_d:
				best = v
				best_d = d
	return best

func try_enter_vehicle() -> bool:
	var v := find_vehicle()
	if v == null:
		return false
	character.velocity = Vector3.ZERO
	_saved_layers = Vector2i(character.collision_layer, character.collision_mask)
	character.collision_layer = 0
	character.collision_mask = 0
	character.set_physics_process(false)
	character.visible = false
	v.driver = character
	vehicle = v
	possess(v)
	InputContexts.switch_to(InputContexts.Context.VEHICLE)
	return true

## `out` = he leaves it whatever it does, there (the car is sinking).
func try_exit_vehicle(out := Vector3.INF) -> bool:
	if vehicle == null or out == Vector3.INF and absf(vehicle.forward_speed()) > vehicle.def.max_exit_speed:
		return false
	var spot := _free_exit_spot(vehicle) if out == Vector3.INF else out
	if spot == Vector3.INF:
		return false
	vehicle.driver = null
	vehicle.brake = vehicle.def.brake_force   # parked: don't roll away
	character.collision_layer = _saved_layers.x
	character.collision_mask = _saved_layers.y
	character.visible = true
	character.set_physics_process(true)
	character.teleport(spot, vehicle.global_rotation.y + PI)
	var v := vehicle
	vehicle = null
	possess(character)
	InputContexts.switch_to(InputContexts.Context.ON_FOOT)
	return true

## First exit point where the character's capsule fits and (except the roof) ground is close below.
func _free_exit_spot(v: VehiclePawn) -> Vector3:
	var shape_node := character.get_node("Shape") as CollisionShape3D
	var space := v.get_world_3d().direct_space_state
	var pts := v.exit_points()
	for i in pts.size():
		var p: Vector3 = pts[i]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape_node.shape
		q.transform = Transform3D(Basis(), p + shape_node.position + Vector3.UP * 0.05)
		q.collision_mask = Layers.SOLID
		q.exclude = [v.get_rid()]
		if not space.intersect_shape(q, 1).is_empty():
			continue
		if i < pts.size() - 1:   # side exits need ground under them
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p - Vector3.UP * 1.5, Layers.WORLD_STATIC | Layers.TERRAIN)
			if space.intersect_ray(ray).is_empty():
				continue
		return p
	return Vector3.INF
