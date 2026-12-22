class_name Stage
extends Node
## Plays the scenes of the story scripts: puts the people in their places, cuts the camera from
## speaker to speaker, shows and speaks the lines, plays the effects, and asks Cole for his
## choices. One line leads to the next on E; Backspace skips to the next choice or the end. Also
## used for a talk with anyone in the street (stay = nobody is moved).

signal ended

var player: CharacterPawn
var rig: CameraRig
var ui: DialogueUi
var profile: Profile
var music: MusicPlayer
var daylight: Daylight
var playing := false
var actors := {}                ## NAME -> pawn
var names := {}                 ## NAME -> shown name, where it differs from Cast
var placed := false
var hands := false             ## the two of a stroll hold hands
var on_phone := false          ## he is on the phone: nobody stands before him
var voice_of := Callable()      ## NAME -> whose recording, where it isn't his own
var fill := {}                  ## words put in for {words} in the lines

var _queue: Array = []
var _options: Array = []
var _shot: TalkShot
var _him: PedAnimator
var _done: Callable
var _wait := -1.0
var _mouse := Input.MOUSE_MODE_VISIBLE
var _count := 0
var _said := ""
var _cracks: Array[Crack] = []
var _at := Vector3.ZERO
var _was_safe := false
var _yaw := 0.0
var _held_shot := false
var _stroll: Stroll
var _rain: Rain
var _spoken := false            ## a recording or voice is speaking this line
var _quiet := 0.0              ## s since it ended
var _black := false            ## after ( fade ): the narrator speaks over a black screen
var streamer: WorldStreamer

func setup() -> void:
	ui.answered.connect(choose)
	ui.skipped.connect(skip)
	if rig != null:
		_shot = TalkShot.new()
		_shot.name = "StageShot"
		rig.add_child(_shot)

## Starts a scene. `who` = NAME -> pawn. With `at`, everybody is put in place there first.
func play(lines: Array, who: Dictionary, done := Callable(), at := Vector3.INF, yaw := 0.0) -> void:
	if playing:
		return
	playing = true
	actors = who
	_done = done
	_queue = lines.duplicate()
	_options = []
	_count = 0
	_yaw = yaw if at != Vector3.INF else player.rotation.y
	placed = at != Vector3.INF
	ui.begin()
	ui.can_skip = true
	ui.love = -1.0
	ui.stage = ""
	ui.speaker = ""
	ui.journal = []
	player.intent = PawnIntent.new()
	player.velocity = Vector3.ZERO
	_was_safe = player.health.invulnerable
	player.health.invulnerable = true
	InputContexts.push(InputContexts.Context.MENU)
	_him = PedAnimator.borrow(player)
	player.pinned = true
	_him.play("idle_neutral_01", 0.0, 0.2)
	for n: StringName in actors:
		_hold(actors[n], true)
		_stand(actors[n])
	if DisplayServer.get_name() != "headless":
		_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if rig != null:
		var first := _first()
		_shot.setup(player, first if first != null else player)
		_shot.solo = first == null
		_shot.snap = placed
		rig.set_behaviour(_shot)
	if placed:
		_at = at
		ui.fade(1.0)
		_wait = 0.5
		_place.call_deferred(at, yaw)
	else:
		_at = player.global_position
		_next()

## Nobody stands with stiff arms until it is his turn to speak.
func _stand(p: CharacterPawn) -> void:
	if not is_instance_valid(p) or p.has_meta(&"seated"):
		return
	var a := p.get_node_or_null(^"PedAnimator") as PedAnimator
	if a != null and not a.awake and (a.clip == "" or a.clip.begins_with("walk") or a.clip.begins_with("run")):
		a.play("idle_neutral_02", randf(), 0.2)

func _first() -> CharacterPawn:
	for n: StringName in actors:
		if is_instance_valid(actors[n]):
			return actors[n]
	return null

func _hold(p: CharacterPawn, on: bool) -> void:
	if not is_instance_valid(p):
		return
	var b := p.get_node_or_null(^"Brain")
	if b != null:
		b.set_physics_process(not on)
	if b is CompanionController:
		if on:
			(b as CompanionController).get_out()   # he came in the car: now he is there to be seen
		(b as CompanionController).held = on
	p.velocity = Vector3.ZERO
	p.pinned = on or (b is PedController and (b as PedController).state == PedController.State.TASK)

## Cole in the middle, the others round him in an arc.
func _place(at: Vector3, yaw: float) -> void:
	bring(at)
	player.teleport(floor_at(at), yaw)
	var i := 0
	for n: StringName in actors:
		var p: CharacterPawn = actors[n]
		if not is_instance_valid(p):
			continue
		var side := deg_to_rad([0.0, 38.0, -38.0, 72.0, -72.0][i % 5])
		var off := Vector3.FORWARD.rotated(Vector3.UP, yaw + side) * (1.45 + 0.15 * (i % 2))
		p.teleport(floor_at(at + off), yaw + side + PI)
		i += 1
	if _shot != null:
		_shot.snap = true

## A long way: the streets there must be loaded before he stands in them.
func bring(at: Vector3) -> void:
	if at.distance_to(player.global_position) > 90.0 and streamer != null:
		player.teleport(at + Vector3.UP * 0.1)
		streamer.prime()

## The ground under `p` (a kerb, a terrace), so nobody sinks in.
func floor_at(p: Vector3) -> Vector3:
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 3.0, Layers.WORLD_STATIC | Layers.TERRAIN))
	return hit.position if not hit.is_empty() else p

func _process(delta: float) -> void:
	if not playing:
		return
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			ui.title = ""
			if not _black:
				ui.fade(0.0)
			_next()
	elif _spoken:   # when the line is spoken, the talk goes on by itself
		_quiet = 0.0 if Voice.speaking() else _quiet + delta
		if _quiet > 0.55:
			_spoken = false
			if _options.is_empty() and ui.open:
				_next()

## Face to face (a street talk moves nobody but turns them).
func _physics_process(delta: float) -> void:
	if not playing:
		return
	if _stroll != null:
		_stroll.step(delta)
		return
	var o := _first()
	if o == null or placed:
		return
	var to := o.global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	var k := 1.0 - exp(-7.0 * delta)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), k)
	if not o.has_meta(&"seated"):
		o.rotation.y = lerp_angle(o.rotation.y, atan2(to.x, to.z), k)
	player.global_position += to.normalized() * (to.length() - clampf(to.length(), 1.0, 1.5)) * (1.0 - exp(-4.0 * delta))

func _next() -> void:
	while not _queue.is_empty():
		var l: Dictionary = _queue.pop_front()
		if l.get("when", "") != "" and not profile.allows(l.when):
			continue
		if _black and (l.kind in [&"say", &"title", &"choice"] or l.kind == &"do" and l.words[0] in ["crack", "stroll"]):
			_black = false
			ui.fade(0.0)
		match l.kind:
			&"say":
				_say(l.who, l.text)
				return
			&"tell":
				_show("", _filled(l.text))
				_tell(l.text)
				return
			&"title":
				ui.text = ""
				ui.title = l.text
				Sfx.play(player, &"title_hit", player.global_position + Vector3.UP * 1.5, -4.0, 0.0)
				_wait = 3.0
				return
			&"choice":   # a choice with no line before it
				_ask(l)
				return
			&"do":
				if _act(l.words):
					return
	_end()

## The narrator's voice.
func _tell(text: String) -> void:
	_spoken = Voice.play(Voice.NARRATOR, text)
	_quiet = 0.0

func _say(who: StringName, text: String) -> void:
	var p: CharacterPawn = player if who == &"HIM" else actors.get(who)
	var line := _filled(text)
	_frame(p)
	_show(names.get(who, Cast.shown(who)) + ("  (phone)" if on_phone and who != &"HIM" else ""), line)
	var female: bool = who != &"HIM" and is_instance_valid(p) and p.get_meta(&"female", false)
	var c: Dictionary = Cast.ALL.get(who, {pitch = 1.0, rate = 1.0})
	_spoken = Voice.play(voice_of.call(who) if voice_of.is_valid() else who, line)
	_quiet = 0.0
	if not _spoken and is_instance_valid(p):
		Sfx.play(p, "talk_f" if female else ("shade_talk" if who == &"SHADE" or who == &"MIRROR" else "talk_m"), p.global_position + Vector3.UP * 1.5, -6.0, 0.06)
	_gesture(who, line)

func _gesture(who: StringName, text: String) -> void:
	if _stroll != null:
		_stroll.speaks(who == &"HIM")
		return
	var talk := "gestic_talk_neutral_01"
	if text.contains("!"):
		talk = "gestic_talk_excited_01"
	elif text.length() < 40:
		talk = "gestic_listen_relaxed_01"
	elif _count % 3 == 0:
		talk = "gestic_talk_relaxed_01"
	elif _count % 3 == 1:
		talk = "gestic_talk_neutral_02"
	if on_phone:
		_him.hold(&"phone")
		_him.play("cell_phone_talk_01" if who == &"HIM" else "cell_phone_listen_01", -1.0, 0.4)
		return
	if who == &"HIM":
		_him.play(talk, -1.0, 0.5)
	elif not _busy_clip(_him.clip):
		_him.play("gestic_listen_neutral_01", -1.0, 0.5)
	for n: StringName in actors:
		var p: CharacterPawn = actors[n]
		if not is_instance_valid(p) or p.has_meta(&"seated"):
			continue
		var a := p.get_node_or_null(^"PedAnimator") as PedAnimator
		if a == null or (n != who and _busy_clip(a.clip)):
			continue
		a.play(talk if n == who else "gestic_listen_neutral_02", -1.0, 0.5)

## Clips the script asked for go on until their owner speaks.
func _busy_clip(c: String) -> bool:
	return c != "" and not c.begins_with("gestic_listen") and not c.begins_with("gestic_talk") and not c.begins_with("idle_neutral")

func _show(who: String, line: String) -> void:
	_said = line
	_options = []
	var texts: Array[String] = []
	while not _queue.is_empty() and _queue[0].kind == &"choice":
		_options = _queue.pop_front().options.filter(func(o: Dictionary) -> bool: return o.when == "" or profile.allows(o.when))
		break
	for o: Dictionary in _options:
		texts.append(_filled(o.text))
	ui.ask(who, line, texts)
	_count += 1

func _ask(l: Dictionary) -> void:
	_queue.push_front(l)
	_show(ui.speaker, "..." if _said == "" else _said)

func _filled(t: String) -> String:
	for k: String in fill:
		t = t.replace("{%s}" % k, str(fill[k]))
	return t

## Who speaks is in the picture; the first line and every sixth show them both.
func _frame(p: CharacterPawn) -> void:
	if _shot == null or not is_instance_valid(p):
		return
	if _stroll != null:
		_shot.stroll = _stroll
		_shot.snap = _shot.to != p and _count % 4 == 3
		_shot.to = p
		return
	var other := _first()
	var a := player if p != player else other
	if _held_shot:   # the script chose the picture for this line
		_held_shot = false
		return
	var changed := _shot.to != p or _shot.fixed
	_shot.setup(a if a != null else player, p)
	_shot.solo = a == null
	_shot.side_on = a != null and actors.size() == 1 and _count % 6 == 5
	_shot.snap = changed and _count > 0

## A direction in brackets. True when the scene waits for it.
func _act(w: Array) -> bool:
	var fx := player.get_parent()
	if String(w[0]) in ["crack", "close", "fade", "wait"]:
		Voice.hush()
		ui.text = ""
	match String(w[0]):
		"shot":
			if _shot != null:
				var b := Basis(Vector3.UP, _yaw)
				_shot.fixed = true
				_shot.eye = _at + b * Vector3(float(w[1]), float(w[2]), float(w[3]))
				_shot.aim = _at + b * Vector3(float(w[4]), float(w[5]), float(w[6]))
				_held_shot = true
		"phone":
			on_phone = w[1] == "on"
			_him.hold(&"phone" if on_phone else &"")
			_him.play("cell_phone_listen_01" if on_phone else "idle_neutral_01", -1.0, 0.4)
		"mark":   # to a spot in the flat
			var m := Flat.mark(StringName(w[2]))
			(player if w[1] == "HIM" else actors[StringName(w[1])] as CharacterPawn).teleport(m[0], m[1])
		"rain":
			rain(w[1])
		"music":
			if music != null:
				music.special = "" if w[1] == "off" else w[1]
		"stroll":
			return _set_stroll(w.size() < 2)
		"crack":
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y)
			var at := floor_at(_at + ahead * 6.0 + ahead.cross(Vector3.UP) * 1.5)
			_cracks.append(Crack.open_at(fx, at))
			if rig != null:
				rig.add_trauma(0.7)
				_shot.fixed = true
				_shot.eye = _at + Vector3.UP * 1.5 + ahead * 2.3 - ahead.cross(Vector3.UP) * 0.8
				_shot.aim = at + Vector3.UP * 1.7
			_wait = 2.2
			return true
		"close":
			for c in _cracks:
				if is_instance_valid(c):
					c.close()
			_cracks.clear()
			_wait = 1.0
			return true
		"shake":
			if rig != null:
				rig.add_trauma(0.8)
			Sfx.play(fx, "crack_open", player.global_position)
		"fade":
			ui.fade(1.0)
			_black = true
			_wait = 0.8
			return true
		"wait":
			_wait = float(w[1])
			return true
		"wide":
			if _shot != null and _first() != null:
				_shot.setup(player, _first())
				_shot.side_on = true
				_shot.snap = true
		"look":
			_frame(player if w[1] == "HIM" else actors.get(StringName(w[1])))
		"high":   # from above, looking down on them
			if _shot != null:
				var back := Vector3.BACK.rotated(Vector3.UP, player.rotation.y)
				_shot.fixed = true
				_shot.eye = _at + Vector3.UP * 5.5 + back * 6.0
				_shot.aim = _at + Vector3.UP
		"sfx":
			Sfx.play(fx, w[1], player.global_position + Vector3.UP * 1.5)
		"light":
			if daylight != null:
				daylight.set_mood(w[1], 1.5)
		"tender":
			if music != null:
				music.tender = true
		"gone":   # somebody leaves the scene
			var p: Variant = actors.get(StringName(w[1]))
			if is_instance_valid(p):
				RingFx.spawn(fx, (p as Node3D).global_position + Vector3.UP * 0.2, 2.5, Color(0.7, 0.3, 1.0))
				p.queue_free()
			actors.erase(StringName(w[1]))
		_:
			var id := StringName(w[0])
			var clip := " ".join(w.slice(1))
			if id == &"HIM":
				_him.play(clip, 0.0, 0.4)
			elif is_instance_valid(actors.get(id)):
				(actors[id].get_node(^"PedAnimator") as PedAnimator).play(clip, 0.0, 0.4)
	return false

func rain(how: String) -> void:
	if how == "off":
		if is_instance_valid(_rain):
			_rain.stop()
		_rain = null
	elif how == "still" and is_instance_valid(_rain):
		_rain.freeze_drops()
	elif not is_instance_valid(_rain) and DisplayServer.get_name() != "headless":
		_rain = Rain.start(player.get_parent())
		if how == "still":
			_rain.freeze_drops.call_deferred()

## Side by side down the street, talking, or standing again.
func _set_stroll(on: bool) -> bool:
	ui.text = ""
	if on == (_stroll != null) or _first() == null:
		return false
	if on:
		_stroll = Stroll.new(player, _first(), _him, _first().get_node(^"PedAnimator") as PedAnimator)
		if hands:
			_stroll.take_hands()
		for n: StringName in actors:
			if actors[n] != _first() and is_instance_valid(actors[n]):
				(actors[n] as Node3D).visible = false
		if _shot != null:
			_shot.setup(player, _first())
			_shot.stroll = _stroll
			_shot.snap = true
	else:
		_end_stroll()
	return false

func _end_stroll() -> void:
	if _stroll == null:
		return
	var o := _first()
	_stroll.let_go()
	_stroll = null
	_at = floor_at(player.global_position)
	for n: StringName in actors:
		if is_instance_valid(actors[n]):
			(actors[n] as Node3D).visible = true
	if o != null:   # they stop and turn to each other
		var to := (o.global_position - player.global_position) * Vector3(1, 0, 1)
		player.rotation.y = atan2(-to.x, -to.z)
		o.rotation.y = atan2(to.x, to.z)
		_him.play("idle_neutral_01")
		(o.get_node(^"PedAnimator") as PedAnimator).play("idle_neutral_01")
	if _shot != null:
		_shot.stroll = null
		_shot.setup(player, o if o != null else player)
		_shot.snap = true

## What he picked he also says: not the things in brackets, those he does.
static func aloud(t: String) -> String:
	var s := t
	while s.contains("(") and s.contains(")"):
		s = s.left(s.find("(")) + s.substr(s.find(")", s.find("(")) + 1)
	return s.strip_edges()

func choose(i: int) -> void:
	if not playing or _wait >= 0.0:
		return
	if not _options.is_empty():
		if i >= _options.size():
			return
		var o: Dictionary = _options[i]
		_options = []
		profile.apply(o.fx)
		if o.has("act"):
			(o.act as Callable).call()
		var rest: Array = o.lines.duplicate()
		if aloud(o.text) != "":
			rest.push_front({kind = &"say", who = &"HIM", text = aloud(o.text), when = ""})
		rest.append_array(_queue)
		_queue = rest
	_next()

## Runs on, without waiting, to the next choice or the end. What happens still happens.
func skip() -> void:
	if not playing or not _options.is_empty():
		return
	_wait = -1.0
	_black = false
	ui.title = ""
	ui.fade(0.0)
	while not _queue.is_empty():
		var l: Dictionary = _queue[0]
		if l.kind == &"choice":
			_queue.pop_front()
			_ask(l)
			if not _options.is_empty():
				return
			continue
		_queue.pop_front()
		if l.get("when", "") != "" and not profile.allows(l.when):
			continue
		if l.kind == &"do" and l.words[0] in ["light", "gone", "rain", "music"]:
			_act(l.words)
	_end()

func _end() -> void:
	stop()
	var d := _done
	_done = Callable()
	if d.is_valid():
		d.call()
	ended.emit()

## Everything back as it was (also when the scene is cut short: then `done` isn't called).
func stop() -> void:
	if not playing:
		return
	_end_stroll()
	hands = false
	on_phone = false
	playing = false
	_wait = -1.0
	_spoken = false
	_held_shot = false
	_black = false
	if music != null:
		music.special = ""
	Voice.hush()
	for c in _cracks:
		if is_instance_valid(c):
			c.close()
	_cracks.clear()
	ui.title = ""
	ui.can_skip = false
	ui.fade(0.0)
	ui.end()
	if music != null:
		music.tender = false
	InputContexts.pop()
	if is_instance_valid(_him):
		_him.wake()
		_him.queue_free()
	player.pinned = false
	player.intent = PawnIntent.new()
	player.health.invulnerable = _was_safe
	for n: StringName in actors:
		_hold(actors[n], false)
	if rig != null:
		rig.set_behaviour(rig.behaviour_named("OrbitFollow"))
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _mouse
