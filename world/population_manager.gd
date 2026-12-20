class_name PopulationManager
extends Node
## The city crowd (M3, DECISIONS §3.8 raised to about 40 by the user): pedestrians spawned on the
## sidewalks of the loaded cells, out of sight, kept within DESPAWN of the player. The nearest FULL
## think fast; the rest think at a low rate. A pedestrian the player hurts becomes an enemy
## (EnemyController); neighbours flee. Also the crowd and city ambience, louder where it is busier.

const CHARACTER := preload("res://actors/character/character.tscn")
const SPAWN_MIN := 35.0
const SPAWN_MAX := 130.0
const DESPAWN := 150.0
const FULL := 8
const BODY_TIME := 8.0
const ALARM_RADIUS := 18.0
const PER_TICK := 2

@export var max_peds := 40            ## adjustable: --peds=N on the command line
var player: Node3D
var streamer: WorldStreamer
var actors: Node
var camera: Camera3D
var peds: Array[CharacterPawn] = []
var hostile := 0                       ## pedestrians turned enemy so far
var _data := {}                        ## cell -> PackedVector3Array of sidewalk points
var _tick := 0.0
var _crowd: AudioStreamPlayer
var _city: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_city = _ambient("city_loop", -14.0)
	_crowd = _ambient("crowd_loop", -40.0)

func _ambient(name: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = VehicleAudio.looped(name)
	p.volume_db = db
	add_child(p)
	if p.stream != null:
		p.play()
	return p

## Sidewalk points (world space) of every loaded cell.
func points() -> PackedVector3Array:
	var out := PackedVector3Array()
	if streamer == null:
		return out
	for c: Vector2i in streamer.loaded_cells():
		if not streamer.is_active(c):   # only cells with ground collision: others would drop pedestrians into the void
			continue
		if not _data.has(c):
			var path := "res://world/cells/%d_%d/cell_data.tres" % [c.x, c.y]
			var d := load(path) as CellData if ResourceLoader.exists(path) else null
			_data[c] = d.walk_spawns if d != null else PackedVector3Array()
		out.append_array(_data[c])
	return out

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or player == null:
		return
	_tick = 0.4
	_prune()
	_tier()
	_spawn()
	_ambience()

func _prune() -> void:
	var keep: Array[CharacterPawn] = []
	for p in peds:
		if not is_instance_valid(p):
			continue
		if p.global_position.y < -4.0 or (p.global_position.distance_to(player.global_position) > DESPAWN and not _hostile(p)):
			p.queue_free()
			continue
		keep.append(p)
	peds = keep

func _hostile(p: CharacterPawn) -> bool:
	return p.is_in_group(&"enemies")

func _tier() -> void:
	var live: Array = peds.filter(func(p: CharacterPawn) -> bool: return p.get_node_or_null("Brain") is PedController)
	live.sort_custom(func(a: CharacterPawn, b: CharacterPawn) -> bool:
		return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	for i in live.size():
		((live[i] as CharacterPawn).get_node("Brain") as PedController).full = i < FULL

func _spawn() -> void:
	var n := peds.size()
	if n >= max_peds:
		return
	var pts := points()
	if pts.is_empty():
		return
	var made := 0
	for tries in 40:
		if made >= PER_TICK or n + made >= max_peds:
			break
		var p := sample(pts)
		var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		if d < SPAWN_MIN or d > SPAWN_MAX or _seen(p):
			continue
		spawn_at(p)
		made += 1

## A random point ON a sidewalk: the spawn points are 64 m apart along each line, so pick one and
## slide it toward a neighbour on the same line (same x or same z).
func sample(pts: PackedVector3Array) -> Vector3:
	var a := pts[_rng.randi() % pts.size()]
	for k in 8:
		var b := pts[_rng.randi() % pts.size()]
		var same_x := absf(a.x - b.x) < 1.5 and absf(a.z - b.z) < 80.0
		var same_z := absf(a.z - b.z) < 1.5 and absf(a.x - b.x) < 80.0
		if (same_x or same_z) and a != b:
			return a.lerp(b, _rng.randf())
	return a

## True if `p` is on screen close enough that a pedestrian popping in would be noticed.
func _seen(p: Vector3) -> bool:
	if camera == null or not camera.is_inside_tree():
		return false
	var to := p - camera.global_position
	if to.length() > 70.0:
		return false
	return (-camera.global_basis.z).dot(to.normalized()) > 0.2

func spawn_at(at: Vector3) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	e.name = "Ped%d" % (Time.get_ticks_usec() % 100000)
	actors.add_child(e)
	e.teleport(at + Vector3.UP * 0.3, _rng.randf() * TAU)
	PedLook.apply(e, _rng)
	var b := PedController.new()
	b.name = "Brain"
	b.points = points
	e.add_child(b)
	b.possess(e)
	if e.health != null:
		e.health.damaged.connect(func(ev: DamageEvent, _d: float) -> void: _on_hurt(e, ev))
		e.health.died.connect(func(_ev: DamageEvent) -> void:
			get_tree().create_timer(BODY_TIME).timeout.connect(func() -> void:
				if is_instance_valid(e):
					e.queue_free()))
	peds.append(e)
	return e

func _on_hurt(ped: CharacterPawn, ev: DamageEvent) -> void:
	if not is_instance_valid(ped) or ped.health.dead and not ped.has_node("Brain"):
		return
	var by := ev.source as Node3D
	if by != null and by.is_in_group(&"player"):
		make_hostile(ped)
	# everyone nearby runs from the trouble
	for o in peds:
		if o == ped or not is_instance_valid(o):
			continue
		var b := o.get_node_or_null("Brain") as PedController
		if b != null and o.global_position.distance_to(ped.global_position) < ALARM_RADIUS:
			b.scare(ped.global_position)

## The player hurt this pedestrian: it stops being a bystander and fights.
func make_hostile(ped: CharacterPawn) -> void:
	var old := ped.get_node_or_null("Brain")
	if not old is PedController:
		return
	old.name = "OldBrain"
	old.queue_free()
	ped.remove_from_group(&"peds")
	ped.controller = null
	var c := EnemyController.new()
	c.name = "Brain"
	c.kind = EnemyController.Kind.BRAWLER
	ped.add_child(c)
	c.possess(ped)
	hostile += 1
	Sfx.play(ped, "ped_yell", ped.global_position + Vector3.UP * 1.5, 0.0, 0.1)

func _ambience() -> void:
	var near := 0
	for p in peds:
		if is_instance_valid(p) and p.global_position.distance_to(player.global_position) < 40.0:
			near += 1
	var want := lerpf(-40.0, -9.0, clampf(near / 14.0, 0.0, 1.0))
	_crowd.volume_db = lerpf(_crowd.volume_db, want, 0.3)
