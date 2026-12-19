class_name CharacterPawn
extends CharacterBody3D
## A walking character (player or NPC). A controller possesses it and writes `intent`
## each physics tick; the CharacterMotor child does the movement and the WeaponHolder child the
## fighting (Architecture §3.2, §3.7). Health and hurtboxes come from the scene.

@onready var motor: CharacterMotor = $Motor
@onready var weapons: WeaponHolder = get_node_or_null("Weapons")
@onready var health: HealthComponent = get_node_or_null("Health")

const EYE_HEIGHT := 1.45   ## m, middle of the (large) head

var intent := PawnIntent.new()
var controller: Node = null

func possess(by: Node) -> void:
	controller = by

func release() -> void:
	controller = null
	intent = PawnIntent.new()

func _physics_process(delta: float) -> void:
	# A melee swing turns the body to its target and steps in. This overrides the controller for
	# this tick only: the controller's own values are put back afterwards.
	var saved_move := intent.move
	var saved_face := intent.face_direction
	var saved_sprint := intent.sprint
	if weapons != null and weapons.is_swinging() and weapons.swing_dir != Vector3.ZERO:
		intent.face_direction = weapons.swing_dir
		if weapons.lunging():
			intent.move = weapons.swing_dir * weapons.current().melee_lunge_speed
			intent.sprint = false
	motor.tick(delta, intent)
	intent.move = saved_move
	intent.face_direction = saved_face
	intent.sprint = saved_sprint
	if weapons != null and (health == null or not health.dead):
		weapons.tick(delta, intent)
	intent.clear_edges()

## Teleport without the camera or interpolation swooping across the map.
func teleport(to: Vector3, yaw := rotation.y) -> void:
	global_position = to
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()

## Point above the pawn the aim ray and eyes start from.
func eye_position() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT
