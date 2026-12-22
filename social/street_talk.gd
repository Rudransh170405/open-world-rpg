class_name StreetTalk
extends Node
## Anybody in the street can be talked to (E): each has a temper and a job that decide what they
## say, about their day, the cracks and what they have heard, and they notice what Cole has done
## and what he is turning into. Now and then somebody says something as he passes. The words are
## in data/talk/street.talk.

const FILE := "res://data/talk/street.talk"
const RANGE := 2.3
const TEMPERS: Array[StringName] = [&"warm", &"sour", &"scared", &"bold"]
const NAMES_F := ["Marta", "Ilona", "Greta", "Sofia", "Anneke", "Dina", "Petra", "Hanna", "Nadia", "Vera", "Clara", "Judith"]
const NAMES_M := ["Pavel", "Emil", "Marcus", "Tomas", "Aldo", "Reza", "Felix", "Anton", "Victor", "Hugo", "Samir", "Leon"]

static var _rows: Array = []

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

func _nearest() -> CharacterPawn:
	var s := story
	if s.busy() or not s.runner._on_foot() or s.romance._enemies_near(16.0) or s.player.weapons.is_swinging() or (s.player.carry != null and s.player.carry.holding()):
		return null
	var best: CharacterPawn = null
	var d := RANGE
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

func _say_in_passing(dt: float) -> void:
	_bark -= dt
	if _bark > 0.0 or story.busy() or story.runner.active():
		return
	_bark = _rng.randf_range(12.0, 26.0)
	for p in story.population.peds:
		if is_instance_valid(p) and p.get_node_or_null(^"Brain") is PedController and p.global_position.distance_to(story.player.global_position) < 9.0:
			story.romance.ui.bubble(p, "", words(person(p), &"bark", _rng.randi() % 7), 4.5)
			Sfx.play(p, "talk_f" if p.get_meta(&"female", false) else "talk_m", p.global_position + Vector3.UP * 1.5, -9.0, 0.08)
			return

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
	var ask := [opt.call("How are you?", words(who, &"life", turn)), opt.call("What do you make of the cracks?", words(who, &"cracks", turn)),
			opt.call("Heard anything?", words(who, &"rumour", turn + 1))]
	var again := ask.duplicate()
	if story.profile.money >= 10 and turn == 0:
		again.append(opt.call("(give $10)", words(who, &"thanks", 0), "", "money-10,hum+1"))
	for o: Dictionary in ask:   # after one answer, one more question if he likes
		o.lines.append({kind = &"choice", options = again.filter(func(a: Dictionary) -> bool: return a.text != o.text).map(func(a: Dictionary) -> Dictionary:
			return {text = a.text, when = "", fx = a.fx, lines = [a.lines[0], say.call(words(who, &"bye"))]}) + [{text = "I'll let you go.", when = "", fx = "", lines = [say.call(words(who, &"bye"))]}]})
	story.stage.play([say.call(words(who, &"hello", turn)), {kind = &"choice", options = ask + [{text = "Nothing. Good day.", when = "", fx = "", lines = []}]}], {&"PED": p}, _over)

func _over() -> void:
	story.stage.names = {}
	if is_instance_valid(with):
		with.remove_meta(&"seated")
		var b := with.get_node_or_null(^"Brain") as PedController
		if b != null:
			b._think = 0.0
	with = null
