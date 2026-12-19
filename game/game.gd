extends Node
## Boot/game root (main.tscn). Spawns the player character at the world's PlayerSpawn and a
## PlayerController that possesses it. CameraRig arrives in M1 step 4.

const CHARACTER := preload("res://actors/character/character.tscn")

@onready var world: Node3D = $World

var controller: PlayerController
var player: CharacterPawn

func _ready() -> void:
	player = CHARACTER.instantiate()
	world.get_node("Actors").add_child(player)
	var spawn: Marker3D = world.get_node("Markers/PlayerSpawn")
	player.teleport(spawn.global_position)
	world.get_node("Terrain3D").collision_target = player   # dynamic terrain collision follows the player

	controller = PlayerController.new()
	controller.name = "PlayerController"
	add_child(controller)
	controller.view = get_viewport().get_camera_3d()
	controller.possess(player)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
