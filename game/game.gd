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
## The parkour course behind the city spawn: its origin in the spawn's frame (x across, z behind).
const COURSE_AT := Vector3(10, 0, 26)   # south of the road that leaves the city to the west
## Props to pick up and throw near the spawn (along, side, kind) in the spawn's frame, like the targets.
const PROPS := [[6, -3, 0], [6.8, -3.4, 0], [7.4, -2.6, 1], [8.4, -3.2, 1], [9.2, -2.8, 2], [6.4, -2.2, 2]]
const RANGE_TARGETS := [Vector3(14, 0, 6), Vector3(20, 0, 7), Vector3(28, 0, 5)]
const WORLDS := {
	"city": "res://world/city/city_core.tscn",
	"m1": "res://world/m1/m1_greybox.tscn",
}
const HINT_SHORT := "F1  all controls      M  journal      K  map      E  talk, use, begin      I  what now?      P  phone      Esc  menu"
const HINTS := {
	"city": "City: WASD move, Shift sprint, C jump (vault and climb at obstacles: parkour course across the street), arrows or mouse/touchpad look, F3 stats, Esc menu\nFight (The Witcher 3 layout): left click (or Ctrl) fast attack, Shift + left click (or X, mouse thumb 2) strong attack, middle click block, Space (or Alt, mouse thumb 1) dodge and roll, Z crouch, T taunt, J spawn enemies, E pick up a crate/barrel/tyre then attack to throw it\nWeapons: 1 fists, 2 sword and shield, 3 thunder hammer, 4 bow, 5 bombs, mouse wheel to switch, hold right click (or R) to aim\nPowers: Q casts the selected power at the nearest enemy ahead (any weapon); with bare hands, hold right click to aim and left click fires; hold Tab for the radial menu (time slows, point and let go) or G / wheel while aiming to pick: fireball, laser eyes, energy blast, telekinesis (keep aiming to hold him up, click again to throw), shockwave, magic shield\nRift Eye: hold Caps Lock (time slows), right click selects the enemy, person or prop under the crosshair, left click swaps places with it; V blinks ahead (they spend the purple rift bar, which refills)\nOne punch: when the rage bar is full, U unleashes one punch that hits everything around you\nFocus: landing hits and dodging at the last moment fill the focus bar; Y when it is full starts Ultra Instinct (about 20 s): attacks on you are dodged on their own and attacking right after a dodge counters\nFlight: H (or jump again in the air) takes off; WASD flies where the camera looks, C rises, Z sinks, Shift boosts; H drops you into a hero landing (it knocks enemies back), or just fly into the ground\nStory: walk to the gold marker and press E to begin; M opens the journal (the story, your jobs, money, training); Backspace skips talk; P calls somebody\nPeople: E talks to anybody (answers: 1-7, mouse or arrows and E); L shows who you know and how close you are; a partner walks, drives and fights beside you\nCountry: K opens the map (click sets a marker); in the water WASD swims, Shift faster, Z dives, C climbs out; buses go out of the city\nCar: F enter/exit (W/S drive, A/D steer, Space handbrake, V camera reset)",
	"m1": "M1: WASD move, Shift sprint, C jump, F enter/exit car (W/S drive, A/D steer, Space handbrake, V camera reset), Esc frees mouse",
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
var quick_menu: QuickMenu
var hit_feel: HitFeel
var music: MusicPlayer
var population: PopulationManager
var car_park: CarPark
var traffic: Traffic
var land_traffic: LandTraffic
var country: Countryside
var map: WorldMap
var minimap: Minimap
var romance: Romance
var story: Story
var menu: GameMenu
var targets: Array[TargetDummy] = []
var course: ParkourCourse
var enemies: Array[CharacterPawn] = []
var _spawn: Marker3D
var _respawn_left := -1.0

const ENEMY_WAVE := [EnemyController.Kind.BRAWLER, EnemyController.Kind.BRAWLER, EnemyController.Kind.ARCHER]
const MAX_ENEMIES := 6
const RESPAWN_DELAY := 4.0   ## s after he dies before he gets up at the spawn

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
		hint.text = HINT_SHORT if world_name == "city" else HINTS.get(world_name, "")

	var actors := world.get_node("Actors")
	var spawn: Marker3D = world.get_node("Markers/PlayerSpawn")
	if streamer != null:
		# Load the cells around the spawn now, so the first frame isn't an empty city.
		streamer.focus = spawn
		var primed := streamer.prime()
		print("world=%s cells=%d primed=%d hlods=%d" % [world_name, streamer.available_cells().size(), primed, streamer.get_node("HLOD").get_child_count()])
	_spawn = spawn
	player = CHARACTER.instantiate()
	player.add_to_group(&"player")
	actors.add_child(player)
	player.faction = &"player"
	player.teleport(spawn.global_position, spawn.global_rotation.y)
	if player.health != null:
		player.health.died.connect(func(_e: DamageEvent) -> void: _respawn_left = RESPAWN_DELAY)

	var car_spawn: Marker3D = world.get_node("Markers/CarSpawn")
	car = CarModel.make(&"sedan")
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
	quick_menu = QuickMenu.new()
	quick_menu.name = "QuickMenu"
	quick_menu.controller = controller
	add_child(quick_menu)
	if streamer != null:   # the city crowd, traffic noise and ambience (city world only)
		population = PopulationManager.new()
		population.name = "Population"
		population.player = player
		population.streamer = streamer
		population.actors = world.get_node("Actors")
		population.camera = rig.camera if rig != null else null
		population.max_peds = int(Settings.get_value("people"))
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--peds="):
				population.max_peds = int(a.substr(7))
		add_child(population)
		car_park = CarPark.new()
		car_park.name = "CarPark"
		car_park.actors = actors
		car_park.streamer = streamer
		car_park.camera = population.camera
		car_park.own = [car]
		car_park.focus = func() -> Node3D: return controller.pawn as Node3D
		add_child(car_park)
		_start_traffic(actors)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smoke="):
			_smoke(float(a.trim_prefix("--smoke=")))
		elif a.begins_with("--monkey="):   # a robot that presses everything (tools/dev/monkey.gd)
			var robot := (load("res://tools/dev/monkey.gd") as GDScript).new() as Node
			robot.name = "Monkey"
			add_child(robot)
	music = MusicPlayer.new()
	music.name = "Music"
	music.target = player
	add_child(music)
	if population != null:
		romance = Romance.new()
		romance.name = "Romance"
		romance.player = player
		romance.population = population
		romance.controller = controller
		romance.rig = rig
		romance.music = music
		romance.ambush = spawn_enemies
		if DisplayServer.get_name() != "headless" and get_tree().current_scene == self:   # not in tests
			romance.save_path = "user://relationships.json"   # until the real save (M5)
		add_child(romance)
		romance.talk_started.connect(func(_id: StringName) -> void: _show_hud(false))
		romance.talk_ended.connect(func(_id: StringName) -> void: _show_hud(true))
		if not perf_run():
			_start_story()
	hit_feel = HitFeel.new()
	hit_feel.name = "HitFeel"
	hit_feel.rig = rig
	hit_feel.hud = hud
	add_child(hit_feel)
	hit_feel.bind(player.weapons)
	player.ultimate.struck.connect(func() -> void:
		rig.add_trauma(1.0)
		hit_feel.hit_stop(0.3))
	if world_name == "city":
		_place_targets(actors, spawn)
		_place_props(actors, spawn)
		course = ParkourCourse.new()
		course.name = "ParkourCourse"
		world.add_child(course)
		var b := Basis(Vector3.UP, spawn.global_rotation.y)
		course.global_transform = Transform3D(b, Vector3(spawn.global_position.x, 0.0, spawn.global_position.z) + b * COURSE_AT)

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
			push_error("--perf-route=core or land / --perf-soak need the city world")
			get_tree().quit(1)
			return
		var land: bool = city_perf.mode == CityRunner.Mode.LAND
		var cr: CityRunner = LandRunner.new() if land else CityRunner.new()
		cr.name = "CityRunner"
		cr.game = self
		cr.mode = CityRunner.Mode.ROUTE if land else city_perf.mode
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
	Settings.apply()
	_picture()
	if streamer != null and not perf_run():
		_open_menu()

## A perf route drives by itself: nothing may get in its way.
static func perf_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-"):
			return true
	return false

## Cars that drive, and the lights they stop at.
func _start_traffic(actors: Node3D) -> void:
	var lights := Signals.new()
	lights.name = "Signals"
	lights.focus = car_park.focus
	add_child(lights)
	traffic = Traffic.new()
	traffic.name = "Traffic"
	for k: String in ["streamer", "camera", "focus"]:
		traffic.set(k, car_park.get(k))
	traffic.actors = actors
	traffic.population = population
	traffic.car_park = car_park
	traffic.ring = not perf_run()
	traffic.max_cars = int(Settings.get_value("cars"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--traffic="):
			traffic.max_cars = int(a.substr(10))
	add_child(traffic)
	country = Countryside.new()
	country.name = "Countryside"
	country.controller = controller
	country.player = player
	country.streamer = streamer
	country.terrain = terrain
	world.add_child(country)
	country.greenery.density = float(Settings.get_value("grass"))
	if perf_run():
		return
	land_traffic = LandTraffic.new()
	land_traffic.name = "LandTraffic"
	for k: String in ["streamer", "camera", "focus", "actors", "population", "car_park", "max_cars"]:
		land_traffic.set(k, traffic.get(k))
	land_traffic.max_cars = ceili(traffic.max_cars * 0.7)
	land_traffic.city = traffic
	add_child(land_traffic)

func _start_story() -> void:
	story = Story.new()
	story.name = "Story"
	for k: String in ["player", "population", "controller", "romance", "rig", "music", "world"]:
		story.set(k, get(k))
	if not romance.save_path.is_empty():
		story.save_path = "user://story.json"
		story.auto = true
		story.on_hold = _wants_menu()
	add_child(story)
	country.say = story.romance.ui.note
	story.hunt.car_park = car_park
	story.hunt.ground = country.ground
	story.pastimes.more.append(country.wildlife.offers)
	story.pastimes.outdoors.country = country
	story.pastimes.outdoors.actors = world.get_node("Actors")
	story.pastimes.more.append(story.pastimes.outdoors.offers)
	story.pastimes.more.append(story.own_life.garage.offers)
	country.wildlife.killed = func(a: Animal, who: Node) -> void:
		if who == player and a.spec.tame:
			story.profile.feel(-3.0)
	map = WorldMap.new()
	map.name = "WorldMap"
	map.game = self
	map.guide = RouteGuide.new()
	map.guide.name = "RouteGuide"
	map.guide.game = self
	map.add_child(map.guide)
	add_child(map)
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.game = self
	minimap.guide = map.guide
	hud.add_child(minimap)   # steps aside with the bars

## The title screen comes first when somebody plays (not in tests, perf and smoke runs).
func _wants_menu() -> bool:
	if DisplayServer.get_name() == "headless" or get_tree().current_scene != self or perf_run():
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smoke=") or a == "--no-menu":
			return false
	return true

func _open_menu() -> void:
	menu = GameMenu.new()
	menu.name = "GameMenu"
	menu.game = self
	menu.story = story
	add_child(menu)
	if _wants_menu():
		menu.title()

## What the menu changed.
var _trying := false

func apply_settings() -> void:
	if population != null:
		population.max_peds = int(Settings.get_value("people"))
	if traffic != null:
		traffic.max_cars = int(Settings.get_value("cars"))
		land_traffic.max_cars = ceili(traffic.max_cars * 0.7)
	if country != null:
		country.greenery.density = float(Settings.get_value("grass"))
	_picture()

func _picture() -> void:
	if story != null and story.daylight != null:
		Graphics.apply(get_viewport(), story.daylight.env, story.daylight.sun)
	if Graphics.rich() and not _trying:
		_trying = true
		get_tree().create_timer(Graphics.SURE).timeout.connect(Graphics.keep)

var _parts := true

func show_hud_parts(on: bool) -> void:
	_parts = on
	_show_hud(on)
	if story != null:
		story.hud.visible = on
		story.romance.ui.visible = on

## Bars, crosshair and key help step aside for a conversation.
func _show_hud(on: bool) -> void:
	hud.visible = on
	var hint := get_node_or_null("UI/Label") as Label
	if hint != null:
		hint.visible = on and (hint.text != HINT_SHORT or story == null or not story.runner.active())

## `--smoke=SECS`: runs the game that long and quits cleanly (CI, the leak check).
func _smoke(secs: float) -> void:
	await get_tree().create_timer(secs).timeout
	quit_clean()

## Quits after silencing everything: a sound still playing when the engine shuts down leaks.
func quit_clean(code := 0) -> void:
	set_process(false)
	if music != null:
		music.process_mode = Node.PROCESS_MODE_DISABLED
	if population != null:
		population.process_mode = Node.PROCESS_MODE_DISABLED
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for p in get_tree().root.find_children("*", kind, true, false):
			p.process_mode = Node.PROCESS_MODE_DISABLED
			p.get_parent().process_mode = Node.PROCESS_MODE_DISABLED   # its owner would start it again
			p.stop()
	await get_tree().create_timer(0.15, true, false, true).timeout   # the audio thread lets go
	get_tree().quit(code)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F1 and world_name == "city":
		var hint := get_node_or_null("UI/Label") as Label
		if hint != null:
			hint.text = HINTS.city if hint.text == HINT_SHORT else HINT_SHORT

func _process(delta: float) -> void:
	if story != null:
		_show_hud(_parts and not (story.stage.playing or romance.talking != &"" or not story.hud.journal.is_empty()))
	if Input.is_action_just_pressed("spawn_enemies") and not player.ordinary and not InputContexts.is_active(InputContexts.Context.MENU):
		spawn_enemies()
	if _respawn_left >= 0.0:
		_respawn_left -= delta
		if _respawn_left < 0.0:
			respawn_player()

## A wave of Shades (two brawlers and an archer) 12-16 m from the player, out in the open where
## possible; at most MAX_ENEMIES alive. Returns the new ones.
func spawn_enemies() -> Array[CharacterPawn]:
	enemies = enemies.filter(func(e: CharacterPawn) -> bool: return is_instance_valid(e))
	var alive := enemies.filter(func(e: CharacterPawn) -> bool: return e.health != null and not e.health.dead).size()
	var out: Array[CharacterPawn] = []
	var actors := world.get_node("Actors")
	var centre := player.global_position
	var base := rig.yaw if rig != null else 0.0
	for i in ENEMY_WAVE.size():
		if alive + out.size() >= MAX_ENEMIES:
			break
		var ang := base + PI + (float(i) - 1.0) * 0.7   # in front of the camera
		var at := _open_spot(centre, ang)
		out.append(Shades.spawn(actors, ENEMY_WAVE[i], at, ang))
	enemies.append_array(out)
	return out

## A floor point 12-16 m from `centre` along `ang` (the first one with nothing in the way), on
## the ground.
func _open_spot(centre: Vector3, ang: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var dir := Vector3(-sin(ang), 0, -cos(ang))
	for tries in 6:
		var a := ang + (tries % 2 * 2 - 1) * tries * 0.35
		dir = Vector3(-sin(a), 0, -cos(a))
		var dist := 14.0 - tries * 0.6
		var eye := centre + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * dist, Layers.WORLD_STATIC | Layers.VEHICLE)
		if space.intersect_ray(q).is_empty():
			var top := centre + dir * dist + Vector3.UP * 4.0
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 10.0, Layers.WORLD_STATIC | Layers.TERRAIN))
			return (down.position as Vector3) + Vector3.UP * 0.05 if not down.is_empty() else centre + dir * dist
	return centre + dir * 6.0

## He gets up at the spawn with full health and empty rage.
func respawn_player() -> void:
	_respawn_left = -1.0
	if player.health != null:
		player.health.reset()
	if player.rage != null:
		player.rage.reset()
	if player.focus != null:
		player.focus.reset()
	if player.rift != null:
		player.rift.reset()
	if story == null:
		player.teleport(_spawn.global_position, _spawn.global_rotation.y)
	elif story.runner.active():
		story.on_respawn()
	else:   # the camera leaves him, and finds him again at the start
		story.stage.fly(_spawn.global_position, _spawn.global_rotation.y, story.on_respawn)

## Crates, barrels and tyres beside the spawn to pick up (E) and throw.
func _place_props(actors: Node, spawn: Marker3D) -> void:
	var basis := Basis(Vector3.UP, spawn.global_rotation.y)
	for row: Array in PROPS:
		var p := ThrowableProp.new()
		p.kind = row[2]
		var at := spawn.global_position + basis * Vector3(row[1], 0, -row[0])
		p.position = Vector3(at.x, 0.6, at.z)
		actors.add_child(p)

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
	if rig.is_inside_tree() and rig.target != null:
		rig.glide(0.7)   # in and out of the car in one move
	rig.set_target(pawn)
	if pawn is VehiclePawn:
		rig.set_behaviour(rig.behaviour_named("VehicleChase"))
		var v := pawn as VehiclePawn
		if not v.camera_reset_requested.is_connected(_on_camera_reset):
			v.camera_reset_requested.connect(_on_camera_reset)
			v.ran_over.connect(func(_who: Node, speed: float) -> void: rig.add_trauma(clampf(speed * 0.025, 0.1, 0.5)))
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
