class_name PopulationManager
extends Node
## The city crowd (M3, DECISIONS §3.8 raised to about 40 by the user): pedestrians spawned on the
## sidewalks of the loaded cells, out of sight, kept within DESPAWN of the player. The nearest FULL
## think fast; the rest think at a low rate. A pedestrian the player hurts becomes an enemy
## (EnemyController); neighbours flee. Also the crowd and city ambience, louder where it is busier.

const CHARACTER := preload("res://actors/character/character.tscn")
const DEFAULT_MOVEMENT := preload("res://actors/character/default_movement.tres")
const SPAWN_MIN := 35.0
const SPAWN_MAX := 130.0
const DESPAWN := 150.0
const FLOOR_SIZE := 1536.0         # the flat city core
const FLOOR_DROP := 0.03           # m under the ground, so nobody near the player touches it
const FULL := 8
const BODY_TIME := 8.0
const ALARM_RADIUS := 18.0
const PER_TICK := 2
const SPOT_SHARE := 0.6
const SPOT_RANGE := 90.0
const KEEPER := 45.0              ## m, by so much sooner a shopkeeper comes than anybody else

@export var max_peds := 40            ## adjustable: --peds=N on the command line
var share := 1.0                       ## of them: fewer at night and in the rain (Story)
var empty := false: set = _set_empty   ## nobody about (the other side of a crack)
var player: Node3D
var streamer: WorldStreamer
var actors: Node
var camera: Camera3D
var peds: Array[CharacterPawn] = []
var hostile := 0                       ## pedestrians turned enemy so far
var _data := {}                        ## cell -> PackedVector3Array of sidewalk points
var _tick := 0.0
var _at_spot := {}                     ## spot index -> who holds it
var _free_at := {}                     ## spot index -> when it may be taken again
var _age := 0.0
var _crowd: AudioStreamPlayer
var _city: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

var _kept := 0   # places in the crowd kept free for the venues nearby

func _ready() -> void:
	_rng.randomize()
	PedCast.preload_all()
	_city = _ambient("city_loop", -14.0)
	_crowd = _ambient("crowd_loop", -40.0)
	if streamer != null:
		_lay_floor()

func _exit_tree() -> void:
	PedCast.collect(true)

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

## The terrain is only solid near the player (Terrain3D's dynamic collision), but people are about
## up to DESPAWN away: a floor a hair under the flat city keeps the far ones from falling out of it.
func _lay_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "FarFloor"
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(FLOOR_SIZE, 1.0, FLOOR_SIZE)
	cs.shape = box
	cs.position.y = -0.5 - FLOOR_DROP
	body.add_child(cs)
	add_child(body)

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or player == null:
		return
	_tick = 0.4
	PedCast.collect()
	_prune()
	_tier()
	if not empty:
		_fill_spots()
		_spawn()
	_ambience()

func _set_empty(on: bool) -> void:
	if on == empty:
		return
	empty = on
	if on:
		for p in peds:
			if is_instance_valid(p) and not _hostile(p) and p.get_node_or_null(^"Brain") is PedController and not p.has_meta(&"story"):
				p.queue_free()
		peds = peds.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not (p as Node).is_queued_for_deletion())
		_at_spot.clear()
	else:
		_age = 0.0   # the city was alive before he came back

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

## Sends people to the venues' spots near the player: the nearest first, out of sight, except in
## the first moments of the game (the city was alive before he came). At most SPOT_SHARE of the
## crowd, so the streets stay busy too.
func _fill_spots() -> void:
	if streamer == null:
		return
	_seek_shelter()
	_age += 0.4
	var here := player.global_position
	var used := 0
	for k: int in _at_spot.keys():
		var p: CharacterPawn = _at_spot[k] if is_instance_valid(_at_spot[k]) else null
		if p != null and p in peds and not (p.get_node_or_null("Brain") is PedController and (p.get_node("Brain") as PedController).spot.is_empty()):
			used += 1
			continue
		if p == null or p.global_position.distance_to(here) > SPAWN_MIN:   # gone or left for good: someone takes over later
			_free_at[k] = _age + 40.0
			_at_spot.erase(k)
	var open: Array = []
	var i := -1
	for v in CityLots.everywhere():
		if v.origin.distance_to(here) > SPOT_RANGE + 60.0:
			i += v.spots.size()
			continue
		for s in v.spots:
			i += 1
			var d := (s.pos as Vector3).distance_to(here)
			if d < SPOT_RANGE and not _at_spot.has(i) and _age >= float(_free_at.get(i, 0.0)) and not (Weather.rain_now > 0.25 and not sheltered(s.pos)) and streamer.is_active(WorldGrid.cell_of(s.pos)):
				var keeps: bool = s.get("keeper", false)   # behind a counter: a shop he walks into isn't empty
				if _age <= 4.0 or (d >= (5.0 if keeps else 14.0) and not _seen(s.pos)) or keeps and (d > 30.0 or d > 5.0 and _behind_walls(s.pos)):
					open.append([d - (KEEPER if keeps else 0.0), i, s])
	var quota := int(room_for() * SPOT_SHARE) - used
	_kept = clampi(open.size(), 0, maxi(quota, 0))   # the street leaves them these places
	if open.is_empty():
		return
	var room := mini(quota, room_for() - peds.size())
	if room <= 0:
		if quota <= 0:
			_release_far_spot()
		else:
			_release_far_walker()
		return
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var made := 0
	for row: Array in open:
		if made >= mini(room, 6 if _age < 4.0 else PER_TICK):
			break
		var s: Dictionary = row[2]
		var id := PedCast.pick_from(s.who, _taken(), _rng) if s.has("who") else PedCast.pick(s.role, _taken(), _rng)
		if _age > 4.0 and not PedCast.ready_now(id):
			continue
		var e := spawn_person(id, s.pos, s.yaw)
		(e.get_node("Brain") as PedController).start_task(s)
		_at_spot[row[1]] = e
		made += 1

func room_for() -> int:
	return roundi(max_peds * share)

## Is there a roof over p?
func sheltered(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.9, p + Vector3.UP * 40.0, Layers.WORLD_STATIC)
	return not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Whoever sits or trains out in the rain gets up and goes.
func _seek_shelter() -> void:
	if Weather.rain_now < 0.25:
		return
	for k: int in _at_spot:
		var p: CharacterPawn = _at_spot[k] if is_instance_valid(_at_spot[k]) else null
		var b := p.get_node_or_null(^"Brain") as PedController if p != null else null
		if b != null and b.state == PedController.State.TASK and not b.spot.is_empty() and not b.spot.get("keeper", false) and not p.has_meta(&"story") and not sheltered(b.spot.pos):
			b.leave_spot()
			return   # one after the other

## Every place is taken: the one furthest away (out of sight, well behind the player) goes, so the
## venue he walks up to fills (at the next look).
func _release_far_spot() -> void:
	var far := 60.0
	var key := -1
	for k: int in _at_spot:
		var p: CharacterPawn = _at_spot[k] if is_instance_valid(_at_spot[k]) else null
		if p == null:
			continue
		var d := p.global_position.distance_to(player.global_position)
		if d > far and not _seen(p.global_position):
			far = d
			key = k
	if key < 0:
		return
	var gone: CharacterPawn = _at_spot[key]
	_at_spot.erase(key)
	_free_at[key] = _age + 10.0
	peds.erase(gone)
	gone.queue_free()

## The crowd is full of passers-by: the furthest one out of sight goes, so a venue can fill.
func _release_far_walker() -> void:
	var far := 60.0
	var gone: CharacterPawn = null
	for p in peds:
		if not is_instance_valid(p) or _hostile(p) or p.health.dead or not p.get_node_or_null("Brain") is PedController:
			continue
		var d := p.global_position.distance_to(player.global_position)
		if d > far and (p.get_node("Brain") as PedController).spot.is_empty() and not _seen(p.global_position):
			far = d
			gone = p
	if gone != null:
		peds.erase(gone)
		gone.queue_free()

func _spawn() -> void:
	var n := peds.size() + _kept
	if n >= room_for():
		if n > room_for() + 2:   # it began to rain, or it got late: they go home, unseen
			_release_far_walker()
		return
	if streamer == null:
		return
	var made := 0
	for tries in 30:
		if made >= PER_TICK or n + made >= room_for():
			break
		var at := Sidewalks.random_spot(player.global_position, SPAWN_MIN, SPAWN_MAX, _rng)
		if at.is_empty() or _seen(at.pos) or not streamer.is_active(WorldGrid.cell_of(at.pos)):
			continue   # only cells with ground collision: others would drop people into the void
		made += _spawn_group(at, room_for() - n - made)

## People come as they do in a street: mostly alone, some in pairs walking together, some
## standing in a small group talking. Returns how many were made.
func _spawn_group(at: Dictionary, room: int) -> int:
	var along := (Sidewalks.pos(at.b) - Sidewalks.pos(at.a)).normalized()
	var kind := _rng.randf()
	if room >= 2 and kind < 0.16:
		var size := mini(room, 2 if _rng.randf() < 0.65 else 3)
		var across := along.cross(Vector3.UP)
		var c := PedChat.new((at.pos as Vector3) + across * (1.2 if _rng.randf() < 0.5 else -0.4), _rng.randf_range(30.0, 120.0))
		var turn := _rng.randf() * TAU
		for i in size:
			var where := c.place(i, size, turn)
			var to := c.centre - where
			var p := spawn_at(where, &"", atan2(-to.x, -to.z))
			(p.get_node("Brain") as PedController).start_chat(c)
		return size
	var flip := _rng.randf() < 0.5
	var a: Vector4i = at.b if flip else at.a
	var b: Vector4i = at.a if flip else at.b
	var dir := -along if flip else along
	var right := dir.cross(Vector3.UP)
	var lead := spawn_at((at.pos as Vector3) + right * 0.8, &"", atan2(-dir.x, -dir.z))
	var brain := lead.get_node("Brain") as PedController
	brain.start_walk(a, b)
	if room >= 2 and kind < 0.36:
		brain.habit = 5   # an easy stroll, hands free, so the friend can keep up and talk
		brain.start_walk(a, b)
		var f := spawn_at((at.pos as Vector3) - right * 0.1, &"", atan2(-dir.x, -dir.z))
		(f.get_node("Brain") as PedController).walk_with(brain)
		return 2
	return 1

## True if `p` is on screen close enough that a pedestrian popping in would be noticed.
func _seen(p: Vector3) -> bool:
	if camera == null or not camera.is_inside_tree():
		return false
	var to := p - camera.global_position
	if to.length() > 70.0:
		return false
	return (-camera.global_basis.z).dot(to.normalized()) > 0.2

## A wall is between the camera and p.
func _behind_walls(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, p + Vector3.UP * 1.5, Layers.WORLD_STATIC)
	return not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## How many of each person are about (id -> count).
func _taken() -> Dictionary:
	var out := {}
	for p in peds:
		if is_instance_valid(p):
			var id: String = p.get_meta(&"person", "")
			out[id] = int(out.get(id, 0)) + 1
	return out

## One person standing at `at`: `role` from PedCast ("" = whoever is in the street).
func spawn_at(at: Vector3, role: StringName = &"", yaw := INF) -> CharacterPawn:
	return spawn_person(PedCast.pick(role, _taken(), _rng), at, yaw)

func spawn_person(id: String, at: Vector3, yaw := INF) -> CharacterPawn:
	var e: CharacterPawn = CHARACTER.instantiate()
	e.name = "Ped%d" % (Time.get_ticks_usec() % 100000)
	e.set_meta(&"person", id)
	var model := PedCast.model(id)
	e.set_meta(&"female", model.female)
	model.dress(e)
	actors.add_child(e)
	e.teleport(at + Vector3.UP * 0.1, _rng.randf() * TAU if yaw == INF else yaw)
	var a := PedAnimator.new()
	a.name = "PedAnimator"
	e.add_child(a)
	a.setup(e, model)
	var b := PedController.new()
	b.name = "Brain"
	b.anim = a
	b.network = streamer != null and maxf(absf(at.x), absf(at.z)) < Land.EDGE   # further out there are no pavements
	e.add_child(b)
	b.possess(e)
	if e.health != null:
		e.health.damaged.connect(func(ev: DamageEvent, _d: float) -> void: _on_hurt(e, ev))
		e.health.died.connect(func(_ev: DamageEvent) -> void:
			Shades.gone_in(e, BODY_TIME))
	peds.append(e)
	return e

func _on_hurt(ped: CharacterPawn, ev: DamageEvent) -> void:
	if not is_instance_valid(ped) or ped.health.dead and not ped.has_node("Brain"):
		return
	wake(ped)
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

## The full character takes over from the light bystander animation (hits, deaths, fighting).
func wake(ped: CharacterPawn) -> void:
	var a := ped.get_node_or_null("PedAnimator") as PedAnimator
	if a != null:
		a.wake()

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
	ped.motor.def = DEFAULT_MOVEMENT
	c.possess(ped)
	hostile += 1
	var a := ped.get_node_or_null("PedAnimator") as PedAnimator
	Sfx.play(ped, "ped_scream" if a != null and a.female else "ped_yell", ped.global_position + Vector3.UP * 1.5, 0.0, 0.1)

func _ambience() -> void:
	var near := 0
	for p in peds:
		if is_instance_valid(p) and p.global_position.distance_to(player.global_position) < 40.0:
			near += 1
	var want := lerpf(-40.0, -9.0, clampf(near / 14.0, 0.0, 1.0))
	_crowd.volume_db = lerpf(_crowd.volume_db, want, 0.3)
