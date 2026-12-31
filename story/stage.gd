class_name Stage
extends Node
## Plays the scenes of the story scripts: puts the people in their places, cuts the camera from
## speaker to speaker, shows and speaks the lines, plays the effects, and asks Cole for his
## choices. One line leads to the next on E; Backspace skips to the next choice or the end. Also
## used for a talk with anyone in the street (stay = nobody is moved).

signal starting                  ## a scene or a flight takes him now
signal ended

var player: CharacterPawn
var rig: CameraRig
var ui: DialogueUi
var profile: Profile
var music: MusicPlayer
var daylight: Daylight
var weather: Weather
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
var _spoken := false            ## a recording or voice is speaking this line
var _quiet := 0.0              ## s since it ended
var _aloft := false            ## after ( fade ): the camera is over the roofs while the narrator speaks
var _walks: Array[WalkTo] = []  ## who is still on the way to his mark
var _sky: SkyFlight
var _flight := {}               ## he is on his way across the city: {at, yaw, then, phase, t}
var streamer: WorldStreamer
var bits: StageBits             ## coins, crowds, somebody who walks off: what the narrator tells, shown

func setup() -> void:
	ui.answered.connect(choose)
	ui.skipped.connect(skip)
	bits = StageBits.new()
	bits.name = "StageBits"
	bits.stage = self
	add_child(bits)
	if rig != null:
		_shot = TalkShot.new()
		_shot.name = "StageShot"
		rig.add_child(_shot)
		_sky = SkyFlight.new()
		_sky.name = "SkyFlight"
		rig.add_child(_sky)

# --- from one place to the next, without a cut --------------------------------------------------------

const HIGH := 48.0              ## m over him, at least

## The way out of a room for the camera: through the window.
func _window(p: Vector3, out: bool) -> PackedVector3Array:
	if not Flat.inside(p):
		return []
	var way := PackedVector3Array([Flat.ORIGIN + Vector3(1.8, 1.6, 2.6), Flat.ORIGIN + Vector3(1.8, 2.6, 11.0)])
	if not out:
		way.reverse()
	return way

## The camera leaves him and waits over the roofs (time passes, the narrator speaks).
func lift(secs := 2.2, tilt := -15.0) -> void:
	if rig == null:
		return
	var way := _window(rig.camera.global_position, true)
	var yaw := rig.camera.global_rotation.y if way.is_empty() else PI
	_sky.look_from(player.global_position + Vector3.UP * HIGH + Vector3.FORWARD.rotated(Vector3.UP, yaw) * (0.0 if way.is_empty() else 26.0), yaw, deg_to_rad(tilt))
	rig.set_behaviour(_sky)
	rig.glide(secs, way)

func aloft() -> bool:
	return rig != null and rig.behaviour == _sky

## Down again, to whatever the camera shows next (`b`, or him).
func come_down(b: CameraBehaviour = null, secs := 2.0) -> void:
	if rig == null:
		return
	rig.set_behaviour(b if b != null else rig.behaviour_named("OrbitFollow"))
	rig.glide(secs, _window(player.global_position, false))

## The next picture is reached in a smooth move of at least `secs`.
func ease_to(secs: float) -> void:
	if rig != null and rig.gliding() < secs:
		rig.glide(secs)

func flying() -> bool:
	return not _flight.is_empty()

## Across the city: the camera rises over the roofs, travels to `at` and comes down there, where
## he is. `then` runs as it begins to come down: what it sets up is what the camera arrives at.
func fly(at: Vector3, yaw: float, then := Callable()) -> void:
	starting.emit()
	if rig == null:
		bring(at)
		player.teleport(stand_at(at) + Vector3.UP * 0.05, yaw)
		if then.is_valid():
			then.call()
		return
	var to := at - player.global_position
	to.y = 0.0
	var far := to.length()
	_flight = {at = at, yaw = yaw, then = then, phase = &"up", t = 0.0, far = far, pinned = player.pinned, safe = player.health.invulnerable}
	player.pinned = true
	player.velocity = Vector3.ZERO
	player.intent = PawnIntent.new()
	player.health.invulnerable = true
	InputContexts.push(InputContexts.Context.MENU)
	_flight.high = clampf(far * 0.25, HIGH, 130.0)
	if rig.behaviour != _sky:
		var way := _window(rig.camera.global_position, true)
		var head := atan2(-to.x, -to.z) if far > 5.0 else rig.camera.global_rotation.y
		_sky.look_from(player.global_position + Vector3.UP * _flight.high + (Vector3.ZERO if way.is_empty() else Vector3(0, 0, 26)), head, deg_to_rad(-28.0))
		rig.set_behaviour(_sky)
		rig.glide(1.7, way)

func _fly(delta: float) -> void:
	var f := _flight
	f.t += delta
	if f.phase == &"up" and rig.gliding() <= 0.0:
		f.phase = &"over"
		f.t = 0.0
		player.teleport(f.at + Vector3.UP * 0.1, f.yaw)   # the streets there load while the camera is on its way
		var back := Vector3.BACK.rotated(Vector3.UP, f.yaw)
		_sky.look_from(f.at + Vector3.UP * f.high + back * f.high * 0.45, f.yaw, deg_to_rad(-52.0))
		rig.glide(clampf(f.far / 240.0, 0.9, 3.0))
	elif f.phase == &"over" and rig.gliding() <= 0.0 and f.t > 0.5 and (streamer == null or streamer.is_settled() or f.t > 9.0):
		if streamer != null and f.t > 9.0:
			streamer.prime()
		_flight = {}
		player.teleport(stand_at(f.at) + Vector3.UP * 0.05, f.yaw)
		player.pinned = f.pinned
		player.health.invulnerable = f.safe
		InputContexts.pop()
		rig.yaw = f.yaw
		rig.pitch = deg_to_rad(-12.0)
		come_down()
		if (f.then as Callable).is_valid():
			(f.then as Callable).call()
		rig.glide(2.0, _window(player.global_position, false))   # to whatever `then` has set up

## Starts a scene. `who` = NAME -> pawn. With `at`, everybody is put in place there first.
func play(lines: Array, who: Dictionary, done := Callable(), at := Vector3.INF, yaw := 0.0) -> void:
	if playing:
		return
	starting.emit()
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
	_walks.clear()
	_at = at if placed else player.global_position
	if placed and rig == null:
		_wait = 0.5
		_place.call_deferred(at, yaw)
	elif placed and (aloft() or player.global_position.distance_to(at) > WALK_IN):
		fly(at, yaw, func() -> void:
			_place(at, yaw)
			_open_shot()
			_next())
	else:
		if placed:
			_take_places(at, yaw)
		if rig != null:
			_open_shot()
			ease_to(1.3)
		_next()

const WALK_IN := 26.0           ## m: from further away he doesn't walk to his mark

func _open_shot() -> void:
	var first := _first()
	_shot.setup(player, first if first != null else player)
	_shot.solo = first == null
	rig.set_behaviour(_shot)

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

## Cole in the middle, the others round him in an arc: the place of the `i`th of them and the way
## he looks.
static func arc(at: Vector3, yaw: float, i: int) -> Array:
	var side := deg_to_rad([0.0, 38.0, -38.0, 72.0, -72.0][i % 5])
	return [at + Vector3.FORWARD.rotated(Vector3.UP, yaw + side) * (1.45 + 0.15 * (i % 2)), yaw + side + PI]

func _place(at: Vector3, yaw: float) -> void:
	bring(at)
	player.teleport(stand_at(at), yaw)
	var i := 0
	for n: StringName in actors:
		var p: CharacterPawn = actors[n]
		if not is_instance_valid(p):
			continue
		var a := arc(at, yaw, i)
		p.teleport(stand_at(a[0]), a[1])
		i += 1

## The same, but everybody walks there.
func _take_places(at: Vector3, yaw: float) -> void:
	_walk(player, stand_at(at), yaw)
	var i := 0
	for n: StringName in actors:
		var p: CharacterPawn = actors[n]
		if not is_instance_valid(p):
			continue
		var a := arc(at, yaw, i)
		i += 1
		if p.global_position.distance_to(a[0]) > WALK_IN:
			p.teleport(stand_at(a[0]), a[1])
		else:
			_walk(p, stand_at(a[0]), a[1])

func _walk(p: CharacterPawn, to: Vector3, yaw: float) -> void:
	var a := _him if p == player else p.get_node_or_null(^"PedAnimator") as PedAnimator
	if a == null or a.awake:
		p.teleport(to, yaw)
		return
	_walks = _walks.filter(func(w: WalkTo) -> bool: return w.pawn != p)
	_walks.append(WalkTo.make(p, a, [to], yaw))

## A clip for somebody: now, or as soon as he is where he is going.
func _does(p: CharacterPawn, a: PedAnimator, clip: String, from := 0.0) -> void:
	for w in _walks:
		if w.pawn == p:
			w.after = clip
			return
	a.play(clip, from, 0.4)

## A long way: the streets there must be loaded before he stands in them.
func bring(at: Vector3) -> void:
	if at.distance_to(player.global_position) > 90.0 and streamer != null:
		player.teleport(at + Vector3.UP * 0.1)
		streamer.prime()

## Where somebody can stand at `p` or right beside it: on the ground, not in or on the furniture.
func stand_at(p: Vector3) -> Vector3:
	return floor_at(Footing.near(player, p))

## The ground under `p` (a kerb, a terrace), so nobody sinks in.
func floor_at(p: Vector3) -> Vector3:
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 3.0, Layers.WORLD_STATIC | Layers.TERRAIN))
	return hit.position if not hit.is_empty() else p

func _process(delta: float) -> void:
	if flying():
		_fly(delta)
		return
	if not playing:
		return
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			ui.title = ""
			_next()
	elif _spoken:   # when the line is spoken, the talk goes on by itself
		_quiet = 0.0 if Voice.speaking() else _quiet + delta
		if _quiet > 0.55:
			_spoken = false
			if _options.is_empty() and ui.open:
				_next()

## Face to face (a street talk moves nobody but turns them).
func _physics_process(delta: float) -> void:
	if not playing or flying():
		return
	if not _walks.is_empty():
		_walks = _walks.filter(func(w: WalkTo) -> bool: return not w.step(delta))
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
		if _aloft and (l.kind in [&"say", &"title", &"choice"] or l.kind == &"do" and l.words[0] in ["crack", "stroll"]):
			_aloft = false
			come_down(_shot)
		if l.kind in [&"say", &"title", &"choice"] and rig != null and (not _walks.is_empty() or rig.gliding() > 0.5):
			_queue.push_front(l)   # first everybody is there, the camera too
			_wait = 0.1
			return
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
	if bits.low.has(player):
		pass
	elif who == &"HIM":
		_him.play(talk, -1.0, 0.5)
	elif not _busy_clip(_him.clip):
		_him.play("gestic_listen_neutral_01", -1.0, 0.5)
	for n: StringName in actors:
		var p: CharacterPawn = actors[n]
		if not is_instance_valid(p) or p.has_meta(&"seated") or bits.low.has(p):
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
				ease_to(1.1)
				var b := Basis(Vector3.UP, _yaw)
				_shot.fixed = true
				_shot.eye = _at + b * Vector3(float(w[1]), float(w[2]), float(w[3]))
				_shot.aim = _at + b * Vector3(float(w[4]), float(w[5]), float(w[6]))
				_held_shot = true
		"phone":
			on_phone = w[1] == "on"
			_him.hold(&"phone" if on_phone else &"")
			_does(player, _him, "cell_phone_listen_01" if on_phone else "idle_neutral_01")
		"mark":   # to a spot in the flat
			var m := Flat.mark(StringName(w[2]))
			var who: CharacterPawn = player if w[1] == "HIM" else actors[StringName(w[1])]
			if rig != null and _count > 0 and who.global_position.distance_to(m[0]) < 9.0:
				_walk(who, m[0], m[1])
			else:
				who.teleport(m[0], m[1])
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
				ease_to(0.5)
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
		"giant":   # ( giant SHADE 2.3 ): as big as it will be in the fight
			var big: CharacterPawn = actors[StringName(w[1])]
			Shades.grow(big, float(w[2]) / float(big.get_meta(&"size", 1.0)))
			big.set_meta(&"size", float(w[2]))
		"shake":
			if rig != null:
				rig.add_trauma(0.8)
			Sfx.play(fx, "crack_open", player.global_position)
		"fade":   # time passes: the camera goes up over the roofs
			lift()
			_aloft = rig != null
			_wait = 1.4 if rig != null else 0.4
			return true
		"wait":
			_wait = float(w[1])
			return true
		"wide":
			if _shot != null and _first() != null:
				_shot.setup(player, _first())
				_shot.side_on = true
				ease_to(1.0)
		"look":
			_frame(player if w[1] == "HIM" else actors.get(StringName(w[1])))
		"high":   # from above, looking down on them
			if _shot != null:
				ease_to(1.4)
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
			if String(w[0]) in StageBits.WORDS:
				bits.word(PackedStringArray(w))
				return false
			if w.size() > 1 and String(w[1]) in StageBits.VERBS:
				bits.does(w[0], w[1], PackedStringArray(w.slice(2)))
				return false
			var id := StringName(w[0])
			var clip := " ".join(w.slice(1))
			if id == &"HIM":
				_does(player, _him, clip)
			elif is_instance_valid(actors.get(id)):
				_does(actors[id], actors[id].get_node(^"PedAnimator") as PedAnimator, clip)
	return false

func rain(how: String) -> void:
	if weather == null:
		return
	# the whole sky takes part, and the street gets wet
	weather.forced = &"clear" if how == "off" else &"rain"
	weather.hang = how == "still"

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
			ease_to(1.2)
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
		ease_to(1.0)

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
	if flying():   # over the city: it goes on when he is there
		return
	_wait = -1.0
	ui.title = ""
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
	bits.clear()
	_end_stroll()
	hands = false
	on_phone = false
	playing = false
	_wait = -1.0
	_spoken = false
	_held_shot = false
	_walks.clear()
	var high := _aloft
	_aloft = false
	if flying():   # called off on the way
		player.pinned = _flight.pinned
		_flight = {}
		InputContexts.pop()
	if music != null:
		music.special = ""
	Voice.hush()
	for c in _cracks:
		if is_instance_valid(c):
			c.close()
	_cracks.clear()
	ui.title = ""
	ui.can_skip = false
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
		if high:
			come_down()
		else:
			rig.set_behaviour(rig.behaviour_named("OrbitFollow"))
			ease_to(1.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _mouse
