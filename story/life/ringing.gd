class_name Ringing
extends Node
## The women have a life with a telephone in it: now and then one of them rings (P answers), asks
## him out, comes up to his flat, or wants to know where he has been. And they have eyes: whoever is
## going out with him and sees him hand in hand with another one says so. Kept in Profile.life
## ("calls").

const FIRST := 150.0              ## s of free time until the first call
const EVERY := Vector2(260.0, 460.0)
const RINGS := 16.0               ## s until she gives up
const NEGLECT := 3                ## days without seeing her
const VISIT_EVERY := 2            ## days
const WAITS := 420.0              ## s she waits at the café or in the park
const STAYS := 600.0              ## s she stays in the flat once he is there
const EYES := 14.0                ## m
const SPOTS := {&"cafe": Vector3(-10, 0, 17.2), &"park": Vector3(0, 0, -25)}
const IN_FLAT := Vector3(-0.35, 0, -1.25)
const AT_HOME: Array[StringName] = [&"make_up", &"scene", &"small", &"flirt", &"hug", &"whisper", &"kiss", &"bye"]

var story: Story
var life: OwnLife
var auto := false                  ## she rings by herself (not in tests of something else)
var who := &""                     ## is ringing now
var kind := &""
var meet := {}                     ## {id, where, at, left}: waits for him there
var guest := {}                    ## {id, left, seen}: is up in his flat, or on her way
var _wait := FIRST
var _left := 0.0
var _buzz := 0.0
var _look := 0.0
var _liked := {}

func _romance() -> Romance:
	return story.romance

func _book(k: String) -> Dictionary:
	var c := life._part("calls")
	if not c.get(k) is Dictionary:
		c[k] = {}
	return c[k]

func _ready() -> void:
	_romance().talk_ended.connect(func(id: StringName) -> void:
		if id != &"stranger":
			met(id))

func met(id: StringName) -> void:
	_book("met")[String(id)] = story.profile.day

func _day_met(id: StringName) -> int:
	if not _book("met").has(String(id)):
		met(id)
	return int(_book("met")[String(id)])

# --- the phone ------------------------------------------------------------------------------------

func _free(quiet := true) -> bool:
	return not story.busy() and not story.runner.active() and story.runner._on_foot() and _romance().talking == &"" and not _romance()._enemies_near(30.0) \
		and story.hunt.level == 0 and not (quiet and Voice.speaking()) and InputContexts.is_active(InputContexts.Context.ON_FOOT)

func _process(delta: float) -> void:
	if who != &"":
		_left -= delta
		_buzz -= delta
		if not _free(false):
			_miss()
		elif _left <= 0.0:
			_miss()
		elif _buzz <= 0.0:
			_buzz = 2.0
			Sfx.play(story.player, "phone_buzz", story.player.global_position + Vector3.UP * 0.9, -4.0, 0.0)
			_romance().ui.note("%s is ringing      P   answer" % _romance()._name(who))
	elif auto and _free() and meet.is_empty() and guest.is_empty() and _romance().with_him == &"":
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(EVERY.x, EVERY.y)
			ring()
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_waits(0.5)
		_visits(0.5)
		_eyes()

## Who has a reason to ring: [id, kind], the most urgent first. Empty: nobody.
func reasons() -> Array:
	var out: Array = []
	var day: int = story.profile.day
	for id in Lovers.IDS:
		var r := _romance().rel(id)
		if r.scene < 1 or r.apart or r.rival != &"" or id == _romance().with_him:
			continue
		if _book("stood").has(String(id)):
			out.append([4.0, id, &"stood"])
		elif day - _day_met(id) >= NEGLECT and r.scene >= 2:
			out.append([3.0, id, &"miss"])
		else:
			if r.dating() and not Flat.inside(story.player.global_position) and day - int(life._part("calls").get("visit", -9)) >= VISIT_EVERY and story.daylight.hour > 16.0:
				out.append([1.6 + randf(), id, &"visit"])
			if r.scene >= 2:
				out.append([1.2 + randf(), id, &"out"])
			out.append([1.0 + randf(), id, &"chat"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out.map(func(a: Array) -> Array: return a.slice(1))

func ring(id := &"", what := &"") -> void:
	if id == &"":
		var all := reasons()
		if all.is_empty():
			return
		id = all[0][0]
		what = all[0][1]
	who = id
	kind = what
	_left = RINGS
	_buzz = 0.0

func _miss() -> void:
	_romance().ui.note("Missed call: %s" % _romance()._name(who))
	who = &""

func _say(id: StringName, t: String) -> Dictionary:
	return {kind = &"say", who = StringName(String(id).to_upper()), text = t, when = ""}

func _opt(t: String, answer: Dictionary, act: Callable) -> Dictionary:
	return {text = t, when = "", fx = "", lines = [answer], act = act}

func _talk(id: StringName, b: Array) -> Array:
	var opts: Array = []
	for a: Array in b[1]:
		opts.append(_opt(a[0], _say(id, a[2]), func() -> void: _romance()._feel(id, a[1])))
	return [_say(id, b[0]), {kind = &"choice", options = opts}]

func answer() -> void:
	var id := who
	var d: Dictionary = Calls.ALL[id]
	var lines: Array = []
	who = &""
	match kind:
		&"stood", &"miss":
			lines = _talk(id, d[String(kind)])
			_book("stood").erase(String(id))
			met(id)
		&"out":
			lines = [_say(id, d.out[1]), {kind = &"choice", options = [_opt(Calls.YES, _say(id, d.out[2]), wait_for_him.bind(id, d.out[0])), _opt(Calls.NO, _say(id, d.out[3]), func() -> void: pass)]}]
		&"visit":
			lines = [_say(id, d.visit[0]), {kind = &"choice", options = [_opt(Calls.KEY, _say(id, d.visit[1]), comes_over.bind(id)), _opt(Calls.NO, _say(id, d.visit[2]), func() -> void: pass)]}]
		_:
			var n := int(_book("chats").get(String(id), 0))
			_book("chats")[String(id)] = n + 1
			lines = _talk(id, d.chat[n % d.chat.size()])
	story.stage.on_phone = true
	story.stage.play(lines, {})

# --- she waits for him ------------------------------------------------------------------------------

func wait_for_him(id: StringName, where: StringName) -> void:
	var here := story.player.global_position
	var best: Venues = null
	for v in Venues.all():
		if v.kind == where and (best == null or v.origin.distance_to(here) < best.origin.distance_to(here)):
			best = v
	meet = {id = id, where = where, at = best.at(SPOTS[where]), yaw = best.yaw(0.0), left = WAITS}
	_romance().elsewhere[id] = true
	story.hud.waypoint = meet.at

func _put(id: StringName, at: Vector3, yaw: float) -> bool:
	var rom := _romance()
	var p := rom.her_pawn(id)
	if p != null:
		if p.global_position.distance_to(at) < 6.0:
			return true
		if rom.population._seen(p.global_position) and p.global_position.distance_to(story.player.global_position) < 60.0:
			if not meet.is_empty() and meet.id == id and p.global_position.distance_to(at) < 60.0:
				meet.at = p.global_position   # she is here already: then it's here
				return true
			return false
		rom.women.erase(id)
		p.queue_free()
	rom.appear(id, {pos = at, yaw = yaw, clips = ["idle_waiting_01", "idle_look_around_01"], role = &"", hold = &""})
	return true

func _waits(dt: float) -> void:
	if meet.is_empty():
		return
	var rom := _romance()
	var id: StringName = meet.id
	var ui := rom.ui
	var me := story.player.global_position
	var d := me.distance_to(meet.at)
	meet.left -= dt
	if rom.rel(id).apart or rom.rel(id).rival != &"":
		_no_more()
		return
	if meet.left <= 0.0:
		_book("stood")[String(id)] = true
		rom._feel(id, -4.0)
		ui.note("%s has gone home" % rom._name(id))
		_no_more()
		return
	if rom.date.is_empty():
		ui.target_text = "%s is waiting: %s, %d m" % [rom._name(id), Romance.PLACES[meet.where], int(d)]
		ui.target_at = (meet.at as Vector3) + Vector3.UP * 2.8
	if d > 90.0 or not story.population.streamer.is_active(WorldGrid.cell_of(meet.at)):
		return
	if not _put(id, meet.at, meet.yaw) or me.distance_to(meet.at) > 5.0 or not _free(false):
		return
	var where: StringName = meet.where
	_no_more()
	var p := rom.her_pawn(id)
	(p.get_node(^"Brain") as PedController).notice(story.player, 4.0, "wave_01")
	rom._feel(id, 5.0)
	met(id)
	ui.bubble(p, rom._name(id), Calls.ALL[id].here, 5.0, String(id).to_upper())
	var r := rom.rel(id)
	if r.ready_for_scene() and r.next_scene().where == String(where):
		rom.start_date(id, where)
	else:
		rom.invite(id)

func _no_more() -> void:
	var rom := _romance()
	rom.elsewhere.erase(meet.id)
	if story.hud.waypoint == meet.at:
		story.hud.waypoint = Vector3.INF
	meet = {}
	if rom.date.is_empty():
		rom.ui.target_text = ""
		rom.ui.target_at = Vector3.INF

# --- up in his flat -----------------------------------------------------------------------------------

func comes_over(id: StringName) -> void:
	life._part("calls")["visit"] = story.profile.day
	guest = {id = id, left = STAYS, seen = false}
	_liked = {}
	_romance().elsewhere[id] = true
	story.hud.waypoint = Stairwell.doorstep()

func _visits(dt: float) -> void:
	if guest.is_empty():
		return
	var rom := _romance()
	var id: StringName = guest.id
	var home := Flat.inside(story.player.global_position)
	var at := Flat.ORIGIN + IN_FLAT
	var flat := Vector2(at.x - story.player.global_position.x, at.z - story.player.global_position.z).length()
	if rom.with_him == id or rom.rel(id).apart or guest.left <= 0.0 and not home and flat > 20.0:
		var p := rom.her_pawn(id)
		if p != null and rom.with_him != id:
			rom.women.erase(id)
			p.queue_free()
		rom.elsewhere.erase(id)
		guest = {}
		return
	if not home and flat < 70.0:
		_put(id, at, atan2(-(3.0 - IN_FLAT.x), -(-2.6 - IN_FLAT.z)))
	guest.left -= dt if guest.seen else dt * 0.4
	if home and not guest.seen and rom.her_pawn(id) != null:
		guest.seen = true
		guest.left = STAYS
		if story.hud.waypoint == Stairwell.doorstep():
			story.hud.waypoint = Vector3.INF
		var p := rom.her_pawn(id)
		(p.get_node(^"Brain") as PedController).notice(story.player, 4.0, "wave_01")
		rom._greeted[id] = rom._now
		rom._feel(id, 4.0)
		met(id)
		rom.ui.bubble(p, rom._name(id), Calls.ALL[id].there, 5.0, String(id).to_upper())

## Is she there with him?
func company() -> StringName:
	return guest.id if not guest.is_empty() and guest.seen and Flat.inside(story.player.global_position) and _romance().her_pawn(guest.id) != null else &""

## `what` = pancake, song or music: once each evening.
func likes(what: StringName, by := 3.0) -> void:
	var id := company()
	if id == &"" or _liked.has(what):
		return
	_liked[what] = true
	var p := _romance().her_pawn(id)
	(p.get_node(^"Brain") as PedController).notice(story.player, 8.0, {&"music": "dancing_neutral", &"song": "gestic_listen_relaxed_01"}.get(what, "gestic_laugh_low"))
	_romance()._feel(id, by)
	_romance().ui.bubble(p, _romance()._name(id), Calls.ALL[id][String(what)], 5.0, String(id).to_upper())

# --- she has eyes -------------------------------------------------------------------------------------

func _eyes() -> void:
	var rom := _romance()
	var a := rom.with_him
	if a == &"" or rom.talking != &"" or story.busy() or rom.her_pawn(a) == null or not (rom.holds_hands(a) or not rom.date.is_empty()):
		return
	for b: StringName in rom.women:
		var p := rom.her_pawn(b)
		if b == a or p == null or not rom.rel(b).dating() or rom.rel(b).apart or rom.rel(b).rival != &"" or p.global_position.distance_to(story.player.global_position) > EYES:
			continue
		var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.6, story.player.global_position + Vector3.UP * 1.5, Layers.WORLD_STATIC)
		if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		rom.rel(b).rival = a
		rom._feel(b, -6.0)
		(p.get_node(^"Brain") as PedController).notice(story.player, 7.0, "gestic_talk_angry_01")
		rom._greeted[b] = rom._now
		rom.ui.bubble(p, rom._name(b), Calls.ALL[b].seen, 5.0, String(b).to_upper())
		return
