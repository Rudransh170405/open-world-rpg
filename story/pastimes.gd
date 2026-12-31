class_name Pastimes
extends Node
## What Cole does because he feels like it: pull-ups, a meal, a dance, a bench in the sun. No
## mission is needed and none is in the way. He walks up to the place, does it for as long as he
## likes (E: once more), and a step in any direction ends it; the camera stays in the player's hand.
##
## An entry (PastimePlaces) has `do`:
##   reps    one E, one repetition: clip, secs (0 = as long as the clip), stat it trains, unit, and
##           what he holds on to: bar (pull-ups), dips, barbell, curls
##   flow    goes on by itself, E changes the step: clips; hit (a bag); look (people come to watch)
##   sit     seat, clips; E changes how he sits
##   act     one thing that takes secs: clip, hold, prop, price
##   hoop    throw at `ring` when the mark is in the middle
##   order   menu: what the place has (data/city/menus.txt); a café has a table for it
##           wage: he gets paid for it (four times a day)
##   swing   bar: the swing hangs from it (CityBits); E pushes it higher
##   path    path, times, clips: down a slide
##   knock, poster   somebody opens, or doesn't; something to read
##   fuel    fills up the car that stands at the pump
##   ride, cinema, hotel
##   fish    catch (sea, lake): E casts, and strikes when the float goes under
##   and what is done out in the country, each an Activity of its own (OWN; story/outdoors)

const OWN := {&"horse": preload("res://story/outdoors/riding.gd"), &"boat": preload("res://story/outdoors/boating.gd"), &"chop": preload("res://story/outdoors/chopping.gd"),
	&"milk": preload("res://story/outdoors/milking.gd"), &"hay": preload("res://story/outdoors/haying.gd"), &"roast": preload("res://story/outdoors/roasting.gd"),
	&"sleep_out": preload("res://story/outdoors/sleeping_out.gd"), &"skip": preload("res://story/outdoors/skipping.gd"), &"photo": preload("res://story/outdoors/snapshot.gd"),
	&"tin": preload("res://story/outdoors/tin_opening.gd"),
	&"dress": preload("res://story/life/dressing.gd"), &"cook": preload("res://story/life/cooking.gd"), &"guitar": preload("res://story/life/guitar_playing.gd"),
	&"water": preload("res://story/life/watering.gd"), &"paint": preload("res://story/life/painting.gd"), &"record": preload("res://story/life/record_playing.gd"), &"spray": preload("res://story/life/spraying.gd")}
const DANCES := ["dancing_neutral", "dancing_cool", "dancing_silly", "avatar/Hip Hop Dancing"]
const BLUE := Color(0.6, 0.95, 0.85)
const SEEN := 17.0                ## m: from here his eye falls on what can be done
const SWEAT := 50                 ## repetitions for the first free step of a stat
const CALM_A_DAY := 10.0          ## what quiet things can give back in a day
const BITES := 5
const THINK := "What does he feel like doing?"
const BUS := "The bus comes when it comes. Where to?"
const RESULTS := {
	&"full": "He'd eaten standing up for a year. It tastes different when you sit down. Try it.",
	&"strong": "Nobody was watching. That's when it counts, he told me. He'd counted out loud.",
	&"crowd": "People had stopped to look. He noticed, and got worse, and they liked him better for it.",
	&"hoops": "Three in a row. He looked round to see if anybody had seen it. A dog had.",
	&"bench": "He sat down for no reason at all. I've always said that's the best one.",
	&"fish": "He stood there for an hour with a stick and a string, and he said that it was the best hour of the week.",
	&"beast": "It was the first talk he'd had in weeks where the other one didn't want anything.",
}
const RIDES := [[&"market", "the market"], [&"gym", "the park and the open gym"], [&"night_cafe", "the Night Café"], [&"club", "the Velvet"], [&"harbour_school", "Harbour School"], [&"home", "home"]]
const COUNTRY := [[&"village", "Saltmere, the village"], [&"old_harbour", "the old harbour"], [&"beach", "the beach"], [&"farm", "Miller's Farm"], [&"lake", "the lake"], [&"viewpoint", "Kestrel Point, up in the mountains"]]
const SHIFTS := 4                 ## so often a day there is work for him, unasked
const KNOCKS := [
	"Nobody was at home. But the curtain moved.",
	"A lady opened. She thought that he was the plumber, and she was so disappointed that he looked at her tap anyway.",
	"A little boy opened the door and said that his mother says there's nobody at home.",
	"A man in a dressing gown said thank you, but they already had a religion.",
	"Behind the door a dog barked, and somebody said, 'Quiet, Princess.' It didn't sound like a Princess.",
	"An old lady gave him a biscuit through the gap in the door. She didn't ask who he was. She said he looked thin.",
	"Nobody opened. There were three locks on that door, and two of them were new.",
	"Somebody was practising the trumpet in there. They couldn't have heard him. Nobody could hear anything.",
]
const POSTERS := [
	"'Missing since March: Emil Adler, twenty-four. Please call Ruth or Henrik, at any hour.'",
	"'Meridian. We keep your lights on.' Somebody had written under it: 'Ask them how.'",
	"'The Velvet. Open from the afternoon. No experience necessary.'",
	"'If the air looks strange, walk away. Do not film it. Your city police.'",
	"'Lost: a cat. He answers to Professor. Please look up.'",
	"'Boxing at the open gym. Fists only. Ask for Tibor.'",
]
const THROWN := 18.0             ## damage that puts him out of the saddle or the boat
const WALKS := 1.5                ## s without a key before a step ends it

var more: Array[Callable] = []    ## others who have something to offer (the animals): -> entries
var story: Story
var now := {}                     ## what he is doing
var phase := &""                  ## walk, do, leave
var count := 0
var _next := {}
var _anim: PedAnimator
var _reach: Reach
var _walk: WalkTo
var _t := 0.0
var _k := -1.0                    ## 0..1 through the repetition or the bite; -1 = resting
var _i := 0
var _released := false            ## the keys that brought him here were let go
var _rise := 0.0
var _shift := Vector3.ZERO
var _base := Vector3.ZERO
var _props: Array[Node3D] = []
var _watch := 3.0
var _train := 0.0
var _streak := 0
var _ball: MeshInstance3D
var _throw := {}
var _calm_day := 0
var _calm_left := CALM_A_DAY
var bits: CityBits
var _swing: CityBits.Swing
var _high := 0.0                  ## how far it swings
var _worked := 0
var _work_day := 0
var _told := {}                   ## what he has heard of KNOCKS and POSTERS
var activity: Activity            ## what he does, when it is one of OWN
var outdoors: Outdoors
var home: OwnLife
var _mine := false                ## the club's music is on because of me

func active() -> bool:
	return not now.is_empty()

## On a horse or in a boat: he does something, but the game goes on round him.
func roaming() -> bool:
	return activity != null and activity.roams()

func _ready() -> void:
	story.stage.starting.connect(quit)
	story.stage.ended.connect(func() -> void:
		if not _next.is_empty():
			var n := _next
			_next = {}
			begin.call_deferred(n))
	story.player.health.damaged.connect(func(_e: DamageEvent, d: float) -> void:
		if not roaming() or d >= THROWN:
			quit())

func _exit_tree() -> void:
	if active():
		InputContexts.pop()

# --- what there is to do here -------------------------------------------------------------------

## For Story: offers with E, in the same form as missions.
func offers() -> Array:
	var p := story.player.global_position
	var out: Array = []
	if story.runner.claims_e:
		return out
	for e in _at_home(p) if p.y > 15.0 and Vector2(p.x - Flat.ORIGIN.x, p.z - Flat.ORIGIN.z).length() < 40.0 else PastimePlaces.near(p, SEEN):
		if e.do == &"sit" and _taken(e.seat):
			continue
		out.append({pos = e.pos, text = e.text, act = begin.bind(e), color = BLUE, far = false, near = e.near, quiet = e.get("quiet", false)})
	for m in more:
		for e: Dictionary in m.call():
			out.append({pos = e.pos, text = e.text, act = e.act if e.has("act") else begin.bind(e), color = BLUE, far = false, near = e.near, quiet = e.get("quiet", false)})
	return out

func _taken(seat: Vector3) -> bool:
	for q in story.population.peds:
		if is_instance_valid(q) and q.global_position.distance_to(seat) < 0.6:
			return true
	return false

func _at_home(p: Vector3) -> Array:
	var o := Flat.ORIGIN
	var out: Array = [
		{pos = o + Vector3(-0.5, 0, -2.75), yaw = 0.0, text = "take a book from the shelf", do = &"act", clip = "newspaper_hand_idle", secs = 8.0, hold = &"paper", turn = PI, calm = 1.0, stat = &"spirit", gain = 4, note = "Two chapters", near = 1.1},
		{pos = o + Vector3(0.6, 0, 2.35), yaw = PI, text = "look out of the window", do = &"act", clip = "idle_look_around_01", secs = 7.0, calm = 1.0, note = "The city goes on", near = 1.1},
	]
	for c: Array in Stairwell.chairs():
		out.append({pos = c[0] + Vector3.FORWARD.rotated(Vector3.UP, c[1]) * 0.6, seat = c[0], yaw = c[1], text = "sit and look at the city", do = &"sit", clips = Venues.SIT, near = 1.4})
	if home != null:
		out.append_array(home.at_home())
	return out.filter(func(e: Dictionary) -> bool: return e.pos.distance_to(p) < SEEN and Flat.inside(p) == Flat.inside(e.pos))

## I: anywhere, whenever he likes.
func ideas() -> void:
	var here := story.player.global_position
	var yaw := story.player.rotation.y
	var rep := func(text: String, clip: String, secs: float, unit: String) -> Dictionary:
		return _option("(%s)" % text, {do = &"reps", clip = clip, secs = secs, unit = unit, stat = &"body"})
	var flow := func(text: String, clips: Array, more := {}) -> Dictionary:
		return _option("(%s)" % text, {do = &"flow", clips = clips}.merged(more))
	var act := func(text: String, clip: String, secs: float, more := {}) -> Dictionary:
		return _option("(%s)" % text, {do = &"act", clip = clip, secs = secs, note = "", again = true}.merged(more))
	var dance := {look = &"dance", calm = 1.0}
	var groups := [["(dance)", [flow.call("take it easy", DANCES, dance), flow.call("show off", [DANCES[1], DANCES[3], DANCES[0], DANCES[2]], dance), flow.call("dance like nobody is looking", [DANCES[2], DANCES[3], DANCES[1]], dance)]],
		["(work out)", [rep.call("push-ups", "pushup", 1.5, "push-up"), rep.call("squats", "squat", 1.8, "squat"), rep.call("jumping jacks", "jumping_jack", 0.0, "jumping jack"),
			flow.call("shadow boxing", ["avatar/Boxing"], {stat = &"fury"}), flow.call("tai chi", ["mocap/TaiChi_Open", "mocap/TaiChi_Push", "mocap/TaiChi_Close"], {stat = &"spirit", calm = 1.0})]],
		["(say it with your hands)", [act.call("wave", "wave_01", 2.5, {look = &"wave"}), act.call("clap", "claphands_01", 4.0, {look = &"clap"}), act.call("cheer", "cheer_01", 3.5, {look = &"clap"}), act.call("laugh out loud", "gestic_laugh_loud", 3.0, {look = &"laugh"})]],
		["(take a moment)", [act.call("take a photograph", "take_picture", 5.0, {hold = &"phone"}), act.call("crouch down and look closely", "crouch_idle", 8.0), act.call("stretch", "idle_stretch_arms_01", 6.0, {calm = 0.5}), act.call("listen to music", "headphones_idle", 20.0, {calm = 1.0})]]]
	var opts: Array = []
	for g: Array in groups:
		for o: Dictionary in g[1]:
			o.act = _pick.bind(o.what.merged({pos = here, yaw = yaw, here = true}))
		opts.append({text = g[0], when = "", fx = "", lines = [{kind = &"choice", options = g[1]}]})
	if outdoors != null and not story.profile.country.get("album", {}).is_empty():
		opts.append({text = "(look at the animal pictures)", when = "", fx = "", lines = [], act = func() -> void: story.stage.ended.connect(func() -> void: outdoors.album.toggle.call_deferred(), CONNECT_ONE_SHOT)})
	if outdoors != null and outdoors.country != null:
		opts.append({text = "(get out of the city)", when = "", fx = "", lines = [{kind = &"choice", options = outdoors.ways()}]})
	if home != null and story.controller != null:
		opts.append({text = "(spend some money)", when = "", fx = "", lines = [{kind = &"choice", options = home.shops()}]})
	opts.append({text = "(nothing, go on)", when = "", fx = "", lines = []})
	story.stage.play([{kind = &"tell", text = THINK, when = ""}, {kind = &"choice", options = opts}], {})

func _option(text: String, what: Dictionary) -> Dictionary:
	return {text = text, when = "", fx = "", lines = [], what = what}

func _pick(e: Dictionary) -> void:
	_next = e

# --- beginning and ending -----------------------------------------------------------------------

func begin(e: Dictionary) -> void:
	if active() or story.stage.playing or story.stage.flying() or story.player.health.dead:
		return
	match e.do:
		&"board":
			story.romance.ui.note(e.say)
			return
		&"order": return _order(e)
		&"ride": return _bus(e)
		&"cinema": return _night_out(e, 12, "( fade )\n  ( light night )\n  -- It was about a door. He didn't like how it ended, and he stayed for the music.", Story.TOLD[5])
		&"hotel": return _night_out(e, 60, "( fade )\n  ( light morning )\n  -- Clean sheets, and a chocolate on the pillow. He slept nine hours.", Story.TOLD[5])
	if e.has("wage") and _work_day == story.profile.day and _worked >= SHIFTS:
		story.romance.ui.note("There's nothing left to do here today")
		return
	if e.do == &"fuel":
		if _car_near(e.pos) == null:
			story.romance.ui.note("There's no car at the pump")
			return
		e = e.merged({do = &"act", clip = "work_mid", secs = 6.0, price = 8, calm = 0.5, note = "Full. It would get to the sea and back"}, true)
	if e.has("price"):
		if story.profile.money < int(e.price):
			story.romance.ui.note("You can't pay for that")
			return
		story.profile.pay(-int(e.price))
	now = e
	story.hud.offers = []
	phase = &"walk"
	count = 0
	_t = 0.0
	_k = -1.0
	_i = 0
	_rise = 0.0
	_shift = Vector3.ZERO
	_watch = 2.5
	_train = 0.0
	_streak = 0
	_released = false
	_throw = {}
	var p := story.player
	p.velocity = Vector3.ZERO
	p.intent = PawnIntent.new()
	p.pinned = true
	InputContexts.push(InputContexts.Context.PASTIME)
	_anim = PedAnimator.borrow(p)
	_reach = Reach.of(p)
	if e.get("here", false):
		_arrive()
		return
	var way: Array = e.get("way", []).duplicate()
	if way.is_empty() and e.pos != e.get("seat"):
		way.append(e.pos)
	if e.has("seat"):
		_walk = WalkTo.to_seat(p, _anim, way, e.seat, e.yaw, e.clips[0] if e.has("clips") else "sit_table_idle_neutral_01")
	else:
		_walk = WalkTo.make(p, _anim, way, e.yaw, "")

func _arrive() -> void:
	phase = &"do"
	_t = 0.0
	_base = story.player.global_position
	_anim.hold(now.get("hold", &""))
	if now.has("turn"):   # he turns back to the street to read
		story.player.rotation.y += now.turn
	if OWN.has(now.do):
		activity = OWN[now.do].new()
		activity.setup(self, now)
		activity.start()
		return
	match now.do:
		&"reps":
			_set_reps()
		&"flow", &"sit":
			_anim.play(now.clips[0], 0.25 if String(now.clips[0]).begins_with("danc") else -1.0, 0.45)
			if now.get("look") == &"dance" and story.music != null and story.music.special == "":
				story.music.special = "club"
				_mine = true
		&"swing":
			_swing = bits.swing_at(now.bar)
			if _swing == null:
				quit()
				return
			_swing.taken(true)
			_high = 0.12
			_anim.play("sit_chair_idle_neutral_01", -1.0, 0.3)
			_reach.grip = 0.9
		&"path":
			_i = -1
		&"knock", &"poster":
			_anim.play("idle_neutral_01" if now.do == &"knock" else "idle_look_around_01", -1.0, 0.3)
		&"act":
			_anim.play(now.clip, -1.0, 0.4)
			if now.has("prop"):
				_set_prop(now.prop)
		&"eat":
			_set_food()
		&"fish":
			_set_rod()
		&"hoop":
			_anim.play("idle_neutral_01", -1.0, 0.3)
			_ball = _thing(SphereMesh.new(), Color(0.85, 0.42, 0.12), Vector3.ONE * 0.24)

## He has had enough. From a chair he gets up and steps away from it first.
func leave() -> void:
	if not active() or phase == &"leave":
		return
	if phase == &"do" and now.do == &"swing" and _high > 0.05:
		_i = -1   # it swings out first
		return
	if phase == &"do" and now.do == &"path":
		return
	if activity != null and not activity.leave():
		return
	if phase == &"do" and (now.has("seat") or now.do == &"swing"):
		phase = &"leave"
		_let_go()
		_clear()
		_end_activity()
		_reach.rest()
		_walk = WalkTo.from_seat(story.player, _anim, [now.get("out", now.pos)], now.yaw)
		return
	quit()

## Ends at once (a blow, a scene that begins).
func quit() -> void:
	if not active():
		return
	var p := story.player
	if phase == &"do" and (now.has("bar") or now.has("dips")):
		p.global_position = _base
	if phase == &"do" and now.do == &"path":
		p.global_position = now.path[-1]
	_let_go()
	_clear()
	_end_activity()
	if now.has("seat") or now.do == &"swing" or phase == &"walk":   # thrown off the chair: beside it, not in it
		p.global_position = Footing.near(p, p.global_position)
	now = {}
	phase = &""
	_walk = null
	_reach.queue_free()
	_anim.wake()
	_anim.queue_free()
	p.pinned = false
	InputContexts.pop()
	if _mine:
		story.music.special = ""
		_mine = false
	story.save()

func _end_activity() -> void:
	var a := activity
	activity = null
	if a != null:
		a.over()

func _let_go() -> void:
	if _swing != null and is_instance_valid(_swing):
		_swing.set_angle(0.0)
		_swing.taken(false)
	_swing = null

func _clear() -> void:
	for n in _props:
		if is_instance_valid(n):
			n.queue_free()
	_props = []
	_ball = null

# --- every frame ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_club_music()
	if not active():
		return
	if story.player.health.dead:
		quit()
		return
	story.romance.claimed = true
	if phase != &"do":
		return
	story.romance.ui.prompt = _hint()
	var stick := InputContexts.move_vector().length()
	_released = _released or stick < 0.2
	if InputContexts.is_active(InputContexts.Context.PASTIME):
		if activity != null and not activity.steps_away():
			pass
		elif _released and stick > 0.5 or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dodge"):
			leave()
			return
		if _t > 0.3 and Input.is_action_just_pressed("interact"):
			hit()
	_t += delta
	if activity != null:
		activity.frame(delta)
	else:
		call("_do_" + String(now.do), delta)
	if active() and phase == &"do":
		_people(delta)

func _physics_process(delta: float) -> void:
	if activity != null:
		activity.tick(delta)
	if _walk == null or not active():
		return
	if _walk.step(delta):
		_walk = null
		if phase == &"walk":
			_arrive()
		else:
			quit()

func _hint() -> String:
	var enough := "      W A S D   enough"
	if activity != null:
		return activity.hint()
	match now.do:
		&"reps": return ("E   once more      %d %s%s" % [count, now.unit, "" if count == 1 else "s"] if count > 0 else "E   " + String(now.unit)) + enough
		&"flow": return ("E   hit harder" if now.get("hit", false) else "E   another step") + enough
		&"sit": return "E   sit another way      W A S D   get up"
		&"swing": return "E   higher" + enough
		&"path": return ""
		&"fish": return ["E   cast", "...", "wait for it", "E   NOW!", "..."][_i] + enough
		&"hoop": return "E   throw when the ball is highest" + enough
		&"eat": return ("E   another bite" if now.how == &"eat" else "E   another sip") + enough
	return "W A S D   enough"

## E while he is at it.
func hit() -> void:
	if phase != &"do":
		return
	if activity != null:
		activity.press()
		return
	match now.do:
		&"reps", &"eat":
			if _k < 0.0:
				_k = 0.0
		&"flow":
			_i += 1
			if now.get("hit", false):
				Sfx.play(story.player, &"punch_hit", _front(0.8, 1.4), -4.0, 0.12)
				_sweat(1.0)
				_anim._player.seek(fposmod(_i * 0.37, 1.0) * _anim.length(now.clips[0]))
			else:
				_anim.play(now.clips[_i % now.clips.size()], 0.25 if String(now.clips[_i % now.clips.size()]).begins_with("danc") else -1.0, 0.45)
		&"sit":
			_i += 1
			_anim.play(now.clips[_i % now.clips.size()], -1.0, 0.6)
		&"swing":
			if _i >= 0:
				_high = minf(_high + 0.12, 0.75)
				count += 1
		&"fish":
			_strike()
		&"hoop":
			_shoot()

func _front(ahead: float, up: float) -> Vector3:
	return story.player.global_position - story.player.global_basis.z * ahead + Vector3.UP * up

# --- repetitions ----------------------------------------------------------------------------------

func _set_reps() -> void:
	if String(now.clip) != "":
		_anim.drive(now.clip, 0.0)
	else:
		_anim.play("idle_neutral_01", -1.0, 0.3)
	if now.get("barbell", false):
		_props.append(_barbell())
	if now.get("curls", false):
		for s in 2:
			_props.append(_dumbbell())

func _do_reps(delta: float) -> void:
	var p := story.player
	var secs: float = now.secs if now.secs > 0.0 else _anim.length(now.clip)
	if _k < 0.0 and Input.is_action_pressed("interact") and InputContexts.is_active(InputContexts.Context.PASTIME) and count > 0:
		_k = 0.0   # E held: he goes on
	if _k >= 0.0:
		_k += delta / (secs * (1.0 + 0.02 * mini(count, 30)))   # and gets tired
		if _k >= 1.0:
			_k = -1.0
			count += 1
			_sweat(float(now.get("gain", 1)))
			Sfx.play(p, &"dodge", p.global_position + Vector3.UP, -22.0, 0.1)
			if count == 12:
				_tell(&"strong")
	var k := maxf(_k, 0.0)
	if String(now.clip) != "":
		_anim.drive(now.clip, k)
	var right := p.global_basis.x
	var ahead := -p.global_basis.z
	if now.has("bar"):
		var bar: Vector3 = now.bar
		if _t > 0.12 and _shift == Vector3.ZERO:   # every body hangs at its own height: measured once
			var mid := (Reach.hand(p, "Left") + Reach.hand(p, "Right")) * 0.5
			_shift = Vector3(bar.x - mid.x, bar.y - 0.01 - mid.y, bar.z - mid.z)
		_rise = move_toward(_rise, 1.0, delta * 3.0)
		if _shift != Vector3.ZERO:
			p.global_position = _base + _shift * smoothstep(0.0, 1.0, _rise)
			_reach.palm = &"front"
			_reach.grip = 0.9
			_reach.both(bar - right * 0.27, bar + right * 0.27, _rise)
	elif now.has("dips"):
		var d: Vector3 = now.dips
		_rise = move_toward(_rise, 1.0, delta * 2.5)
		var down := 0.5 - 0.5 * cos(k * TAU)
		p.global_position = _base + Vector3.UP * (0.36 * _rise - 0.3 * down)
		_reach.palm = &"down"
		_reach.grip = 0.9
		_reach.both(d - right * 0.35, d + right * 0.35, _rise)
	elif now.get("barbell", false):
		var neck := _bone_at("Neck") - ahead * 0.07
		_props[0].global_transform = Transform3D(p.global_basis, neck)
		_reach.palm = &"front"
		_reach.grip = 0.9
		_reach.both(neck - right * 0.42, neck + right * 0.42)
	elif now.get("curls", false):
		_reach.palm = &"up"
		_reach.grip = 0.9
		var up := 0.5 - 0.5 * cos(k * TAU)
		var h := p.global_position + ahead * lerpf(0.22, 0.3, sin(up * PI)) + Vector3.UP * lerpf(0.92, 1.36, up)
		_reach.both(h - right * 0.24, h + right * 0.24)
		_props[0].global_transform = Transform3D(p.global_basis, Reach.hand(p, "Left") + ahead * 0.07)
		_props[1].global_transform = Transform3D(p.global_basis, Reach.hand(p, "Right") + ahead * 0.07)

## Work makes him stronger, slowly, without the trainer's bill.
func _sweat(by: float) -> void:
	if not now.has("stat"):
		return
	_train += by
	var pr := story.profile
	if pr.exercise(now.stat, by, SWEAT):
		story.romance.ui.note("%s  +1" % Profile.STATS[now.stat])
		Sfx.play(story.player, &"task_done", story.player.global_position, -8.0, 0.0)

# --- things that go on by themselves -------------------------------------------------------------------

func _do_flow(delta: float) -> void:
	if fposmod(_t, 3.0) < delta:
		_sweat(1.0)
	if fposmod(_t, 12.0) < delta:
		_soothe(now.get("calm", 0.0))

## Sitting he lets the time go by: an hour in eight seconds.
func _do_sit(delta: float) -> void:
	story.daylight.hurry(delta * 14.0)
	if fposmod(_t, 9.0) < delta:
		_soothe(1.0)
		_sweat(3.0)
		_heal(4.0)
	if _t > 14.0:
		_tell(&"bench")

func _do_act(delta: float) -> void:
	if now.get("prop") == &"coin" and not _props.is_empty():
		var k := clampf((_t - 0.7) / 0.8, 0.0, 1.0)
		_props[0].global_position = Reach.hand(story.player).lerp(_front(2.0, 0.45), k) + Vector3.UP * sin(k * PI) * 0.9
		_props[0].rotate_x(delta * 14.0)
	if _t >= float(now.secs):
		_soothe(now.get("calm", 0.0))
		_sweat(float(now.get("gain", 0)))
		if now.has("wage"):
			_worked = _worked + 1 if _work_day == story.profile.day else 1
			_work_day = story.profile.day
			story.profile.pay(int(now.wage))
		if now.has("heal"):
			_heal(float(now.heal))
		if now.has("sfx"):
			Sfx.play(story.player, now.sfx, _front(3.0, 1.0), -8.0, 0.0)
		if now.get("note", "") != "":
			story.romance.ui.note(now.note)
		if now.has("animal"):
			_tell(&"beast")
		leave()

## On the swing: his hands on the ropes, his weight in the seat.
func _do_swing(delta: float) -> void:
	if not is_instance_valid(_swing):
		quit()
		return
	var p := story.player
	if _i < 0:
		_high = move_toward(_high, 0.0, delta * 0.7)
	_rise = move_toward(_rise, 1.0, delta * 2.5)
	_swing.set_angle(_high * sin(_t * sqrt(9.8 / _swing.long)))
	p.global_position = _base.lerp(_swing.seat() - Vector3.UP * Venues.SEAT, smoothstep(0.0, 1.0, _rise))
	var right := p.global_basis.x
	var hold := _swing.global_position.lerp(_swing.seat(), 1.0 - 0.62 / _swing.long)
	_reach.palm = &"front"
	_reach.both(hold - right * 0.25, hold + right * 0.25, _rise)
	if fposmod(_t, 9.0) < delta:
		_soothe(now.get("calm", 0.0))
	if _i < 0 and _high <= 0.05:
		leave()

## Up the ladder and down the slide.
func _do_path(_delta: float) -> void:
	var t := _t
	for i in now.times.size():
		if t < now.times[i]:
			if i != _i:
				_i = i
				_anim.play(now.clips[i], -1.0, 0.25)
			var a: Vector3 = now.path[i]
			var b: Vector3 = now.path[i + 1]
			var k: float = t / now.times[i]
			story.player.global_position = a.lerp(b, k * k if i == 3 else k)
			return
		t -= now.times[i]
	_soothe(now.get("calm", 0.0))
	story.romance.ui.note(now.note)
	quit()

func _do_knock(delta: float) -> void:
	for at: float in [0.35, 0.6, 0.85]:
		if _t >= at and _t - delta < at:
			Sfx.play(story.player, &"shield_block", _front(0.7, 1.4), -16.0, 0.08)
	var k := smoothstep(0.0, 0.3, _t) - smoothstep(1.0, 1.4, _t)
	_reach.palm = &"front"
	_reach.grip = 0.9
	_reach.one("Right", _front(0.5 + 0.06 * sin(_t * TAU * 4.0), 1.42) + story.player.global_basis.x * 0.15, k)
	if _t > 2.4:
		_hear(&"knock", KNOCKS)

func _do_poster(_delta: float) -> void:
	if _t > 1.2:
		_hear(&"poster", POSTERS)

## The next line of `lines` that he hasn't heard; then he goes on.
func _hear(id: StringName, lines: Array) -> void:
	var n: int = _told.get(id, randi() % lines.size())
	_told[id] = n + 1
	story.narrate(lines[n % lines.size()])
	quit()

func _car_near(p: Vector3) -> VehiclePawn:
	for c in story.player.get_parent().get_children():
		if c is VehiclePawn and c.global_position.distance_to(p) < 7.0:
			return c
	return null

func _soothe(by: float) -> void:
	if _calm_day != story.profile.day:
		_calm_day = story.profile.day
		_calm_left = CALM_A_DAY
	by = minf(by, _calm_left)
	if by > 0.0:
		_calm_left -= by
		story.profile.feel(by)

func _heal(by: float) -> void:
	var h := story.player.health
	h.health = minf(h.max_health, h.health + by)

func _tell(id: StringName) -> void:
	if not story.profile.has("said_" + id) and not Voice.speaking():
		story.profile.flags["said_" + id] = true
		story.narrate(RESULTS.get(id, Outdoors.SAID.get(id, OwnLife.SAID.get(id, ""))))

func tell(id: StringName) -> void:
	_tell(id)

## Paid work: so often a day there is something for it. Counts this one.
func may_earn() -> bool:
	if _work_day == story.profile.day and _worked >= SHIFTS:
		return false
	_worked = _worked + 1 if _work_day == story.profile.day else 1
	_work_day = story.profile.day
	return true

## He lands in the water.
func splash() -> void:
	if outdoors != null and outdoors.country != null:
		outdoors.country._on_dived(6.0)

## People who pass by stop and look, clap, or join in.
func _people(delta: float) -> void:
	if not now.has("look"):
		return
	_watch -= delta
	if _watch > 0.0:
		return
	_watch = 2.2
	var seen := 0
	for q in story.population.peds:
		if not is_instance_valid(q) or q.health.dead or q.has_meta(&"story") or q.global_position.distance_to(story.player.global_position) > 9.0:
			continue
		var b := q.get_node_or_null(^"Brain") as PedController
		if b == null or not b.state in [PedController.State.WALK, PedController.State.IDLE]:
			continue
		seen += 1
		var what: String = {&"dance": ["claphands_01", "dancing_neutral", "take_picture", "cheer_01", "dancing_silly"][randi() % 5], &"wave": "wave_01", &"clap": "claphands_01", &"laugh": "gestic_laugh_low"}[now.look]
		if b.state == PedController.State.WALK or randf() < 0.3:
			b.notice(story.player, randf_range(5.0, 9.0), what)
			break
	if seen >= 3 and now.look == &"dance":
		_tell(&"crowd")

func _club_music() -> void:
	var m := story.music
	if m == null or active() or story.stage.playing:
		return
	PastimePlaces.near(Vector3.ZERO, 0.0)   # (the places are worked out)
	var here := false
	for c in PastimePlaces.clubs:
		here = here or c.distance_to(story.player.global_position) < 17.0
	if here and m.special == "" and not story.runner.active():
		m.special = "club"
		_mine = true
	elif not here and _mine:
		m.special = ""
		_mine = false

# --- fishing --------------------------------------------------------------------------------------------

## What bites: name, how often, $ for it at the fish market (sold on the spot to whoever stands there).
const CATCH := {
	&"sea": [["a mackerel", 5.0, 4], ["a fat cod", 3.0, 7], ["a crab, and it's furious", 2.0, 3], ["a sea bass as long as his arm", 1.0, 15], ["a boot. It isn't even his size", 1.5, 0]],
	&"lake": [["a perch", 5.0, 3], ["a trout", 3.0, 6], ["a pike with a bad temper", 1.5, 12], ["an old tin with a wedding ring in it. He throws the tin back", 0.4, 30], ["somebody's hat", 1.5, 0]],
}

func _set_rod() -> void:
	_anim.play("idle_waiting_01", -1.0, 0.4)
	_reach.grip = 0.9
	var c := CylinderMesh.new()
	c.top_radius = 0.004
	c.bottom_radius = 0.014
	c.height = 1.0
	_thing(c, Color(0.3, 0.2, 0.12), Vector3(1, 2.4, 1))                  # 0 the rod
	_thing(c, Color(0.85, 0.87, 0.9), Vector3(0.35, 1, 0.35))             # 1 the line
	_thing(SphereMesh.new(), Color(0.9, 0.2, 0.12), Vector3.ONE * 0.09)   # 2 the float
	_thing(SphereMesh.new(), Color(0.55, 0.62, 0.66), Vector3(0.09, 0.14, 0.34))   # 3 the fish
	_props[3].visible = false
	_k = 0.0

## _i: 0 the rod is ready, 1 the cast, 2 waiting, 3 it bites, 4 it comes out of the water.
func _do_fish(delta: float) -> void:
	var p := story.player
	_k += delta
	var ahead := -p.global_basis.z
	var side := p.global_basis.x
	var swing := 0.0
	match _i:
		1: swing = -sin(clampf(_k / 0.55, 0.0, 1.0) * PI) * 1.1
		3: swing = -0.12 + 0.1 * sin(_k * 38.0)
		4: swing = -0.75 * smoothstep(0.0, 0.35, _k)
	var grip := p.global_position + ahead * 0.42 + side * 0.06 + Vector3.UP * 1.08
	_reach.palm = &"in"
	_reach.both(grip + ahead * 0.17 - side * 0.02 + Vector3.UP * 0.1, grip)
	var along := (ahead * cos(0.75 + swing * -1.0) + Vector3.UP * sin(0.75 - swing)).normalized()
	var tip := grip - along * 0.25 + along * 2.4
	_span(_props[0], grip - along * 0.25, tip, 1.0)
	var out := Vector3(p.global_position.x, Land.WATER, p.global_position.z) + ahead * 8.5
	var float_at := tip + Vector3.DOWN * 0.9
	match _i:
		1:
			var k := clampf((_k - 0.4) / 0.8, 0.0, 1.0)
			float_at = tip.lerp(out, k) + Vector3.UP * sin(k * PI) * 1.6
			if k >= 1.0:
				Sfx.play(p, &"dodge", out, -14.0, 0.1)
				_next_bite()
		2:
			float_at = out + Vector3.UP * 0.03 * sin(_t * 2.1)
			_soothe(delta * 0.1)
			if _k > _high:
				_i = 3
				_k = 0.0
				Sfx.play(p, &"dodge", out, -8.0, 0.1)
		3:
			float_at = out + Vector3.DOWN * (0.12 + 0.08 * absf(sin(_k * 16.0)))
			if _k > 1.15:
				story.romance.ui.note("It got away")
				_next_bite()
		4:
			var k := clampf(_k / 0.9, 0.0, 1.0)
			float_at = out.lerp(grip + ahead * 0.35 + Vector3.UP * 0.15, k) + Vector3.UP * sin(k * PI) * 1.8
			_props[3].rotation.y += delta * 9.0
			if _k > 2.6:
				_props[3].visible = false
				_i = 0
				_k = 0.0
	_props[2].global_position = float_at
	_props[3].global_position = float_at + Vector3.DOWN * 0.2
	_span(_props[1], tip, float_at, 0.35)

func _next_bite() -> void:
	_i = 2
	_k = 0.0
	_high = randf_range(3.0, 9.0)

func _strike() -> void:
	match _i:
		0:
			_i = 1
			_k = 0.0
			Sfx.play(story.player, &"dodge", _front(0.5, 1.6), -10.0, 0.1)
		2:
			story.romance.ui.note("Too soon")
			_next_bite()
		3:
			var all: Array = CATCH[now.get("catch", &"lake")]
			var w := PackedFloat32Array(all.map(func(c: Array) -> float: return c[1]))
			var c: Array = all[RandomNumberGenerator.new().rand_weighted(w)]
			_i = 4
			_k = 0.0
			count += 1
			_tell(&"fish")
			_props[3].visible = c[2] > 0
			_soothe(1.0)
			_heal(5.0)
			if c[2] > 0:
				story.profile.pay(c[2])
			story.romance.ui.note("He caught " + c[0] + ("   +$%d" % c[2] if c[2] > 0 else ""))

## Lays a rod of 1 m between a and b.
func _span(n: Node3D, a: Vector3, b: Vector3, thick: float) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	n.global_transform = Transform3D(Basis(x * thick, d, x.cross(y) * thick), (a + b) * 0.5)

# --- eating and drinking ------------------------------------------------------------------------------

func _set_food() -> void:
	var sits: bool = now.has("seat")
	_anim.play("sit_table_idle_neutral_01" if sits else "idle_neutral_01", -1.0, 0.45)
	_i = BITES
	if now.how == &"drink":
		_anim.hold(&"cup")
	else:
		var at: Vector3 = now.plate if now.has("plate") else Vector3.INF
		var c := CylinderMesh.new()
		c.top_radius = 0.13
		c.bottom_radius = 0.08
		c.height = 0.02
		_thing(c, Color(0.93, 0.92, 0.88), Vector3.ONE)
		var heap := SphereMesh.new()
		_thing(heap, now.get("color", Color(0.78, 0.5, 0.2)), Vector3(0.17, 0.09, 0.17))
		_thing(SphereMesh.new(), now.get("color", Color(0.78, 0.5, 0.2)), Vector3.ONE * 0.05)
		if at != Vector3.INF:
			_props[0].global_position = at + Vector3.UP * 0.01
	_k = -1.0
	_reach.grip = 0.6

func _do_eat(delta: float) -> void:
	var p := story.player
	var ahead := -p.global_basis.z
	var right := p.global_basis.x
	if _k < 0.0 and _t > 1.6 and fposmod(_t, 4.5) < delta:
		_k = 0.0   # nobody has to press anything to eat
	var mouth := _bone_at("Head") + ahead * 0.13 + Vector3.UP * 0.035
	var eats: bool = now.how == &"eat"
	var plate: Vector3
	if eats:
		if now.has("plate"):
			plate = _props[0].global_position
		else:   # standing: it lies on his left hand
			plate = p.global_position + ahead * 0.34 - right * 0.1 + Vector3.UP * 1.1
			_props[0].global_position = plate
			_reach.palm = &"up"
			_reach.one("Left", plate - Vector3.UP * 0.05)
		_props[1].global_position = plate + Vector3.UP * 0.03
		_props[1].scale = Vector3(0.17, 0.09, 0.17) * (0.25 + 0.75 * _i / BITES)
		_props[2].visible = _k > 0.25 and _k < 0.62
	else:
		plate = p.global_position + ahead * 0.3 + right * 0.2 + Vector3.UP * (0.86 if now.has("seat") else 1.08)
	var reach := smoothstep(0.0, 0.22, _k) - smoothstep(0.85, 1.0, _k) if _k >= 0.0 else 0.0
	var up := smoothstep(0.28, 0.55, _k) - smoothstep(0.62, 0.85, _k) if _k >= 0.0 else 0.0
	if eats:
		_reach.one("Right", (plate + Vector3.UP * 0.06).lerp(mouth, up), reach)
		_props[2].global_position = Reach.hand(p) + ahead * 0.06 + Vector3.UP * 0.05
	else:
		_reach.one("Right", plate.lerp(mouth - Vector3.UP * 0.05 + right * 0.03, up), 1.0)
	if _k >= 0.0:
		_k += delta / 1.9
		if _k >= 1.0:
			_k = -1.0
			_i -= 1
			count += 1
			if _i <= 0:
				story.romance.ui.note("That was good")
				_effects(now.fx)
				if now.has("seat"):
					_tell(&"full")
				leave()

## "heal+20,hum+1,flowers"
func _effects(fx: String) -> void:
	var rest: Array[String] = []
	for f in fx.split(",", false):
		if f.strip_edges().begins_with("heal"):
			_heal(f.strip_edges().substr(4).to_float())
		else:
			rest.append(f)
	story.profile.apply(",".join(rest))

func _order(e: Dictionary) -> void:
	var m: Dictionary = PastimePlaces.menus()[e.menu]
	var opts: Array = []
	var racks := {}   # shirts hang together, and so do trousers
	for t: Dictionary in m.things:
		if home != null and not home.wants(t):
			continue
		var can: bool = story.profile.money >= t.price
		var o := {text = "(%s%s)" % [t.what, "   $%d" % t.price if t.price > 0 else ""], when = "", fx = "", lines = [] if can else [{kind = &"tell", text = Story.TOLD[5], when = ""}]}
		if can:
			o.act = _buy.bind(e, t)
		var rack: String = {"top": "(a shirt)", "bottom": "(something for the legs)"}.get(t.fx.get_slice(":", 0), "") if t.how == &"wear" else ""
		if rack == "":
			opts.append(o)
		elif racks.has(rack):
			racks[rack].append(o)
		else:
			racks[rack] = [o]
			opts.append({text = rack, when = "", fx = "", lines = [{kind = &"choice", options = racks[rack]}]})
	for r: Array in racks.values():
		r.append({text = "(none of these)", when = "", fx = "", lines = []})
	opts.append({text = "(nothing today)", when = "", fx = "", lines = []})
	var lines: Array = [{kind = &"choice", options = opts}]
	if not _looked.has(e.menu):
		lines.push_front({kind = &"tell", text = m.told, when = ""})
		_looked[e.menu] = true
	story.stage.play(lines, {})

var _looked := {}

func _buy(e: Dictionary, t: Dictionary) -> void:
	story.profile.pay(-int(t.price))
	var tint := Color.from_hsv(0.03 + 0.1 * fposmod(hash(t.what) * 0.001, 1.0), 0.6, 0.75)
	match t.how:
		&"eat", &"drink":
			var n := {do = &"eat", how = t.how, fx = t.fx, color = tint, pos = e.pos, yaw = e.yaw + PI}
			if e.has("table_seat") and not _taken(e.table_seat):
				n.merge({seat = e.table_seat, yaw = e.table_yaw, way = e.way, out = e.way[-1], plate = e.plate}, true)
			else:   # a few steps away from the counter, back to the street
				n.pos = e.pos + Vector3.FORWARD.rotated(Vector3.UP, n.yaw) * 1.0
			_next = n
		&"read":
			_effects(t.fx)
			_next = {do = &"act", clip = "newspaper_hand_idle", secs = 7.0, hold = &"paper", pos = e.pos + Vector3.FORWARD.rotated(Vector3.UP, e.yaw + PI) * 1.0, yaw = e.yaw + PI, note = "He reads the last page first"}
		&"wear", &"own":
			var all: PackedStringArray = String(t.fx).split(",", false)
			_effects(",".join(all.slice(1)))
			if t.how == &"own":
				home.gets(StringName(all[0]))
				story.romance.ui.note("They'll bring it to your flat" if all[0] in FlatThings.BIG else "You take it home")
			else:
				var slot := StringName(all[0].get_slice(":", 0))
				home.wear(slot, StringName(all[0].get_slice(":", 1)))
				_next = {do = &"dress", once = true, slot = slot, pos = story.player.global_position, yaw = story.player.rotation.y, here = true}
		_:
			_effects(t.fx)
			story.romance.ui.note(String(t.what).capitalize() if t.what.length() < 24 else "Done")

# --- bus, pictures, a room ----------------------------------------------------------------------------

func _bus(e: Dictionary) -> void:
	var opts := _rides(RIDES, e.pos, 2)
	if maxf(absf(e.pos.x), absf(e.pos.z)) < Land.EDGE:   # in the city: one step further
		var out := _rides(COUNTRY, e.pos, 4)
		out.append({text = "(no, not that far)", when = "", fx = "", lines = []})
		opts = opts.slice(-4)
		opts.push_front({text = "(out of the city)", when = "", fx = "", lines = [{kind = &"choice", options = out}]})
	opts.append({text = "(walk instead)", when = "", fx = "", lines = []})
	story.stage.play([{kind = &"tell", text = BUS, when = ""}, {kind = &"choice", options = opts.slice(-6)}], {})

func _rides(where: Array, from: Vector3, price: int) -> Array:
	var opts: Array = []
	for r: Array in where:
		if Places.pos(r[0]).distance_to(from) > 90.0:
			var o := {text = "(%s   $%d)" % [r[1], price], when = "", fx = "", lines = []}
			if story.profile.money >= price:
				o.act = _ride.bind(r[0], price)
			else:
				o.lines = [{kind = &"tell", text = Story.TOLD[5], when = ""}]
			opts.append(o)
	return opts

func _ride(to: StringName, price := 2) -> void:
	story.profile.pay(-price)
	story.stage.ended.connect(func() -> void: story.stage.fly.call_deferred(Places.pos(to), Places.yaw(to)), CONNECT_ONE_SHOT)

func _night_out(e: Dictionary, price: int, what: String, no: String) -> void:
	if story.profile.money < price:
		story.stage.play([{kind = &"tell", text = no, when = ""}], {})
		return
	story.profile.pay(-price)
	if e.do == &"hotel":
		if story.daylight.hour >= 7.5:
			story.profile.day += 1
		story.player.health.reset()
	story.profile.feel(3.0)
	var lines: Array = StoryBook.parse("=== out | Out | home\n*\n- (go in)\n  " + what)[0].steps[0].lines
	story.stage.play(lines[0].options[0].lines, {})

## What the narrator says here, for the recordings.
static func spoken() -> Array:
	var out: Array = [THINK, BUS, "It was about a door. He didn't like how it ended, and he stayed for the music.", "Clean sheets, and a chocolate on the pillow. He slept nine hours."] + RESULTS.values() + KNOCKS + POSTERS + Outdoors.spoken() + OwnLife.spoken()
	for m: Dictionary in PastimePlaces.menus().values():
		out.append(m.told)
	return out

# --- hoops ------------------------------------------------------------------------------------------------

func _aim() -> float:   # 0..1..0: the ball goes up and down in his hands
	return 0.5 - 0.5 * cos(_t * 3.4)

func _do_hoop(delta: float) -> void:
	var p := story.player
	var ahead := -p.global_basis.z
	var right := p.global_basis.x
	_reach.palm = &"front"
	_reach.grip = 0.15
	if _throw.is_empty():
		var c := p.global_position + ahead * 0.33 + Vector3.UP * lerpf(1.05, 1.95, _aim())
		_reach.both(c - right * 0.12, c + right * 0.12)
		_ball.global_position = c + ahead * 0.06
		return
	_throw.t += delta
	_reach.want = {"Left": maxf(0.0, 1.0 - _throw.t * 2.0), "Right": maxf(0.0, 1.0 - _throw.t * 2.0)}
	var k := minf(_throw.t / 1.05, 1.0)
	if k < 1.0:
		_ball.global_position = (_throw.from as Vector3).lerp(_throw.to, k) + Vector3.UP * sin(k * PI) * 1.5
	elif _throw.good:
		_ball.global_position = _throw.to + Vector3.DOWN * minf(4.9 * pow(_throw.t - 1.05, 2.0), _throw.to.y - 0.15)
	else:
		var f: float = _throw.t - 1.05
		_ball.global_position = _throw.to + _throw.off * f * 2.0 + Vector3.DOWN * minf(4.9 * f * f, _throw.to.y - 0.15)
	if k >= 1.0 and not _throw.said:
		_throw.said = true
		_streak = _streak + 1 if _throw.good else 0
		count += 1
		_sweat(1.0)
		story.romance.ui.note(["In!", "Two in a row", "Three in a row"][mini(_streak, 3) - 1] if _throw.good else "Off the ring")
		Sfx.play(p, &"task_done" if _throw.good else &"shield_block", _throw.to, -14.0, 0.05)
		if _streak == 3:
			_tell(&"hoops")
			_soothe(2.0)
	if _throw.t > 2.1:
		_throw = {}
		_t = 0.31

func _shoot() -> void:
	if not _throw.is_empty():
		return
	var good := _aim() > 0.86
	var ring: Vector3 = now.ring
	var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	_throw = {t = 0.0, from = _ball.global_position, to = ring if good else ring + off * 0.27 + Vector3.UP * 0.1, good = good, off = off, said = false}
	Sfx.play(story.player, &"throw", _front(0.3, 1.8), -14.0, 0.1)

# --- things ---------------------------------------------------------------------------------------------------

func _bone_at(bone: String) -> Vector3:
	var sk := story.player.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin

func _mesh(m: PrimitiveMesh, c: Color, metal := 0.0) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.metallic = metal
	mat.roughness = 0.6 if metal == 0.0 else 0.35
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi

func _thing(m: PrimitiveMesh, c: Color, size: Vector3) -> MeshInstance3D:
	var mi := _mesh(m, c)
	mi.top_level = true
	add_child(mi)
	mi.scale = size
	mi.global_position = story.player.global_position + Vector3.UP
	_props.append(mi)
	return mi

## A bar along x with weights at its ends.
func _bar(long: float, thick: float, disc: float, wide: float) -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	add_child(n)
	var c := CylinderMesh.new()
	c.top_radius = thick
	c.bottom_radius = thick
	c.height = long
	var b := _mesh(c, Color(0.6, 0.62, 0.65), 0.8)
	b.rotation.z = PI * 0.5
	n.add_child(b)
	for s: float in [-1.0, 1.0]:
		var d := CylinderMesh.new()
		d.top_radius = disc
		d.bottom_radius = disc
		d.height = wide
		var w := _mesh(d, Color(0.12, 0.12, 0.13))
		w.rotation.z = PI * 0.5
		w.position.x = s * (long * 0.5 - wide)
		n.add_child(w)
	return n

func _barbell() -> Node3D:
	return _bar(2.0, 0.016, 0.21, 0.07)

func _dumbbell() -> Node3D:
	return _bar(0.3, 0.015, 0.065, 0.07)

func _set_prop(kind: StringName) -> void:
	match kind:
		&"coin":
			var c := CylinderMesh.new()
			c.top_radius = 0.018
			c.bottom_radius = 0.018
			c.height = 0.004
			_thing(c, Color(0.95, 0.78, 0.3), Vector3.ONE)
		&"candle":
			var c := CylinderMesh.new()
			c.top_radius = 0.025
			c.bottom_radius = 0.028
			c.height = 0.12
			var m := _thing(c, Color(0.95, 0.92, 0.82), Vector3.ONE)
			m.global_position = _front(0.55, 0.1)
			var f := _thing(SphereMesh.new(), Color(1.0, 0.75, 0.3), Vector3(0.022, 0.05, 0.022))
			f.global_position = _front(0.55, 0.19)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.7, 0.35)
			l.omni_range = 2.5
			l.top_level = true
			f.add_child(l)
			l.global_position = _front(0.5, 0.35)
