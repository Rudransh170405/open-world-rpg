class_name CharacterPawn
extends CharacterBody3D
## A walking character (player or NPC). A controller possesses it and writes `intent`
## each physics tick; the CharacterMotor child does the movement and the WeaponHolder child the
## fighting (Architecture §3.2, §3.7). Health and hurtboxes come from the scene.

@onready var motor: CharacterMotor = $Motor
@onready var weapons: WeaponHolder = get_node_or_null("Weapons")
@onready var health: HealthComponent = get_node_or_null("Health")
@onready var animator: CharacterAnimator = get_node_or_null("AnimationTree")

const EYE_HEIGHT := 1.78   ## m, eye level of the avatar (1.91 m)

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
	var down := animator != null and animator.knocked_down()
	if down:   # knocked down: no moving or fighting until he is standing
		intent.move = Vector3.ZERO
		intent.sprint = false
		intent.jump_pressed = false
		intent.jump_held = false
		intent.face_direction = Vector3.ZERO
	if weapons != null and weapons.is_swinging() and weapons.swing_dir != Vector3.ZERO:
		intent.face_direction = weapons.swing_dir
		if weapons.lunging():
			intent.move = weapons.swing_dir * weapons.lunge_amount()
			intent.sprint = weapons.approaching()
	if weapons != null and weapons.is_swinging() and weapons.swing_move != null and not weapons.approaching():
		_plant_before(weapons.swing_target, weapons.swing_move.contact, delta)
	motor.tick(delta, intent)
	intent.move = saved_move
	intent.face_direction = saved_face
	intent.sprint = saved_sprint
	if weapons != null and (health == null or not health.dead) and not down:
		weapons.tick(delta, intent)
	var free := animator != null and not down and (weapons == null or not weapons.is_swinging())
	if intent.taunt_pressed and free:
		animator.context_taunt()
	if intent.browse_clip_pressed and free:
		animator.next_emote()
	intent.clear_edges()

## During a move, don't slide into the target closer than the move's contact distance: the
## speed toward it is capped so this tick ends exactly at contact.
func _plant_before(target: Node3D, contact: float, delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return
	var dir := to.normalized()
	var toward := velocity.dot(dir)
	var allowed := maxf(to.length() - contact, 0.0) / maxf(delta, 0.0001)
	if toward > allowed:
		velocity -= dir * (toward - allowed)

## Teleport without the camera or interpolation swooping across the map.
func teleport(to: Vector3, yaw := rotation.y) -> void:
	global_position = to
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()

## Point above the pawn the aim ray and eyes start from.
func eye_position() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT
