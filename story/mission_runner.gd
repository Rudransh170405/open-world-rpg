class_name MissionRunner
extends Node
## Plays one mission (StoryBook): step after step, each at its place. It leads him there, puts the
## enemies, clues, cracks and people into the world, watches whether the step is done or failed,
## and takes everything away again. A failed step starts over where he began it.

signal finished(mission: Dictionary)
signal step_started(index: int)

const NEAR := 7.0
const FIGHT_NEAR := 40.0
const PRESS := 0.17                ## the timing ring: how far off still counts
const RING_TIME := 1.35

var player: CharacterPawn
var population: PopulationManager
var controller: PlayerController
var romance: Romance
var stage: Stage
var hud: StoryHud
var profile: Profile
var daylight: Daylight
var mission := {}
var index := -1
var phase := &""                   ## travel, play, scene, failed
var claims_e := false              ## E belongs to the step now
var foes: Array[CharacterPawn] = []
var actors := {}                   ## NAME -> pawn, people of the story in the world
var prompt := ""

var _step := {}
var _own: Array[Node] = []         ## everything this step put into the world
var _leavers: Array = []            ## [pawn, s]: people of the last scene on their way home
var _expected := false              ## the people of the scene ahead are there already
var _guests := {}                  ## the women of Romance taken along: NAME -> where she stood
var _checkpoint := Vector3.ZERO
var _t := 0.0
var _count := 0
var _misses := 0
var _waves: PackedStringArray = []
var _clues: Array[Node3D] = []
var _notes: Array = []
var _cracks: Array[Crack] = []
var _guarded := {}
var _who: CharacterPawn
var _used := {}
var _close_t := 0.0
var _say_i := 0                   ## the talk on the way
var _say_t := 0.0
var _work: Handwork               ## what the timing ring does, for all to see
var _lead := &""                  ## he must get here before the step can begin
var arena: BossArena              ## round a big fight
var _fighter: BossFighter
var _lost := 0                    ## how often he died in this step
var _down := 0.0                  ## s until the great blow lands
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	player.powers.used.connect(_on_power)
	player.health.damaged.connect(_on_hurt)
	player.health.died.connect(func(_e: DamageEvent) -> void:
		if active() and phase != &"scene":
			phase = &"failed"
			if _fighter != null:
				_boss_says(_fighter.book.won)
				_lost += 1
				if _lost == 3 and int(Settings.get_value("fights")) > 0:
					stage.ui.note("Boss fights can be made easier: Esc, Settings."))

func active() -> bool:
	return not mission.is_empty()

func start(m: Dictionary, from := 0) -> void:
	abort()
	mission = m
	index = from - 1
	_lead = _place_before(m, from)
	_light_before(m, from)
	hud.title = m.title
	_advance()

## Where the story stands when step `from` begins: a scene happens there, not wherever he is.
static func _place_before(m: Dictionary, from: int) -> StringName:
	for i in range(mini(from, m.steps.size()) - 1, -1, -1):
		var s: Dictionary = m.steps[i]
		if s.kind == &"put":
			return StringName(s.args[0])
		if s.get("at", &"") != &"":
			return s.at
	return m.place

## Begun in the middle (after loading): the light is what the steps before it made it.
func _light_before(m: Dictionary, from: int) -> void:
	var mood := ""
	for s: Dictionary in m.steps.slice(0, from):
		if s.kind == &"light":
			mood = s.light
		for l: Dictionary in s.get("lines", []):
			if l.kind == &"do" and l.words[0] == "light":
				mood = l.words[1]
	if mood != "" and daylight != null:
		daylight.set_mood(mood, 0.5)

## Ends it where it is; nothing of it stays in the world.
func abort() -> void:
	if stage.playing and phase == &"scene":
		stage.stop()
	_clean()
	_dismiss()
	mission = {}
	phase = &""
	index = -1
	hud.clear()
	hud.title = ""

func _advance() -> void:
	_clean()
	_lost = 0
	_expected = false
	_arrived = 0.0
	index += 1
	while index < mission.steps.size() and mission.steps[index].when != "" and not profile.allows(mission.steps[index].when):
		index += 1
	if index >= mission.steps.size():
		var m := mission
		abort()
		finished.emit(m)
		return
	_step = mission.steps[index]
	step_started.emit(index)
	_begin_step()

func _begin_step() -> void:
	_checkpoint = player.global_position
	_t = 0.0
	_count = 0
	_misses = 0
	hud.clear()
	hud.task = _step.text
	_say_i = 0
	_say_t = 2.5
	if _step.kind == &"put":   # to another place, over the roofs
		_put(_step.at if _step.at != &"" else StringName(_step.args[0]))
		return
	if _step.kind == &"light":
		if daylight != null:
			daylight.set_mood(_step.light)
		_advance()
		return
	var at: StringName = _step.get("at", &"")
	phase = &"travel"
	var lead := _lead
	_lead = &""
	var starts_here: bool = at == &"" or _step.kind in [&"escort", &"tail", &"race", &"carry"]
	if starts_here and lead != &"" and _flat(player.global_position, Places.pos(lead)) > 25.0:
		_lead = lead
		hud.task = "Go to %s" % Places.shown(lead)
		return
	var near := FIGHT_NEAR if _step.kind == &"fight" else NEAR   # the next wave finds him where he fought the last
	if starts_here or _flat(player.global_position, Places.pos(at)) < near and absf(player.global_position.y - Places.pos(at).y) < 5.0 and _on_foot():
		_play()
	elif _step.kind != &"go" and _step.kind != &"scene":   # what to do there he reads when he is there
		hud.task = "Go to %s" % Places.shown(at)

## He died or lost: after he is up again, the same step from its start.
func retry() -> void:
	if not active() or phase == &"put":
		return
	_clean()
	phase = &"put"
	stage.fly(_checkpoint + Vector3.UP * 0.05, player.rotation.y, func() -> void:
		if phase == &"put":
			_begin_step())

func fail(why: String) -> void:
	if phase == &"failed":
		return
	phase = &"failed"
	stage.ui.note(why + "  Again.")
	Sfx.play(player, "task_fail", player.global_position + Vector3.UP * 1.5)
	_clean()
	_t = 2.2

func _put(at: StringName) -> void:
	phase = &"put"
	_lead = &""   # he is brought there: nobody has to find the mission's first address any more
	_t = 0.0
	var i := index
	stage.fly.call_deferred(Places.pos(at), Places.yaw(at), func() -> void:
		if phase != &"put" or index != i:   # given up on the way
			return
		phase = &"play"
		_t = 0.0
		_advance())

## People talk while he walks or drives ("+ NAME: words" under a step).
func _on_the_way(delta: float) -> void:
	if _step.kind == &"find" or _lead != &"" or _arrived > 0.0 or _say_i >= _step.notes.size() or phase == &"failed" or not foes.is_empty():
		return
	_say_t -= delta
	if _say_t > 0.0 or Voice.speaking():
		return
	var line: String = _step.notes[_say_i]
	var i := line.find(":")
	var who := StringName(line.left(i))
	var words := line.substr(i + 1).strip_edges()
	_say_i += 1
	var spoken := Voice.play(who, words)
	var secs := Voice.length if spoken else maxf(2.5, words.length() * 0.065)
	_say_t = 0.5 if spoken else secs + 0.4
	stage.ui.caption(Cast.shown(who), words, secs + 0.6)

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _on_foot() -> bool:
	return (controller == null or controller.vehicle == null) and not player.has_meta(&"riding") and player.motor.state == CharacterMotor.State.GROUNDED

func here() -> Vector3:
	if _lead != &"":
		return Places.pos(_lead)
	return Places.pos(_step.at) if _step.get("at", &"") != &"" else player.global_position

# --- every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	prompt = ""
	claims_e = false
	if not _leavers.is_empty():
		_see_off(delta)
	if not active() or phase == &"scene":
		return
	_on_the_way(delta)
	if phase == &"put":
		return
	if phase == &"failed":
		if player.health.dead:
			return   # Game gets him up and calls retry()
		_t -= delta
		if _t < 0.0:
			retry()
		return
	if phase == &"travel":
		_travel()
		return
	_t += delta
	foes = foes.filter(func(f: CharacterPawn) -> bool: return is_instance_valid(f) and not f.health.dead)
	call("_do_" + String(_step.kind), delta)

func _travel() -> void:
	_expect()
	var place: StringName = _lead if _lead != &"" else _step.at
	var to := Places.pos(place)
	var d := _flat(player.global_position, to)
	if absf(player.global_position.y - to.y) > 4.0 and not player.motor.flying():   # right over it, on the stairs
		d = maxf(d, 40.0)
	hud.target = to
	if hud.task == "":
		hud.task = "Go to %s" % Places.shown(place)
	hud.detail = Places.shown(place)
	if d < Places.near(place):
		if controller != null and controller.vehicle != null:
			hud.detail = "Get out of the car (F)"
		elif player.motor.state != CharacterMotor.State.GROUNDED:
			hud.detail = "Land"
		elif _lead != &"":
			_lead = &""
			_play()
		elif _said_out():
			_play()
	else:
		_arrived = 0.0

var _arrived := 0.0

## He is there: whoever is in the middle of a sentence may finish it (some seconds at most).
func _said_out() -> bool:
	_arrived += get_process_delta_time()
	return _step.notes.is_empty() or not Voice.speaking() or _arrived > 9.0

func _play() -> void:
	phase = &"play"
	hud.task = _step.text
	hud.target = Vector3.INF
	hud.detail = ""
	_t = 0.0
	call("_start_" + String(_step.kind))

func _done() -> void:
	if phase != &"play":
		return
	Sfx.play(player, "task_done", player.global_position + Vector3.UP * 1.5, -5.0, 0.0)
	if _step.kind != &"escort":
		_say_i = 99
	for n: String in _notes:
		stage.ui.note(n)
	_advance()

## Takes the step's things out of the world.
func _clean() -> void:
	if _work != null:
		_work.finish()
		_work = null
		if stage.rig != null:
			stage.rig.set_behaviour(stage.rig.behaviour_named("OrbitFollow"))
			stage.ease_to(0.9)
	for c in _cracks:
		if is_instance_valid(c):
			c.close()
	for n in _own:
		if not is_instance_valid(n):
			continue
		if n is CharacterPawn and (n as CharacterPawn).health.dead:   # a body lies there a while
			Shades.gone_in(n, 6.0)
		else:
			n.queue_free()
	_own.clear()
	_cracks.clear()
	_clues.clear()
	_notes = []
	_guarded.clear()
	_used.clear()
	_waves = []
	foes.clear()
	_who = null
	_down = 0.0
	arena = null
	if _fighter != null:
		_fighter = null
		if player.parried.is_connected(_on_parried):
			player.parried.disconnect(_on_parried)
		if stage.music != null and stage.music.special == "boss":
			stage.music.special = ""

# --- people -----------------------------------------------------------------------------------

func _parent() -> Node:
	return player.get_parent()

## Somebody of the cast, wherever they are now.
func actor(id: StringName, at: Vector3) -> CharacterPawn:
	if is_instance_valid(actors.get(id)):
		return actors[id]
	for l: Array in _leavers:   # he was just leaving
		if is_instance_valid(l[0]) and l[0].get_meta(&"story", &"") == id:
			_leavers.erase(l)
			actors[id] = l[0]
			return l[0]
	var p: CharacterPawn
	var lover := StringName(String(id).to_lower())
	if romance != null and Lovers.ALL.has(lover) and romance.her_pawn(lover) != null:
		p = romance.her_pawn(lover)   # the one who is there, not a second one
		if romance.with_him != lover:
			_guests[id] = p.global_transform
	elif Cast.body(id) == "":
		p = Shades.body(_parent(), at, 0.0, id == &"MIRROR")
		PedAnimator.borrow(p)
	else:
		p = population.spawn_person(Cast.body(id), at)
		population.peds.erase(p)
		p.remove_from_group(&"peds")
		p.set_meta(&"story", id)
		p.health.damage_filter = func(_e: DamageEvent) -> float: return 0.0
	actors[id] = p
	return p

## The people of the last scene go home.
func _dismiss() -> void:
	for id: StringName in actors:
		var p: Variant = actors[id]
		if not is_instance_valid(p):
			continue
		if _guests.has(id):
			var t: Transform3D = _guests[id]
			(p as CharacterPawn).teleport(t.origin, t.basis.get_euler().y)
		elif (p as Node).has_meta(&"lover"):
			pass   # she came with him and goes on with him
		else:
			_walk_off(p)
	actors.clear()
	_guests.clear()

## Nobody disappears before his eyes: who has said his piece walks off down the street.
func _walk_off(p: CharacterPawn) -> void:
	var b := p.get_node_or_null(^"Brain") as PedController
	if stage.rig == null or b == null or p.health.dead or p.global_position.distance_to(player.global_position) > 60.0:
		p.queue_free()
		return
	stage._hold(p, false)
	var from := Sidewalks.nearest(p.global_position)
	b.spot = {}
	b.start_walk(from, Sidewalks.neighbours(from).pick_random())
	_leavers.append([p, 45.0])

func _see_off(delta: float) -> void:
	for l: Array in _leavers:
		l[1] -= delta
		if is_instance_valid(l[0]) and (l[0].global_position.distance_to(player.global_position) > 60.0 or l[1] < 0.0 and not population._seen(l[0].global_position)):
			l[0].queue_free()
	_leavers = _leavers.filter(func(l: Array) -> bool: return is_instance_valid(l[0]) and not l[0].is_queued_for_deletion())

## The people of the scene ahead stand there and wait for him before he arrives.
func _expect() -> void:
	if _step.kind != &"scene" or _step.who.is_empty() or _expected or _lead != &"" or stage.rig == null:
		return
	var at := Places.pos(_step.at)
	if at.distance_to(player.global_position) > 55.0 or absf(at.y - player.global_position.y) > 6.0:
		return
	_expected = true
	var yaw := open_way(at, Places.yaw(_step.at), 2.6)
	var i := 0
	for id: StringName in _step.who:
		var new: bool = not is_instance_valid(actors.get(id))
		var a := Stage.arc(at, yaw, i)
		var p := actor(id, a[0])
		if new and not _guests.has(id) and not p.has_meta(&"lover"):
			p.teleport(stage.stand_at(a[0]), a[1])
			stage._hold(p, true)
			stage._stand(p)
		i += 1

# --- scenes -----------------------------------------------------------------------------------

func _start_scene() -> void:
	phase = &"scene"
	var kept := {}
	for id: StringName in actors.keys():   # who isn't in this scene leaves
		if id in _step.who:
			kept[id] = actors[id]
			actors.erase(id)
	var guests := _guests.duplicate()
	for id: StringName in kept:
		_guests.erase(id)
	_dismiss()
	actors = kept
	for id: StringName in kept:
		if guests.has(id):
			_guests[id] = guests[id]
	var at: Vector3 = Places.pos(_step.at) if _step.at != &"" else player.global_position
	var yaw: float = Places.yaw(_step.at) if _step.at != &"" else player.rotation.y
	yaw = open_way(at, yaw, 2.6)
	var who := {}
	var here: bool = stage.rig != null and not stage.aloft() and player.global_position.distance_to(at) < Stage.WALK_IN
	for id: StringName in _step.who:
		var new: bool = not is_instance_valid(actors.get(id))
		who[id] = actor(id, at + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 1.5)
		if new and here and not _guests.has(id) and not who[id].has_meta(&"lover") and not Flat.inside(at):   # he comes up from behind the camera
			var back := open_way(at, stage.rig.camera.global_rotation.y + PI, 7.5)
			who[id].teleport(stage.stand_at(at + Vector3.FORWARD.rotated(Vector3.UP, back) * (6.5 + who.size() * 0.7)))
	_clear_bodies(at)
	stage.play(_step.lines, who, _scene_over, at if not who.is_empty() else Vector3.INF, yaw)

## No fallen Shade lies, or still stands, in the picture while people talk.
func _clear_bodies(at: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as CharacterPawn
		if e != null and e.health != null and e.health.dead and e.global_position.distance_to(at) < 20.0:
			e.queue_free()

func _scene_over() -> void:
	phase = &"play"
	_advance()

## A direction near `yaw` with nothing solid within `far` metres.
func open_way(at: Vector3, yaw: float, far: float) -> float:
	var space := player.get_world_3d().direct_space_state
	var eye := at + Vector3.UP * 1.0
	for i in 12:
		var a := yaw + (i + 1) / 2 * (1 if i % 2 == 0 else -1) * TAU / 12.0
		var q := PhysicsRayQueryParameters3D.create(eye, eye + Vector3.FORWARD.rotated(Vector3.UP, a) * far, Layers.WORLD_STATIC | Layers.VEHICLE)
		if space.intersect_ray(q).is_empty():
			return a
	return yaw

func _spot(centre: Vector3, dist: float) -> Vector3:
	var a := open_way(centre, _rng.randf() * TAU, dist + 0.6)
	return stage.stand_at(centre + Vector3.FORWARD.rotated(Vector3.UP, a) * dist) + Vector3.UP * 0.05

# --- fighting ---------------------------------------------------------------------------------

func _wave(spec: String, centre: Vector3, people := false) -> void:
	for ch in spec:
		var at := _spot(centre, _rng.randf_range(7.0, 11.0) if ch != "a" else 14.0)
		var to := player.global_position - at
		var yaw := atan2(-to.x, -to.z)
		var e: CharacterPawn
		if people:
			e = population.spawn_person(Cast.body(&"GUARD"), at, yaw)
			population.peds.erase(e)
			Shades.person(e, 90.0)
		else:
			e = Shades.spawn(_parent(), EnemyController.Kind.ARCHER if ch == "a" else EnemyController.Kind.BRAWLER, at, yaw)
			Burst.spawn(_parent(), at + Vector3.UP, 1.4, Color(0.7, 0.3, 1.0))
		foes.append(e)
		_own.append(e)

func _start_fight() -> void:
	_waves = String(_step.args[0]).split(",")
	if not "human" in _step.args:
		var c := Crack.open_at(_parent(), _spot(here(), 8.0))
		_cracks.append(c)

func _do_fight(_d: float) -> void:
	if foes.is_empty() and _count < _waves.size() and _t > 0.6:
		_wave(_waves[_count], here() if _flat(player.global_position, here()) < 40.0 else player.global_position, "human" in _step.args)
		_count += 1
	hud.detail = "%d left" % foes.size() + ("   more are coming" if _count < _waves.size() else "")
	_point_at_foes()
	if foes.is_empty() and _count >= _waves.size():
		_done()

func _point_at_foes() -> void:
	hud.points = []
	if foes.size() <= 2:
		for f in foes:
			if _flat(f.global_position, player.global_position) > 12.0:
				hud.points.append(f.global_position + Vector3.UP * 2.2)

func _start_boss() -> void:
	var id := StringName(_step.args[0])
	var hp := float(_step.args[1])
	var at := _spot(player.global_position, 6.0)
	var e: CharacterPawn
	if is_instance_valid(actors.get(id)) and not _guests.has(id):
		at = (actors[id] as CharacterPawn).global_position
		(actors[id] as Node).queue_free()
		actors.erase(id)
	var style := BossBook.of(_step.args)
	if style != &"":
		_start_fighter(style, id, hp)
		return
	if Cast.body(id) == "" or "shade" in _step.args:
		e = Shades.boss(_parent(), at, 0.0, hp)
		(e.get_node(^"Brain") as BossBrain).calls_help.connect(func() -> void: _wave("bb", player.global_position))
	else:
		e = population.spawn_person(Cast.body(id), at)
		population.peds.erase(e)
		Shades.person(e, hp)
	_who = e
	foes.append(e)
	_own.append(e)
	hud.boss = e
	hud.boss_name = Cast.shown(id) if id != &"SHADE" else "The nameless"

## One of the big fights (BossBook): he stands across from Cole, says his name, and the place closes.
func _start_fighter(style: StringName, id: StringName, hp: float) -> void:
	var mid := stage.floor_at(BossArena.open_ground(player.get_world_3d(), stage.floor_at(here())))
	var way := player.global_position - mid
	way.y = 0.0
	if way.length() > 26.0:   # (he began this far off after a loaded game)
		player.teleport(stage.stand_at(mid + way.normalized() * 7.0) + Vector3.UP * 0.05)
		way = way.normalized() * 7.0
	var yaw := open_way(player.global_position, player.rotation.y, 8.0)
	var at := stage.stand_at(player.global_position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 7.5)
	var off := (at - mid) * Vector3(1, 0, 1)
	if off.length() > 11.0:
		at = stage.stand_at(mid + off.normalized() * 10.0)
	var to := player.global_position - at
	var p: CharacterPawn = null
	if Cast.body(id) != "":
		p = population.spawn_person(Cast.body(id), at)
		population.peds.erase(p)
	var e := Shades.fighter(_parent(), style, at + Vector3.UP * 0.05, atan2(-to.x, -to.z), hp, p)
	_fighter = e.get_node(^"Brain")
	arena = BossArena.open(_parent(), mid, _fighter.book.arena, player, e, _fighter.book.glow)
	arena.daylight = daylight
	arena.population = population
	arena.note = stage.ui.note
	_own.append(arena)
	_fighter.arena = arena
	_fighter.target = player
	_fighter.says.connect(_boss_says)
	_fighter.calls_help.connect(func() -> void: _wave("bb", player.global_position))
	_fighter.stage_changed.connect(func(_i: int, what: StringName) -> void:
		arena.drop_clones()
		arena.turn(what)
		_shake(0.8))
	_fighter.broke.connect(func() -> void: _shake(0.6))
	_fighter.wants.connect(_bring_clones)
	e.health.died.connect(func(_ev: DamageEvent) -> void:
		if is_instance_valid(arena):
			arena.drop_clones()
			arena.give_back()
		_shake(1.0)
		get_tree().call_group(&"hit_feel", &"last_blow"))
	if not player.parried.is_connected(_on_parried):
		player.parried.connect(_on_parried)
	_who = e
	foes.append(e)
	_own.append(e)
	hud.boss = e
	hud.boss_name = _fighter.book.title
	hud.fighter = _fighter
	hud.card = [_fighter.book.title, _fighter.book.about, 0.0]
	if stage.rig != null:   # the camera turns to him, and he is locked on
		stage.rig.yaw = lerp_angle(stage.rig.yaw, atan2(to.x, to.z), 1.0)
		stage.ease_to(1.2)
	if controller != null and controller.lock != null and controller.pawn == player:
		controller.lock._take(e)
	if stage.music != null:
		stage.music.special = "boss"

func _shake(k: float) -> void:
	if stage.rig != null:
		stage.rig.add_trauma(k)

func _boss_says(words: String) -> void:
	if _fighter == null:
		return
	var who: StringName = _fighter.book.voice
	var spoken := Voice.play(who, words)
	stage.ui.caption(String(_fighter.book.title).capitalize() if who in [&"SHADE", &"MIRROR"] else Cast.shown(who), words, (Voice.length if spoken else words.length() * 0.065) + 1.2)

func _on_parried(e: DamageEvent) -> void:
	_shake(0.35)
	get_tree().call_group(&"hit_feel", &"hit_stop", 0.09)
	if is_instance_valid(_fighter):
		_fighter.on_parried(e)

## The mirror steps out of himself: copies that fall at one blow, and hit softly.
func _bring_clones(_what: StringName, n: int) -> void:
	for i in n:
		var at := _spot(player.global_position, 5.0)
		var to := player.global_position - at
		var c := EnemyController.new()
		var e := Shades.body(_parent(), at, atan2(-to.x, -to.z), true)
		c.name = "Brain"
		e.add_child(c)
		c.possess(e)
		Shades.toughen(e, 12.0)
		e.weapons.damage_scale = 0.35
		Burst.spawn(_parent(), at + Vector3.UP, 1.4, _fighter.book.glow)
		arena.add_clone(e)
		_own.append(e)

## While he is on his knees: E, and Cole goes in with everything he has.
func _great_blow(d: float) -> void:
	if _down > 0.0:
		_down -= d
		player.intent.move = Vector3.ZERO
		if _down <= 0.0 and is_instance_valid(_who):
			_fighter.take_down(player)
			_shake(1.0)
			Burst.spawn(_parent(), _who.global_position + Vector3.UP * 1.2, 1.8, Color(1.0, 0.8, 0.4))
			Sfx.play(player, "ultimate_punch", _who.global_position + Vector3.UP, 4.0)
			get_tree().call_group(&"hit_feel", &"hit_stop", 0.16)
		return
	if not _fighter.kneeling() or _fighter._kneel < 0.9:
		return
	var to := (_who.global_position - player.global_position) * Vector3(1, 0, 1)
	hud.detail = "He's on his knees. Go in!"
	if to.length() < 2.6 + 0.6 * _fighter.size and player.motor.state == CharacterMotor.State.GROUNDED and not player.animator.input_locked():
		claims_e = true
		prompt = "E   the great blow"
		if Input.is_action_just_pressed("interact"):
			great_blow()

func great_blow() -> void:
	var to := (_who.global_position - player.global_position) * Vector3(1, 0, 1)
	player.rotation.y = atan2(-to.x, -to.z)
	player.animator.play_action(&"Flying Knee Punch Combo", 1.5, 1.1)
	player.animator.grant_iframes(1.3)
	player.motor.burst(to.normalized() * maxf(to.length() - 1.0, 0.0) / 0.4, 0.4)
	_fighter._kneel = maxf(_fighter._kneel, 1.2)
	_down = 0.62

func _do_boss(_d: float) -> void:
	if _fighter != null and is_instance_valid(_who) and not _who.health.dead:
		hud.detail = "Gold can be blocked. Red can't: get out of it." if _t < 14.0 else ""
		_great_blow(_d)
		return
	if not is_instance_valid(_who) or _who.health.dead:
		if _t > 1.0 and foes.is_empty():
			_done()
		else:
			hud.detail = "%d left" % foes.size()

func _start_box() -> void:
	_start_boss()
	player.weapons.equip(0)
	hud.detail = "Fists only: no weapons, no magic"

func _do_box(_d: float) -> void:
	if player.weapons.index != 0:
		player.weapons.equip(0)
	_do_boss(_d)

func _on_power(id: StringName) -> void:
	if not active() or phase != &"play":
		return
	if _step.kind == &"box":
		fail("Magic in the ring: the bell rings.")
	elif _fighter != null:
		_fighter.on_power(id)
	elif _step.kind == &"show":
		_used[id] = int(_used.get(id, 0)) + 1
		_count += 1 if _used[id] == 1 else 0
		if _used[id] > 1:
			_misses += 1
			if _misses % 3 == 0:
				_count += 1
		Sfx.play(player, "crowd_cheer", player.global_position, -3.0)
		for p in population.peds:
			if is_instance_valid(p) and _flat(p.global_position, player.global_position) < 16.0 and p.get_node_or_null(^"Brain") is PedController:
				(p.get_node(^"Brain") as PedController).notice(player, 4.0, ["cheer_01", "claphands_01", "take_picture"].pick_random())

func _on_hurt(_e: DamageEvent, _d: float) -> void:
	if active() and phase == &"play" and _step.kind == &"carry":
		_misses += 1
		if _misses >= 3:
			fail("It broke in your arms.")

func _start_hold() -> void:
	_cracks.append(Crack.open_at(_parent(), _spot(here(), 9.0), 1.3))

func _do_hold(_d: float) -> void:
	hud.left = maxf(0.0, float(_step.args[0]) - _t)
	if hud.left <= 0.0:
		_done()
		return
	if _flat(player.global_position, here()) > 35.0:
		hud.detail = "Go back!"
		hud.target = here()
		_close_t += _d
		if _close_t > 10.0:
			fail("You left them.")
		return
	_close_t = 0.0
	hud.target = Vector3.INF
	hud.detail = "%d around you" % foes.size()
	if foes.size() < 2 and hud.left > 6.0:
		_wave("bba" if _count % 3 == 2 else "bb", here())
		_count += 1

func _start_wait() -> void:
	pass

func _do_wait(_d: float) -> void:
	hud.left = maxf(0.0, float(_step.args[0]) - _t)
	if hud.left <= 0.0:
		_done()

## Cracks round the place: beat what guards each, then hold E beside it to sew it shut.
func _start_seal() -> void:
	for i in int(_step.args[0]):
		var r := Sidewalks.pos(Sidewalks.nearest(here())) if i > 0 else here()
		var n := Sidewalks.nearest(here())
		if i > 0:
			r = Sidewalks.pos(Sidewalks.neighbours(n)[(i - 1) % 3])
		_cracks.append(Crack.open_at(_parent(), _spot(r, 5.0)))
	_count = 0

func _do_seal(d: float) -> void:
	_cracks = _cracks.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c._closing)
	hud.points = []
	hud.progress = -1.0
	hud.detail = "%d open" % _cracks.size()
	if _cracks.is_empty():
		_done()
		return
	var best := _cracks[0]
	for c in _cracks:
		hud.points.append(c.global_position + Vector3.UP * 4.0)
		if _flat(c.global_position, player.global_position) < _flat(best.global_position, player.global_position):
			best = c
	var dist := _flat(best.global_position, player.global_position)
	if dist < 14.0 and not _guarded.has(best):
		_guarded[best] = true
		_wave("bb", best.global_position)
	if dist < 3.0 and foes.is_empty():
		claims_e = true
		prompt = "hold E   sew it shut"
		if Input.is_action_pressed("interact"):
			_close_t += d
			hud.progress = _close_t / 3.5
			if _close_t >= 3.5:
				_close_t = 0.0
				best.close()
				profile.feel(-1.0)   # it takes a thread of him each time
		else:
			_close_t = 0.0

# --- looking, carrying, following ---------------------------------------------------------------

func _start_find() -> void:
	for i in int(_step.args[0]):
		var g := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = 0.13
		b.height = 0.26
		g.mesh = b
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.85, 0.6, 1.0)
		g.material_override = m
		_parent().add_child(g)
		g.global_position = _spot(here(), 5.0 + 4.5 * i) + Vector3.UP * 0.5 if _step.at != &"flat" else Flat.ORIGIN + Flat.CLUES[i]
		g.scale = Vector3.ONE * (0.4 if _step.at == &"flat" else 1.0)
		_clues.append(g)
		_own.append(g)

func _do_find(_d: float) -> void:
	hud.points = []
	hud.detail = "%d of %d" % [_count, int(_step.args[0])]
	if _clues.is_empty():   # what he thinks about the last one is heard to its end
		if not stage.ui.talking() or _t > 25.0:
			_done()
		return
	for c in _clues:
		c.scale = Vector3.ONE * (1.0 + 0.25 * sin(_t * 5.0)) * (0.4 if _step.at == &"flat" else 1.0)
		hud.points.append(c.global_position + Vector3.UP * 0.6)
		if _flat(c.global_position, player.global_position) < (1.3 if _step.at == &"flat" else 2.2):
			claims_e = true
			prompt = "E   look closer"
			if Input.is_action_just_pressed("interact") and _on_foot():
				look_closer(c)
				return

func look_closer(c: Node3D) -> void:
	_clues.erase(c)
	c.queue_free()
	if _count < _step.notes.size():
		stage.ui.bubble(player, "Cole", _step.notes[_count], 6.0, "HIM")
	Sfx.play(player, "clue", player.global_position + Vector3.UP, -4.0)
	_count += 1
	_t = 0.0

func _start_escort() -> void:
	var id := StringName(_step.args[0])
	var p := actor(id, _spot(player.global_position, 2.0))
	if romance != null and romance.with_him != &"" and romance.her_pawn(romance.with_him) == p:
		_who = p
		return
	var old := p.get_node_or_null(^"Brain")
	if old != null:
		old.name = "OldBrain"
		old.queue_free()
	if _guests.has(id):   # a woman of Romance: a companion of her own for the walk
		romance.women.erase(StringName(String(id).to_lower()))
		_guests.erase(id)
	var c := CompanionController.new()
	c.name = "Brain"
	p.add_child(c)
	c.vehicle = func() -> Node3D: return controller.vehicle if controller != null else null
	c.possess(p, p.get_node(^"PedAnimator") as PedAnimator, player)
	p.pinned = false
	_who = p

func _do_escort(_d: float) -> void:
	var to := here()
	hud.target = to
	hud.detail = "%s follows you" % Cast.shown(StringName(_step.args[0]))
	var d := _flat(player.global_position, to)
	if _count == 0 and _t > 20.0 and _on_foot() and d > 40.0 and not "calm" in _step.args:
		_count = 1
		_wave("bb", player.global_position)
	if d < NEAR and foes.is_empty() and _on_foot():
		if _flat(_who.global_position, player.global_position) < 14.0:
			if _said_out():
				_done()
		elif _t > 5.0:
			(_who.get_node(^"Brain") as CompanionController).appear_near()

## Follows somebody unseen: neither too near nor too far.
func _start_tail() -> void:
	var id := StringName(_step.args[0])
	var p := actor(id, _spot(player.global_position, 9.0))
	var route := Places.route(p.global_position, here())
	var b := p.get_node_or_null(^"Brain") as PedController
	if b == null:   # a Shade has nobody walking it yet
		b = PedController.new()
		b.name = "Brain"
		b.anim = p.get_node(^"PedAnimator") as PedAnimator
		p.add_child(b)
		b.possess(p)
	p.teleport(route[0] + Vector3.UP * 0.1)
	b.start_task({pos = route[0] + Vector3.UP * 0.1, yaw = 0.0, clips = ["walk_fast_01"], laps = route})
	b._lap = 0
	b.goal = route[0]
	p.pinned = false
	_who = p

func _do_tail(d: float) -> void:
	var far := _flat(_who.global_position, player.global_position)
	hud.target = _who.global_position
	hud.detail = "Too close!" if far < 7.0 else ("You are losing them!" if far > 45.0 else "Good. Stay behind.")
	_close_t = _close_t + d if far < 7.0 or far > 45.0 else maxf(0.0, _close_t - d)
	if _t > 8.0 and _close_t > 5.0:
		_close_t = 0.0
		fail("They saw you." if far < 7.0 else "You lost them.")
	elif _flat(_who.global_position, here()) < 6.0:
		_done()

func _start_race() -> void:
	pass

func _do_race(_d: float) -> void:
	hud.target = here()
	hud.left = float(_step.args[0]) - _t
	if _flat(player.global_position, here()) < NEAR:
		if _on_foot():
			_done()
		else:
			hud.detail = "Down, quick!"
	elif hud.left <= 0.0:
		fail("Too late.")

func _start_carry() -> void:
	_misses = 0

func _do_carry(_d: float) -> void:
	hud.target = here()
	hud.detail = ["Don't get hit: it breaks easily", "It has a crack. Careful!", "One more knock and it's gone!"][mini(_misses, 2)]
	if _count == 0 and _t > 15.0 and _on_foot():
		_count = 1
		_wave("bb", player.global_position)
	if _flat(player.global_position, here()) < NEAR and _on_foot():
		_done()

func _start_go() -> void:
	_done()

func _do_go(_d: float) -> void:
	pass

## Magic for people: different powers count, the same one again hardly.
func _start_show() -> void:
	_count = 0

func _do_show(_d: float) -> void:
	hud.left = 75.0 - _t
	hud.detail = "Different powers: %d of %d   (Q casts, G picks the next)" % [_count, int(_step.args[0])]
	if _count >= int(_step.args[0]):
		_done()
	elif _flat(player.global_position, here()) > 25.0:
		hud.target = here()
	elif hud.left <= 0.0:
		fail("They wander off, yawning.")

## Work that needs a steady hand: E when the ring closes, `n` times, three misses allowed. What he
## does is played out by Handwork, in time with the ring.
func _start_play() -> void:
	_misses = 0
	_count = 0
	_work = Handwork.new()
	_parent().add_child(_work)
	_work.begin(self, _step.args)
	if "dance" in _step.args and stage.music != null:
		stage.music.special = "club"

func _do_play(d: float) -> void:
	claims_e = true
	player.intent.move = Vector3.ZERO
	var speed := 1.0 + 0.05 * _count
	hud.ring = 1.0 - fposmod(_t * speed / RING_TIME, 1.0)
	hud.detail = "%d of %d   press E when the rings meet" % [_count, int(_step.args[0])]
	_work.tick(hud.ring, d)
	if _work.resting() or _count >= int(_step.args[0]):   # the last one is still in his hands
		hud.ring = -1.0
		_t = 0.0
		if not _work.resting():
			_done()
		return
	if Input.is_action_just_pressed("interact") and _on_foot():
		press(hud.ring)

func press(ring: float) -> void:
	if phase != &"play" or _work == null or _work.resting() or _count >= int(_step.args[0]):
		return
	if absf(ring - 0.25) <= PRESS:
		_count += 1
		hud.ring_flash = 1.0
		Sfx.play(player, "clue", player.global_position + Vector3.UP, -4.0)
		_work.hit(_count, int(_step.args[0]))
	else:
		_misses += 1
		Sfx.play(player, "task_fail", player.global_position + Vector3.UP, -8.0)
		_work.miss()
	_t = 0.0
	if _misses > 3:
		fail(Handwork.LOST.get(_work.kind, "Your hands shake."))
