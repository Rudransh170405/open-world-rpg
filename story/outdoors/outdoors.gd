class_name Outdoors
extends Node
## What the country has for him: his horse, the boats, the courses against the clock, the wild
## animals for his album, and Marthe's tins. Knows where they are and what can be done with them
## (offers(), for Pastimes); how each is done is in the Activity of its name.

const HORSE_AWAY := 220.0
## Boats: place, point in its frame, the way they look (deg), kind, where he gets in (a ladder down
## from there, Venues frame) and the way he looks then.
const BOATS := [
	[&"camp", Vector3(-71, 0, 3.55), 270.0, &"row", Vector3(-71, 0.0, 5.35), "take the rowing boat out"],
	[&"harbour", Vector3(57.5, 0, -4.2), 90.0, &"motor", Vector3(57.5, 0.08, -6.45), "take the motor boat out"],
]
## Shores with flat stones: place, point, and the way to the water (deg).
const SHORES := [[&"camp", Vector3(-31, 0, 19), 270.0], [&"beach", Vector3(6, 0, 23), 0.0], [&"harbour", Vector3(20, 0, -73), 90.0]]
const TIN := Color(0.62, 0.16, 0.12)
## Marthe's tins: where each is hidden (place, point), and what the note says that leads to the next.
const TINS := [
	[&"green", Vector3(-5.2, 0, -10.0), "read the note on the post", "Marthe's note: 'To my two, for a dull summer. I have hidden six tins. The first is where the old boats sleep. Go right to the end of the pier.'"],
	[&"harbour", Vector3(75.2, 0.08, -9.2), "open the tin", "The first tin. 'Well done. Now go where three giants wave their arms all day and never get tired. Look behind the little hut.'"],
	[&"turbines", Vector3(-13.0, 0, -26.5), "open the tin", "The second tin. 'You must be hungry. The third is at the house that only opens one eye, and only at night. Go round the back.'"],
	[&"lighthouse", Vector3(9.6, 0, -9.0), "open the tin", "The third tin. 'Were you frightened of the wind? I was. The next one is as high up as the road will take you.'"],
	[&"viewpoint", Vector3(22.5, 0, 14.5), "open the tin", "The fourth tin. 'From here you can see every place you've been. Now all the way down, to the four little houses that nobody lives in, by the sea.'"],
	[&"beach", Vector3(-8.0, 0, -19.5), "open the tin", "The fifth tin. 'Only one more. It is where we sleep in August. Behind the middle tent, so that I can see your faces.'"],
	[&"camp", Vector3(4.6, 0, -13.4), "open the last tin", "The last tin was still shut. They'd grown up before they got there. 'Now you've seen the whole island,' it said. 'That was the treasure. The money is for the petrol.'"],
]
const PRIZE := 250
const MEDALS := ["bronze", "silver", "gold"]
const PAY := [10, 20, 40]         ## for each medal, once

## What the narrator says out here, once each (Pastimes.RESULTS has the others).
const SAID := {
	&"ride": "He'd never sat on a horse in his life. The horse knew that. It was very kind about it.",
	&"row": "You row with your back to where you're going. He said that he'd been doing that for years.",
	&"boat": "He asked the harbour master how fast it goes. The harbour master said, 'You'll see,' and went for a coffee.",
	&"wood": "Split wood warms you twice, they say out there. He'd got as far as once.",
	&"milk": "The cow looked round at him, to see who it was. Then she let him get on with it.",
	&"sausage": "I've eaten in good restaurants. I never had anything as good as what he told me about that sausage.",
	&"stars": "There are more of them than you'd think. In the city you forget. He lay there and forgot the city.",
	&"stones": "His record was five. Then six. He told me the number every time he came in, for weeks.",
	&"photo": "A deer looks at you, and for a moment you're the one who's being looked at. He got the picture. Just.",
	&"album": "The paper in Saltmere printed them all on one page. 'Our Neighbours', it said. He's got it on his wall.",
	&"gold": "He said he wasn't racing anybody. He'd asked for the time twice before he'd even got his breath back.",
}
## Kinds of animals in the album: [shown as, metres for three stars, two].
const ALBUM := {&"deer": ["A deer", 11.0, 18.0], &"stag": ["A stag", 12.0, 20.0], &"fox": ["A fox", 9.0, 15.0], &"bull": ["The bull", 11.0, 16.0],
	&"cow": ["A cow", 4.0, 8.0], &"horse": ["A horse", 4.0, 8.0], &"dog": ["A dog", 3.5, 7.0]}
const STAR_PAY := 5

var story: Story
var country: Countryside
var actors: Node3D
var horse: Animal                 ## his
var boats: Array[Boat] = []
var course: Course
var album: Album
var hay := Vector3.INF
var _tin: Node3D
var _tin_n := -1
var _left: Array[Node3D] = []
var _tick := 0.0

func _ready() -> void:
	album = Album.new()
	album.name = "Album"
	album.outdoors = self
	add_child(album)
	course = Course.new()
	course.name = "Course"
	course.outdoors = self
	add_child(course)

func _book() -> Dictionary:
	return story.profile.country

func _here() -> Vector3:
	return story.player.global_position

static func spoken() -> Array:
	return TINS.map(func(t: Array) -> String: return t[3]) + SAID.values()

static func place(k: StringName) -> Venues:
	var v: Venues = LandPlaces.named_place(k)
	return v if v != null else LandPlaces.all().filter(func(p: Venues) -> bool: return p.kind == k)[0]

## Where there is what, for the I menu: it puts his mark on the map, and the route leads there.
func ways() -> Array:
	var out: Array = []
	for w: Array in [["ride a horse: Hollow Farm", &"farm_b", Vector3(8, 0, 2)], ["row on the lake: the camp", &"camp", Vector3(-30, 0, 9)], ["a fast boat: the old harbour", &"harbour", Vector3(36, 0, -8)],
			["work on the land: Miller's Farm", &"farm_a", Vector3(0, 0, 0)], ["a night by the fire: the camp", &"camp", Vector3(6, 0, 8)], ["race up the mountain", &"", Vector3(Course.ALL[&"hill"].start.x, 0, Course.ALL[&"hill"].start.y)],
			["look for something hidden: Saltmere, the green", &"green", Vector3(-5, 0, -7)]]:
		var at: Vector3 = place(w[1]).at(w[2]) if w[1] != &"" else w[2]
		out.append({text = "(%s)" % w[0], when = "", fx = "", lines = [], act = func() -> void:
			story.hud.waypoint = at
			story.romance.ui.note("It's on the map")})
	return out

# --- every frame ----------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if country != null and Input.is_action_just_pressed("whistle") and InputContexts.is_active(InputContexts.Context.ON_FOOT) and not story.busy():
		whistle()

func _physics_process(delta: float) -> void:
	if country == null or actors == null:   # a world without a countryside
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var p := _here()
	if story.pastimes.phase == &"walk":   # it waits for him
		for k: String in ["horse", "cow"]:
			if is_instance_valid(story.pastimes.now.get(k)):
				(story.pastimes.now[k] as Animal).hold(2.0)
	if horse != null:
		if not is_instance_valid(horse) or horse.state == Animal.State.DEAD:
			horse = null
			_book().erase("horse")
		else:
			horse.process_mode = Node.PROCESS_MODE_INHERIT if horse.global_position.distance_to(p) < HORSE_AWAY else Node.PROCESS_MODE_DISABLED
	_moor(p)
	_hide(p)

## The boats lie where he left them; a new one is at the jetty when that one is far away.
func _moor(p: Vector3) -> void:
	if maxf(absf(p.x), absf(p.z)) < Land.CITY:
		return
	for i in BOATS.size():
		var b: Array = BOATS[i]
		var v := place(b[0])
		var at := v.at(b[1])
		at.y = Land.WATER
		var mine: Array = boats.filter(func(x: Boat) -> bool: return is_instance_valid(x) and x.get_meta(&"berth") == i)
		if mine.is_empty():
			if at.distance_to(p) < 260.0:
				var x := Boat.make(b[3], country.terrain)
				x.set_meta(&"berth", i)
				actors.add_child(x)
				x.global_position = at
				x.rotation.y = v.yaw(b[2])
				x.reset_physics_interpolation()
				boats.append(x)
		else:
			var x: Boat = mine[0]
			if x.global_position.distance_to(p) > 420.0 and not in_use(x):
				boats.erase(x)
				x.queue_free()

func in_use(x: Node) -> bool:
	var a := story.pastimes.activity
	return a != null and (a.now.get("boat") == x or a.now.get("horse") == x)

func _hide(p: Vector3) -> void:
	for old: Node3D in _left.duplicate():
		if old.global_position.distance_to(p) > 70.0:
			_left.erase(old)
			old.queue_free()
	var n := int(_book().get("tins", 0))
	if n >= TINS.size():
		if _tin != null and not _tin.has_meta(&"open"):
			_left.append(_tin)
			_tin = null
		return
	var at := place(TINS[n][0]).at(TINS[n][1])
	if _tin != null and (_tin_n != n or at.distance_to(p) > 160.0):
		if _tin.has_meta(&"open"):   # he is still at it
			return
		_left.append(_tin)   # it stays there, empty, until he has gone
		_tin = null
	if _tin == null and at.distance_to(p) < 150.0:
		_tin = _make_tin(n == 0)
		_tin_n = n
		actors.add_child(_tin)
		_tin.global_position = at
		_tin.rotation.y = place(TINS[n][0]).yaw(180.0)

func tin() -> Node3D:
	return _tin

## A tin with a lid on a flat stone; the first one is a post with a note on it.
func _make_tin(post: bool) -> Node3D:
	var n := Node3D.new()
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD_DYNAMIC
	solid.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	c.shape = s
	if post:
		var stake := Activity.box(Vector3(0.09, 1.5, 0.09), Color(0.42, 0.3, 0.19))
		stake.position.y = 0.75
		n.add_child(stake)
		var board := Activity.box(Vector3(0.5, 0.4, 0.03), Color(0.5, 0.37, 0.24))
		board.position = Vector3(0, 1.35, 0.06)
		n.add_child(board)
		var paper := Activity.box(Vector3(0.21, 0.29, 0.004), Color(0.95, 0.91, 0.78))
		paper.position = Vector3(0.02, 1.35, 0.08)
		paper.rotation.z = 0.05
		paper.name = "Paper"
		n.add_child(paper)
		s.size = Vector3(0.3, 1.5, 0.15)
		c.position.y = 0.75
	else:
		var stone := Activity.ball(0.5, Color(0.45, 0.44, 0.42))
		stone.scale = Vector3(0.8, 0.32, 0.65)
		stone.position.y = 0.05
		n.add_child(stone)
		var tin_ := Activity.box(Vector3(0.24, 0.13, 0.17), TIN, 0.5)
		tin_.position.y = 0.27
		n.add_child(tin_)
		var hinge := Node3D.new()
		hinge.name = "Lid"
		hinge.position = Vector3(0, 0.335, -0.085)
		n.add_child(hinge)
		var lid := Activity.box(Vector3(0.25, 0.025, 0.18), TIN.lightened(0.15), 0.5)
		lid.position = Vector3(0, 0.012, 0.085)
		hinge.add_child(lid)
		s.size = Vector3(0.7, 0.3, 0.55)
		c.position.y = 0.15
	solid.add_child(c)
	n.add_child(solid)
	return n

# --- what there is to do ------------------------------------------------------------------------

func offers() -> Array:
	var p := _here()
	var out: Array = []
	if country == null or country.focus() != story.player or maxf(absf(p.x), absf(p.z)) < Land.CITY and horse == null:
		return out
	for a in _horses():
		var d: float = a.global_position.distance_to(p)
		if (p - a.global_position).slide(Vector3.UP).dot(-a.global_basis.z) >= 0.9 and d < 2.6:   # at its head he strokes it
			continue
		if d > 12.0 or a.state in [Animal.State.DEAD, Animal.State.FLEE, Animal.State.RIDDEN]:
			continue
		var side := signf((p - a.global_position).dot(a.global_basis.x))
		var at := a.global_position + a.global_basis.x * (side if side != 0.0 else 1.0) * 0.95
		at.y = country.ground(at) if a != horse else a.floor_at(at)
		if d < 3.2:
			a.hold(1.2)
		out.append({pos = at, yaw = a.rotation.y, text = "ride the horse" if a != horse else "ride your horse", do = &"horse", near = 2.4, horse = a})
	for b in boats:
		if is_instance_valid(b) and b.global_position.distance_to(p) < 16.0:
			out.append(_boat_offer(b, p))
	var n := int(_book().get("tins", 0))
	if _tin != null and _tin_n == n and not _tin.has_meta(&"open") and _tin.global_position.distance_to(p) < 17.0:
		var yaw := _tin.rotation.y
		out.append({pos = _tin.global_position + Vector3(0, 0, 0.75).rotated(Vector3.UP, yaw), yaw = yaw, text = TINS[n][2], do = &"tin", near = 1.8, n = n})
	for a in country.wildlife.herd:
		if is_instance_valid(a) and a.kind == &"cow" and a.roam <= 0.0 and a.state != Animal.State.DEAD and a.global_position.distance_to(p) < 15.0:
			var side := a.global_basis.x.normalized()
			var seat := a.global_position + side * 0.8 + a.global_basis.z.normalized() * 0.42
			out.append({pos = seat + side * 0.6, seat = seat, yaw = atan2(side.x, side.z), clips = ["sit_chair_idle_neutral_01"], text = "milk the cow", do = &"milk", near = 2.0, cow = a, stat = &"body"})
	for s in _stones():
		if s.pos.distance_to(p) < 17.0:
			out.append(s)
	out.append_array(_pictures(p))
	out.append_array(course.offers(p))
	return out

var _shores: Array = []

func _stones() -> Array:
	if _shores.is_empty():
		for s: Array in SHORES:
			var v := place(s[0])
			var yaw := v.yaw(s[2])
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
			var at := v.at(s[1])
			var far := 0.0
			while far < 60.0 and Water.depth(country.terrain, at + ahead * (far + 1.5)) < 0.05:
				far += 0.5
			at += ahead * far
			at.y = country.ground(at) + 0.03
			_shores.append({pos = at, yaw = yaw, text = "skip a stone", do = &"skip", near = 2.4})
	return _shores

func _horses() -> Array[Animal]:
	var out: Array[Animal] = []
	for a in country.wildlife.herd:
		if is_instance_valid(a) and a.kind == &"horse":
			out.append(a)
	if is_instance_valid(horse) and horse not in out:
		out.append(horse)
	return out

func _boat_offer(b: Boat, p: Vector3) -> Dictionary:
	var row: Array = BOATS[b.get_meta(&"berth")]
	var e := {text = row[5], do = &"boat", near = 2.4, boat = b, yaw = b.rotation.y, pos = p}
	var top := place(row[0]).at(row[4])
	if absf(p.y - top.y) < 1.0 and Vector2(b.global_position.x - top.x, b.global_position.z - top.z).length() < 4.0:   # down the ladder
		e.pos = top
		var out := b.global_position - top
		e.yaw = atan2(out.x, out.z)
	else:   # from the bank or out of the water
		var side := p - b.global_position
		side.y = 0.0
		var d := side.length()
		if d < 3.4 and absf(p.y - Land.WATER) < 2.6:
			e.pos = p
			e.yaw = atan2(side.x, side.z)
		else:
			e.pos = b.global_position + Vector3.UP * 0.3
			e.near = 0.0
	return e

## Something wild that he can see, near enough for his telephone.
func _pictures(p: Vector3) -> Array:
	var cam := get_viewport().get_camera_3d()
	var best: Animal = null
	var best_d := 34.0
	for a in country.wildlife.herd:
		if not is_instance_valid(a) or a.state == Animal.State.DEAD:
			continue
		var d := a.global_position.distance_to(p)
		var tame: bool = a.spec.tame
		if tame and (int(_book().get("album", {}).get(String(a.kind), 0)) > 0 or d < 3.2):
			continue
		if d < best_d and (cam == null or (-cam.global_basis.z).dot((a.global_position - cam.global_position).normalized()) > 0.8):
			best = a
			best_d = d
	if best == null:
		return []
	var to := best.global_position - p
	return [{pos = p + Vector3(to.x, 0, to.z).normalized() * 1.7, stand = p, yaw = atan2(-to.x, -to.z), text = "photograph %s" % String(ALBUM[best.kind][0]).to_lower(), do = &"photo", near = 2.0, quiet = true, animal_ = best}]

# --- the horse ------------------------------------------------------------------------------------

## This one is his now; the one before goes back to grazing.
func take(a: Animal) -> void:
	if horse == a:
		return
	if is_instance_valid(horse):
		horse.process_mode = Node.PROCESS_MODE_INHERIT
		if horse not in country.wildlife.herd:
			country.wildlife.herd.append(horse)
	horse = a
	country.wildlife.his = a
	country.wildlife.herd.erase(a)   # it doesn't vanish when he goes away
	_book()["horse"] = true

func whistle() -> void:
	var p := _here()
	Sfx.play(story.player, &"whistle", p + Vector3.UP * 1.7, -2.0, 0.02)
	if not _book().has("horse"):
		story.romance.ui.note("Nobody comes. He'd need to have ridden a horse first: Hollow Farm, south of the city")
		return
	if absf(p.y - country.ground(p)) > 4.0:
		story.romance.ui.note("A horse doesn't climb stairs")
		return
	if not is_instance_valid(horse):
		horse = Animal.make(&"horse", country)
		horse.roam = 4.0
		country.wildlife.his = horse
		country.wildlife.add_child(horse)
		_beyond(p)
	horse.process_mode = Node.PROCESS_MODE_INHERIT
	if horse.global_position.distance_to(p) > 90.0:
		_beyond(p)
	var from := horse.global_position - p
	from.y = 0.0
	horse.come(p + from.normalized() * 2.2)
	story.romance.ui.note("Here he comes")

## Out of his sight, but near: it comes from there.
func _beyond(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var back := cam.global_basis.z if cam != null else Vector3.BACK
	back.y = 0.0
	back = back.normalized()
	var best := p + back * 12.0
	for far: float in [55.0, 40.0, 28.0, 18.0]:
		for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2]:
			var at := p + back.rotated(Vector3.UP, turn) * far
			if country.ground(at) < Land.WATER + 0.5:
				continue
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, at + Vector3.UP * (country.ground(at) - at.y + 1.2), Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC, [story.player.get_rid()])
			if story.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				best = at
				horse.global_position = Vector3(best.x, country.ground(best), best.z)
				horse.reset_physics_interpolation()
				return
	horse.global_position = Vector3(best.x, country.ground(best), best.z)
	horse.reset_physics_interpolation()

# --- the courses ----------------------------------------------------------------------------------

func course_here(how: StringName) -> String:
	return course.here(how)

func begin_course(how: StringName) -> void:
	course.begin(how)

func drop_course() -> void:
	course.stop()
