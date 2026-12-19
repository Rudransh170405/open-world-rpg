class_name CharacterPawn
extends CharacterBody3D
## A walking character (player or NPC). A controller possesses it and writes `intent`
## each physics tick; the CharacterMotor child does the movement (Architecture §3.2).

@onready var motor: CharacterMotor = $Motor

var intent := PawnIntent.new()
var controller: Node = null

func possess(by: Node) -> void:
	controller = by

func release() -> void:
	controller = null
	intent = PawnIntent.new()

func _physics_process(delta: float) -> void:
	motor.tick(delta, intent)
	intent.clear_edges()

## Teleport without the camera or interpolation swooping across the map.
func teleport(to: Vector3, yaw := rotation.y) -> void:
	global_position = to
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()
