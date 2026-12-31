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
var weather: Weather
var talk: StreetTalk
var trouble: Trouble
var hunt: Hunt                    ## Meridian looks for him
var pastimes: Pastimes            ## what he does because he feels like it
var job := &""                     ## the career whose job is on, "" = the main story or nothing
var pinned_job := &""              ## the career marked in the journal

var phone := false                ## a call is on
var on_hold := false              ## the menu is open: nothing begins by itself yet
var auto := false                 ## the first day runs from one thing to the next (not in tests)
var tram_stop: TramStop
var flat: Flat
var own_life: OwnLife             ## clothes, the flat, his car, who rings him
var _offer := {}
var _calls := {}
var _car_seen := false
var _idle := 0.0
var _calm := 9.0
var _chatter := 0.0
var _own_time := 0.0              ## s since the story last held the light

## Things the narrator says once, when they happen for the first time.
const REMARKS := {
	&"car": "He'd want me to say that he was only borrowing it.",
	&"run_over": "He told me he didn't see them. I'm not sure I believed him.",
	&"fly": "And then there was the flying. He was dreadful at it at first. He'll deny that.",
	&"roof": "He liked it up there. Nobody up there wants anything from you.",
	&"rich": "Five hundred. He'd never had five hundred at one time in his life. He bought a better umbrella. He lost it.",
	&"hollow": "He'd begun to look at people as if they were furniture. That's what the fire does. He didn't notice. I did.",
	&"whole": "He laughed that day, out loud, in the middle of the street. He'd nearly forgotten how.",
	&"idle": "Take your time. I've got the whole bench.",
	&"free": "You can go straight on, of course. Or you can look round a bit. He did.",
	&"night": "He hadn't slept that well for weeks.",
	&"love": "I'm not going to describe that. There are things that a gentleman looks at the ducks for.",
	&"traffic": "They stop for him, have you noticed? They never used to. It's the look on his face.",
	&"dance": "I've seen storks land with more grace. But he went back. That's the thing about him. He went back.",
	&"country": "He'd lived there all his life, and he'd never once gone past the last bus stop. There was a lot of it, he said. Of the outside.",
	&"swim": "He swam as if he'd learned it from a book. But he swam.",
	&"rain": "It rains a good deal there. He'd tell you he doesn't mind it. He minds it.",
	&"storm": "He counted the seconds between the flash and the bang. Everybody does. I still do.",
	&"hunted": "Meridian had told everybody the same thing. If you see something strange, ring us. And people did. He couldn't even be angry with them.",
	&"hunted_after": "Lorne was gone by then. But somebody still answered the phone at Meridian, and somebody still paid.",
	&"got_away": "They walked right past him. He told me that he'd counted their shoes.",
	&"hunt_won": "That was the last they sent for a while. I think they'd run out of people who wanted to go.",
	&"mountain": "You can see the whole city from up there. He looked for his own window. He says that he found it.",
}
## What the narrator says outside the scripts: the flat, the trainer.
const TOLD := ["Two rooms, one window, and a kettle that still works.", "He slept. For once nobody whispered.", "He woke when the lamps came on.",
	"He sweated, he swore, and he got better.", "There was nothing left that they could teach him here.", "He couldn't pay for that yet.", "The trainer looked him up and down. Money first, he said."]
const CALL := "Who do you want to call?"
const AGAIN := ["No, no. That's not how it went. Let me go back a bit.", "And that would have been the end of it. But it wasn't. Again.", "He says that he slipped. We'll say that he slipped."]

const TAKEN := "They emptied his pockets and left him where he was. They only wanted him to know that they could."

func _ready() -> void:
	daylight = Daylight.new()
	daylight.name = "Daylight"
	add_child(daylight)
	if world != null:
		daylight.setup(world)
	daylight.player = player
	daylight.new_day.connect(func() -> void: profile.day += 1)
	weather = Weather.new()
	weather.name = "Weather"
	weather.focus = player
	weather.light = daylight
	if world != null:
		weather.ground = world.get_node_or_null("Terrain3D") as Node3D
	add_child(weather)
	daylight.weather = weather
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
	stage.weather = weather
	add_child(stage)
	stage.setup()
	if population != null:
		stage.streamer = population.streamer
		stage.bits.population = population
	_build_places()
	runner = MissionRunner.new()
	runner.name = "MissionRunner"
	for k: String in ["player", "population", "controller", "romance", "stage", "hud", "profile", "daylight"]:
		runner.set(k, get(k))
	add_child(runner)
	stage.bits.person = runner.actor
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
	hunt = Hunt.new()
	hunt.name = "Hunt"
	hunt.story = self
	add_child(hunt)
	pastimes = Pastimes.new()
	pastimes.name = "Pastimes"
	pastimes.story = self
	add_child(pastimes)
	pastimes.bits = CityBits.new()
	pastimes.bits.name = "CityBits"
	pastimes.bits.focus = func() -> Vector3: return player.global_position
	add_child(pastimes.bits)
	pastimes.outdoors = Outdoors.new()
	pastimes.outdoors.name = "Outdoors"
	pastimes.outdoors.story = self
	add_child(pastimes.outdoors)
	own_life = OwnLife.new()
	own_life.name = "OwnLife"
	own_life.story = self
	add_child(own_life)
	pastimes.home = own_life
	romance.story = self
	romance.scene_finished.connect(func(id: StringName, i: int) -> void:
		profile.feel(3.0)
		profile.set_flag("met_%s" % id)
		if i >= 2:
			profile.set_flag("love_%s" % id))
	player.powers.used.connect(func(id: StringName) -> void: profile.feel(-float(COST.get(id, COST_ANY))))
	player.ultimate.struck.connect(func() -> void: profile.feel(-COST_ULTIMATE))
	Events.damaged.connect(_on_damaged)
	stage.ended.connect(func() -> void:
		stage.on_phone = false
		if _coming != &"":
			_come())
	profile.changed.connect(apply_body)
	if save_path != "" and profile.read(save_path):
		_catch_up()
		daylight.go_to(profile.hour, 0.01)
		if not on_hold:
			_resume()
	Voice.enabled = profile.voices
	apply_body()

## His flat on the roof, and the tram stop on Harbour Street.
func _build_places() -> void:
	var where: Node = world if world != null else player.get_parent()
	flat = Flat.new()
	where.add_child(flat)
	where.add_child(Stairwell.new())
	tram_stop = TramStop.new()
	where.add_child(tram_stop)

## A story begun before there was a first day: that day is behind him.
func _catch_up() -> void:
	if (profile.done.keys() + [profile.mission]).any(func(k: String) -> bool: return k.begins_with("m")):
		_skip_day()

func _skip_day() -> void:
	for m: Dictionary in StoryBook.main():
		if m.id.begins_with("p"):
			profile.done[m.id] = true
	profile.set_flag("ordinary", false)
	profile.set_flag("rift")

func started() -> bool:
	return not profile.done.is_empty() or profile.mission != ""

func go_on() -> void:
	on_hold = false
	_resume()

## From the beginning: the first morning, or the day he comes back.
func start_new(skip_day: bool) -> void:
	on_hold = false
	runner.abort()
	if romance.with_him != &"":
		romance.part()
	if save_path != "":
		for p: String in [save_path, romance.save_path]:
			if FileAccess.file_exists(p):
				DirAccess.copy_absolute(p, p + ".old")
	job = &""
	romance.forget()
	var keep := profile.voices
	profile.from_dict(Profile.new().to_dict())
	profile.voices = keep
	if skip_day:
		_skip_day()
		daylight.go_to(profile.hour)
	else:
		profile.set_flag("ordinary")
		begin(next_mission())
	save()

func _exit_tree() -> void:
	Voice.hush()
	save()

func save() -> void:
	if daylight != null:
		profile.hour = daylight.hour
	if save_path != "":
		profile.write(save_path)

## His training shows: more health, more energy, harder hits.
func apply_body() -> void:
	player.ordinary = profile.has("ordinary")
	if player.ordinary and player.weapons.index != 0:
		player.weapons.equip(0)
	if tram_stop != null:
		tram_stop.broken = profile.done.has("p07") and not (profile.done.has("m20") and not profile.has("end_king"))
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
		_light_for(m)
	save()
	runner.start(m)

## The main story keeps its own time of day: it begins in the light the part before it ended in.
func _light_for(m: Dictionary) -> void:
	var mood := "day"
	for b: Dictionary in StoryBook.main():
		if b.id == m.id:
			break
		mood = StoryBook.last_light(b, mood)
	if mood in ["day", "dusk", "night"]:
		daylight.set_mood(mood, 5.0)

## Nobody holds the light any more: the clock goes on. In the main story the weather is what the
## script says.
func _time_goes_on(delta: float) -> void:
	daylight.running = not on_hold
	weather.quiet = on_hold or runner.active() and job == &""
	var holds := on_hold or runner.active() or stage.playing or stage.flying() or romance.talking != &""
	_own_time = 0.0 if holds else _own_time + delta
	if daylight.held and _own_time > 1.2:
		daylight.release()
	if _own_time > 1.2 and weather.forced != &"":
		weather.forced = &""
		weather.hang = false
	if population != null:
		var h := daylight.hour
		var night := smoothstep(21.5, 24.0, h) if h > 12.0 else 1.0 - smoothstep(4.5, 7.0, h)
		population.share = 1.0 if holds and job == &"" else (1.0 - 0.45 * night) * (1.0 - 0.4 * Weather.rain_now)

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
		_light_for(m)
		runner.start.call_deferred(m, clampi(profile.step, 0, m.steps.size() - 1))

func _on_step(i: int) -> void:
	if job == &"":
		profile.step = i
		save()

func _on_finished(m: Dictionary) -> void:
	if job == &"side":
		job = &""
		if m.id == "velvet":
			remark(&"dance")
		profile.feel(1.0)
		save()
		mission_done.emit(m.id)
		return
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
		romance.ui.note("%s   +$%d" % [m.title, m.pay] if m.pay > 0 else m.title)
		apply_body()
	if m.id.begins_with("p") and auto:
		begin.call_deferred(next_mission())
	elif m.id == "m01":
		remark.call_deferred(&"free")
	save()
	mission_done.emit(m.id)

## Something else has him: no offers, no small talk.
func busy() -> bool:
	return stage.playing or stage.flying() or pastimes.active() and not pastimes.roaming() or romance.talking != &"" or player.health.dead or runner.phase == &"failed"

func on_respawn() -> void:
	narrate(TAKEN if hunt.took else AGAIN.pick_random())
	hunt.took = false
	if runner.active():
		runner.retry()

# --- every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_watch(delta)
	_time_goes_on(delta)
	if population != null:
		population.empty = daylight.mood == "other"
	if daylight.held and daylight.mood == "other" and runner.active():   # the streets hang in the sky as long as he is there
		OtherSide.round_him(self, runner.here())
	elif daylight.mood != "other":
		get_tree().call_group(&"other_side", &"queue_free")
	hud.clock = "" if daylight.held else "%s, %s" % [daylight.clock(), Weather.SHOWN[weather.shown()]]
	hud.hidden = stage.playing or romance.talking != &""
	_calm += delta
	if busy():
		_calm = 0.0   # the E that ended a talk begins nothing new
		romance.claimed = stage.playing or pastimes.active() or player.health.dead
		return
	if Input.is_action_just_pressed("phone") and hud.journal.is_empty() and InputContexts.is_active(InputContexts.Context.ON_FOOT):
		if own_life.phone.who != &"":
			own_life.phone.answer()
		else:
			call_somebody()
		return
	if Input.is_action_just_pressed("ideas") and hud.journal.is_empty() and InputContexts.is_active(InputContexts.Context.ON_FOOT) and runner._on_foot() and not romance._enemies_near(18.0):
		pastimes.ideas()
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
		if _calm > 0.8 and Input.is_action_just_pressed("interact") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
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
		if Flat.inside(player.global_position):
			out = [{pos = Flat.ORIGIN + Vector3(-2.3, 0, -1.7), text = "lie down", act = rest, color = Color(0.7, 0.9, 1), far = false, near = 1.4}]
			return out
		for m2: Dictionary in StoryBook.talk("side"):
			if side_open(m2.id):
				out.append({pos = Places.pos(m2.place) + Vector3(2.5, 0, 0), text = m2.title, act = begin.bind(m2, &"side"), color = Color(1, 0.6, 0.8), far = false})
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
		if d < minf(best, o.get("near", OFFER_RANGE)) and runner._on_foot() and not romance._enemies_near(18.0):
			best = d
			_offer = o
	if _offer.is_empty() and runner._on_foot() and not romance._enemies_near(18.0):   # nothing of the story here: what the place has
		best = OFFER_RANGE
		var shown := pastimes.offers()
		for o: Dictionary in shown:
			var d := player.global_position.distance_to(o.pos)
			if d < minf(best, o.near):
				best = d
				_offer = o
		shown = shown.filter(func(o: Dictionary) -> bool: return not o.quiet)
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_squared_to(player.global_position) < b.pos.distance_squared_to(player.global_position))
		for o: Dictionary in shown.slice(0, 4):
			hud.offers.append([o.pos, o.text, o.color])
	var his := own_life.garage.car()
	if his != null and his.driver == null and runner._on_foot() and his.global_position.distance_to(player.global_position) < 60.0:
		hud.offers.append([his.global_position + Vector3.UP, "your car", Garage.MARK])
	if not runner.active() and player.global_position.y < 4.0 and player.global_position.distance_to(Stairwell.doorstep()) < 90.0:
		hud.offers.append([Stairwell.doorstep(), "your house: up the stairs", Color(0.7, 0.9, 1)])

func side_open(id: String) -> bool:
	match id:
		"jonas": return profile.done.has("m05") and not profile.done.has("m10")   # what he did comes out in m10
		"bench": return profile.done.has("m20")
	return true

# --- the narrator ---------------------------------------------------------------------------------

## Says something once in this story.
func remark(id: StringName) -> void:
	if stage.playing or on_hold or romance.talking != &"" or romance.ui.talking() or profile.has("said_%s" % id):
		return
	profile.flags["said_%s" % id] = true
	narrate(REMARKS[id])

func narrate(line: String) -> void:
	var spoken := Voice.play(Voice.NARRATOR, line)
	romance.ui.caption("", line, Voice.length + 0.6 if spoken else 2.0 + line.length() * 0.065)

func _watch(delta: float) -> void:
	_chatter -= delta
	if _chatter > 0.0 or on_hold or stage.playing or runner.active() and runner.mission.id.begins_with("p"):
		return
	_chatter = 1.0
	if controller != null and controller.vehicle != null:
		remark(&"car")
	elif player.motor.flying():
		remark(&"fly" if player.global_position.y < 40.0 else &"roof")
	elif player.motor.swimming():
		remark(&"swim")
	elif player.velocity.length() < 0.1:
		_idle += 1.0
		if _idle > 45.0:
			remark(&"idle")
	else:
		_idle = 0.0
	var at := player.global_position
	if maxf(absf(at.x), absf(at.z)) > Land.OUT:
		remark(&"country")
		if at.distance_to(Places.pos(&"viewpoint")) < 40.0:
			remark(&"mountain")
	if not Flat.inside(at) and Weather.rain_now > 0.5:
		remark(&"storm" if weather.now.rain > 0.95 and profile.has("said_rain") else &"rain")
	if profile.money >= 500:
		remark(&"rich")
	if profile.humanity < 28.0:
		remark(&"hollow")
	elif profile.humanity > 82.0:
		remark(&"whole")

# --- the phone --------------------------------------------------------------------------------------

func contacts() -> Array:
	var out: Array = [[&"JONAS", "Jonas"], [&"LENA", "Lena"]]
	for id in Lovers.IDS:
		if romance.rel(id).scene >= 1 and not romance.rel(id).apart:
			out.append([StringName(String(id).to_upper()), Lovers.of(id).name.get_slice(" ", 0)])
	return out

## P: whom he can ring up.
func call_somebody() -> void:
	var opts: Array = []
	if own_life.garage.park() != null:
		opts.append({text = "(the petrol station: have my car brought)", when = "", fx = "", lines = [{kind = &"do", words = ["sfx", "phone_ring"], when = ""}, {kind = &"do", words = ["wait", "1.1"], when = ""}, {kind = &"choice", options = own_life.garage.calls()}]})
	for c: Array in contacts():
		opts.append({text = "(call %s)" % c[1], when = "", fx = "", lines = [{kind = &"do", words = ["sfx", "phone_ring"], when = ""}, {kind = &"do", words = ["wait", "1.1"], when = ""}] + _call(c[0])})
	if opts.size() > 6:
		opts = opts.slice(0, 5) + [{text = "(somebody else)", when = "", fx = "", lines = [{kind = &"choice", options = opts.slice(5)}]}]
	opts.append({text = "(put it away)", when = "", fx = "", lines = []})
	stage.names[&"SELLER"] = "The car dealer"
	stage.on_phone = true
	stage.play([{kind = &"tell", text = CALL, when = ""}, {kind = &"choice", options = opts}], {})

func _call(who: StringName) -> Array:
	var n: int = _calls.get(who, 0)
	_calls[who] = n + 1
	if who == &"JONAS" or who == &"LENA":
		var m := StoryBook.talk_of("phone", String(who).to_lower())
		var open: Array = m.steps.filter(func(s: Dictionary) -> bool: return s.when == "" or profile.allows(s.when))
		return open[n % open.size()].lines.duplicate()
	var id := StringName(String(who).to_lower())
	var r := romance.rel(id)
	var say := func(w: StringName, t: String) -> Dictionary: return {kind = &"say", who = w, text = t, when = ""}
	var d := Lovers.of(id)
	var a: Array = d.flirt[n % d.flirt.size()]
	var b: Array = d.flirt[(n + 1) % d.flirt.size()]
	var opts: Array = [{text = a[0], when = "", fx = "", lines = [say.call(who, a[1])]}, {text = b[0], when = "", fx = "", lines = [say.call(who, b[1])]}]
	if r.scene >= Romance.COMPANION_FROM and romance.with_him != id and not runner.active():
		opts.append({text = Lovers.COME[id][0], when = "", fx = "", lines = [say.call(who, Lovers.COME[id][1])], act = func() -> void: _coming = id})
	if r.dating() and own_life.phone.guest.is_empty() and own_life.phone.meet.is_empty() and romance.with_him != id and not Flat.inside(player.global_position):
		opts.append({text = Calls.OVER, when = "", fx = "", lines = [say.call(who, Calls.OVER_YES)], act = own_life.phone.comes_over.bind(id)})
	own_life.phone.met(id)
	var hello: String = Lovers.DEAR[id][n % Lovers.DEAR[id].size()] if r.dating() else d.hello[n % d.hello.size()]
	return [say.call(who, hello), {kind = &"choice", options = opts}]

var _coming := &""

## She said she'd come: round the next corner she is.
func _come() -> void:
	var id := _coming
	_coming = &""
	var p := romance.her_pawn(id)
	if p == null or p.global_position.distance_to(player.global_position) > 30.0:
		if p != null:
			p.queue_free()
			romance.women.erase(id)
		var back := -player.global_basis.z * -7.0
		p = romance.appear(id, {pos = stage.stand_at(player.global_position + back) + Vector3.UP * 0.05, yaw = player.rotation.y, clips = ["idle_neutral_01"], role = &"", hold = &""})
	romance.invite(id)

# --- sleep and training -------------------------------------------------------------------------------

## At home: sleep until morning or until night.
func rest() -> void:
	var lines := StoryBook.parse("=== home | Home | home\n*\n-- Two rooms, one window, and a kettle that still works.\n- (sleep until morning)\n  ( fade )\n  ( light morning )\n  -- He slept. For once nobody whispered.\n- (sleep until dark)\n  ( fade )\n  ( light night )\n  -- He woke when the lamps came on.\n- (not now)")[0].steps[0].lines as Array
	lines[1].options[0].act = _slept.bind(7.5)
	lines[1].options[1].act = _slept.bind(22.0)
	remark.call_deferred(&"night")
	stage.play(lines, {})

## Until hour h: the next day, if that hour is over today.
func _slept(h: float) -> void:
	if daylight.hour >= h:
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
		opts.append({text = "(%s %d/%d   %s   %s)" % [Profile.STATS[s], lv, Profile.STAT_MAX, what, "as far as it goes" if full else "$%d" % profile.price(s)], when = "", fx = "",
				lines = [{kind = &"tell", text = TOLD[3] if can else (TOLD[4] if full else TOLD[5]), when = ""}],
				act = profile.train.bind(s)})
	opts.append({text = "(leave it)", when = "", fx = "", lines = []})
	stage.play([{kind = &"tell", text = TOLD[6], when = ""}, {kind = &"choice", options = opts}], {})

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
	out.append(["Spoken lines: %s" % ("on" if profile.voices else "off"), "Everybody's voice, and the narrator's.", Color.WHITE, &"voices"])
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
