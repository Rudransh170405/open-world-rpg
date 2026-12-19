class_name PlayerController
extends Node
## Reads InputContexts and writes a PawnIntent into the possessed pawn every physics tick
## (Architecture §3.2). Movement is camera-relative: `view` gives the yaw (the CameraRig later).

var pawn: Node = null
## Node whose global yaw defines "forward" for movement (CameraRig / current camera).
var view: Node3D = null

func possess(new_pawn: Node) -> void:
	if pawn != null and pawn.has_method("release"):
		pawn.release()
	pawn = new_pawn
	if pawn != null and pawn.has_method("possess"):
		pawn.possess(self)

func _physics_process(_delta: float) -> void:
	if pawn == null:
		return
	var intent: PawnIntent = pawn.intent
	if InputContexts.is_active(InputContexts.Context.ON_FOOT):
		var stick := InputContexts.move_vector()          # x = right, y = back
		var yaw := view.global_rotation.y if view != null else 0.0
		intent.move = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
		intent.sprint = Input.is_action_pressed("sprint")
		intent.jump_pressed = intent.jump_pressed or Input.is_action_just_pressed("jump")
		intent.jump_held = Input.is_action_pressed("jump")
		intent.interact_pressed = intent.interact_pressed or Input.is_action_just_pressed("interact")
		intent.enter_exit_pressed = intent.enter_exit_pressed or Input.is_action_just_pressed("enter_exit_vehicle")
