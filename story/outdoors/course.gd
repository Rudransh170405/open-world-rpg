class_name Course
extends Node3D
## Against the clock: round Hollow Farm on a horse, up to Kestrel Point in a car, round the bay in
## a boat. Two flags are a gate; the clock starts at the first one. Three medals, a prize for each
## of them once, and his best time is kept.

const REACH := {&"horse": 5.5, &"car": 7.5, &"boat": 9.0}
## id -> name, how, the start (x, z), the gates (x, z), seconds for gold, silver, bronze
const ALL := {
	&"farm": {name = "Round Hollow Farm", how = &"horse", start = Vector2(556, 1141), par = [60.0, 72.0, 100.0], jumps = [2, 4, 6, 8],
		gates = [Vector2(530, 1150), Vector2(480, 1185), Vector2(440, 1230), Vector2(450, 1285), Vector2(500, 1310), Vector2(560, 1290), Vector2(610, 1255), Vector2(640, 1205), Vector2(610, 1165), Vector2(560, 1150)]},
	&"hill": {name = "Up to Kestrel Point", how = &"car", start = Vector2(64, -1478), par = [95.0, 115.0, 150.0]},
	&"bay": {name = "Round the bay", how = &"boat", start = Vector2(1545, 40), par = [92.0, 105.0, 135.0],
		gates = [Vector2(1585, 45), Vector2(1700, 20), Vector2(1820, -40), Vector2(1960, -90), Vector2(2070, -10), Vector2(2040, 120), Vector2(1920, 190), Vector2(1790, 160), Vector2(1680, 110), Vector2(1585, 75)]},
}
const START := 14.0               ## m from the start he can begin

var outdoors: Outdoors
var id := &""
var n := 0                        ## the next gate
var time := 0.0
var gates: Array[Vector3] = []
var _flags: Array[Node3D] = []
var _was := Vector3.INF
var _fences: Array[Node3D] = []

static func points(k: StringName) -> PackedVector2Array:
	var c: Dictionary = ALL[k]
	if c.has("gates"):
		return PackedVector2Array(c.gates)
	var line := Land.line(&"mountain")
	var out := PackedVector2Array()
	for i in range(10, line.size() - 6, 28):
		out.append(line[i])
	out.append(line[line.size() - 4])
	return out

## A board at each start, with its name.
func _board(k: StringName) -> void:
	var c: Dictionary = ALL[k]
	var at := Vector3(c.start.x, 0, c.start.y)
	if outdoors.country == null or c.how == &"boat":
		return
	var near := at.distance_to(outdoors.story.player.global_position * Vector3(1, 0, 1)) < 170.0
	if near == _boards.has(k):
		return
	if not near:
		_boards[k].queue_free()
		_boards.erase(k)
		return
	var n := StaticBody3D.new()
	n.collision_layer = Layers.WORLD_DYNAMIC
	n.collision_mask = 0
	for x: float in [-0.75, 0.75]:
		var post := Activity.box(Vector3(0.09, 2.0, 0.09), Color(0.42, 0.3, 0.19))
		post.position = Vector3(x, 1.0, 0)
		n.add_child(post)
	var plate := Activity.box(Vector3(1.9, 0.75, 0.05), Color(0.93, 0.9, 0.82))
	plate.position = Vector3(0, 1.65, 0.06)
	n.add_child(plate)
	for q: Array in [[c.name.to_upper(), 1.78, 34], ["AGAINST THE CLOCK", 1.5, 24]]:
		var l := Label3D.new()
		l.text = q[0]
		l.font_size = q[2] * 2
		l.pixel_size = 0.0021
		l.modulate = Color(0.75, 0.2, 0.08) if q[2] > 30 else Color(0.15, 0.15, 0.17)
		l.outline_size = 0
		l.position = Vector3(0, q[1], 0.09)
		n.add_child(l)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.9, 2.0, 0.16)
	shape.shape = b
	shape.position.y = 1.0
	n.add_child(shape)
	add_child(n)
	var first := points(k)[0]
	var to := Vector3(first.x - at.x, 0, first.y - at.z).normalized()
	var stand := at + to.cross(Vector3.UP) * (3.2 if c.how == &"horse" else 7.5)
	stand.y = _ground(stand)
	n.global_position = stand
	n.look_at(stand + to)
	_boards[k] = n

var _boards := {}
var _look := 0.0

func _process(_delta: float) -> void:
	_look -= _delta
	if _look <= 0.0:
		_look = 0.7
		for k: StringName in ALL:
			_board(k)
	var s := outdoors.story
	if s.controller != null and s.controller.vehicle != null and InputContexts.is_active(InputContexts.Context.VEHICLE) and not s.busy():
		var c := here(&"car")
		if c != "":
			s.romance.claimed = true
			s.romance.ui.prompt = "E   " + c
			if Input.is_action_just_pressed("interact"):
				begin(&"car")

func _me() -> Node3D:
	var s := outdoors.story
	if s.pastimes.activity is Riding:
		return (s.pastimes.activity as Riding).horse
	if s.pastimes.activity is Boating:
		return (s.pastimes.activity as Boating).boat
	return s.controller.vehicle if s.controller != null else null

## What can be started from here, for whoever goes `how` ("" = nothing).
func here(how: StringName) -> String:
	if id != &"" or outdoors.story.runner.active():
		return ""
	var me := _me()
	if me == null:
		return ""
	for k: StringName in ALL:
		var st: Vector2 = ALL[k].start
		if ALL[k].how == how and Vector2(me.global_position.x, me.global_position.z).distance_to(st) < START + (10.0 if how == &"boat" else 0.0):
			return "%s, against the clock%s" % [ALL[k].name, _best(k)]
	return ""

func _best(k: StringName) -> String:
	var b: float = outdoors.story.profile.country.get("best", {}).get(String(k), 0.0)
	return "   (best %s)" % shown(b) if b > 0.0 else ""

static func shown(secs: float) -> String:
	return "%d:%04.1f" % [int(secs) / 60, fmod(secs, 60.0)]

## On foot he is told what it is, and what he needs.
func offers(p: Vector3) -> Array:
	var out: Array = []
	if outdoors.story.runner.active():
		return out
	for k: StringName in ALL:
		var c: Dictionary = ALL[k]
		if c.how == &"boat":
			continue
		if not _boards.has(k):
			continue
		var board: Node3D = _boards[k]
		var at := board.global_position + board.global_basis.z * 1.3
		at.y = outdoors.country.ground(at) + 0.05
		if at.distance_to(p) < 17.0:
			var e := {pos = at, yaw = 0.0, text = "%s: a course for %s" % [c.name, "riders" if c.how == &"horse" else "drivers"], do = &"board", near = 2.6}
			e.say = "%s, against the clock%s. %s" % [c.name, _best(k), "Come back on a horse" if c.how == &"horse" else "Come back in a car"]
			out.append(e)
	return out

func begin(how: StringName) -> void:
	if here(how) == "":
		return
	var me := _me()
	for k: StringName in ALL:
		if ALL[k].how == how and Vector2(me.global_position.x, me.global_position.z).distance_to(ALL[k].start) < START + 10.0:
			id = k
	n = 0
	time = 0.0
	_was = Vector3.INF
	gates = []
	for q in points(id):
		var g := Vector3(q.x, 0, q.y)
		g.y = Land.WATER if how == &"boat" else _ground(g)
		gates.append(g)
	_show()
	for i: int in ALL[id].get("jumps", []):
		_fence(i)
	Sfx.play(outdoors.story.player, &"clue", outdoors.story.player.global_position, -4.0, 0.0)
	outdoors.story.romance.ui.note("The clock starts at the first gate")

func _ground(p: Vector3) -> float:
	var y := outdoors.country.ground(p)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 9.0, p.z), Vector3(p.x, y - 0.5, p.z), Layers.WORLD_STATIC)
	var hit := outdoors.get_viewport().find_world_3d().direct_space_state.intersect_ray(ray)
	return maxf(y, hit.position.y) if not hit.is_empty() else y

func _way(i: int) -> Vector3:
	var a := gates[maxi(i - 1, 0)]
	var b := gates[mini(i + 1, gates.size() - 1)]
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()

## The next two gates stand there; the others are not needed yet.
func _show() -> void:
	for f in _flags:
		f.queue_free()
	_flags = []
	var how: StringName = ALL[id].how
	for i in range(n, mini(n + 2, gates.size())):
		var side := _way(i).cross(Vector3.UP)
		for s: float in [-1.0, 1.0]:
			var f := _flag(how == &"boat", i == gates.size() - 1, i == n)
			add_child(f)
			var at := gates[i] + side * s * (float(REACH[how]) - (0.6 if how != &"car" else 1.9))
			at.y = gates[i].y if how == &"boat" else _ground(at)
			f.global_position = at
			f.look_at(at + _way(i))
			_flags.append(f)

func _flag(buoy: bool, last: bool, next: bool) -> Node3D:
	var f := Node3D.new()
	var c := Color(0.95, 0.95, 0.95) if last else Color(0.95, 0.35, 0.08)
	if not next:
		c = c.darkened(0.35)
	if buoy:
		var b := Activity.ball(0.75, c)
		b.position.y = 0.15
		f.add_child(b)
	var pole := Activity.rod(0.035, 0.03, 3.0, Color(0.9, 0.9, 0.9))
	pole.position.y = 1.5
	f.add_child(pole)
	var cloth := MeshInstance3D.new()
	var p := PrismMesh.new()
	p.size = Vector3(0.7, 1.0, 0.02)
	p.left_to_right = 0.5
	p.material = Activity.paint(c)
	cloth.mesh = p
	cloth.position = Vector3(0.5, 2.6, 0)
	cloth.rotation.z = -PI * 0.5
	f.add_child(cloth)
	return f

## A fence of two bars across the way, half way to gate i: over it, or round it.
func _fence(i: int) -> void:
	var at := (gates[i - 1] + gates[i]) * 0.5
	at.y = _ground(at)
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD_DYNAMIC
	b.collision_mask = 0
	for y: float in [0.45, 0.95]:
		var bar := Activity.rod(0.055, 0.055, 5.0, Color(0.93, 0.93, 0.9) if y > 0.5 else Color(0.8, 0.2, 0.12))
		bar.rotation.z = PI * 0.5
		bar.position.y = y
		b.add_child(bar)
	for s: float in [-2.5, 2.5]:
		var post := Activity.box(Vector3(0.14, 1.35, 0.14), Color(0.93, 0.93, 0.9))
		post.position = Vector3(s, 0.6, 0)
		b.add_child(post)
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.1, 1.0, 0.16)
	c.shape = box
	c.position.y = 0.5
	b.add_child(c)
	add_child(b)
	b.global_position = at
	b.look_at(at + (gates[i] - gates[i - 1]) * Vector3(1, 0, 1))
	_fences.append(b)

func _physics_process(delta: float) -> void:
	if id == &"":
		return
	var me := _me()
	var s := outdoors.story
	if me == null or s.runner.active():
		stop()
		return
	if n > 0:
		time += delta
	var p := me.global_position
	if _was != Vector3.INF and _through(_was, p):
		n += 1
		Sfx.play(s.player, &"clue", p, -6.0, 0.02)
		if n >= gates.size():
			_done()
			return
		_show()
	_was = p
	var par: Array = ALL[id].par
	s.hud.title = ALL[id].name
	s.hud.task = "%s      gate %d of %d" % [shown(time), n + 1, gates.size()] if n > 0 else "Through the first gate"
	var next := 0
	while next < 2 and time > par[next]:
		next += 1
	s.hud.detail = "%s: %s" % [MEDAL[next], shown(par[next])] + _best(id)
	s.hud.target = gates[n]
	if n > 0 and time > par[2] * 2.0:
		s.romance.ui.note("That's no race any more. Another time")
		stop()

const MEDAL := ["Gold", "Silver", "Bronze"]

## Did he go through the gate on the way from a to b?
func _through(a: Vector3, b: Vector3) -> bool:
	var g := gates[n]
	var w := _way(n)
	var r: float = REACH[ALL[id].how]
	var da := (a - g).slide(Vector3.UP).dot(w)
	var db := (b - g).slide(Vector3.UP).dot(w)
	if da > 0.0 or db <= 0.0:
		return false
	return (b - g).slide(Vector3.UP).length() < r + 0.8

func _done() -> void:
	var s := outdoors.story
	var book := s.profile.country
	var par: Array = ALL[id].par
	var medal := 3   # 1 gold .. 3 bronze, 0 none (they count down so that more is better)
	medal = 3 if time <= par[0] else (2 if time <= par[1] else (1 if time <= par[2] else 0))
	var best: Dictionary = book.get_or_add("best", {})
	var had: float = best.get(String(id), 0.0)
	if had <= 0.0 or time < had:
		best[String(id)] = snappedf(time, 0.1)
	var medals: Dictionary = book.get_or_add("medals", {})
	var before := int(medals.get(String(id), 0))
	var pay := 0
	for m in range(before, medal):
		pay += Outdoors.PAY[m]
	medals[String(id)] = maxi(before, medal)
	if pay > 0:
		s.profile.pay(pay)
	s.romance.ui.note("%s: %s%s%s" % [shown(time), ["no medal this time", "bronze", "silver", "gold!"][medal], ", his best" if had > 0.0 and time < had else "", "   +$%d" % pay if pay > 0 else ""])
	Sfx.play(s.player, &"crowd_cheer" if medal == 3 else &"task_done", s.player.global_position, -8.0, 0.0)
	if medal == 3:
		s.pastimes.tell(&"gold")
	s.save()
	stop()

func stop() -> void:
	if id == &"":
		return
	id = &""
	for f in _flags + _fences:
		f.queue_free()
	_flags = []
	_fences = []
	outdoors.story.hud.clear()
	outdoors.story.hud.title = ""
