extends Node
## Boot/game root (main.tscn). Spawns the player character at the world's PlayerSpawn and a
## PlayerController that possesses it, and the CameraRig that follows it.

const CHARACTER := preload("res://actors/character/character.tscn")
const CAMERA_RIG := preload("res://camera/camera_rig.tscn")

@onready var world: Node3D = $World

var controller: PlayerController
var player: CharacterPawn
var rig: CameraRig

func _ready() -> void:
	player = CHARACTER.instantiate()
	world.get_node("Actors").add_child(player)
	var spawn: Marker3D = world.get_node("Markers/PlayerSpawn")
	player.teleport(spawn.global_position)
	world.get_node("Terrain3D").collision_target = player   # dynamic terrain collision follows the player

	controller = PlayerController.new()
	controller.name = "PlayerController"
	add_child(controller)
	rig = CAMERA_RIG.instantiate()
	world.add_child(rig)
	rig.set_target(player)
	rig.yaw = spawn.global_rotation.y
	player.rotation.y = spawn.global_rotation.y
	controller.view = rig.pivot
	controller.possess(player)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
