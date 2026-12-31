class_name Hunt
extends Node
## Meridian looks for people like him. Who sees him use a power rings them up; he can talk them out
## of it. Then the collectors come: two on foot (1), a car full (2), two cars and one of them with
## powers himself (3). They only know what they see. Out of their sight for long enough he has lost
## them: sooner at night, in the rain, out of the city, ducked, or in a car they don't know. Only
## when he has the city to himself: a mission or a job calls it off.

signal started
signal lost_them
signal beaten

const TOP := 3
const SEEN_AT := 26.0          ## m: people notice a power this near
const CALL := 8.0              ## s until they have told Meridian
const REACH := 2.6             ## m to talk somebody out of it
const SIGHT := 44.0            ## m a collector sees by day
const HOLD := 1.3              ## s they still know where he is after losing sight of him
const HIDE := [0.0, 22.0, 32.0, 42.0]      ## s out of sight, by level
const PATIENCE := 75.0         ## s in their sight before they send more
const MAX_MEN := 6
const PEACE := 240.0           ## s of quiet after he has beaten them all
const QUIET := 25.0            ## s before anybody rings again after he got away
const PRICE := 25
const PRIZE := 80
const TAKEN := 60              ## $ they take off him at most

const CALLS: Array[String] = ["Hello, Meridian? There's a man here, and he isn't normal.", "It's one of them! He did something with his hands. Please come quickly.",
	"Meridian? You said there's a reward. Well, I'm looking at him."]
const PLEASE: Array[String] = ["Please don't. They lock people like me up.", "It's all right. I won't hurt you. Just put the phone away."]
const FINE: Array[String] = ["All right. I didn't see anything.", "You've got kind eyes. Go on, before I change my mind."]
const PAID := "For twenty-five dollars? I've forgotten you already."
const SPOT: Array[String] = ["There he is!", "That's him! Take him alive!", "He's over there. Go round the other side!"]
const LOST: Array[String] = ["Where did he go?", "He was here a second ago. Look round."]
const GIVE_UP: Array[String] = ["We've lost him. Let's go.", "He's gone. You tell them this time."]
const OUT := "Get out of the car, Mr Cole."
const COLLECTOR := "I came out of a crack too, Cole. I sold my name. You'd be surprised what they pay for one."
const MEN := ["police_male_03", "business_male_07"]
const VOICES := ["GUARD", "FOE"]
const PAINT := Color(0.03, 0.3, 0.16)      ## Meridian green

var story: Story
var level := 0
var last := Vector3.ZERO       ## where he was seen last
var lost := 0.0                ## s they have been without him (times how well he hides)
var crumbs: Array[Vector3] = []            ## the way he went while they saw him
var men: Array[CharacterPawn] = []
var cars: Array[Pursuit] = []
var callers: Array = []        ## {who, t}
var took := false              ## they got him: his pockets are empty
var car_park: CarPark
var ground: Callable
var on := true                 ## Settings
var peace := 0.0
var _seen := 0.0
var _age := 0.0
var _due: Array = []           ## [s, what]: on their way
var _next := -1.0
var _down := 0
var _told := 0.0               ## s in which people still tell them where he is
var _came := false             ## they have been where he was seen last
var _known_car := 0
var _bark := 0.0
var _said_lost := true
var _tick := 0.0
var _fly := 0.0
var _boss: CharacterPawn
var _gone: Array = []          ## those who go home
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	on = bool(Settings.get_value("hunters"))
	story.player.powers.used.connect(func(_id: StringName) -> void: shown())
	story.player.ultimate.struck.connect(shown)
	if story.player.rift != null:
		story.player.rift.used.connect(func(k: StringName) -> void:
			if k != &"slow":
				shown())
	story.player.health.died.connect(func(_e: DamageEvent) -> void: _caught())

# --- what others ask ----------------------------------------------------------------------------

func seen() -> bool:
	return level > 0 and _seen > 0.0

func car() -> VehiclePawn:
	return story.controller.vehicle if story.controller != null else null

## Something else has him: they wait.
func idle() -> bool:
	return story.busy()

func at_large() -> bool:
	var s := story
	return on and not s.player.ordinary and not s.runner.active() and s.daylight.mood != "other"

## How far they can make him out just now.
func sight() -> float:
	var r := SIGHT * lerpf(1.0, 0.6, Daylight.lamps_now) * (1.0 - 0.35 * Weather.rain_now)
	var c := car()
	if c != null:
		return r if c.get_instance_id() == _known_car else r * 0.25
	if story.player.motor.crouched:
		r *= 0.5
	return r

func can_see(eye: Vector3, ahead: Vector3) -> bool:
	var p := story.player
	if p.health.dead or Flat.inside(p.global_position):
		return false
	var to := p.global_position - eye
	var d := to.length()
	if d > sight() or d > 6.0 and ahead.dot(to / d) < 0.1:
		return false
	var ex: Array[RID] = [p.get_rid()]
	if car() != null:
		ex.append(car().get_rid())
	var space := p.get_world_3d().direct_space_state
	for h: float in ([0.7] if p.motor.crouched else [1.6, 1.0]):
		var q := PhysicsRayQueryParameters3D.create(eye, p.global_position + Vector3.UP * h, Layers.WORLD_STATIC | Layers.TERRAIN, ex)
		if space.intersect_ray(q).is_empty():
			return true
	return false

## One of them has him in sight, and says so over the radio.
func spotted(by: Node3D) -> void:
	if level == 0:
		return
	if not seen() and _bark <= 0.0 and by is CharacterPawn:
		_say(by, SPOT.pick_random())
	_seen = HOLD
	_said_lost = false
	last = story.player.global_position
	lost = 0.0
	if car() != null:
		_known_car = car().get_instance_id()
	if crumbs.is_empty() or crumbs[-1].distance_to(last) > 7.0:
		crumbs.append(last)
		if crumbs.size() > 80:
			crumbs.remove_at(0)

# --- being seen ------------------------------------------------------------------------------------

## He has used a power. Who saw it?
func shown() -> void:
	if not at_large() or idle():
		return
	if level > 0 and seen():
		_age += 6.0
	if peace > 0.0 or callers.size() >= 2 or story.population == null:
		return
	var at := story.player.global_position
	var near: Array = []
	for p in story.population.peds:
		if not is_instance_valid(p) or p.health.dead or p.has_meta(&"story"):
			continue
		var b := p.get_node_or_null(^"Brain") as PedController
		var d := p.global_position.distance_to(at)
		if b == null or d > SEEN_AT or b.state == PedController.State.FLEE or not _clear(p.global_position + Vector3.UP * 1.6, at + Vector3.UP * 1.5):
			continue
		if callers.any(func(c: Dictionary) -> bool: return c.who == p):
			continue
		near.append([d, p, b])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rings := level == 0 or _rng.randf() < 0.4
	for row: Array in near:
		var far_enough: bool = row[0] > 5.0
		if rings and far_enough and not row[2].spot.get("keeper", false):
			rings = false
			_ring(row[1], row[2])
		elif _rng.randf() < 0.45 and not row[2].spot.get("keeper", false):
			(row[2] as PedController).scare(at, 5.0)

func _ring(p: CharacterPawn, b: PedController) -> void:
	b.report(story.player, CALL + 2.0)
	callers.append({who = p, t = CALL})
	story.romance.ui.bubble(p, "", CALLS.pick_random(), 5.0, _scared(p))
	Sfx.play(p, "phone_ring", p.global_position + Vector3.UP * 1.5, -8.0)
	story.remark.call_deferred(&"hunted_after" if story.profile.done.has("m20") else &"hunted")

static func _scared(p: Node) -> String:
	return "f_scared" if p.get_meta(&"female", false) else "m_scared"

func _callers(delta: float) -> void:
	var s := story
	for c: Dictionary in callers.duplicate():
		var p: CharacterPawn = c.who if is_instance_valid(c.who) else null
		var b := p.get_node_or_null(^"Brain") as PedController if p != null else null
		if b == null or p.health.dead or not b.calling:
			callers.erase(c)
			continue
		c.t -= delta
		s.hud.offers.append([p.global_position + Vector3.DOWN * 2.0, "calling Meridian  %d s" % ceili(c.t), Color(1, 0.45, 0.3), true])
		if c.t <= 0.0:
			callers.erase(c)
			b.calling = false
			last = p.global_position.lerp(s.player.global_position, 0.7)
			raise()
			continue
		if car() == null and p.global_position.distance_to(s.player.global_position) < REACH and not s.romance.claimed:
			s.romance.claimed = true
			var kind := s.profile.humanity >= 45.0
			var can := kind or s.profile.money >= PRICE
			s.romance.ui.prompt = "E   ask %s not to" % ("her" if p.get_meta(&"female", false) else "him") if kind else ("E   $%d to keep quiet" % PRICE if can else "afraid of you: $%d would help" % PRICE)
			if can and Input.is_action_just_pressed("interact"):
				ask(c)

## Talks them out of it. Somebody who has kept his heart is believed; the others pay.
func ask(c: Dictionary) -> void:
	var p: CharacterPawn = c.who
	callers.erase(c)
	var b := p.get_node(^"Brain") as PedController
	b.calling = false
	var kind := story.profile.humanity >= 45.0
	if kind:
		story.profile.feel(0.5)
	else:
		story.profile.pay(-PRICE)
	story.romance.ui.bubble(story.player, "Cole", PLEASE.pick_random(), 3.0, "HIM")
	story.romance.ui.bubble(p, "", FINE.pick_random() if kind else PAID, 4.0, "f_warm" if p.get_meta(&"female", false) else "m_warm")
	b.notice(story.player, 6.0, "gestic_talk_relaxed_01")

# --- the levels ---------------------------------------------------------------------------------------

## They know, or they know more: the next level.
func raise() -> void:
	lost = 0.0
	if level >= TOP or level > 0 and _age < 8.0:
		return
	level += 1
	_age = 0.0
	_next = -1.0
	_down = 0
	if level == 1:
		crumbs.clear()
		started.emit()
	_send()
	Sfx.play(story.player, "clue", story.player.global_position + Vector3.UP, -4.0, 0.0)

func _send() -> void:
	_came = false
	_told = 35.0
	match level:
		1: _due.append([5.0, ["b", "b"]])
		2: _due.append([4.0, [&"car", "b", "b", "a"]])
		3: _due.append_array([[4.0, [&"car", "x", "b"]], [9.0, [&"car", "b", "b"]]])

func _process(delta: float) -> void:
	_leavers()
	peace = maxf(0.0, peace - delta)
	var s := story
	s.hud.hunt = []
	s.hud.hunters = []
	if not at_large():
		if level > 0 or not callers.is_empty():
			call_off()
		return
	if idle():
		return
	_watch_flying(delta)
	_callers(delta)
	if level == 0:
		return
	_bark -= delta
	_seen = maxf(0.0, _seen - delta)
	men = men.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not (m as CharacterPawn).health.dead)
	cars = cars.filter(func(c: Variant) -> bool: return is_instance_valid(c) and is_instance_valid((c as Pursuit).car))
	_arrive(delta)
	_came = _came or _about()
	_told = maxf(0.0, _told - delta)
	if not _came and _told > 0.0 and not Flat.inside(story.player.global_position):
		last = story.player.global_position
	if seen():
		_age += delta
		if _age > PATIENCE:
			raise()
	else:
		lost += delta * hiding() * (1.0 if _came or last.distance_to(story.player.global_position) > 150.0 else 0.35)   # nobody there yet to look for him
		if not _said_lost and lost > 2.5 and not men.is_empty():
			_said_lost = true
			_say(men.pick_random(), LOST.pick_random())
		if lost > HIDE[level]:
			_got_away()
			return
	_tick -= delta
	if _tick < 0.0:
		_tick = 0.6
		_left_behind()
	if men.is_empty() and cars.is_empty() and _due.is_empty():
		_all_down(delta)
	_show()

## Is any of them where he was seen last?
func _about() -> bool:
	return men.any(func(m: CharacterPawn) -> bool: return m.global_position.distance_to(last) < 30.0) \
		or cars.any(func(c: Pursuit) -> bool: return c.car.global_position.distance_to(last) < 45.0)

## How well he hides: the search is over sooner.
func hiding() -> float:
	var r := 1.0 + 0.4 * Daylight.lamps_now + 0.4 * Weather.rain_now
	var p := story.player.global_position
	if not Pursuit.in_city(p):
		r += 0.3
	if Flat.inside(p):
		r += 2.0
	if car() != null and car().get_instance_id() != _known_car or car() == null and story.player.motor.crouched:
		r += 0.5
	return r

## Those on their way are here.
func _arrive(delta: float) -> void:
	for d: Array in _due.duplicate():
		d[0] -= delta
		if d[0] > 0.0:
			continue
		if men.size() + cars.size() * 2 >= MAX_MEN + 2:
			d[0] = 4.0
			continue
		var who: Array = d[1]
		if who[0] is StringName:
			if send_car(who.slice(1)):
				_due.erase(d)
			else:
				d[0] = 1.5
				d.append(0)
				if d.size() > 7:   # no road for a car here: they walk
					d[1] = who.slice(1)
			continue
		var at := _unseen_place()
		if at == Vector3.INF:
			d[0] = 0.7
			continue
		_due.erase(d)
		for i in who.size():
			collector(who[i], at + Vector3(i * 1.2, 0, 0))

	# he drives, and nobody is behind him any more
	if level >= 2 and car() != null and seen() and cars.is_empty() and _due.is_empty():
		_due.append([7.0, [&"car", "b", "b"]])

## A place where nobody sees them come round the corner.
func _unseen_place() -> Vector3:
	var town := Pursuit.in_city(last)
	for i in 14:
		var at := Vector3.INF
		if town:
			var r := Sidewalks.random_spot(last, 30.0, 70.0, _rng)
			if r.is_empty():
				continue
			at = r.pos
		else:
			at = story.player.global_position + Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(34.0, 44.0)
			at.y = float(ground.call(at)) if ground.is_valid() else 0.0
			if at.y < Land.WATER + 0.3:
				continue
		if hidden(at) and _active(at):
			return at + Vector3.UP * 0.05
	return Vector3.INF

func _active(p: Vector3) -> bool:
	var st := story.population.streamer
	return st == null or st.is_active(WorldGrid.cell_of(p))

## Not on the screen, or behind something, or far off.
func hidden(p: Vector3) -> bool:
	if p.distance_to(story.player.global_position) < 22.0:
		return false
	var cam := story.get_viewport().get_camera_3d()
	if cam == null:
		return true
	var to := p - cam.global_position
	if to.length() > 110.0 or (-cam.global_basis.z).dot(to.normalized()) < 0.3:
		return true
	return not _clear(cam.global_position, p + Vector3.UP * 1.6) and not _clear(cam.global_position, p + Vector3.UP * 0.6)

func _clear(a: Vector3, b: Vector3) -> bool:
	return story.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Layers.WORLD_STATIC | Layers.TERRAIN)).is_empty()

## One of them, standing at `at`: "b" fists, "a" a bow, "x" the one with powers.
func collector(what: String, at: Vector3) -> CharacterPawn:
	var p := story.population.spawn_person(MEN[men.size() % MEN.size()] if what != "x" else "business_male_07", at)
	story.population.peds.erase(p)
	p.add_to_group(&"hunters")
	p.set_meta(&"hunter", what)
	p.set_meta(&"voice", VOICES[men.size() % VOICES.size()] if what != "x" else "FOE")
	var b := HunterBrain.new()
	b.hunt = self
	b.human = what != "x"
	if what == "a":
		b.kind = EnemyController.Kind.ARCHER
	Shades.person(p, {"b": 80.0, "a": 60.0, "x": 260.0}[what], b)
	p.health.died.connect(func(_e: DamageEvent) -> void: _down += 1)
	men.append(p)
	if what == "x":
		_boss = p
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.7, 0.3, 1.0)
		glow.light_energy = 0.8
		glow.omni_range = 2.5
		glow.position.y = 1.4
		p.add_child(glow)
	return p

## A green car with `crew` in it, on a street out of his sight.
func send_car(crew: Array) -> bool:
	var me := story.player.global_position
	var place := _road_place(me)
	if place.is_empty():
		return false
	var c := CarModel.make(&"suv", PAINT)
	c.name = "Meridian%d" % (Time.get_ticks_usec() % 100000)
	c.transform = Transform3D(Basis(Vector3.UP, atan2(place.dir.x, place.dir.z)), (place.pos as Vector3) + Vector3.UP * CarModel.GROUND)
	story.player.get_parent().add_child(c)
	var p := Pursuit.new()
	p.name = "Pursuit"
	p.hunt = self
	p.car = c
	p.crew = crew
	p.ground = ground
	c.add_child(p)
	if place.has("from"):
		p.start(place.from, place.to)
	cars.append(p)
	return true

func _road_place(me: Vector3) -> Dictionary:
	if Pursuit.in_city(me):
		for i in 24:
			var mid := Vector2i(Pursuit.nearest_line(me.x), Pursuit.nearest_line(me.z))
			var a := (mid + Vector2i(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1))).clamp(Vector2i.ZERO, Vector2i(11, 11))
			var step: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][_rng.randi() % 4]
			var b := a + step
			if b.x < 0 or b.y < 0 or b.x > 11 or b.y > 11:
				continue
			if MissionRunner._flat(Traffic.junction(b), me) > MissionRunner._flat(Traffic.junction(a), me):   # his way
				var c := a
				a = b
				b = c
			var dir := Traffic._dir(a, b)
			var at := Traffic.junction(a) + dir * _rng.randf_range(20.0, 90.0) + Traffic._right(dir) * Traffic.LANE
			var d := at.distance_to(me)
			if d > 60.0 and d < (140.0 if i < 14 else 180.0) and hidden(at) and _active(at) and _room(at):
				return {pos = at, dir = dir, from = a, to = b}
		return {}
	if not ground.is_valid():
		return {}
	var best := {}
	var near := 170.0
	for r in LandTraffic.ROADS:
		var l := Land.line(r)
		for i in range(1, l.size() - 1, 3):
			var d := Vector2(me.x, me.z).distance_to(l[i])
			if d > 75.0 and d < near:
				var at := Vector3(l[i].x, 0, l[i].y)
				at.y = float(ground.call(at))
				if hidden(at) and _active(at):
					var dir := Vector3(l[i + 1].x - l[i].x, 0, l[i + 1].y - l[i].y).normalized()
					near = d
					best = {pos = at, dir = dir * (1.0 if dir.dot(me - at) > 0.0 else -1.0)}
	return best

func _room(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5, 1.2, 8)
	q.shape = box
	q.transform = Transform3D(Basis(), at + Vector3.UP * 1.2)
	q.collision_mask = Layers.PLAYER | Layers.NPC | Layers.VEHICLE | Layers.WORLD_STATIC
	return story.player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## The car has stopped: they get out on both sides, and it stays there as any other car.
func get_out(p: Pursuit) -> void:
	cars.erase(p)
	var c := p.car
	if c.controller == p:
		c.release()
		c.brake = c.def.brake_force
	c.remove_from_group(&"pursuit")
	if car_park != null:
		car_park.own.append(c)
	Sfx.play(c, "car_door", c.global_position + Vector3.UP * 0.5)
	if not p.leaving:
		for i in p.crew.size():
			if men.size() >= MAX_MEN:
				break
			var side := 1.0 if i % 2 == 0 else -1.0
			var at := c.global_position + c.global_basis.x * side * 1.7 + c.global_basis.z * (0.5 - float(i / 2) * 1.3)
			at.y = c.global_position.y - CarModel.GROUND + 0.1
			var m := collector(p.crew[i], at)
			if p.crew[i] == "x":
				_say(m, COLLECTOR)
	p.queue_free()

## They have him by the door of his car, and it stands.
func pull_out(by: CharacterPawn) -> void:
	if car() == null or not story.controller.try_exit_vehicle():
		return
	_say(by, OUT)
	Sfx.play(story.player, "car_door", story.player.global_position + Vector3.UP)

func _say(who: Node3D, line: String) -> void:
	_bark = 7.0
	story.romance.ui.bubble(who, "Meridian", line, 3.0, String(who.get_meta(&"voice", "GUARD")))

## Everybody they sent lies in the street. They send more, until there is nobody left to send.
func _all_down(delta: float) -> void:
	if _down == 0:   # he has left them all behind: others come, if they know where he is
		if seen():
			_send()
		return
	if _next < 0.0:
		_next = 4.0 if level >= TOP else 14.0
	_next -= delta
	if _next > 0.0:
		return
	_next = -1.0
	if level < TOP:
		_age = 100.0
		raise()
		return
	story.profile.pay(PRIZE)
	story.romance.ui.note("Meridian has nobody left to send.   +$%d" % PRIZE)
	Sfx.play(story.player, "mission_done", story.player.global_position + Vector3.UP * 1.5, -3.0, 0.0)
	story.remark(&"hunt_won")
	peace = PEACE
	call_off()
	story.save()
	beaten.emit()

func _got_away() -> void:
	if not men.is_empty():
		_say(men.pick_random(), GIVE_UP.pick_random())
	story.romance.ui.note("They've lost you.")
	Sfx.play(story.player, "task_done", story.player.global_position + Vector3.UP, -5.0, 0.0)
	story.remark.call_deferred(&"got_away")
	peace = maxf(peace, QUIET)
	call_off()
	lost_them.emit()

## They got him: he wakes up with empty pockets.
func _caught() -> void:
	if level == 0:
		return
	took = true
	story.profile.pay(-mini(TAKEN, story.profile.money / 2))
	peace = QUIET
	call_off()

## It is over: whoever is still about goes home.
func call_off() -> void:
	level = 0
	lost = 0.0
	_seen = 0.0
	_due.clear()
	for c: Dictionary in callers:
		if is_instance_valid(c.who):
			var b := (c.who as Node).get_node_or_null(^"Brain") as PedController
			if b != null:
				b.calling = false
	callers.clear()
	for m in men:
		if is_instance_valid(m) and not m.health.dead:
			(m.get_node(^"Brain") as HunterBrain).leaving = true
			m.remove_from_group(&"enemies")
			_gone.append(m)
	for c in cars:
		if is_instance_valid(c):
			c.leaving = true
			_gone.append(c.car)
	men.clear()
	cars.clear()
	if story.hud.boss == _boss:
		story.hud.boss = null
	_boss = null
	story.hud.hunt = []
	story.hud.hunters = []

## Those who go home are taken away as soon as nobody sees it.
func _leavers() -> void:
	if _gone.is_empty():
		return
	for n: Variant in _gone.duplicate():
		if not is_instance_valid(n):
			_gone.erase(n)
		elif n is VehiclePawn and (n as VehiclePawn).driver != null:
			_gone.erase(n)
		elif hidden((n as Node3D).global_position) or story.daylight.mood == "other":
			_gone.erase(n)
			(n as Node).queue_free()

## Too far behind to matter: gone, and if he is still in sight of nobody, nobody replaces them.
func _left_behind() -> void:
	var me := story.player.global_position
	for m: CharacterPawn in men.duplicate():
		var town := Pursuit.in_city(m.global_position)   # (out there the ground is only solid round him)
		var d := m.global_position.distance_to(me)
		if ((minf(d, m.global_position.distance_to(last)) > 130.0 if town else d > 60.0) or m.global_position.y < Land.WATER - 6.0) and hidden(m.global_position):
			men.erase(m)
			m.queue_free()
	for c: Pursuit in cars.duplicate():
		if minf(c.car.global_position.distance_to(me), c.car.global_position.distance_to(last)) > 260.0 and hidden(c.car.global_position):
			cars.erase(c)
			c.car.queue_free()

## Flying low over the street is something people look at.
func _watch_flying(delta: float) -> void:
	_fly += delta
	if _fly > 4.0:
		_fly = 0.0
		if story.player.motor.flying() and story.player.global_position.y < 30.0:
			shown()

# --- what he sees of it -------------------------------------------------------------------------------

func _show() -> void:
	var hud := story.hud
	var text := "they've seen you"
	var by := 0.0
	if not seen():
		by = clampf(lost / HIDE[level], 0.0, 1.0)
		text = "they're looking for you" if not men.is_empty() or not cars.is_empty() else "Meridian is on the way"
	hud.hunt = [level, seen(), by, text]
	var me := story.player.global_position
	for m in men:
		if m.global_position.distance_to(me) < 60.0:
			hud.hunters.append(m.global_position)
	for c in cars:
		if c.car.global_position.distance_to(me) < 140.0:
			hud.hunters.append(c.car.global_position)
	if is_instance_valid(_boss) and not _boss.health.dead and _boss.global_position.distance_to(me) < 40.0:
		hud.boss = _boss
		hud.boss_name = "The Collector"
	elif hud.boss == _boss:
		hud.boss = null
