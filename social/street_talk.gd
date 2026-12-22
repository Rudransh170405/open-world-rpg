class_name StreetTalk
extends Node
## Anybody in the street can be talked to (E): each has a temper and a job that decide what they
## say, about their day, the cracks and what they have heard, and they notice what Cole has done
## and what he is turning into. Now and then somebody says something as he passes. The words are
## in data/talk/street.talk.

const FILE := "res://data/talk/street.talk"
const RANGE := 2.3
const HAIL_RANGE := 9.0
const TEMPERS: Array[StringName] = [&"warm", &"sour", &"scared", &"bold"]
const NAMES_F := ["Marta", "Ilona", "Greta", "Sofia", "Anneke", "Dina", "Petra", "Hanna", "Nadia", "Vera", "Clara", "Judith"]
const NAMES_M := ["Pavel", "Emil", "Marcus", "Tomas", "Aldo", "Reza", "Felix", "Anton", "Victor", "Hugo", "Samir", "Leon"]

const OVERHEARD := "res://data/talk/overheard.talk"
## Cole's side of it.
const GREET := ["Hey. Got a minute?", "Morning. Or whatever it is.", "Hi. Sorry to bother you.", "Evening."]
const ASKS := {
	life = ["How's your day?", "You all right?", "Busy?"],
	cracks = ["What do you make of the cracks?", "Seen any cracks round here?", "Aren't you scared of them?"],
	rumour = ["Heard anything?", "Anything going on?", "What's the word on the street?"],
}
## O: a word in passing, kind or not, without stopping (Shift+O: not).
const HAIL := ["Morning.", "Evening.", "Hey there.", "Nice day for it.", "Mind how you go."]
const RUDE := ["What are you looking at?", "Out of my way.", "Nobody asked you.", "Did you lose a bet with that hat?"]
const LEAVE := ["I'll let you go.", "Take care.", "Nothing. Have a good one."]

static var _rows: Array = []
static var _heard: Array = []

var story: Story
var near: CharacterPawn
var with: CharacterPawn
var _look := 0.0
var _bark := 15.0
var _rng := RandomNumberGenerator.new()

## [who, when, condition, words]
static func rows() -> Array:
	if _rows.is_empty():
		for l in FileAccess.get_file_as_string(FILE).split("\n"):
			if l.begins_with("#") or not l.contains("|"):
				continue
			var p := l.split("|")
			var when := p[1].strip_edges()
			_rows.append([StringName(p[0].strip_edges()), StringName(when.get_slice("[", 0)), when.get_slice("[", 1).trim_suffix("]") if when.contains("[") else "", p[2].strip_edges()])
	return _rows

## Little exchanges between two people: [first, second, first ...]
static func overheard() -> Array:
	if _heard.is_empty():
		for l in FileAccess.get_file_as_string(OVERHEARD).split("\n"):
			if not l.begins_with("#") and l.contains(" / "):
				_heard.append(l.split(" / "))
	return _heard

## Whose recordings speak for this person.
static func key(p: CharacterPawn) -> String:
	return ("f_" if p.get_meta(&"female", false) else "m_") + String(person(p).temper)

func _ready() -> void:
	_rng.randomize()

## Who somebody is: made up once, kept as long as they are about.
static func person(p: CharacterPawn) -> Dictionary:
	if not p.has_meta(&"self"):
		var r := RandomNumberGenerator.new()
		r.seed = p.get_instance_id()
		var names: Array = NAMES_F if p.get_meta(&"female", false) else NAMES_M
		var role := &"street"
		for k: StringName in PedCast.ROLES:
			if p.get_meta(&"person", "") in PedCast.ROLES[k]:
				role = k
		p.set_meta(&"self", {name = names[r.randi() % names.size()], temper = TEMPERS[r.randi() % 4], role = role, seed = r.randi(), told = 0})
	return p.get_meta(&"self")

## What this person says on `topic`; a line whose condition holds comes before the plain ones.
func words(who: Dictionary, topic: StringName, turn := 0) -> String:
	var plain: Array[String] = []
	var special: Array[String] = []
	for tag: StringName in [who.temper, who.role, &"any"]:
		for r: Array in rows():
			if r[0] != tag or r[1] != topic:
				continue
			if r[2] == "":
				plain.append(r[3])
			elif story.profile.allows(r[2]):
				special.append(r[3])
		if tag != &"any" and not (plain.is_empty() and special.is_empty()):
			break
	var from := special if not special.is_empty() and (turn % 2 == 0 or plain.is_empty()) else plain
	return from[(int(who.seed) + turn) % from.size()] if not from.is_empty() else "..."

func _process(delta: float) -> void:
	_exchange(delta)
	_wave(delta)
	if Input.is_action_just_pressed("greet") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
		greet(Input.is_key_pressed(KEY_SHIFT))
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		near = _nearest()
		_say_in_passing(0.2)
	if near == null or not is_instance_valid(near) or story.busy() or not story.hud.journal.is_empty() or story.romance.claimed or story.romance._near != null:
		return
	story.romance.ui.prompt = "E   talk"
	if Input.is_action_just_pressed("interact") and InputContexts.is_active(InputContexts.Context.ON_FOOT):
		start(near)

var _hand: Reach
var _hand_t := 0.0

## He says a word to whoever is in front of him, raises a hand, and gets what he gave.
func greet(rude: bool) -> void:
	var p := _nearest(HAIL_RANGE)
	if p == null:
		return
	var who := person(p)
	var line: String = RUDE[_rng.randi() % RUDE.size()] if rude else HAIL[[0, 2, 3, 4][_rng.randi() % 4] if story.daylight.mood == "day" else [1, 2, 4][_rng.randi() % 3]]
	story.romance.ui.bubble(story.player, "", line, 2.2, "HIM")
	story.romance.ui.bubble(p, "", words(who, &"rude" if rude else &"hail", _rng.randi() % 60), 3.0, key(p))
	var b := p.get_node(^"Brain") as PedController
	if rude:
		story.profile.feel(-1.0)
		b.notice(story.player, 4.0, {&"warm": "gestic_shrug_01", &"sour": "gestic_talk_angry_01", &"scared": "idle_nervous_01", &"bold": "gestic_talk_angry_01"}[who.temper])
	else:
		if not who.has("hailed"):
			story.profile.feel(0.5)
		who.hailed = true
		b.notice(story.player, 3.0, "wave_01" if who.temper != &"sour" else "idle_neutral_01")
		if _hand == null:
			_hand = Reach.of(story.player)
		_hand.palm = &"front"
		_hand_t = 1.1

func _wave(delta: float) -> void:
	if _hand == null:
		return
	_hand_t -= delta
	var p := story.player
	if _hand_t > 0.0:
		_hand.one("Right", p.global_position + p.global_basis.x * (0.34 + 0.05 * sin(_hand_t * 14.0)) - p.global_basis.z * 0.22 + Vector3.UP * 1.62)
	elif _hand_t > -0.4:
		_hand.rest()
	else:
		_hand.queue_free()
		_hand = null

func _nearest(d := RANGE) -> CharacterPawn:
	var s := story
	if s.busy() or not s.runner._on_foot() or s.romance._enemies_near(16.0) or s.player.weapons.is_swinging() or (s.player.carry != null and s.player.carry.holding()):
		return null
	var best: CharacterPawn = null
	for p in s.population.peds:
		if not is_instance_valid(p) or p.health.dead or p.has_meta(&"story"):
			continue
		var b := p.get_node_or_null(^"Brain") as PedController
		var to := p.global_position - s.player.global_position
		if b == null or b.state == PedController.State.FLEE or not b.laps.is_empty() or to.length() > d or to.normalized().dot(-s.player.global_basis.z) < 0.3:
			continue
		d = to.length()
		best = p
	return best

var _lately: Array[String] = []   ## what was called after him: not the same again so soon

func _fresh(p: CharacterPawn) -> String:
	var line := ""
	for i in 8:
		line = words(person(p), &"bark", _rng.randi() % 60)
		if not line in _lately:
			break
	_lately.append(line)
	if _lately.size() > 6:
		_lately.pop_front()
	return line

func _say_in_passing(dt: float) -> void:
	_bark -= dt
	if _bark > 0.0 or story.busy() or story.runner.active():
		return
	_bark = _rng.randf_range(12.0, 26.0)
	for p in story.population.peds:
		if is_instance_valid(p) and p.get_node_or_null(^"Brain") is PedController and p.global_position.distance_to(story.player.global_position) < 9.0:
			var b := p.get_node(^"Brain") as PedController
			if b.chat != null and b.chat.members.size() > 1:   # two who stand talking: he hears a bit of it
				_two = b.chat.members.slice(0, 2)
				_lines = overheard()[_next_heard()]
				_i = 0
				_t = 0.0
				return
			if not story.romance.ui.bubble(p, "", _fresh(p), 4.5, key(p)):
				Sfx.play(p, "talk_f" if p.get_meta(&"female", false) else "talk_m", p.global_position + Vector3.UP * 1.5, -9.0, 0.08)
			return

var _heard_at := -1

func _next_heard() -> int:   # one after the other: none twice before he has heard them all
	_heard_at = (_heard_at + 1) % overheard().size() if _heard_at >= 0 else _rng.randi() % overheard().size()
	return _heard_at

var _two: Array = []            ## the two he overhears, and where they are in it
var _lines := PackedStringArray()
var _i := 0
var _t := 0.0

func _exchange(delta: float) -> void:
	if _two.is_empty():
		return
	_t -= delta
	if _t > 0.0 or story.romance.ui.talking():
		return
	var ok := _i < _lines.size() and not story.busy()
	for b: Variant in _two:
		ok = ok and is_instance_valid(b) and b.chat != null and is_instance_valid(b.pawn) and b.pawn.global_position.distance_to(story.player.global_position) < 14.0
	if not ok:
		_two = []
		return
	var who := (_two[_i % 2] as PedController).pawn
	(_two[0] as PedController).chat.speaks(_two[_i % 2])
	var line := _lines[_i]
	var secs := maxf(2.2, line.length() * 0.065)
	_t = 0.35 if story.romance.ui.bubble(who, "", line, secs + 1.0, ("f_" if who.get_meta(&"female", false) else "m_") + ("one" if _i % 2 == 0 else "two")) else secs
	_i += 1

## A little scene for this temper that he hasn't heard yet; nothing when he has heard them all.
func little_scene(p: CharacterPawn, who: Dictionary) -> Array:
	var kinds := ["f", who.temper] if p.get_meta(&"female", false) and story.romance.with_him == &"" and int(who.seed) % 3 == 0 else [who.temper]
	for k: String in kinds:
		var fresh := StoryBook.talk("chats").filter(func(m: Dictionary) -> bool: return String(m.id).begins_with(k + "_") and not _told.has(m.id))
		if not fresh.is_empty():
			var m: Dictionary = fresh[int(who.seed) % fresh.size()]
			_told[m.id] = true
			return m.steps[0].lines
	return []

var _told := {}

## "Morning." isn't said at night.
func greeting() -> String:
	var mood := story.daylight.mood
	return GREET[[0, 1, 2][_rng.randi() % 3] if mood == "day" else [0, 2, 3][_rng.randi() % 3]]

func start(p: CharacterPawn) -> void:
	var who := person(p)
	var turn := int(who.told)
	who.told = turn + 1
	with = p
	var b := p.get_node(^"Brain") as PedController
	var sits := not b.spot.is_empty() and String(b.spot.clips[0]).begins_with("sit")
	if sits:
		p.set_meta(&"seated", true)
	story.stage.names = {&"PED": who.name}
	var say := func(t: String) -> Dictionary: return {kind = &"say", who = &"PED", text = t, when = ""}
	var opt := func(t: String, answer: String, when := "", fx := "") -> Dictionary: return {text = t, when = when, fx = fx, lines = [say.call(answer)]}
	var r := int(who.seed) + turn
	var pick := func(a: Array) -> String: return a[r % a.size()]
	var ask := [opt.call(pick.call(ASKS.life), words(who, &"life", turn)), opt.call(pick.call(ASKS.cracks), words(who, &"cracks", turn)),
			opt.call(pick.call(ASKS.rumour), words(who, &"rumour", turn + 1))]
	var again := ask.duplicate()
	if story.profile.money >= 10 and turn == 0:
		again.append(opt.call("(give $10)", words(who, &"thanks", 0), "", "money-10,hum+1"))
	for o: Dictionary in ask:   # after one answer, one more question if he likes
		o.lines.append({kind = &"choice", options = again.filter(func(a: Dictionary) -> bool: return a.text != o.text).map(func(a: Dictionary) -> Dictionary:
			return {text = a.text, when = "", fx = a.fx, lines = [a.lines[0], say.call(words(who, &"bye"))]}) + [{text = pick.call(LEAVE), when = "", fx = "", lines = [say.call(words(who, &"bye"))]}]})
	var voice := key(p)
	story.stage.voice_of = func(n: StringName) -> StringName: return StringName(voice) if n == &"PED" else n
	var scene_: Array = little_scene(p, who) if turn == 0 else []
	if scene_.is_empty():
		scene_ = [{kind = &"say", who = &"HIM", text = greeting(), when = ""}, say.call(words(who, &"hello", turn)), {kind = &"choice", options = ask + [{text = pick.call(LEAVE), when = "", fx = "", lines = []}]}]
	story.stage.play(scene_, {&"PED": p}, _over)

func _over() -> void:
	story.stage.names = {}
	story.stage.voice_of = Callable()
	if is_instance_valid(with):
		with.remove_meta(&"seated")
		var b := with.get_node_or_null(^"Brain") as PedController
		if b != null:
			b._think = 0.0
	with = null
