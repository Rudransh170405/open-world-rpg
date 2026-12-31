class_name Romance
extends Node
## Love in the city: puts the women of Lovers at their places, lets them (and strangers in the
## street) flirt with him, runs the conversations, the dates and the story scenes, and lets one of
## them come along (CompanionController). What has grown between them is kept in Relationship and
## saved. A talk is a small state machine: every answer leads to the next line, so nothing hangs
## when it is cut short by a fight.

signal talk_started(id: StringName)
signal talk_ended(id: StringName)
signal scene_finished(id: StringName, index: int)

const TALK_RANGE := 2.6
const SPAWN_RANGE := 95.0
const GONE_RANGE := 150.0
const COMPANION_FROM := 1       ## scenes played before she comes along
const HUG_FROM := 2
const NIGHT_FROM := 4            ## a couple: she asks him to stay
const SAVE_EVERY := 20.0
const DATE_ARRIVE := 7.0
const HAND_IN_HAND := 2           ## scenes played before they hold hands
const HAND_PACE := 1.4            ## m/s, walking hand in hand
const CLOSE := 0.62          ## m between them when he whispers
const PLACES := {&"cafe": "the café", &"park": "the park"}
const MAKE_UP := 50.0

var player: CharacterPawn
var population: PopulationManager
var controller: PlayerController
var rig: CameraRig
var music: MusicPlayer
var ambush: Callable            ## sends Shades (Game.spawn_enemies)
var ui: DialogueUi
var story: Node                 ## Story, when there is one
var claimed := false            ## E belongs to the story now
var save_path := ""             ## empty = nothing is written
var relations := {}             ## id -> Relationship
var women := {}                 ## id -> her pawn, while she is in the world
var elsewhere := {}              ## id -> true: not at her usual place now (Ringing)
var with_him := &""             ## who comes along
var companion: CompanionController
var date := {}                  ## {id, where, seats}: on the way to a date
var talking := &""              ## the id, or "stranger"
var phase := &""                ## menu, ask, reply, embrace, last, wait
var her: CharacterPawn

var _now := 1000.0
var _look_t := 0.0
var _age := 0.0
var _near: CharacterPawn        ## who E talks to now
var _acts: Array[StringName] = []
var _beats: Array = []
var _beat := 0
var _scene := {}
var _gain := 0.0
var _learned: Array[String] = []
var _seated := false
var _timer := -1.0
var _next: Callable
var _him: PedAnimator
var _shot: TalkShot
var _mouse := Input.MOUSE_MODE_VISIBLE
var aloud := DisplayServer.get_name() != "headless"   ## he says what he picks
var _his := Callable()             ## after his words
var _her_name := ""
var _spoken := false
var _quiet := 0.0
var _two: Array[Closeness] = []
var _greeted := {}              ## id -> when she last spoke first
var _flirt_t := 25.0
var _passer: CharacterPawn
var _passer_line: Array = []
var _passer_i := -1
var _passer_left := 0.0
var _banter_t := 40.0
var _walk_t := 0.0
var _ambush_t := 0.0
var _after_fight := -1.0
var _save_t := SAVE_EVERY
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	forget()
	ui = DialogueUi.new()
	ui.name = "DialogueUi"
	add_child(ui)
	ui.answered.connect(choose)
	if rig != null:
		_shot = TalkShot.new()
		_shot.name = "TalkShot"
		rig.add_child(_shot)
	if player != null and player.health != null:
		player.health.damaged.connect(func(_e: DamageEvent, _d: float) -> void: stop_talk())
	load_game()

func _exit_tree() -> void:
	save_game()

## Everything between them from the beginning.
func forget() -> void:
	for id in Lovers.IDS:
		relations[id] = Relationship.new(id)

func rel(id: StringName) -> Relationship:
	return relations[id]

func _driving() -> bool:
	return controller != null and controller.vehicle != null

func _name(id: StringName) -> String:
	return String(Lovers.of(id).name).get_slice(" ", 0)

# --- every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_now += delta
	_age += delta
	_tick_amble(delta)
	if _timer >= 0.0:
		_timer -= delta
		if _timer < 0.0:
			_next.call()
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = SAVE_EVERY
		save_game()
	if talking != &"" and _spoken:   # spoken lines go on by themselves
		_quiet = 0.0 if Voice.speaking() else _quiet + delta
		if _quiet > 0.5:
			_spoken = false
			if ui.options.is_empty() and (_his.is_valid() or phase in [&"reply", &"last"]):
				choose(0)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		_place_women()
		_near = _who_is_near()
		if talking == &"" and not ui.open:
			_speak_first()
			_stranger(0.25)
			_together(0.25)
	if player.carry != null:
		player.carry.blocked = _near != null or talking != &"" or claimed or (story != null and story.talk.near != null)
	ui.prompt = ""
	if not claimed and talking == &"" and _near != null and is_instance_valid(_near):
		ui.prompt = _prompt()
		if Input.is_action_just_pressed("interact") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
			interact()
	if Input.is_action_just_pressed("relationships") and talking == &"" and not ui.open:
		ui.journal = [] if not ui.journal.is_empty() else journal()

func _prompt() -> String:
	if _near == _passer:
		return "E   answer her"
	var id := id_of(_near)
	if id == with_him and companion.state == CompanionController.State.DOWN:
		return "E   help %s up" % _name(id)
	return "E   talk to %s" % (_name(id) if rel(id).scene > 0 else "her")

func id_of(p: CharacterPawn) -> StringName:
	return p.get_meta(&"lover", &"") if is_instance_valid(p) else &""

func _who_is_near() -> CharacterPawn:
	if claimed or _driving() or player.health.dead or (player.carry != null and player.carry.holding()) or (player.weapons != null and player.weapons.is_swinging()):
		return null
	var best: CharacterPawn = null
	var best_d := TALK_RANGE
	var all: Array = women.values()
	if is_instance_valid(_passer):
		all.append(_passer)
	for p: Variant in all:
		if not is_instance_valid(p):
			continue
		var w := p as CharacterPawn
		if not w.visible:
			continue
		var fighting := _enemies_near(16.0)
		if fighting and not (id_of(w) == with_him and companion.state == CompanionController.State.DOWN):
			continue
		var to := w.global_position - player.global_position
		var d := to.length()
		to.y = 0.0
		if d < best_d and (d < 1.0 or to.normalized().dot(-player.global_basis.z) > 0.2):
			best = w
			best_d = d
	return best

func _enemies_near(r: float) -> bool:
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as CharacterPawn
		if e != null and e.health != null and not e.health.dead and e.global_position.distance_to(player.global_position) < r:
			return true
	return false

## E: talk to whoever stands before him (or help her up).
func interact() -> void:
	if _near == null or not is_instance_valid(_near):
		return
	if _near == _passer:
		_answer_stranger()
		return
	var id := id_of(_near)
	if id == with_him and companion.state == CompanionController.State.DOWN:
		companion.help_up()
		_feel(id, 3.0)
		ui.bubble(her_pawn(id), _name(id), "I'm fine. I'm fine! ...Don't let go yet.", 4.5, String(id).to_upper())
		return
	start_talk(id)

func her_pawn(id: StringName) -> CharacterPawn:
	var p: Variant = women.get(id)
	return p as CharacterPawn if is_instance_valid(p) else null

# --- where they are ---------------------------------------------------------------------------

func home(id: StringName) -> Dictionary:
	var d := Lovers.of(id)
	var v := Venues.named(d.venue)
	return {pos = v.at(d.spot), yaw = v.yaw(d.face), clips = d.clips, role = &"", hold = d.get("hold", &""), venue = d.venue}

func _place_women() -> void:
	if population == null or population.streamer == null:
		return
	for id in Lovers.IDS:
		var p := her_pawn(id)
		if p == null:
			women.erase(id)
			if elsewhere.has(id):
				continue
			var h := home(id)
			var d := (h.pos as Vector3).distance_to(player.global_position)
			if d > SPAWN_RANGE or not population.streamer.is_active(WorldGrid.cell_of(h.pos)):
				continue
			if _age > 4.0 and (d < 10.0 or population._seen(h.pos) or not PedCast.ready_now(Lovers.of(id).person)):
				continue
			appear(id, h)
			return   # one at a look
		elif id != with_him:
			var d := p.global_position.distance_to(player.global_position)
			if d > GONE_RANGE or p.global_position.y < -4.0 or (d > 45.0 and p.has_meta(&"going") and not population._seen(p.global_position)):
				p.queue_free()
				women.erase(id)

## Puts her into the world at a spot {pos, yaw, clips, hold}.
func appear(id: StringName, spot: Dictionary) -> CharacterPawn:
	var p := population.spawn_person(Lovers.of(id).person, spot.pos, spot.yaw)
	population.peds.erase(p)   # not one of the crowd: nobody replaces her
	p.set_meta(&"lover", id)
	_protect(id, p)
	(p.get_node(^"Brain") as PedController).start_task(spot)
	women[id] = p
	return p

## She can't be hurt, only offended.
func _protect(id: StringName, p: CharacterPawn) -> void:
	p.health.damage_filter = func(e: DamageEvent) -> float:
		if e.source == player:
			_offend(id)
		return 0.0

func _offend(id: StringName) -> void:
	if not rel(id).counts(&"hurt", _now, 5.0):
		return
	stop_talk()
	rel(id).change(-10.0)
	var p := her_pawn(id)
	ui.bubble(p, _name(id), "Hey! What is WRONG with you?", 4.5, String(id).to_upper())
	Sfx.play(p, "pain_grunt_f", p.global_position + Vector3.UP * 1.5)
	ui.note("%s won't forget that" % _name(id))

# --- small things in passing --------------------------------------------------------------------

## The women who know him call out first when he comes by.
func _speak_first() -> void:
	for id: StringName in women:
		var p := her_pawn(id)
		if p == null or id == with_him or p.has_meta(&"going"):
			continue
		var d := p.global_position.distance_to(player.global_position)
		if d > 7.5 or _driving() or _now - float(_greeted.get(id, -INF)) < 75.0:
			continue
		_greeted[id] = _now
		if not ui.bubble(p, _name(id) if rel(id).scene > 0 else "", _hello(id), 4.5, String(id).to_upper()):
			_voice(p, "talk_f")

func _hello(id: StringName) -> String:
	var r := rel(id)
	if r.dating() and not r.apart:
		return Lovers.DEAR[id].pick_random()
	return "Oh. It's you." if r.apart else Lovers.of(id).hello.pick_random()

## Now and then a woman in the street likes the look of him.
func _stranger(dt: float) -> void:
	if is_instance_valid(_passer) and _passer_left > 0.0:
		_passer_left -= dt
		if _passer_left <= 0.0 or _passer.global_position.distance_to(player.global_position) > 9.0:
			_release_passer()
		return
	_flirt_t -= dt
	if _flirt_t > 0.0 or population == null or _driving() or _enemies_near(30.0) or with_him != &"":
		return
	for p in population.peds:
		if not is_instance_valid(p) or not p.get_meta(&"female", false):
			continue
		var b := p.get_node_or_null(^"Brain") as PedController
		var to := p.global_position - player.global_position
		if b == null or b.friend != null or b.state != PedController.State.WALK or not b.laps.is_empty() or to.length() > 5.5 \
				or to.normalized().dot(-player.global_basis.z) < 0.3:
			continue
		flirt_from(p)
		return

func flirt_from(p: CharacterPawn) -> void:
	_passer = p
	_passer_left = 7.0
	_passer_i = (_passer_i + 1) % Lovers.STREET.size() if _passer_i >= 0 else _rng.randi() % Lovers.STREET.size()
	_passer_line = Lovers.STREET[_passer_i]   # in turn: none twice before all were said
	_flirt_t = _rng.randf_range(70.0, 130.0)
	(p.get_node(^"Brain") as PedController).notice(player, 8.0, "wave_01")
	if not ui.bubble(p, "", _passer_line[0], 6.5, "STRANGER"):
		_voice(p, "giggle_f")

func _release_passer() -> void:
	_passer = null
	_passer_left = 0.0

func _answer_stranger() -> void:
	her = _passer
	talking = &"stranger"
	_begin()
	ui.speaker = "A stranger"
	ui.love = -1.0
	ui.stage = ""
	phase = &"ask"
	_scene = {}
	_beats = [[_passer_line[0], _passer_line[1].map(func(o: Array) -> Array: return [o[0], 0, o[1]])]]
	_beat = 0
	_ask()

# --- walking together ---------------------------------------------------------------------------

func invite(id: StringName) -> void:
	if with_him != &"" and with_him != id:
		part()
	var p := her_pawn(id)
	if p == null or with_him == id:
		return
	with_him = id
	p.remove_meta(&"going")
	var old := p.get_node_or_null(^"Brain")
	if old != null:
		old.name = "OldBrain"
		old.queue_free()
	companion = CompanionController.new()
	companion.name = "Brain"
	p.add_child(companion)
	companion.vehicle = func() -> Node3D: return controller.vehicle if controller != null else null
	companion.possess(p, p.get_node(^"PedAnimator") as PedAnimator, player)
	companion.offended = func() -> void: _offend(id)
	companion.fight_began.connect(func() -> void: _banter("fight"))
	companion.fight_ended.connect(_on_fight_ended)
	companion.went_down.connect(func() -> void: ui.note("%s is down: help her up" % _name(id)))
	_walk_t = 0.0
	_ambush_t = _rng.randf_range(25.0, 40.0)
	_banter_t = 20.0

## They part: she walks off home.
func part() -> void:
	if with_him == &"":
		return
	var id := with_him
	var p := her_pawn(id)
	with_him = &""
	date = {}
	ui.target_text = ""
	ui.target_at = Vector3.INF
	if p == null:
		return
	p.remove_from_group(&"companions")
	p.remove_meta(&"down")
	if not p.visible:   # out of the car
		companion.get_out()
	companion.name = "OldBrain"
	companion.queue_free()
	companion = null
	var a := p.get_node(^"PedAnimator") as PedAnimator
	a.rest()
	p.set_meta(&"going", true)
	var b := PedController.new()
	b.name = "Brain"
	b.anim = a
	b.network = population != null and population.streamer != null
	p.add_child(b)
	b.possess(p)
	p.pinned = false
	p.remove_from_group(&"peds")
	_protect(id, p)
	if b.network:
		var n := Sidewalks.nearest(p.global_position)
		b.start_walk(n, n)

## Close enough for that, and nothing between them.
func holds_hands(id: StringName) -> bool:
	return rel(id).scene >= HAND_IN_HAND and not rel(id).apart

func _together(dt: float) -> void:
	if controller != null:
		controller.pace = 0.0
	if with_him == &"":
		return
	if is_instance_valid(companion):
		companion.hand = holds_hands(with_him) and talking == &"" and not (player.has_node(^"PedAnimator")) and not player.motor.guarding and not player.weapons.is_swinging()
		if companion.holding() and controller != null:
			controller.pace = HAND_PACE   # hand in hand nobody jogs (Shift still runs, and lets go)
	var id := with_him
	var p := her_pawn(id)
	if p == null:
		with_him = &""
		date = {}
		return
	if companion.staying and p.global_position.distance_to(player.global_position) > 160.0:
		part()
		return
	var r := rel(id)
	if companion.state == CompanionController.State.FOLLOW and not companion.staying:
		_walk_t += dt
		if _walk_t >= 45.0:   # time together counts
			_walk_t = 0.0
			_feel(id, 1.5)
		_banter_t -= dt
		if _banter_t <= 0.0 and not _driving():
			_banter_t = _rng.randf_range(45.0, 80.0)
			_banter("idle")
	if _after_fight >= 0.0:
		_after_fight -= dt
		if _after_fight < 0.0 and not _enemies_near(25.0) and companion.state == CompanionController.State.FOLLOW and p.global_position.distance_to(player.global_position) < 12.0 \
				and player.motor.state == CharacterMotor.State.GROUNDED and not _driving():
			if r.ready_for_scene() and r.next_scene().where == "fight":
				_open(id)
				play_scene()
			return
	elif r.ready_for_scene() and r.next_scene().where == "fight" and date.is_empty() and not _driving():
		_ambush_t -= dt
		if _ambush_t <= 0.0:   # they are not left in peace
			_ambush_t = 90.0
			if ambush.is_valid():
				ambush.call()
	if not date.is_empty():
		_on_the_way()

func _on_fight_ended() -> void:
	if with_him == &"":
		return
	_banter("won")
	if rel(with_him).counts(&"fight", _now):
		_feel(with_him, 5.0)
	_after_fight = 3.5

var _amble: Array = []
var _amble_t := 0.0

## Something small between the two of them, line by line, while they walk.
func amble() -> void:
	_amble = (Lovers.AMBLE[with_him].pick_random() as Array).duplicate()
	_amble.push_front(0)
	_amble_t = 0.0

func _tick_amble(delta: float) -> void:
	if _amble.is_empty():
		return
	_amble_t -= delta
	if _amble_t > 0.0 or ui.talking():
		return
	var p := her_pawn(with_him) if with_him != &"" else null
	if p == null or talking != &"" or _amble.size() < 2 or ui.open or _enemies_near(16.0):
		_amble = []
		return
	var i: int = _amble[0]
	var line: String = _amble[1]
	_amble.remove_at(1)
	_amble[0] = i + 1
	var secs := maxf(2.0, line.length() * 0.065)
	var she := i % 2 == 0
	var spoken := ui.bubble(p if she else player, _name(with_him) if she else "Cole", line, secs + 1.0, String(with_him).to_upper() if she else "HIM")
	_amble_t = 0.35 if spoken else secs

func _banter(kind: String) -> void:
	if kind == "idle" and _rng.randf() < 0.75:
		amble()
		return
	var p := her_pawn(with_him)
	if p == null or talking != &"":
		return
	if not ui.bubble(p, _name(with_him), Lovers.of(with_him).banter[kind].pick_random(), 4.5, String(with_him).to_upper()):
		_voice(p, "talk_f")

# --- a date ---------------------------------------------------------------------------------------

func start_date(id: StringName, where: StringName) -> void:
	invite(id)
	var best: Venues = null
	for v in Venues.all():
		if v.kind == where and (best == null or v.origin.distance_to(player.global_position) < best.origin.distance_to(player.global_position)):
			best = v
	date = {id = id, where = where, seats = seats_at(best)}

## Two free places: a café table for two, or the bench by the park path.
static func seats_at(v: Venues) -> Array:
	if v.kind == &"cafe":
		return [{pos = v.at(Vector3(-10.85, 0, 14.5)), yaw = v.yaw(90), clip = "sit_table_idle_neutral_01"},
				{pos = v.at(Vector3(-9.15, 0, 14.5)), yaw = v.yaw(270), clip = "sit_table_idle_relaxed_01"}, v.at(Vector3(-10, 0, 17.2))]
	return [{pos = v.at(Vector3(-3.38, 0, -25.42)), yaw = v.yaw(90), clip = "sit_chair_idle_neutral_01"},
			{pos = v.at(Vector3(-3.38, 0, -24.58)), yaw = v.yaw(90), clip = "sit_chair_idle_relaxed_01"}, v.at(Vector3(0, 0, -25))]

func _on_the_way() -> void:
	var at: Vector3 = date.seats[0].pos
	var d := at.distance_to(player.global_position)
	ui.target_text = "Date with %s: walk to %s, %d m" % [_name(date.id), PLACES[date.where], int(d)]
	ui.target_at = at + Vector3.UP * 2.8
	var p := her_pawn(date.id)
	if d < DATE_ARRIVE and p != null and p.visible and not _driving() and not _enemies_near(25.0) and companion.state == CompanionController.State.FOLLOW \
			and p.global_position.distance_to(player.global_position) < 14.0 and player.motor.state == CharacterMotor.State.GROUNDED:
		_sit_down()

func _sit_down() -> void:
	var d := date
	_open(d.id)
	phase = &"wait"
	if _shot != null:
		_shot.low = true
		_shot.side_on = d.where == &"park"
		rig.glide(2.2)
	# they walk up to their seats and sit down
	var i := 0
	for p: CharacterPawn in [player, her]:
		var s: Dictionary = d.seats[i]
		var before: Vector3 = s.pos + Vector3.FORWARD.rotated(Vector3.UP, s.yaw) * 0.55 if d.where == &"park" else s.pos
		_walks.append(WalkTo.to_seat(p, _him if p == player else _her_anim(), [before], s.pos, s.yaw, s.clip))
		i += 1
	_arrived = func() -> void:
		_seated = true
		_after(0.8, play_scene)

var _walks: Array[WalkTo] = []
var _arrived := Callable()

func _tick_walks(delta: float) -> void:
	if _walks.is_empty():
		return
	_walks = _walks.filter(func(w: WalkTo) -> bool: return not w.step(delta))
	if _walks.is_empty() and _arrived.is_valid():
		var f := _arrived
		_arrived = Callable()
		f.call()

func _stand_up() -> void:
	var c: Vector3 = date.seats[2]
	var dir := Vector3.RIGHT
	player.teleport(Footing.near(player, c - dir * 0.6), atan2(-dir.x, -dir.z))
	her.teleport(Footing.near(her, c + dir * 0.6), atan2(dir.x, dir.z))
	_seated = false
	if _shot != null:
		_shot.low = false
		rig.glide(1.0)
	_him.play("idle_neutral_01", 0.0, 0.4)
	_her_anim().play("idle_neutral_01", 0.0, 0.4)

# --- the talk ---------------------------------------------------------------------------------------

func _her_anim() -> PedAnimator:
	return her.get_node(^"PedAnimator") as PedAnimator

func start_talk(id: StringName) -> void:
	if talking != &"" or her_pawn(id) == null:
		return
	_open(id)
	var r := rel(id)
	if r.rival != &"":
		_jealous()
	elif r.scene == 0:
		play_scene()
	else:
		_menu(_hello(id))

func _open(id: StringName) -> void:
	talking = id
	her = her_pawn(id)
	_greeted[id] = _now
	if story != null and story.pastimes != null:
		story.pastimes.quit()
	_begin()
	if story != null and story.profile.has("flowers"):   # bought in a shop, for her
		story.profile.set_flag("flowers", false)
		_feel(id, 4.0)
		ui.note("You give her the flowers")
	ui.speaker = Lovers.of(id).name
	_show_love()

func _begin() -> void:
	_gain = 0.0
	_learned.clear()
	_seated = false
	_scene = {}
	ui.journal = []
	ui.begin()
	player.intent = PawnIntent.new()
	player.velocity = Vector3.ZERO
	InputContexts.push(InputContexts.Context.MENU)
	_him = PedAnimator.borrow(player)
	player.pinned = true
	_him.play("idle_neutral_01", 0.0, 0.3)
	her.pinned = true
	her.velocity = Vector3.ZERO
	var b := her.get_node_or_null(^"Brain")
	if b is CompanionController:
		(b as CompanionController).held = true
	if b != null:
		b.set_physics_process(false)
	_her_anim().hold(&"")
	if rig != null:
		_shot.setup(player, her)
		rig.set_behaviour(_shot)
		rig.glide(0.9)
	if DisplayServer.get_name() != "headless":
		_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	talk_started.emit(talking)

## Ends the talk, whatever it was at (goodbye, or something hit him).
func stop_talk() -> void:
	if talking == &"":
		return
	var id := talking
	if _seated and is_instance_valid(her):
		_stand_up()
	talking = &""
	phase = &""
	_timer = -1.0
	_walks.clear()
	_arrived = Callable()
	_his = Callable()
	_spoken = false
	_let_go()
	Voice.hush()
	ui.end()
	if music != null:
		music.tender = false
	InputContexts.pop()
	if is_instance_valid(_him):
		_him.wake()
		_him.queue_free()
	player.pinned = false
	player.visible = true
	player.intent = PawnIntent.new()
	if is_instance_valid(her):
		her.visible = true
		var b := her.get_node_or_null(^"Brain")
		if b != null:
			b.set_physics_process(true)
		if b is CompanionController:
			(b as CompanionController).held = false
			her.pinned = false
		elif b is PedController:
			her.pinned = (b as PedController).state == PedController.State.TASK
	if rig != null:
		rig.set_behaviour(rig.behaviour_named("OrbitFollow"))
		rig.glide(1.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _mouse
	if id == &"stranger":
		_release_passer()
	save_game()
	talk_ended.emit(id)

## They turn to each other and stand at a good distance (closer for a hug or a kiss).
func _physics_process(delta: float) -> void:
	_tick_walks(delta)
	if talking == &"" or _seated or phase == &"wait" or not is_instance_valid(her):
		return
	var to := her.global_position - player.global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / d if d > 0.05 else -player.global_basis.z
	var k := 1.0 - exp(-7.0 * delta)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-dir.x, -dir.z), k)
	her.rotation.y = lerp_angle(her.rotation.y, atan2(dir.x, dir.z), k)
	var want := clampf(d, 0.95, 1.3)
	if _scene.get("close", false):
		want = CLOSE
	if phase == &"embrace":
		want = Closeness.GAP[Closeness.Kind.KISS if _scene.end == "kiss" else Closeness.Kind.HUG]
	player.global_position += dir * (d - want) * (1.0 - exp(-4.0 * delta))

func _after(secs: float, what: Callable) -> void:
	_timer = secs
	_next = what

func _show_love() -> void:
	var r := rel(talking)
	ui.love = r.love / 100.0
	ui.stage = r.stage()

func _feel(id: StringName, by: float) -> void:
	var got := rel(id).change(by)
	if got >= 1.0 or got <= -1.0:
		ui.note("%s  %s" % [_name(id), "likes that" if got > 0.0 else "is hurt"])
	if talking == id:
		_show_love()

func _voice(p: Node3D, sound: String) -> void:
	if is_instance_valid(p):
		Sfx.play(p, sound, p.global_position + Vector3.UP * 1.5, -6.0, 0.06)

func _say(line: String, answers: Array[String], mood := "talk") -> void:
	ui.ask(ui.speaker, line, answers)
	_spoken = Voice.play(&"STRANGER" if talking == &"stranger" else StringName(String(talking).to_upper()), line)
	_quiet = 0.0
	if not _spoken:
		_voice(her, "talk_f" if mood != "laugh" else "giggle_f")
	if _seated:
		_her_anim().play("sit_table_gestic_thoughtful" if date.where == &"cafe" else "sit_chair_gestic_thoughtful")
		return
	var clips := {talk = ["gestic_talk_relaxed_01", "gestic_talk_neutral_01", "gestic_talk_neutral_02"], sad = ["gestic_talk_sad_01"],
		laugh = ["gestic_laugh_low", "gestic_listen_excited_01"], cold = ["gestic_talk_angry_01"], soft = ["idle_touch_hair_01", "gestic_listen_relaxed_01"]}
	_her_anim().play((clips[mood] as Array).pick_random(), -1.0, 0.5)
	_him.play("gestic_listen_neutral_01", -1.0, 0.5)

## What he can say to her now.
func topics() -> Array:
	var r := rel(talking)
	var out: Array = []
	if r.apart:
		if r.love >= MAKE_UP:
			out.append([&"make_up", "Can we start again?"])
	elif r.ready_for_scene():
		var s := r.next_scene()
		match s.where:
			"": out.append([&"scene", "Can we talk? Just us.  (%s)" % s.title])
			"cafe", "park":
				if date.is_empty():
					out.append([&"date", "Go out with me. %s, now.  (%s)" % ["The café" if s.where == "cafe" else "The park", s.title]])
			"fight":
				if with_him != talking:
					out.append([&"come", "Walk with me tonight.  (%s)" % s.title])
	out.append([&"small", "How are you today?"])
	if not r.apart:
		out.append([&"flirt", "(flirt)"])
		if r.scene >= 1 and story != null and not _driving():
			out.append([&"walk", "Walk with me a bit."])
		if r.scene >= HUG_FROM:
			out.append([&"hug", "Come here.  (hug)"])
		if r.dating():
			out.append([&"whisper", "(whisper in her ear)"])
			out.append([&"kiss", "(kiss her)"])
		if r.scene >= NIGHT_FROM and story != null and not story.runner.active():
			out.append([&"night", "Let's not say good night.  (stay with her)"])
		if with_him == talking:
			out.append([&"stay", "Wait here for me." if not companion.staying else "Come on, let's go."])
			out.append([&"part", "Let's part here for now."])
		elif r.scene >= COMPANION_FROM and not out.any(func(o: Array) -> bool: return o[0] == &"come"):
			out.append([&"come", "Come with me."])
	out.append([&"bye", "See you soon."])
	if Flat.inside(player.global_position):   # up in his flat they stay where they are
		out = out.filter(func(o: Array) -> bool: return o[0] in Ringing.AT_HOME)
	return out

func _menu(line: String, mood := "talk") -> void:
	phase = &"menu"
	_acts.clear()
	var texts: Array[String] = []
	for t: Array in topics():
		_acts.append(t[0])
		texts.append(t[1])
	_say(line, texts, mood)

## His answer (from the screen, or a test).
func choose(i: int) -> void:
	if _his.is_valid():
		var then := _his
		_his = Callable()
		ui.speaker = _her_name
		if _shot != null and not _seated:
			_shot.setup(player, her)
		then.call()
		return
	if aloud and phase in [&"menu", &"ask"] and i >= 0 and i < ui.options.size():
		var line := Stage.aloud(ui.options[i])
		if line != "":
			_his = _chosen.bind(i)
			_her_name = ui.speaker
			var none: Array[String] = []
			ui.ask("Cole", line, none)
			_spoken = Voice.play(&"HIM", line)
			_quiet = 0.0
			if not _spoken:
				_voice(player, "talk_m")
			if not _seated:
				_him.play(["gestic_talk_relaxed_01", "gestic_talk_neutral_01", "gestic_talk_neutral_02"].pick_random(), -1.0, 0.4)
				_her_anim().play("gestic_listen_relaxed_01", -1.0, 0.5)
				if _shot != null:
					_shot.setup(her, player)
			return
	_chosen(i)

func _chosen(i: int) -> void:
	match phase:
		&"menu":
			if i < _acts.size():
				_do(_acts[i])
		&"ask":
			var opts: Array = _beats[_beat][1]
			if i >= opts.size():
				return
			var o: Array = opts[i]
			_gain += float(o[1])
			if o.size() > 3:
				_learned.append(o[3])
			phase = &"reply"
			var mood := "cold" if float(o[1]) < 0.0 else ("laugh" if String(o[2]).contains("Ha") or String(o[2]).contains("HA") else ("soft" if float(o[1]) >= 5.0 else "talk"))
			var none: Array[String] = []
			_say(o[2], none, mood)
		&"reply":
			_beat += 1
			if _beat < _beats.size():
				phase = &"ask"
				_ask()
			else:
				_beats_done()
		&"last":
			stop_talk()

func _ask() -> void:
	var b: Array = _beats[_beat]
	var texts: Array[String] = []
	for o: Array in b[1]:
		texts.append(o[0])
	phase = &"ask"
	_say(b[0] if talking == &"stranger" else rel(talking).line(b[0]), texts)

## The next chapter of their story.
func play_scene() -> void:
	var r := rel(talking)
	_scene = r.next_scene()
	_beats = _scene.beats
	_beat = 0
	ui.note(_scene.title)
	if music != null:
		music.tender = true
	_ask()

func _beats_done() -> void:
	if talking == &"stranger":
		stop_talk()
		return
	var r := rel(talking)
	if _scene.has("beats"):   # a chapter: it counts only when it was played to the end
		var index := r.scene
		for m in _learned:
			r.memory[m] = true
		r.finish_scene()
		_feel(talking, _gain)
		_show_love()
		if not date.is_empty():
			_stand_up()
			date = {}
			ui.target_text = ""
			ui.target_at = Vector3.INF
		_found_out()
		scene_finished.emit(talking, index)
		ui.note("%s: %s" % [_name(talking), r.stage()])
		Sfx.play(player, "love_up", player.global_position + Vector3.UP * 1.5, -4.0, 0.0)
		save_game()
		if _scene.end != "":
			_embrace(StringName(_scene.end))
			return
		_menu("So. Now you know." if index > 0 else "So. That's us introduced.", "soft")
		return
	if _scene.has("night"):
		_night()
		return
	if _scene.has("counts"):
		if r.counts(_scene.counts, _now):
			_feel(talking, _gain)
	_menu(["Anything else?", "Mm?", "Go on, I've got a minute."].pick_random(), "soft")

## One woman learns about the other: he has to face her next time.
func _found_out() -> void:
	if not rel(talking).dating() or rel(talking).apart:
		return
	for id in Lovers.IDS:
		if id != talking and rel(id).dating() and not rel(id).apart:
			rel(id).rival = talking

func _jealous() -> void:
	var r := rel(talking)
	phase = &"menu"
	_acts = [&"choose_her", &"honest", &"excuse"]
	var other := _name(r.rival)
	var texts: Array[String] = ["It's over with %s. I choose you." % other, "It's true. I'm sorry.", "It's not what it looked like."]
	_say(Lovers.JEALOUS[0] % other, texts, "cold")

func _do(act: StringName) -> void:
	var id := talking
	var r := rel(id)
	var d := r.data()
	var none: Array[String] = []
	match act:
		&"scene":
			play_scene()
		&"date":
			var where := StringName(r.next_scene().where)
			start_date(id, where)
			companion.held = true
			companion.set_physics_process(false)
			her.pinned = true
			phase = &"last"
			_say("%s? You're buying. Lead the way." % ("The café" if where == &"cafe" else "The park"), none, "soft")
		&"small":
			var t: Array = d.small[r.small % d.small.size()]
			r.small += 1
			_scene = {counts = &"small"}
			_gain = 0.0
			_beats = [t]
			_beat = 0
			_ask()
		&"flirt":
			var f: Array = d.flirt[r.flirts % d.flirt.size()]
			r.flirts += 1
			_scene = {counts = &"flirt"}
			_gain = 0.0
			var other: Array = d.flirt[r.flirts % d.flirt.size()]
			_beats = [["Mm? You have that look again.", [[f[0], 4, f[1]], [other[0], 3, other[1]], ["Nothing. I just like looking at you.", 3, "Then look. I'm not charging. Yet."]]]]
			_beat = 0
			_ask()
		&"whisper":   # close, and only for the two of them
			_scene = {counts = &"whisper", close = true}
			_gain = 0.0
			_beats = Nights.WHISPER[id][r.flirts % Nights.WHISPER[id].size()]
			r.flirts += 1
			_beat = 0
			if music != null:
				music.tender = true
			_ask()
		&"walk":
			stop_talk()
			walk(id)
		&"hug", &"kiss":
			_scene = {end = String(act)}
			if r.counts(act, _now, 90.0):
				_feel(id, 2.0)
			_embrace(act)
		&"night":
			_scene = {night = true, counts = &"night", close = true}
			_gain = 0.0
			_beats = [Nights.EVENING[id][r.flirts % Nights.EVENING[id].size()], Nights.DOOR[id]]
			_beat = 0
			if music != null:
				music.tender = true
			if story.daylight.mood == "day":
				story.daylight.set_mood("dusk")
			_ask()
		&"come":
			invite(id)
			companion.held = true
			companion.set_physics_process(false)
			her.pinned = true
			phase = &"last"
			_say("With you? Always." if r.dating() else "All right. Show me this city of yours.", none, "soft")
		&"stay":
			companion.staying = not companion.staying
			phase = &"last"
			_say("I'll be right here. Don't be a hero without me." if companion.staying else "Finally. My feet were getting cold.", none)
		&"part":
			phase = &"last"
			_say("Come home in one piece." if r.dating() else "It was nice. See you around.", none, "soft")
			talk_ended.connect(func(_i: StringName) -> void: part(), CONNECT_ONE_SHOT)
		&"make_up":
			r.apart = false
			_scene = {end = "hug"}
			_embrace(&"hug")
		&"choose_her":
			var rival := r.rival
			r.rival = &""
			rel(rival).apart = true
			rel(rival).rival = &""
			rel(rival).change(-25.0)
			_feel(id, 4.0)
			_menu("Then tell her yourself. And then come back, and be here. ...All right. All right.", "sad")
		&"honest", &"excuse":
			r.rival = &""
			r.apart = true
			_feel(id, -12.0 if act == &"honest" else -30.0)
			phase = &"last"
			_say(Lovers.JEALOUS[1 if act == &"honest" else 2], none, "sad" if act == &"honest" else "cold")
			if with_him == id:
				talk_ended.connect(func(_i: StringName) -> void: part(), CONNECT_ONE_SHOT)
		_:
			stop_talk()

## The two of them down the street, side by side, talking about nothing and everything.
func walk(id: StringName) -> void:
	var p := her_pawn(id)
	var n := 1 if not story.profile.has("walked_%s_1" % id) else (2 if not story.profile.has("walked_%s_2" % id) else 1 + int(_now) % 2)
	var m := StoryBook.talk_of("strolls", "%s_%d" % [id, n])
	if p == null or m.is_empty():
		return
	story.profile.love_gain = 0.0
	story.stage.hands = holds_hands(id)
	story.stage.play(m.steps[0].lines, {StringName(String(id).to_upper()): p}, func() -> void:
		var first: bool = not story.profile.has("walked_%s_%d" % [id, n])
		story.profile.set_flag("walked_%s_%d" % [id, n])
		_feel(id, story.profile.love_gain * (1.0 if first else 0.25))
		story.profile.feel(1.0)
		if id != with_him and is_instance_valid(p):   # she strolls home from there
			with_him = id
			companion = CompanionController.new()
			p.add_child(companion)
			part())

func _let_go() -> void:
	for c in _two:
		if is_instance_valid(c):
			c.kind = Closeness.Kind.NONE
	_two.clear()

## One kiss at the door.
func _night() -> void:
	_kiss_at_the_door.call_deferred()

func _kiss_at_the_door() -> void:
	if talking == &"":
		return
	phase = &"embrace"
	_scene = {end = "kiss"}
	ui.text = ""
	ui.options = []
	if _shot != null:
		_shot.side_on = true
	_two = Closeness.pair(player, her)
	for c in _two:
		c.kind = Closeness.Kind.KISS
	Sfx.play(player, "kiss", player.global_position + Vector3.UP * 1.6, -8.0, 0.05)
	_after(3.2, func() -> void:
		_let_go()
		_close_the_door())

## The door closes behind them. The camera stays outside: it goes up over the roofs, the night
## passes over the city, and it comes down again in the morning.
func _close_the_door() -> void:
	var id := talking
	phase = &"wait"
	ui.text = ""
	ui.options = []
	story.stage.lift(2.6, -6.0)
	Sfx.play(player, "heartbeat", player.global_position + Vector3.UP * 1.3, -6.0, 0.0)
	story.remark.call_deferred(&"love")
	_after(2.6, func() -> void:
		player.visible = false
		her.visible = false
		var today: bool = story.daylight.hour < 8.0   # it was after midnight already
		story.daylight.go_to(8.0, 3.5)
		_after(4.2, _the_morning.bind(id, today)))

func _the_morning(id: StringName, today := false) -> void:
	player.visible = true
	her.visible = true
	if not today:
		story.profile.day += 1
	story.profile.feel(4.0)
	player.health.reset()
	story.save()
	ui.note("The next morning")
	if rig != null:
		story.stage.come_down(_shot, 2.6)
	_scene = {counts = &"morning"}
	_beats = [Nights.MORNING[id][story.profile.day % Nights.MORNING[id].size()]]
	_beat = 0
	_after(2.0 if rig != null else 0.05, _ask)

func _embrace(kind: StringName) -> void:
	phase = &"embrace"
	_scene = {end = String(kind)}
	ui.text = ""
	ui.options = []
	if music != null:
		music.tender = true
	if _shot != null:
		_shot.side_on = true
	_him.play("idle_neutral_01", 0.0, 0.9)
	_her_anim().play("idle_neutral_01", 0.0, 0.9)
	_two = Closeness.pair(player, her)
	_close(kind)

## They have stepped up to each other: now the arms, and the lips.
func _close(kind: StringName) -> void:
	for c in _two:
		c.kind = Closeness.Kind.KISS if kind == &"kiss" else Closeness.Kind.HUG
	_after(1.0, func() -> void:
		Sfx.play(player, "heartbeat", player.global_position + Vector3.UP * 1.3, -6.0, 0.0)
		if kind == &"kiss":
			Sfx.play(player, "kiss", player.global_position + Vector3.UP * 1.6, -8.0, 0.05)
		_after(4.4, func() -> void:
			_let_go()
			if _shot != null:
				_shot.side_on = false
			_menu(["...Hi.", "Stay a little longer.", "Mm. I needed that."].pick_random(), "soft")))

# --- what he can look up, and the save -----------------------------------------------------------

## A row for each woman: {name, about, stage, love, hint}.
func journal() -> Array:
	var out: Array = []
	for id in Lovers.IDS:
		var r := rel(id)
		var d := r.data()
		var place: String = {&"cafe": "Café Rosa", &"hospital": "the City Hospital", &"park": "City Park", &"school": "the City School"}[d.venue]
		var hint := "Get closer: talk, flirt, walk and fight together"
		if r.scene == 0:
			hint = "Somebody worth meeting: %s" % place
		elif r.rival != &"":
			hint = "She has heard about %s" % _name(r.rival)
		elif r.apart:
			hint = "She needs time. Be kind to her, then ask again"
		elif not r.scenes_left():
			hint = "She is yours, and you are hers"
		elif r.ready_for_scene():
			match r.next_scene().where:
				"": hint = "There is something she wants to tell you"
				"cafe", "park": hint = "Ask her out"
				_: hint = "Take her along through the city"
		out.append({name = d.name if r.scene > 0 else "?", about = "%d, %s" % [d.age, d.about] if r.scene > 0 else "", stage = r.stage(), love = r.love / 100.0,
			hint = hint, here = "with you" if id == with_him else place})
	return out

func to_dict() -> Dictionary:
	var out := {"version": 1, "women": {}}
	for id in Lovers.IDS:
		out.women[String(id)] = rel(id).to_dict()
	return out

func from_dict(d: Dictionary) -> void:
	var w: Dictionary = d.get("women", {})
	for id in Lovers.IDS:
		if w.get(String(id)) is Dictionary:
			rel(id).from_dict(w[String(id)])

func save_game() -> void:
	if save_path.is_empty():
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))

func load_game() -> void:
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if d is Dictionary:
		from_dict(d)
