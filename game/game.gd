extends Node
## Boot/game root (main.tscn). Loads the world, spawns the player character and a car at the
## world's markers, a PlayerController that possesses the character, and the CameraRig.
## On every possession change the camera mode, Terrain3D's collision target and the
## WorldStreamer's focus follow the pawn.
##
## World choice (user args after `--`): `--world=city` (default, the M2 city core) or
## `--world=m1` (the M1 greybox). The M1 perf route (`--perf-route`) implies `--world=m1`.

const CHARACTER := preload("res://actors/character/character.tscn")
const SEDAN := preload("res://actors/vehicle/sedan.tscn")
const CAMERA_RIG := preload("res://camera/camera_rig.tscn")
const DEBUG_OVERLAY := preload("res://ui/debug_overlay.gd")
const COMBAT_HUD := preload("res://ui/combat_hud.gd")
## Practice targets beside the city spawn: offsets from the spawn (x along the street, z across).
const RANGE_TARGETS := [Vector3(14, 0, 6), Vector3(20, 0, 7), Vector3(28, 0, 5)]
const WORLDS := {
	"city": "res://world/city/city_core.tscn",
	"m1": "res://world/m1/m1_greybox.tscn",
}
const HINTS := {
	"city": "City: WASD move, Shift sprint, Space jump, arrows or mouse/touchpad look, F3 stats, Esc frees mouse\nFight: Ctrl (or left click) punch, X kick, Q (or right click) block, C dodge, Z crouch, T taunt\nWeapons: 1 fists, 2 sword and shield, 3 great sword, 4 katana, 5 knife, 6 thunder hammer, 7 bow, 8 bombs (Tab next): punch = attack, X = heavy\nCar: F enter/exit (W/S drive, A/D steer, Space handbrake, V camera reset)",
	"m1": "M1: WASD move, Shift sprint, Space jump, F enter/exit car (W/S drive, A/D steer, Space handbrake, V camera reset), Esc frees mouse",
}

## Which world to load; empty = from the command line (tests set it before adding the node).
@export var world_name := ""

var world: Node3D
var terrain: Node3D
var streamer: WorldStreamer   # null in worlds that don't stream (M1)

var controller: PlayerController
var player: CharacterPawn
var car: VehiclePawn
var rig: CameraRig
var hud: CombatHud
var hit_feel: HitFeel
var targets: Array[TargetDummy] = []

## The world named on the command line (`--world=NAME`), else m1 for the M1 route, else city.
static func world_from_args(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with("--world="):
			return a.trim_prefix("--world=")
	return "m1" if "--perf-route" in args else "city"

func _ready() -> void:
	if world_name.is_empty():
		world_name = world_from_args(OS.get_cmdline_user_args())
	if not WORLDS.has(world_name):
		push_error("Unknown --world=%s (known: %s); using city" % [world_name, ", ".join(WORLDS.keys())])
		world_name = "city"
	world = (load(WORLDS[world_name]) as PackedScene).instantiate()
	world.name = "World"
	add_child(world)
	move_child(world, 0)
	terrain = world.get_node("Terrain3D")
	streamer = world.get_node_or_null("WorldStreamer") as WorldStreamer
	var hint := get_node_or_null("UI/Label") as Label
	if hint != null:
		hint.text = HINTS.get(world_name, "")

	var actors := world.get_node("Actors")
	var spawn: Marker3D = world.get_node("Markers/PlayerSpawn")
	if streamer != null:
		# Load the cells around the spawn now, so the first frame isn't an empty city.
		streamer.focus = spawn
		var primed := streamer.prime()
		print("world=%s cells=%d primed=%d hlods=%d" % [world_name, streamer.available_cells().size(), primed, streamer.get_node("HLOD").get_child_count()])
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
	controller.rig = rig
	controller.possessed.connect(_on_possessed)
	controller.possess(player)

	hud = COMBAT_HUD.new()
	hud.name = "CombatHud"
	hud.controller = controller
	add_child(hud)
	hit_feel = HitFeel.new()
	hit_feel.name = "HitFeel"
	hit_feel.rig = rig
	hit_feel.hud = hud
	add_child(hit_feel)
	hit_feel.bind(player.weapons)
	if world_name == "city":
		_place_targets(actors, spawn)

	var overlay: DebugOverlay = DEBUG_OVERLAY.new()
	overlay.name = "DebugOverlay"
	overlay.speed_source = _controlled_speed
	overlay.streamer = streamer
	add_child(overlay)

	var args := OS.get_cmdline_user_args()
	if "--vsync=off" in args:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var city_perf := CityRunner.from_args(args)
	if not city_perf.is_empty():
		if streamer == null:
			push_error("--perf-route=core / --perf-soak need the city world")
			get_tree().quit(1)
			return
		var cr := CityRunner.new()
		cr.name = "CityRunner"
		cr.game = self
		cr.mode = city_perf.mode
		cr.soak_minutes = city_perf.get("minutes", 20.0)
		add_child(cr)
		overlay.visible = true
	elif "--perf-route" in args:
		var runner := RouteRunner.new()
		runner.name = "RouteRunner"
		runner.game = self
		add_child(runner)
		overlay.visible = true
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Three practice dummies on the pavement ahead of the spawn, facing it.
func _place_targets(actors: Node, spawn: Marker3D) -> void:
	var basis := Basis(Vector3.UP, spawn.global_rotation.y)
	for off: Vector3 in RANGE_TARGETS:
		var d := TargetDummy.new()
		d.name = "Target%d" % targets.size()
		actors.add_child(d)
		# forward is -z in the spawn's frame; offsets are (along, 0, side)
		var p := spawn.global_position + basis * Vector3(off.z, 0, -off.x)
		d.global_position = Vector3(p.x, spawn.global_position.y - 0.1, p.z)
		d.rotation.y = spawn.global_rotation.y
		targets.append(d)

func _on_possessed(pawn: Node) -> void:
	terrain.collision_target = pawn   # dynamic terrain collision follows whatever the player controls
	if streamer != null:
		streamer.focus = pawn as Node3D   # and so does cell streaming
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

func _controlled_speed() -> float:
	if controller.pawn is VehiclePawn:
		return (controller.pawn as VehiclePawn).linear_velocity.length()
	return player.velocity.length()
