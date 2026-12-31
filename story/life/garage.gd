class_name Garage
extends Node
## His cars. At the petrol stations somebody sells used ones: four stand there with a price on a
## board, every one of them drivable. The car he uses last waits at his door when he has left it far
## behind or slept; the others are brought when he rings the station. What he owns is kept in
## Profile.life ("cars": [{kind, paint}], "car": which one).

const KINDS := {   ## kind -> what it is called, $, and what the seller says about it
	&"hatch": ["a small car", 180, "She's small, she's old and she starts every single morning. You can't say that about people."],
	&"sedan": ["a family car", 240, "One owner. He only drove it to church. And to the races, but that's near the church."],
	&"van": ["a van", 320, "You can sleep in the back. I did, for a year. Best sleep of my life."],
	&"pickup": ["a pickup", 380, "She'll carry anything. A piano, a cow, a brother-in-law."],
	&"suv": ["a big one, for bad roads", 520, "She'll climb a mountain. She'll also drink a lake on the way up. I'm being honest with you."],
	&"sport": ["a fast one", 980, "Don't look at her like that, or I'll have to put the price up. All right, look."],
}
const HELLO := ["Take your time. Kick the tyres, everybody does. Don't ask me why.", "What can I do for you? The coffee's free, the cars aren't."]
const LESS := "I've got two children and a boat. ...All right. Ten percent. Don't tell the boat."
const DONE := "She's yours. The keys are in her. They always were, if I'm honest."
const NO := "Then she waits here. She's good at that."
const BACK := "I'll give you half of what she's worth. That's not an insult, that's the trade."
const HEY := "Hey! HEY! That one isn't paid for!"
const BRING := "I'll send the boy round with it. He drives like his grandmother. That's why I picked him."
const ASKS := ["What would you give me for my car?", "Which one is the best?", "I'm only looking.", "Could you go down a bit?", "Not today."]
const WHO := "male_adult_13"
const HIS := {"kind": "sedan", "paint": "bf291f"}   ## the one he came with
const LOT := Vector3(-17.0, 0, -4.4)   ## Venues frame of a station: the first car; the others go on along +z
const GAP := 4.7
const MARK := Color(0.55, 1.0, 0.65)  ## his car on the maps
const NEAR := 150.0
const GONE := 185.0
const NEW_STOCK := 3               ## days until other cars stand there
const LEFT := 480.0                ## m from him: his car is brought home
const RESPRAY := 40
const FETCH := 5
const COLOURS := {"red": Color("bf291f"), "white": Color("e4e6e8"), "black": Color("17171c"), "blue": Color("1f3f80"), "green": Color("1a5242"), "yellow": Color("d9a520"), "silver": Color("9ea3a8")}

const SHOT := {kind = &"do", words = ["shot", "1.5", "1.8", "2.6", "-0.3", "0.75", "-2.6"], when = ""}

var story: Story
var life: OwnLife
var brings_home := false           ## (not in tests of something else)
var lot := {}                      ## {venue, i, node, cars: [], seller}: the station he is near
var _t := 0.0
var _day := -1
var _less := -1                    ## the day somebody was talked down
var _said := false

static func spoken() -> Array:
	var out: Array = HELLO + [LESS, DONE, NO, BACK, HEY, BRING]
	for k: Array in KINDS.values():
		out.append(k[2])
	return out

func park() -> CarPark:
	return story.hunt.car_park if story.hunt != null else null

func list() -> Array:
	var b := life.book()
	if not b.get("cars") is Array or (b.cars as Array).is_empty():
		b["cars"] = [HIS.duplicate()]
	return b.cars

func which() -> int:
	return clampi(int(life.book().get("car", 0)), 0, list().size() - 1)

## The car he uses, wherever it stands.
func car() -> VehiclePawn:
	var p := park()
	if p == null or p.own.is_empty() or not is_instance_valid(p.own[0]):
		return null
	return p.own[0]

static func door() -> Array:
	return [Vector3(-401.0, 0, 170.4), PI * 0.5]

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or park() == null:
		return
	_t = 0.5
	var here := (park().focus.call() as Node3D).global_position if park().focus.is_valid() else story.player.global_position
	_lots(here)
	_theft()
	_home(here)

# --- his car ----------------------------------------------------------------------------------------

func _as_booked(c: VehiclePawn) -> bool:
	var e: Dictionary = list()[which()]
	return c.kind == StringName(e.kind) and c.get_meta(&"paint", HIS.paint) == e.paint

func _home(here: Vector3) -> void:
	if not brings_home:
		return
	var p := park()
	if p.kept.is_empty():   # the place at his door is his
		for i in CarSpots.all().size():
			if (CarSpots.all()[i].pos as Vector3).distance_to(door()[0]) < 2.0:
				p.kept[i] = true
	var c := car()
	var at: Vector3 = door()[0]
	var slept: bool = story.profile.day != _day   # (and when the game begins)
	_day = story.profile.day
	if c != null and _as_booked(c):
		if c.driver != null or c.global_position.distance_to(at) < 60.0:
			return
		var d := c.global_position.distance_to(here)
		if d < 60.0 or d < LEFT and not slept:
			return
	elif c != null and c.driver != null:
		return
	if p._seen(at) and here.distance_to(at) > 4.0 and not Flat.inside(here) and c != null:
		return
	put(at, door()[1])

## The car of the book stands there now.
func put(at: Vector3, yaw: float) -> VehiclePawn:
	var e: Dictionary = list()[which()]
	var p := park()
	var old := car()
	var c := CarModel.make(StringName(e.kind), Color(e.paint))
	c.name = "HisCar"
	c.set_meta(&"paint", e.paint)
	c.position = at + Vector3.UP * CarModel.GROUND
	c.rotation.y = yaw
	p.actors.add_child(c)
	c.set_parked(at.distance_to(story.player.global_position) > CarPark.NEAR)
	_mine(c)
	if old != null and (old.get_meta(&"paint", HIS.paint) == e.paint and old.kind == c.kind or old.global_position.distance_to(story.player.global_position) > 60.0):
		p.own.erase(old)
		old.queue_free()
	return c

func _mine(c: VehiclePawn) -> void:
	var p := park()
	p.own.erase(c)
	p.own.push_front(c)

func called(i: int) -> String:
	var e: Dictionary = list()[i]
	var tone := "his"
	var best := INF
	for n: String in COLOURS:
		var a: Color = COLOURS[n]
		var b := Color(e.paint)
		var d := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
		if d < best:
			best = d
			tone = n
	return "the %s %s" % [tone, {"hatch": "small car", "sedan": "family car", "suv": "big car", "sport": "sports car"}.get(e.kind, e.kind)]

## For the phone: what he can have brought.
func calls() -> Array:
	var out: Array = []
	for i in list().size():
		if story.profile.money >= FETCH:
			out.append({text = "(%s, please   $%d)" % [called(i), FETCH], when = "", fx = "", lines = [{kind = &"say", who = &"SELLER", text = BRING, when = ""}], act = func() -> void:
				story.stage.ended.connect(func() -> void: bring.call_deferred(i), CONNECT_ONE_SHOT)})
	if out.is_empty():
		out.append({text = "(ask what it costs)", when = "", fx = "", lines = [{kind = &"tell", text = Story.TOLD[5], when = ""}]})
	out.append({text = "(never mind)", when = "", fx = "", lines = []})
	return out

## The boy from the station leaves it at the kerb, round the corner.
func bring(i: int) -> void:
	var me := story.player.global_position
	var c := car()
	if c != null and which() == i and c.global_position.distance_to(me) < 60.0 and c.global_basis.y.y > 0.5:
		story.romance.ui.note("It's standing right there")
		return
	life.book()["car"] = i
	story.profile.pay(-FETCH)
	var spot := kerb(me)
	c = put(spot[0], spot[1])
	story.hud.waypoint = c.global_position
	story.romance.ui.note("Your car is %d m from here" % int(c.global_position.distance_to(me)) if spot[2] else "They left it at your door")

## A free place at the side of the road near `me` that he isn't looking at: [pos, yaw, found].
func kerb(me: Vector3) -> Array:
	var p := park()
	var best: Dictionary = {}
	var d_ := 110.0
	var spots := CarSpots.all()
	for i in spots.size():
		var at: Vector3 = spots[i].pos
		var d := at.distance_to(me)
		if d < 14.0 or d > d_ or p.cars.has(i) or p._seen(at) or not p.streamer.is_active(WorldGrid.cell_of(at)):
			continue
		if get_tree().get_nodes_in_group(&"vehicles").any(func(v: Node) -> bool: return (v as Node3D).global_position.distance_to(at) < 5.0):
			continue
		best = {pos = at, yaw = spots[i].yaw}
		d_ = d
	if best.is_empty():   # every place is taken: behind one that is parked
		for i in p.cars:
			if not is_instance_valid(p.cars[i]):
				continue
			var at: Vector3 = spots[i].pos
			var d := at.distance_to(me)
			if d > 14.0 and d < d_ and not p._seen(at) and (p.cars[i] as VehiclePawn).driver == null:
				best = {pos = at, yaw = spots[i].yaw, out = i}
				d_ = d
		if best.has("out"):
			(p.cars[best.out] as Node).queue_free()
			p.cars.erase(best.out)
	return [best.pos, best.yaw, true] if not best.is_empty() else [door()[0], door()[1], false]

# --- where they are sold ----------------------------------------------------------------------------

static func stations() -> Array:
	return CityLots.everywhere().filter(func(v: Venues) -> bool: return v.kind == &"fuel" and maxf(absf(v.origin.x), absf(v.origin.z)) < Land.EDGE)

static func stand(v: Venues, k: int) -> Vector3:
	return v.at(LOT + Vector3(0, 0, GAP * k))

## What stands at station `i` now: four of the six kinds, other ones every few days.
func stock(i: int) -> Array:
	var rng := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	rng.seed = hash([i, story.profile.day / NEW_STOCK, "cars"])
	var kinds: Array = KINDS.keys()
	for k in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var x: Variant = kinds[k]
		kinds[k] = kinds[j]
		kinds[j] = x
	var out: Array = []
	for k: StringName in kinds.slice(0, 4):
		out.append({kind = k, paint = COLOURS.values()[rng.randi() % COLOURS.size()], price = int(round(KINDS[k][1] * rng.randf_range(0.85, 1.15) / 10.0)) * 10})
	return out

func _sold(k: int) -> String:
	@warning_ignore("integer_division")
	return "%d_%d_%d" % [lot.i, story.profile.day / NEW_STOCK, k]

## The nearest place where cars are sold.
static func nearest(p: Vector3) -> Vector3:
	var all := stations()
	all.sort_custom(func(a: Venues, b: Venues) -> bool: return a.origin.distance_to(p) < b.origin.distance_to(p))
	return stand(all[0], 1)

func _lots(here: Vector3) -> void:
	if not lot.is_empty():
		if (lot.venue as Venues).origin.distance_to(here) < GONE:
			return
		for c: Variant in lot.cars:
			if c != null and is_instance_valid(c) and (c as VehiclePawn).driver == null and c != car():
				park().own.erase(c)
				(c as Node).queue_free()
		for n: Variant in [lot.node, lot.seller]:
			if is_instance_valid(n):
				(n as Node).queue_free()
		lot = {}
	var all := stations()
	for i in all.size():
		var v: Venues = all[i]
		if v.origin.distance_to(here) < NEAR and park().streamer.is_active(WorldGrid.cell_of(v.origin)) and PedCast.ready_now(WHO):
			_open(v, i)
			return

func _open(v: Venues, i: int) -> void:
	var node := Node3D.new()
	node.name = "CarSale"
	park().actors.add_child(node)
	lot = {venue = v, i = i, node = node, cars = [], stock = stock(i), seller = null}
	var turn := v.yaw(90.0) + PI
	var gone: Dictionary = life._part("sold")
	for k in 4:
		var e: Dictionary = lot.stock[k]
		if gone.has(_sold(k)):
			lot.cars.append(null)
			continue
		var c := CarModel.make(e.kind, e.paint)
		c.name = "ForSale%d" % k
		c.set_meta(&"paint", (e.paint as Color).to_html(false))
		c.set_meta(&"sale", k)
		c.position = stand(v, k) + Vector3.UP * CarModel.GROUND
		c.rotation.y = turn
		park().actors.add_child(c)
		c.set_parked(true)
		park().own.append(c)
		lot.cars.append(c)
		_board(node, v.at(LOT + Vector3(2.9, 0, GAP * k + 0.95)), turn, "$%d" % e.price)
	_sign(node, v.at(LOT + Vector3(-1.6, 0, GAP * 3 + 3.4)), v.yaw(0.0) + PI)
	var p := story.population.spawn_person(WHO, v.at(LOT + Vector3(5.6, 0, GAP * 1.5)), v.yaw(90.0))
	story.population.peds.erase(p)
	(p.get_node(^"Brain") as PedController).start_task({pos = v.at(LOT + Vector3(5.6, 0, GAP * 1.5)), yaw = v.yaw(110.0), clips = ["idle_waiting_01", "idle_look_around_01", "drink_idle"], role = &"", hold = &""})
	lot.seller = p

func _board(node: Node3D, at: Vector3, yaw: float, text: String) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_STATIC
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.6, 0.85, 0.2)
	cs.shape = s
	cs.position.y = 0.43
	b.add_child(cs)
	for side: float in [-1.0, 1.0]:
		var m := Activity.box(Vector3(0.58, 0.86, 0.02), Color(0.93, 0.92, 0.86))
		m.position = Vector3(0, 0.43, side * 0.1)
		m.rotation.x = -side * 0.2
		m.visibility_range_end = 70.0
		b.add_child(m)
		var l := Label3D.new()
		l.text = text
		l.font_size = 96
		l.pixel_size = 0.0021
		l.modulate = Color(0.7, 0.08, 0.06)
		l.outline_size = 0
		l.position = Vector3(0, 0.5, side * 0.104)
		l.rotation = Vector3(-side * 0.2, 0.0 if side > 0.0 else PI, 0)
		if side < 0.0:
			l.rotation.x = -0.2
		l.visibility_range_end = 45.0
		b.add_child(l)
	node.add_child(b)
	b.global_position = at
	b.rotation.y = yaw

func _sign(node: Node3D, at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	node.add_child(n)
	n.global_position = at
	n.rotation.y = yaw
	for x: float in [-1.3, 1.3]:
		var post := Activity.rod(0.05, 0.05, 2.9, Color(0.5, 0.5, 0.52), 0.6)
		post.position = Vector3(x, 1.45, 0)
		n.add_child(post)
	var b := Activity.box(Vector3(3.0, 0.9, 0.08), Color(0.12, 0.25, 0.42))
	b.position.y = 2.5
	n.add_child(b)
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "GOOD CARS\nmostly"
		l.font_size = 80
		l.pixel_size = 0.0042
		l.line_spacing = -14.0
		l.outline_size = 0
		l.modulate = Color(0.97, 0.95, 0.86)
		l.position = Vector3(0, 2.5, side * 0.045)
		l.rotation.y = 0.0 if side > 0.0 else PI
		l.visibility_range_end = 90.0
		n.add_child(l)

func seller() -> CharacterPawn:
	if lot.is_empty() or not is_instance_valid(lot.seller) or (lot.seller as CharacterPawn).health.dead:
		return null
	return lot.seller

## He just drove off with one of them.
func _theft() -> void:
	if lot.is_empty():
		return
	for k in lot.cars.size():
		var c: Variant = lot.cars[k]
		if c != null and is_instance_valid(c) and (c as VehiclePawn).driver == story.player and c != car():
			lot.cars[k] = null
			life._part("sold")[_sold(k)] = true
			story.profile.feel(-2.0)
			var s := seller()
			if s != null:
				(s.get_node(^"Brain") as PedController).notice(story.player, 6.0, "gestic_talk_angry_01")
				story.romance.ui.bubble(s, "The car dealer", HEY, 4.0, "SELLER")

## For Pastimes: the cars on their boards, the man, and a tin of spray for his own.
func offers() -> Array:
	var out: Array = []
	if lot.is_empty() or story.player.global_position.distance_to((lot.venue as Venues).origin) > 45.0 or seller() == null:
		return out
	var v: Venues = lot.venue
	for k in lot.cars.size():
		var c: Variant = lot.cars[k]
		if c == null or not is_instance_valid(c):
			continue
		var e: Dictionary = lot.stock[k]
		out.append({pos = v.at(LOT + Vector3(3.3, 0, GAP * k)), text = "%s, $%d" % [KINDS[e.kind][0], e.price], near = 1.8, act = look_at.bind(k)})
	out.append({pos = seller().global_position + (-seller().global_basis.z) * 0.9, text = "talk to the car dealer", near = 1.5, act = talk})
	var mine := car()
	if mine != null and mine.driver == null and mine.global_position.distance_to(v.origin) < 30.0 and mine.linear_velocity.length() < 0.5:
		out.append({pos = beside(mine, 1.0, 0.0), text = "paint your car ($%d)" % RESPRAY, near = 2.0, act = colours})
	return out

func _say(t: String) -> Dictionary:
	return {kind = &"say", who = &"SELLER", text = t, when = ""}

func _play(lines: Array, near := false) -> void:
	story.stage.names[&"SELLER"] = "The car dealer"
	story.stage.play(lines, {&"SELLER": seller()} if near else {})

## He turns to it, and it is in the picture.
func _face(c: VehiclePawn) -> void:
	var to := c.global_position - story.player.global_position
	story.player.rotation.y = atan2(-to.x, -to.z)

func talk() -> void:
	var opts: Array = []
	var here: Vector3 = (lot.venue as Venues).origin
	var c := car()
	if list().size() > 1 and c != null and c.global_position.distance_to(here) < 30.0:
		var pay := int(KINDS[StringName(list()[which()].kind)][1] / 2.0)
		opts.append({text = "What would you give me for my car?", when = "", fx = "", lines = [_say(BACK), {kind = &"choice", options = [
			{text = "(sell him %s   $%d)" % [called(which()), pay], when = "", fx = "", lines = [], act = sell.bind(pay)}, {text = "(keep it)", when = "", fx = "", lines = []}]}]})
	opts.append({text = "Which one is the best?", when = "", fx = "", lines = [_say(KINDS[(lot.stock as Array).reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if a.price > b.price else b).kind][2])]})
	opts.append({text = "I'm only looking.", when = "", fx = "", lines = [_say(NO)]})
	var hello: String = HELLO[story.profile.day % HELLO.size()]
	_play([_say(hello), {kind = &"choice", options = opts}], true)

## In front of one of them.
func look_at(k: int) -> void:
	var e: Dictionary = lot.stock[k]
	_face(lot.cars[k])
	_play([SHOT, _say(KINDS[e.kind][2]), {kind = &"choice", options = _deal(k, e.price)}])

func _deal(k: int, price: int) -> Array:
	var opts: Array = []
	if story.profile.money >= price:
		opts.append({text = "(buy it   $%d)" % price, when = "", fx = "", lines = [_say(DONE)], act = buy.bind(k, price)})
	else:
		opts.append({text = "(buy it   $%d)" % price, when = "", fx = "", lines = [{kind = &"tell", text = Story.TOLD[5], when = ""}]})
	if _less != story.profile.day:
		opts.append({text = "Could you go down a bit?", when = "", fx = "", lines = [_say(LESS), {kind = &"choice", options = [
			{text = "(buy it   $%d)" % int(price * 0.9), when = "", fx = "", lines = [_say(DONE)] if story.profile.money >= int(price * 0.9) else [{kind = &"tell", text = Story.TOLD[5], when = ""}],
				act = (buy.bind(k, int(price * 0.9)) if story.profile.money >= int(price * 0.9) else func() -> void: pass)},
			{text = "Not today.", when = "", fx = "", lines = [_say(NO)]}]}], act = func() -> void: _less = story.profile.day})
	opts.append({text = "Not today.", when = "", fx = "", lines = [_say(NO)]})
	return opts

func buy(k: int, price: int) -> void:
	var c := lot.cars[k] as VehiclePawn
	if c == null or story.profile.money < price:
		return
	list()
	story.profile.pay(-price)
	life._part("sold")[_sold(k)] = true
	lot.cars[k] = null
	c.remove_meta(&"sale")
	(life.book().cars as Array).append({"kind": String(c.kind), "paint": c.get_meta(&"paint")})
	life.book()["car"] = list().size() - 1
	_mine(c)
	story.profile.feel(1.0)
	story.romance.ui.note("It's yours. It will wait at your door")
	Sfx.play(story.player, "task_done", story.player.global_position + Vector3.UP, -6.0, 0.0)
	story.save()

func sell(pay: int) -> void:
	var c := car()
	if c == null or list().size() < 2:
		return
	list().remove_at(which())
	life.book()["car"] = 0
	story.profile.pay(pay)
	park().own.erase(c)
	c.queue_free()
	put(door()[0], door()[1])
	story.save()

# --- a new colour -------------------------------------------------------------------------------------

## Beside a car: `side` 1 = its left, `along` 1 = the front, -1 = the back.
static func beside(c: VehiclePawn, side: float, along: float) -> Vector3:
	var s := CarModel.spec(c.kind)
	return c.global_transform * Vector3(side * (s.wid * 0.5 + 0.75), -CarModel.GROUND, along * (s.len * 0.5 - 0.5))

func colours() -> void:
	var opts: Array = []
	var now: String = list()[which()].paint
	for n: String in COLOURS:
		var c: Color = COLOURS[n]
		if c.to_html(false) == now:
			continue
		var can: bool = story.profile.money >= RESPRAY
		var o := {text = "(%s)" % n, when = "", fx = "", lines = [] if can else [{kind = &"tell", text = Story.TOLD[5], when = ""}]}
		if can:
			o.act = _spray.bind(c)
		opts.append(o)
	opts = opts.slice(0, 6)
	opts.append({text = "(leave it as it is)", when = "", fx = "", lines = []})
	_face(car())
	story.stage.play([SHOT, {kind = &"choice", options = opts}], {})

func _spray(c: Color) -> void:
	var mine := car()
	var side := free_side(mine)
	if side == 0.0:
		story.romance.ui.note("There's no room to get round it")
		return
	var at := beside(mine, side, -1.0)
	var to := -side * mine.global_basis.x
	story.pastimes._pick({do = &"spray", pos = at, yaw = atan2(-to.x, -to.z), side = side, color = c, car = mine, near = 2.5})

## The side of the car he can walk along (0 = neither).
func free_side(c: VehiclePawn) -> float:
	for side: float in [1.0, -1.0]:
		var q := PhysicsRayQueryParameters3D.create(beside(c, side, -1.15) + Vector3.UP * 0.7, beside(c, side, 1.15) + Vector3.UP * 0.7, Layers.WORLD_STATIC | Layers.VEHICLE)
		q.hit_from_inside = true
		q.exclude = [c.get_rid()]
		if c.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return side
	return 0.0

func painted(c: VehiclePawn, col: Color) -> void:
	story.profile.pay(-RESPRAY)
	list()[which()]["paint"] = col.to_html(false)
	c.set_meta(&"paint", col.to_html(false))
	(c.get_node(^"Body") as MeshInstance3D).mesh = CarModel.mesh(c.kind, col, false)
	(c.get_node(^"Far") as MeshInstance3D).mesh = CarModel.mesh(c.kind, col, true)
	story.save()
