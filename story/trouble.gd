class_name Trouble
extends Node
## Things that happen while he is just walking about: a crack opens near somebody in the street,
## a hurt person who could use a warm hand, a purse and the man running off with it. Ignoring it
## is allowed, and has its price.

const GAP := Vector2(100.0, 190.0)

const CRIES: Array[String] = ["Help! HELP! It's opening!", "Please... somebody. My leg."]
const THIEF := "Out of my way!"
const CAUGHT := "All right, all right! Take it. It's hers anyway."
const THANKS: Array[String] = ["I thought that was it. I thought... thank you.", "My children won't believe me. I hardly do.",
	"It's warm. It stopped hurting. What ARE you?", "God. You just... Thank you. Thank you."]

var story: Story
var kind := &""                 ## what is going on
var who: CharacterPawn
var foes: Array[CharacterPawn] = []
var crack: Crack
var _wait := 80.0
var _t := 0.0
var _heal := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func _process(delta: float) -> void:
	var s := story
	if s.runner.active():
		if kind != &"":
			_over()
		return
	if s.on_hold or s.player.ordinary:
		return
	if s.busy() or not s.hud.journal.is_empty():
		return
	if kind == &"":
		if s.hunt.level > 0:   # one thing at a time
			return
		_wait -= delta
		if _wait <= 0.0 and s.runner._on_foot() and not s.romance._enemies_near(40.0) and s.romance.date.is_empty():
			start([&"crack", &"hurt", &"thief"].pick_random())
		return
	_t += delta
	if not is_instance_valid(who) or _t > 100.0 or MissionRunner._flat(who.global_position, s.player.global_position) > 90.0:
		if kind == &"hurt" or kind == &"crack":
			s.profile.feel(-0.5)
		_over()
		return
	s.hud.offers.append([who.global_position, {&"crack": "Help!", &"hurt": "somebody is hurt", &"thief": "Stop him!"}[kind], Color(1, 0.5, 0.45), true])
	foes = foes.filter(func(f: CharacterPawn) -> bool: return is_instance_valid(f) and not f.health.dead)
	match kind:
		&"crack":
			if foes.is_empty():
				_thanks(THANKS.slice(0, 2).pick_random(), 25, 1.5)
		&"thief":
			if who.health.dead or who.health.fraction() < 0.98:
				_thanks(CAUGHT, 30, 0.5)
		&"hurt":
			if who.global_position.distance_to(s.player.global_position) < 2.4:
				s.romance.claimed = true
				s.romance.ui.prompt = "hold E   warm hands on the wound"
				if Input.is_action_pressed("interact"):
					_heal += delta
					s.hud.progress = _heal / 3.0
					if _heal >= 3.0:
						s.player.powers.energy = maxf(0.0, s.player.powers.energy - 25.0)
						_thanks(THANKS.slice(2).pick_random(), 0, 2.5)
				else:
					_heal = 0.0
					s.hud.progress = -1.0

## Picks somebody near and lets it happen to them. False if the street is empty.
func start(k: StringName) -> bool:
	_wait = 12.0
	var best: CharacterPawn = null
	for p in story.population.peds:
		if not is_instance_valid(p) or p.health.dead:
			continue
		var b := p.get_node_or_null(^"Brain") as PedController
		var d := p.global_position.distance_to(story.player.global_position)
		if b != null and b.state == PedController.State.WALK and b.laps.is_empty() and b.friend == null and d > 10.0 and d < 45.0:
			best = p
			break
	if best == null:
		return false
	kind = k
	who = best
	_t = 0.0
	_heal = 0.0
	var brain := who.get_node(^"Brain") as PedController
	var at := who.global_position
	match k:
		&"crack":
			crack = Crack.open_at(who.get_parent(), story.runner._spot(at, 5.0))
			for i in 2:
				var e := Shades.spawn(who.get_parent(), EnemyController.Kind.BRAWLER, story.runner._spot(at, 6.0), 0.0)
				foes.append(e)
			brain.scare(crack.global_position, 5.0)
			story.romance.ui.bubble(who, "", CRIES[0], 5.0, _key())
		&"hurt":
			brain.notice(story.player, 100.0, "crouch_idle")
			story.romance.ui.bubble(who, "", CRIES[1], 6.0, _key())
		&"thief":
			brain.scare(story.player.global_position, 60.0)
			story.romance.ui.bubble(who, "", THIEF, 4.0, "m_sour" if _key() == "m_scared" else "f_sour")
	Sfx.play(who, "ped_scream" if who.get_meta(&"female", false) else "ped_yell", at + Vector3.UP * 1.5)
	return true

func _key() -> String:
	return "f_scared" if who.get_meta(&"female", false) else "m_scared"

func _thanks(line: String, money: int, soul: float) -> void:
	if is_instance_valid(who):
		story.romance.ui.bubble(who, "", line, 6.0, _key() if line != CAUGHT else ("m_sour" if _key() == "m_scared" else "f_sour"))
		var b := who.get_node_or_null(^"Brain") as PedController
		if b != null and not who.health.dead:
			b.notice(story.player, 6.0, "gestic_talk_relaxed_01")
	if kind == &"crack":   # it isn't always the money
		story.profile.set_flag("known_hero")
	story.profile.pay(money)
	story.profile.feel(soul)
	story.save()
	Sfx.play(story.player, "task_done", story.player.global_position + Vector3.UP, -5.0, 0.0)
	_over()

func _over() -> void:
	kind = &""
	who = null
	if is_instance_valid(crack):
		crack.close()
	crack = null
	foes.clear()
	story.hud.progress = -1.0
	_wait = _rng.randf_range(GAP.x, GAP.y)
