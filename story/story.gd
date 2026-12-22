class_name Story
extends Node
## The game around the fights: which mission or job is on, what is offered where, the journal (M),
## the day's end at home, training, the people in the street, trouble that finds him, what his
## powers cost him, and the save file.

signal mission_done(id: String)

const OFFER_RANGE := 3.5
const COST := {&"laser_eyes": 0.05}      ## humanity per use; any other power COST_ANY
const COST_ANY := 0.03
const COST_ULTIMATE := 1.0

var player: CharacterPawn
var population: PopulationManager
var controller: PlayerController
var romance: Romance
var rig: CameraRig
var music: MusicPlayer
var world: Node
var save_path := ""
var show_hud: Callable             ## Game: bars and help on or off

var profile := Profile.new()
var hud: StoryHud
var stage: Stage
var runner: MissionRunner
var daylight: Daylight
var talk: StreetTalk
var trouble: Trouble
var job := &""                     ## the career whose job is on, "" = the main story or nothing
var pinned_job := &""              ## the career marked in the journal

var _offer := {}

func _ready() -> void:
	daylight = Daylight.new()
	daylight.name = "Daylight"
	add_child(daylight)
	if world != null:
		daylight.setup(world)
	hud = StoryHud.new()
	hud.name = "StoryHud"
	hud.profile = profile
	hud.player = player
	add_child(hud)
	stage = Stage.new()
	stage.name = "Stage"
	stage.player = player
	stage.rig = rig
	stage.ui = romance.ui
	stage.profile = profile
	stage.music = music
	stage.daylight = daylight
	add_child(stage)
	stage.setup()
	runner = MissionRunner.new()
	runner.name = "MissionRunner"
	for k: String in ["player", "population", "controller", "romance", "stage", "hud", "profile", "daylight"]:
		runner.set(k, get(k))
	add_child(runner)
	runner.finished.connect(_on_finished)
	runner.step_started.connect(_on_step)
	talk = StreetTalk.new()
	talk.name = "StreetTalk"
	talk.story = self
	add_child(talk)
	trouble = Trouble.new()
	trouble.name = "Trouble"
	trouble.story = self
	add_child(trouble)
	romance.story = self
	romance.scene_finished.connect(func(id: StringName, i: int) -> void:
		profile.feel(3.0)
		profile.set_flag("met_%s" % id)
		if i >= 2:
			profile.set_flag("love_%s" % id))
	player.powers.used.connect(func(id: StringName) -> void: profile.feel(-float(COST.get(id, COST_ANY))))
	player.ultimate.struck.connect(func() -> void: profile.feel(-COST_ULTIMATE))
	Events.damaged.connect(_on_damaged)
	profile.changed.connect(apply_body)
	if save_path != "" and profile.read(save_path):
		_resume()
	Voice.enabled = profile.voices
	apply_body()

func _exit_tree() -> void:
	Voice.hush()
	save()

func save() -> void:
	if save_path != "":
		profile.write(save_path)

## His training shows: more health, more energy, harder hits.
func apply_body() -> void:
	if player.health.max_health != profile.max_health():
		var share := player.health.fraction()
		player.health.max_health = profile.max_health()
		if not player.health.dead:
			player.health.health = player.health.max_health * share
	player.weapons.damage_scale = profile.damage_scale()
	player.powers.max_energy = Powers.MAX_ENERGY * profile.max_energy_scale()

func _on_damaged(victim: Node, e: DamageEvent, _dealt: float) -> void:
	if e.source == player and victim is CharacterPawn and victim.has_meta(&"person") and not victim.is_in_group(&"enemies") and not victim.has_meta(&"story"):
		profile.feel(-2.0)

# --- missions ---------------------------------------------------------------------------------

## The next mission of the main story, {} when it is over.
func next_mission() -> Dictionary:
	for m: Dictionary in StoryBook.main():
		if not profile.done.has(m.id):
			return m
	return {}

func begin(m: Dictionary, career := &"") -> void:
	job = career
	if career == &"":
		_heart()
		profile.mission = m.id
		profile.step = 0
	save()
	runner.start(m)

## Who he loves most, for the scenes that ask (heart_ID, or heart_none).
func _heart() -> void:
	var best := &"none"
	var most := 0.0
	for id in Lovers.IDS:
		profile.flags.erase("heart_%s" % id)
		var r := romance.rel(id)
		if r.dating() and not r.apart and r.love > most:
			most = r.love
			best = id
	profile.flags.erase("heart_none")
	profile.set_flag("heart_%s" % best)

func _resume() -> void:
	var m := next_mission()
	if profile.mission != "" and not m.is_empty() and m.id == profile.mission:
		runner.start.call_deferred(m, clampi(profile.step, 0, m.steps.size() - 1))

func _on_step(i: int) -> void:
	if job == &"":
		profile.step = i
		save()

func _on_finished(m: Dictionary) -> void:
	profile.pay(m.pay)
	Sfx.play(player, "mission_done", player.global_position + Vector3.UP * 1.5, -3.0, 0.0)
	if job != &"":
		var r := profile.rank(job)
		if r < StoryBook.jobs(job).size():
			profile.jobs[String(job)] = r + 1
		romance.ui.note("%s: %s   +$%d" % [Careers.ALL[job].name, Careers.rank_name(job, profile.rank(job)), m.pay])
		job = &""
	else:
		profile.done[m.id] = true
		profile.mission = ""
		profile.step = 0
		romance.ui.note("%s   +$%d" % [m.title, m.pay])
	if daylight.mood != "day" and next_mission().is_empty():
		daylight.set_mood("day")
	save()
	mission_done.emit(m.id)

## Something else has him: no offers, no small talk.
func busy() -> bool:
	return stage.playing or romance.talking != &"" or player.health.dead or runner.phase == &"failed"

func on_respawn() -> void:
	if runner.active():
		runner.retry()

# --- every frame ------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	hud.hidden = stage.playing or romance.talking != &""
	if busy():
		romance.claimed = stage.playing or player.health.dead
		return
	if Input.is_action_just_pressed("journal"):
		toggle_journal()
	if not hud.journal.is_empty():
		_journal_keys()
		return
	_look_for_offers()
	romance.claimed = runner.claims_e or not _offer.is_empty()
	if runner.claims_e:
		romance.ui.prompt = runner.prompt
	elif not _offer.is_empty():
		romance.ui.prompt = "E   " + _offer.text
		if Input.is_action_just_pressed("interact") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
			(_offer.act as Callable).call()

## What can be started: the next mission, the careers, his flat and the trainer.
func offers() -> Array:
	var out: Array = []
	if not runner.active():
		var m := next_mission()
		if not m.is_empty():
			out.append({pos = Places.pos(m.place), text = m.title, act = begin.bind(m), color = StoryHud.GOLD, far = true})
		for id: StringName in Careers.ALL:
			var j := Careers.next_job(id, profile.rank(id))
			out.append({pos = Places.pos(j.place), text = "%s: %s" % [Careers.ALL[id].name, j.title], act = begin.bind(j, id), color = StoryHud.VIOLET, far = id == pinned_job})
		out.append({pos = Places.pos(&"home"), text = "go home and rest", act = rest, color = Color(0.7, 0.9, 1), far = false})
	out.append({pos = Places.pos(&"gym") + Vector3(3.5, 0, 0), text = "train", act = train, color = Color(0.6, 1, 0.7), far = false})
	return out

func _look_for_offers() -> void:
	_offer = {}
	hud.offers = []
	var best := OFFER_RANGE
	for o: Dictionary in offers():
		var d := player.global_position.distance_to(o.pos)
		if o.far or d < 90.0:
			hud.offers.append([o.pos, o.text, o.color, true] if o.far else [o.pos, o.text, o.color])
		if d < best and runner._on_foot() and not romance._enemies_near(18.0):
			best = d
			_offer = o

## At home: sleep until morning or until night.
func rest() -> void:
	var lines := StoryBook.parse("=== home | Home | home\n*\n-- Two rooms, one window. The kettle still works.\n- (sleep until morning)\n  ( fade )\n  ( light day )\n  -- You sleep. For once nobody whispers.\n- (sleep until dark)\n  ( fade )\n  ( light night )\n  -- You wake when the lamps come on.\n- (not now)")[0].steps[0].lines as Array
	lines[1].options[0].act = _slept
	lines[1].options[1].act = _slept
	stage.play(lines, {})

func _slept() -> void:
	profile.day += 1
	profile.feel(2.0)
	player.health.reset()
	save()

## The trainer at the open gym: money for a stronger body.
func train() -> void:
	var opts: Array = []
	for s: StringName in Profile.STATS:
		var lv := int(profile.stats[s])
		var what: String = {&"body": "+15 health", &"fury": "+8% damage", &"spirit": "+12% energy"}[s]
		var full := lv >= Profile.STAT_MAX
		var can := not full and profile.money >= profile.price(s)
		opts.append({text = "%s %d/%d   %s   %s" % [Profile.STATS[s], lv, Profile.STAT_MAX, what, "as far as it goes" if full else "$%d" % profile.price(s)], when = "", fx = "",
				lines = [{kind = &"tell", text = "You sweat, you swear, you get better." if can else ("There is nothing left to teach you here." if full else "You can't pay for that yet."), when = ""}],
				act = profile.train.bind(s)})
	opts.append({text = "Leave it", when = "", fx = "", lines = []})
	stage.play([{kind = &"tell", text = "The trainer looks you up and down. You have $%d." % profile.money, when = ""}, {kind = &"choice", options = opts}], {})

# --- the journal --------------------------------------------------------------------------------

func toggle_journal() -> void:
	if not hud.journal.is_empty():
		hud.journal = []
		InputContexts.pop()
		return
	hud.journal = journal()
	hud.pick = 0
	InputContexts.push(InputContexts.Context.MENU)

func journal() -> Array:
	var out: Array = []
	var m := next_mission()
	if m.is_empty():
		out.append(["The story is told.", "The city is still there, and so are you.", StoryHud.GOLD, &""])
	else:
		out.append([m.title, "%s  (%s)" % [m.about, Places.shown(m.place)], StoryHud.GOLD, &"story"])
	if runner.active():
		out.append(["Give up: %s" % runner.mission.title, "You can start it again at its place.", Color(1, 0.6, 0.55), &"abort"])
	for id: StringName in Careers.ALL:
		var c: Dictionary = Careers.ALL[id]
		out.append([c.name + ("   (marked)" if pinned_job == id else ""), "%s.  %s  At %s." % [Careers.rank_name(id, profile.rank(id)).capitalize(), c.about, Places.shown(Careers.next_job(id, profile.rank(id)).place)], StoryHud.VIOLET, id])
	var st := PackedStringArray()
	for s: StringName in Profile.STATS:
		st.append("%s %d" % [Profile.STATS[s], int(profile.stats[s])])
	out.append(["Day %d.  $%d.  You are %s." % [profile.day, profile.money, profile.mood()], ", ".join(st) + ".  Train at the open gym, rest at your flat.", Color.WHITE, &""])
	out.append(["Spoken lines: %s" % ("on" if profile.voices else "off"), "Uses the computer's own voices.", Color.WHITE, &"voices"])
	return out

func _journal_keys() -> void:
	if Input.is_action_just_pressed("ui_down"):
		hud.pick = (hud.pick + 1) % hud.journal.size()
	elif Input.is_action_just_pressed("ui_up"):
		hud.pick = posmod(hud.pick - 1, hud.journal.size())
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		pick_entry(hud.journal[hud.pick][3])

func pick_entry(id: StringName) -> void:
	match id:
		&"voices":
			profile.voices = not profile.voices
			Voice.enabled = profile.voices
		&"abort":
			runner.abort()
			job = &""
			profile.mission = ""
			profile.step = 0
		&"story", &"":
			pinned_job = &""
		_:
			pinned_job = id if pinned_job != id else &""
	hud.journal = journal()
	hud.pick = mini(hud.pick, hud.journal.size() - 1)
