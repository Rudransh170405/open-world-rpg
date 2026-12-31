class_name Wildlife
extends Node3D
## Who lives where in the country: cows and a bull in the pens, horses and cows on the pastures,
## deer, stags and foxes in the woods, dogs in the village and at the farms. Only the ones near the
## player exist (at most MAX); they come and go out of his sight.

const MAX := 8
const SEEN := Vector2(55, 130)     ## m from him where a wild one appears
const GONE := 175.0
## [place, point in its frame, kind, how many, roam (0 = it stands there, looking to +x)]
const HOMES := [
	[&"farm_a", Vector3(24, 0, 2), &"cow", 4, 13.0], [&"farm_b", Vector3(24, 0, 2), &"horse", 3, 13.0], [&"farm_c", Vector3(24, 0, 2), &"cow", 3, 13.0],
	[&"farm_b", Vector3(24, 0, 29), &"bull", 1, 6.0], [&"farm_a", Vector3(2, 0, 8), &"dog", 1, 5.0], [&"farm_c", Vector3(2, 0, 8), &"dog", 1, 5.0],
	[&"green", Vector3(-6, 0, 12), &"dog", 2, 6.0], [&"harbour", Vector3(8, 0, 4), &"dog", 1, 7.0], [&"camp", Vector3(4, 0, 9), &"dog", 1, 3.5],
	[&"farm_a", Vector3(3.2, 0, -19.0), &"cow", 1, 0.0], [&"farm_c", Vector3(3.2, 0, -19.0), &"cow", 1, 0.0],   # in the barn, to be milked
]
const NAMES := {&"cow": "the cow", &"horse": "the horse", &"dog": "the dog"}
const THANKS := {&"cow": "It leans on him with its whole weight", &"horse": "Warm breath on his neck. It smells of hay", &"dog": "It decides that he belongs to it now"}

var land: Countryside
var herd: Array[Animal] = []
var his: Animal                   ## his own horse isn't in the herd (Outdoors)
var killed := Callable()          ## (Animal, who) -> tells the story
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _homes: Array = []
var _away := {}                   ## home index -> s until its animals are back (killed)

func _ready() -> void:
	_rng.randomize()
	for h: Array in HOMES:
		var v: Venues = LandPlaces.named_place(h[0])
		if v == null:   # the village has no middle of its own: its green
			v = LandPlaces.all().filter(func(p: Venues) -> bool: return p.kind == h[0])[0]
		_homes.append([v.at(h[1]), h[2], h[3], h[4], v.yaw(90.0)])

func _physics_process(delta: float) -> void:
	for k: int in _away.keys():
		_away[k] -= delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.6
	var me := land.focus()
	if me == null:
		return
	var here := me.global_position
	for a: Animal in herd.duplicate():
		if a.gone() and not _seen(a.global_position) or a.global_position.distance_to(here) > GONE:
			herd.erase(a)
			a.queue_free()
	if maxf(absf(here.x), absf(here.z)) < Land.CITY - 60.0:
		return
	for i in _homes.size():
		var h: Array = _homes[i]
		if (h[0] as Vector3).distance_to(here) < 140.0 and float(_away.get(i, 0.0)) <= 0.0:
			var there := herd.filter(func(a: Animal) -> bool: return a.get_meta(&"home", -1) == i).size() + (1 if is_instance_valid(his) and his.get_meta(&"home", -1) == i else 0)
			while there < int(h[2]) and herd.size() < MAX:
				var r: float = h[3]
				var a := add(h[1], h[0] + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r)), r)
				a.home = h[0]
				a.penned = r > 0.0 and h[1] != &"dog"
				a.set_meta(&"home", i)
				if r <= 0.0:
					a.rotation.y = h[4]
				there += 1
	if herd.size() < MAX and _rng.randf() < 0.5:
		_wild(here)

func add(kind: StringName, at: Vector3, roam := 25.0) -> Animal:
	var a := Animal.make(kind, land)
	a.roam = roam
	a.home = at
	a.position = Vector3(at.x, land.ground(at), at.z)
	a.rotation.y = _rng.randf() * TAU
	add_child(a)
	herd.append(a)
	return a

## Something wild (or cows on a pasture) somewhere round him, by what grows there.
func _wild(here: Vector3) -> void:
	var ang := _rng.randf() * TAU
	var p := here + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(SEEN.x, SEEN.y)
	if maxf(absf(p.x), absf(p.z)) < Land.CITY + 40.0 or Land.suburb(p.x, p.z) > 0.05 or land.ground(p) < Land.WATER + 1.5 or _seen(p) and p.distance_to(here) < 90.0:
		return
	for k: StringName in Land.PLACES:
		var c := Land.place(k)
		if Vector2(p.x, p.z).distance_to(c) < maxf(Land.PLACES[k][1].x, Land.PLACES[k][1].y) + 25.0:
			return
	var kind := &""
	var n := 1
	if Land.wood(p.x, p.z) > 0.35:
		kind = [&"deer", &"deer", &"stag", &"fox"][_rng.randi() % 4]
		n = 3 if kind == &"deer" else 1
	elif Land.farmed(p.x, p.z) > 0.5:
		var f := Land.field(p.x, p.z)
		if f[0] == Land.PASTURE and f[1] > 14.0:
			kind = &"cow" if _rng.randf() < 0.6 else &"horse"
			n = 3
		else:
			kind = &"fox"
	elif _rng.randf() < 0.4:
		kind = &"deer"
		n = 2
	if kind == &"" or herd.any(func(a: Animal) -> bool: return a.global_position.distance_to(p) < 30.0):
		return
	for i in mini(n, MAX - herd.size()):
		add(kind, p + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)), 12.0 if NAMES.has(kind) else 25.0)

## A shot, a fall: those around run too.
func alarm(at: Vector3, from: Vector3) -> void:
	for a in herd:
		if is_instance_valid(a) and a.state != Animal.State.DEAD and a.global_position.distance_to(at) < 28.0 and a.state != Animal.State.FLEE and a.state != Animal.State.ATTACK and a.global_position != at:
			a.scare(from, 5.0)

func fell(a: Animal, who: Node) -> void:
	alarm(a.global_position, a.global_position)
	if a.has_meta(&"home"):
		_away[a.get_meta(&"home")] = 600.0
	if killed.is_valid():
		killed.call(a, who)

## For Pastimes: the tame ones he can stroke.
func offers() -> Array:
	var out: Array = []
	var p := land.player.global_position
	if land.focus() != land.player:
		return out
	for a in herd:
		if not a.spec.tame or a.state != Animal.State.GRAZE and a.state != Animal.State.WALK or a.global_position.distance_to(p) > 2.6:
			continue
		var side := p - a.global_position
		side.y = 0.0
		if a.roam <= 0.0 or a.kind == &"horse" and side.dot(-a.global_basis.z) < 0.9:   # it is milked; beside a horse he gets on
			continue
		side = side.normalized() if side.length() > 0.05 else a.global_basis.x
		var reach := lerpf(float(a.spec.wide), float(a.spec.long), absf(side.dot(a.global_basis.z))) + 0.45
		var at := a.global_position + side * reach
		at.y = land.ground(at) + 0.03
		a.hold(1.2)
		out.append({pos = at, yaw = atan2(side.x, side.z), text = "stroke " + NAMES[a.kind], do = &"act", near = 2.2, clip = "work_mid" if a.kind != &"dog" else "crouch_idle", secs = 5.0, calm = 2.0, note = THANKS[a.kind], animal = a})
	return out

func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := p - cam.global_position
	return to.length() < 160.0 and (-cam.global_basis.z).dot(to.normalized()) > 0.5
