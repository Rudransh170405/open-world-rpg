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
## The on-foot body, kept while driving.
var character: CharacterPawn = null
var vehicle: VehiclePawn = null
var _saved_layers := Vector2i.ZERO

func possess(new_pawn: Node) -> void:
	if pawn != null and pawn.has_method("release"):
		pawn.release()
	pawn = new_pawn
	if pawn is CharacterPawn:
		character = pawn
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
			intent.sprint = Input.is_action_pressed("sprint")
			intent.jump_pressed = intent.jump_pressed or Input.is_action_just_pressed("jump")
			intent.jump_held = Input.is_action_pressed("jump")
			intent.interact_pressed = intent.interact_pressed or Input.is_action_just_pressed("interact")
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
		if v != null and v.driver == null:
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

func try_exit_vehicle() -> bool:
	if vehicle == null or absf(vehicle.forward_speed()) > vehicle.def.max_exit_speed:
		return false
	var spot := _free_exit_spot(vehicle)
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
