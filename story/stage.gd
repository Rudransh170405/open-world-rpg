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
		(b as CompanionController).held = on
	p.velocity = Vector3.ZERO
	p.pinned = on or (b is PedController and (b as PedController).state == PedController.State.TASK)

## Cole in the middle, the others round him in an arc.
func _place(at: Vector3, yaw: float) -> void:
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
			ui.fade(0.0)
			_next()

## Face to face (a street talk moves nobody but turns them).
func _physics_process(delta: float) -> void:
	if not playing:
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
		match l.kind:
			&"say":
				_say(l.who, l.text)
				return
			&"tell":
				_show("", l.text)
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

func _say(who: StringName, text: String) -> void:
	var p: CharacterPawn = player if who == &"HIM" else actors.get(who)
	var line := _filled(text)
	_frame(p)
	_show(names.get(who, Cast.shown(who)), line)
	var female: bool = who != &"HIM" and is_instance_valid(p) and p.get_meta(&"female", false)
	var c: Dictionary = Cast.ALL.get(who, {pitch = 1.0, rate = 1.0})
	if not Voice.say(line, female, c.pitch, c.rate) and is_instance_valid(p):
		Sfx.play(p, "talk_f" if female else ("shade_talk" if who == &"SHADE" or who == &"MIRROR" else "talk_m"), p.global_position + Vector3.UP * 1.5, -6.0, 0.06)
	_gesture(who, line)

func _gesture(who: StringName, text: String) -> void:
	var talk := "gestic_talk_neutral_01"
	if text.contains("!"):
		talk = "gestic_talk_excited_01"
	elif text.length() < 40:
		talk = "gestic_listen_relaxed_01"
	elif _count % 3 == 0:
		talk = "gestic_talk_relaxed_01"
	elif _count % 3 == 1:
		talk = "gestic_talk_neutral_02"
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
	var other := _first()
	var a := player if p != player else other
	var changed := _shot.to != p or _shot.fixed
	_shot.setup(a if a != null else player, p)
	_shot.solo = a == null
	_shot.side_on = a != null and actors.size() == 1 and _count % 6 == 5
	_shot.snap = changed and _count > 0

## A direction in brackets. True when the scene waits for it.
func _act(w: Array) -> bool:
	var fx := player.get_parent()
	if String(w[0]) in ["crack", "close", "fade", "wait"]:
		ui.text = ""
	match String(w[0]):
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
			_wait = 1.2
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
		rest.append_array(_queue)
		_queue = rest
	_next()

## Runs on, without waiting, to the next choice or the end. What happens still happens.
func skip() -> void:
	if not playing or not _options.is_empty():
		return
	_wait = -1.0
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
		if l.kind == &"do" and l.words[0] in ["light", "gone"]:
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
	playing = false
	_wait = -1.0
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
