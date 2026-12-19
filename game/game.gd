extends Node
## Boot/game root (main.tscn). Spawns the player character and the M1 car at the world's
## markers, a PlayerController that possesses the character, and the CameraRig.
## On every possession change the camera mode and Terrain3D's collision target follow the pawn.

const CHARACTER := preload("res://actors/character/character.tscn")
const SEDAN := preload("res://actors/vehicle/sedan.tscn")
const CAMERA_RIG := preload("res://camera/camera_rig.tscn")

@onready var world: Node3D = $World
@onready var terrain: Node3D = $World/Terrain3D

var controller: PlayerController
var player: CharacterPawn
var car: VehiclePawn
var rig: CameraRig

func _ready() -> void:
	var actors := world.get_node("Actors")
	var spawn: Marker3D = world.get_node("Markers/PlayerSpawn")
	player = CHARACTER.instantiate()
	actors.add_child(player)
	player.teleport(spawn.global_position, spawn.global_rotation.y)

	var car_spawn: Marker3D = world.get_node("Markers/CarSpawn")
	car = SEDAN.instantiate()
	actors.add_child(car)
	car.global_transform = car_spawn.global_transform

	rig = CAMERA_RIG.instantiate()
	world.add_child(rig)
	rig.yaw = spawn.global_rotation.y

	controller = PlayerController.new()
	controller.name = "PlayerController"
	add_child(controller)
	controller.view = rig.pivot
	controller.possessed.connect(_on_possessed)
	controller.possess(player)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_possessed(pawn: Node) -> void:
	terrain.collision_target = pawn   # dynamic terrain collision follows whatever the player controls
	rig.set_target(pawn)
	if pawn is VehiclePawn:
		rig.set_behaviour(rig.behaviour_named("VehicleChase"))
		var v := pawn as VehiclePawn
		if not v.camera_reset_requested.is_connected(_on_camera_reset):
			v.camera_reset_requested.connect(_on_camera_reset)
	else:
		var orbit := rig.behaviour_named("OrbitFollow")
		rig.set_behaviour(orbit)

func _on_camera_reset() -> void:
	var chase := rig.behaviour_named("VehicleChase") as VehicleChase
	if rig.behaviour == chase:
		chase.reset_behind(rig)
