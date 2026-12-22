class_name StageBits
extends Node
## What the narrator says is also seen: the small deeds of a scene, written into the story scripts.
##   ( WHO coin 3 9 )       takes out a coin, lets go of it after 3 s (it hangs there), puts it away after 9
##   ( WHO coin 3 falls )   ... and it falls
##   ( WHO at X Z )         walks to a spot of the scene (metres right of / behind Cole's mark)
##   ( WHO away [run|back] ) goes off down the street; back = backwards, waving
##   ( WHO kneel ) ( WHO lie ) ( WHO up )
##   ( WHO hold THING )     THING: see PedAnimator.hold; "nothing" puts it away
##   ( WHO touch chest|wrist|photo ) comes close to Cole and does so;  ( WHO embrace )
##   ( WHO watch )          looks at his watch and nods;  ( WHO hidden )
##   ( WHO into )           walks into the crack that stands there, and is gone
##   ( WHO becomes ID )     a Shade turns back into somebody
##   ( put THING X Z )      on the ground: jacket coin box radio umbrella hand paper
##   ( crowd N people|shades|kneel|hands )   others round the scene
##   ( lamp on|off )  ( door )  ( rope A B )  ( see WHO )

const VERBS: Array[String] = ["coin", "at", "away", "kneel", "lie", "up", "hold", "touch", "embrace", "watch", "hidden", "becomes", "into"]
const WORDS: Array[String] = ["put", "crowd", "lamp", "door", "rope", "see"]
const THINGS: Array[String] = ["jacket", "coin", "box", "radio", "umbrella", "hand", "paper"]

var stage: Stage
var population: PopulationManager
var person := Callable()         ## NAME, place -> pawn (MissionRunner.actor)
var low: Array[CharacterPawn] = []   ## on their knees or on the ground: they talk without getting up
var _coins: Array[Dictionary] = []   ## {pawn, reach, node, t, let, end, falls}
var _going: Array[Dictionary] = []   ## {walk, back}
var _touch: Array[Dictionary] = []
var _things: Array[Node3D] = []
var _extras: Array[CharacterPawn] = []
var _to_come: Array = []
var _lying := {}                 ## model -> its own transform
var _hidden: Array[CharacterPawn] = []
var _reaches := {}
var _hugs: Array[Closeness] = []
var _rope: MeshInstance3D
var _ends: Array[CharacterPawn] = []
var _t := 0.0

func _who(id: String) -> CharacterPawn:
	if id == "HIM":
		return stage.player
	var p: Variant = stage.actors.get(StringName(id))
	return p if is_instance_valid(p) else null

func _anim(p: CharacterPawn) -> PedAnimator:
	return stage._him if p == stage.player else p.get_node_or_null(^"PedAnimator") as PedAnimator

func _reach(p: CharacterPawn) -> Reach:
	if not is_instance_valid(_reaches.get(p)):
		_reaches[p] = Reach.of(p)
	return _reaches[p]

## A place of the scene: x to the right, z behind Cole's mark; not through a wall.
func spot(x: float, z: float) -> Vector3:
	var off := Vector3(x, 0, z).rotated(Vector3.UP, stage._yaw)
	return stage.floor_at(stage._at + off.normalized() * minf(off.length(), _free(stage._at, off.normalized(), off.length()) ))

func _free(from: Vector3, dir: Vector3, far: float) -> float:
	var a := from + Vector3.UP
	var hit := stage.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + dir * (far + 0.5), Layers.WORLD_STATIC))
	return far if hit.is_empty() else maxf(a.distance_to(hit.position) - 0.5, 0.0)

# --- what somebody does ------------------------------------------------------------------------------

func does(id: String, verb: String, w: PackedStringArray) -> void:
	var p := _who(id)
	if p == null:
		return
	var a := _anim(p)
	match verb:
		"coin":
			_coin(p, w)
		"at":
			var at := spot(float(w[0]), float(w[1]))
			var to := stage._at - at if p != stage.player else stage.player.global_basis.z * -1.0
			if stage._count == 0 and at.distance_to(stage._at) > 6.0:   # he has been standing there all the time
				p.teleport(at, atan2(-to.x, -to.z))
			else:
				stage._walk(p, at, atan2(-to.x, -to.z))
		"away":
			_away(p, a, w[0] if not w.is_empty() else "")
		"into":
			_into(p, a)
		"kneel":
			low.append(p)
			stage._does(p, a, "crouch_idle")
		"lie":
			_lie(p, a)
		"up":
			low.erase(p)
			_rise(p)
			stage._does(p, a, "idle_neutral_01")
		"hold":
			if a != null:
				a.hold(&"" if w[0] == "nothing" else StringName(w[0]))
				if w[0] == "box":
					stage._does(p, a, "documents_idle")
		"touch":
			_come(p, 0.85)
			_touch.append({pawn = p, what = w[0], t = 0.0})
		"embrace":
			_come(p, Closeness.GAP[Closeness.Kind.HUG])
			_touch.append({pawn = p, what = "hug", t = 0.0})
		"watch":
			_touch.append({pawn = p, what = "watch", t = 0.0})
		"hidden":
			p.visible = false
			_hidden.append(p)
		"becomes":
			if person.is_valid():
				var n: CharacterPawn = person.call(StringName(w[0]), p.global_position)
				stage.actors[StringName(w[0])] = n
				stage._hold(n, true)
				n.teleport(p.global_position, p.rotation.y)
				stage._stand(n)
				Burst.spawn(p.get_parent(), p.global_position + Vector3.UP, 1.4, Color(0.7, 0.3, 1.0))
			stage.actors.erase(StringName(id))
			p.queue_free()

func _come(p: CharacterPawn, gap: float) -> void:
	var from := (p.global_position - stage.player.global_position) * Vector3(1, 0, 1)
	from = from.normalized() if from.length() > 0.05 else -stage.player.global_basis.z
	stage._walk(p, stage.stand_at(stage.player.global_position + from * gap), atan2(from.x, from.z))

func _coin(p: CharacterPawn, w: PackedStringArray) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.026
	c.bottom_radius = 0.026
	c.height = 0.005
	var n := _thing(c, Color(1.0, 0.8, 0.3), 0.7)
	(n.material_override as StandardMaterial3D).emission_enabled = true
	(n.material_override as StandardMaterial3D).emission = Color(0.8, 0.5, 0.1)
	n.visible = false
	var falls := w.size() > 1 and w[1] == "falls"
	_coins.append({pawn = p, reach = _reach(p), node = n, t = 0.0, let = float(w[0]) if w.size() > 0 else 0.0,
		end = float(w[1]) if w.size() > 1 and not falls else INF, falls = falls, v = 0.0})
	see(p)

## Where a hand holds something for everybody to see.
func _before(p: CharacterPawn, ahead: float, up: float, right := 0.0) -> Vector3:
	return p.global_position - p.global_basis.z * ahead + p.global_basis.x * right + Vector3.UP * up

func _step_coin(c: Dictionary, delta: float) -> bool:
	var p: Variant = c.pawn
	if not is_instance_valid(p) or not is_instance_valid(c.node):
		return false
	c.t += delta
	var t: float = c.t
	var n: Node3D = c.node
	var tall := 0.75 if p in low else 1.4
	var hang := _before(p, 0.42, tall, 0.1)
	var r: Reach = c.reach
	r.palm = &"up"
	n.visible = t > 0.45
	if t < c.let:
		r.grip = 0.45
		r.one("Right", hang - Vector3.UP * 0.03)
		n.global_position = (hang + Vector3.UP * 0.035).lerp(Reach.hand(p), clampf(1.0 - (t - 0.1) * 2.2, 0.0, 1.0))
		n.rotation = Vector3(0.5, p.rotation.y, 0)
	elif c.falls:
		r.one("Right", hang - Vector3.UP * 0.03)
		var ground: float = p.global_position.y + 0.01
		if n.global_position.y > ground:
			c.v += 9.8 * delta
			n.global_position.y = maxf(n.global_position.y - c.v * delta, ground)
			n.rotate_x(delta * 17.0)
			if n.global_position.y <= ground:
				n.rotation = Vector3.ZERO
		if t > c.let + 1.4:
			r.rest()
	elif t < c.end:   # nobody holds it, and it stays where it is
		r.grip = 0.05
		r.one("Right", hang - Vector3(0, 0.03 + 0.2 * smoothstep(0.0, 0.9, t - c.let), 0) - p.global_basis.z * 0.02)
		n.global_position = hang + Vector3.UP * (0.05 * smoothstep(0.0, 1.0, t - c.let) + 0.012 * sin(t * 2.2))
		n.rotation = Vector3(PI * 0.5, 0, 0)
		n.rotate_y((t - c.let) * 2.4)
	else:
		var k := clampf((t - c.end) * 3.0, 0.0, 1.0)
		r.one("Right", hang)
		n.global_position = n.global_position.lerp(hang, k)
		if k >= 1.0:
			r.rest()
			n.queue_free()
			return false
	return true

## Down the street, the way that is open; the camera stays and looks after them.
func _away(p: CharacterPawn, a: PedAnimator, how: String) -> void:
	if a == null:
		return
	var out := (p.global_position - stage.player.global_position) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.05 else -stage.player.global_basis.z
	var best := out
	var far := 0.0
	for deg: float in [0, 25, -25, 50, -50, 80, -80]:
		var d := out.rotated(Vector3.UP, deg_to_rad(deg))
		var f := _free(p.global_position, d, 22.0 if how == "run" else 12.0)
		if f > far + 2.0:
			best = d
			far = f
	var to := stage.floor_at(p.global_position + best * far)
	var w := WalkTo.make(p, a, [to], atan2(-best.x, -best.z))
	w.speed = 5.2 if how == "run" else 1.5
	stage._walks = stage._walks.filter(func(o: WalkTo) -> bool: return o.pawn != p)
	_going.append({walk = w, back = how == "back", dir = best, t = 0.0, anim = a, left = far})
	if stage._shot != null:
		var side := best.cross(Vector3.UP)
		stage.ease_to(1.0)
		stage._shot.fixed = true
		stage._shot.eye = stage.player.global_position - best * 0.5 + side * 0.95 + Vector3.UP * 1.62
		stage._shot.aim = p.global_position + best * minf(far, 5.0) + Vector3.UP * 1.25
		stage._held_shot = false

func _into(p: CharacterPawn, a: PedAnimator) -> void:
	if stage._cracks.is_empty() or not is_instance_valid(stage._cracks[-1]) or a == null:
		return
	low.erase(p)
	var c := stage._cracks[-1].global_position
	var dir := ((c - p.global_position) * Vector3(1, 0, 1)).normalized()
	var w := WalkTo.make(p, a, [stage.floor_at(c - dir * 0.3)], atan2(-dir.x, -dir.z))
	w.speed = 1.7
	stage._walks = stage._walks.filter(func(o: WalkTo) -> bool: return o.pawn != p)
	_going.append({walk = w, back = false, into = true})
	_reach(p).palm = &"front"
	if _ends.has(p):   # he lets go of the rope
		_ends.clear()
		if is_instance_valid(_rope):
			_rope.visible = false
	if stage._shot != null:
		stage.ease_to(1.0)
		stage._shot.fixed = true
		stage._shot.eye = stage.player.global_position + dir * 0.4 + dir.cross(Vector3.UP) * -1.1 + Vector3.UP * 1.65
		stage._shot.aim = c + Vector3.UP * 1.45
		stage._held_shot = false

func _step_away(g: Dictionary, delta: float) -> bool:
	var w: WalkTo = g.walk
	if not is_instance_valid(w.pawn):
		return false
	if g.has("into"):
		_reach(w.pawn).one("Right", _before(w.pawn, 0.5, 1.4, 0.1))
	if not g.back:
		var there := w.step(delta)
		if there and g.has("into"):
			w.pawn.visible = false
			_hidden.append(w.pawn)
			Burst.spawn(w.pawn.get_parent(), w.pawn.global_position + Vector3.UP, 1.6, Color(0.7, 0.3, 1.0))
			Sfx.play(w.pawn, "crack_close", w.pawn.global_position + Vector3.UP, -4.0, 0.0)
		return not there
	g.t += delta   # looking at him all the way
	var p := w.pawn
	var d: Vector3 = g.dir
	var r := _reach(p)
	p.rotation.y = lerp_angle(p.rotation.y, atan2(d.x, d.z), 1.0 - exp(-8.0 * delta))
	r.palm = &"front"
	r.one("Right", _before(p, 0.2, 1.72, 0.3 + 0.13 * sin(g.t * 7.0)))
	if g.left <= 0.0:
		r.rest()
		(g.anim as PedAnimator).play("idle_neutral_01")
		return false
	g.left -= 1.0 * delta
	p.global_position += d * 1.0 * delta
	p.global_position.y = lerpf(p.global_position.y, stage.floor_at(p.global_position).y, 1.0 - exp(-10.0 * delta))
	(g.anim as PedAnimator).play("walk_neutral_01", -1.0, 0.3)
	(g.anim as PedAnimator)._player.speed_scale = -0.8
	return true

func _lie(p: CharacterPawn, a: PedAnimator) -> void:
	var m := p.get_node(^"Model") as Node3D
	low.append(p)
	if a != null:
		a.play("idle_neutral_01")
	if not _lying.has(m):
		_lying[m] = m.transform
	m.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.14, -0.9)) * (_lying[m] as Transform3D)

func _rise(p: CharacterPawn) -> void:
	var m := p.get_node(^"Model") as Node3D
	if _lying.has(m):
		m.transform = _lying[m]
		_lying.erase(m)

func _step_touch(c: Dictionary, delta: float) -> bool:
	if not is_instance_valid(c.pawn):
		return false
	var p: CharacterPawn = c.pawn
	var him := stage.player
	if c.what != "watch" and not stage._walks.is_empty():
		return true
	c.t += delta
	match c.what:
		"chest", "photo":
			var up := 1.3 if c.what == "chest" else 1.2
			_reach(p).palm = &"front"
			_reach(p).one("Right", _before(him, 0.16 if c.what == "chest" else 0.42, up))
			if c.what == "photo":   # Cole holds it; or he takes what is held out to him
				_reach(him).one("Right", _before(him, 0.34, 1.16, 0.06))
		"wrist":
			var at := (p.global_position + him.global_position) * 0.5 + Vector3.UP * 1.08
			var x := him.global_basis.x
			_reach(him).palm = &"up"
			_reach(him).one("Left", at - x * 0.03 - him.global_basis.z * 0.05)
			_reach(p).both(at + p.global_basis.x * -0.05, at + p.global_basis.x * 0.05 + Vector3.UP * 0.03)
		"hug":
			if _hugs.is_empty():
				_hugs = Closeness.pair(him, p)
				for h in _hugs:
					h.kind = Closeness.Kind.HUG
		"watch":
			var r := _reach(p)
			r.palm = &"down"
			if c.t < 2.4:
				r.one("Left", _before(p, 0.3, 1.32, -0.02))
			else:
				r.rest()
				_anim(p).play("gestic_listen_accept_01")
				return false
	return true

# --- things and others -------------------------------------------------------------------------------

func _thing(m: PrimitiveMesh, c: Color, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.metallic = metal
	mat.roughness = 0.35 if metal > 0.0 else 0.9
	mi.mesh = m
	mi.material_override = mat
	mi.top_level = true
	add_child(mi)
	_things.append(mi)
	return mi

func _box(size: Vector3, c: Color, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := _thing(b, c)
	mi.global_position = at
	mi.rotation = turn
	return mi

func put(kind: String, at: Vector3) -> void:
	var y := stage._yaw
	var side := Vector3.RIGHT.rotated(Vector3.UP, y)
	var back := Vector3.BACK.rotated(Vector3.UP, y)
	match kind:
		"jacket":
			_box(Vector3(0.5, 0.05, 0.55), Color(0.13, 0.14, 0.2), at + Vector3.UP * 0.025, Vector3(0, y + 0.2, 0))
			_box(Vector3(0.5, 0.045, 0.14), Color(0.11, 0.12, 0.18), at + side * 0.42 + back * 0.08 + Vector3.UP * 0.022, Vector3(0, y - 0.5, 0))
			_box(Vector3(0.46, 0.045, 0.14), Color(0.11, 0.12, 0.18), at - side * 0.38 - back * 0.1 + Vector3.UP * 0.022, Vector3(0, y + 0.8, 0))
			_box(Vector3(0.24, 0.07, 0.1), Color(0.2, 0.21, 0.3), at - back * 0.25 + Vector3.UP * 0.05, Vector3(0, y + 0.2, 0))
		"coin":
			var c := CylinderMesh.new()
			c.top_radius = 0.026
			c.bottom_radius = 0.026
			c.height = 0.006
			_thing(c, Color(1.0, 0.8, 0.3), 0.6).global_position = at + Vector3.UP * 0.055
		"box":
			_box(Vector3(0.34, 0.2, 0.24), Color(0.72, 0.56, 0.36), at + Vector3.UP * 0.1, Vector3(0, y + 0.3, 0))
			_box(Vector3(0.05, 0.205, 0.245), Color(0.9, 0.85, 0.7), at + Vector3.UP * 0.1, Vector3(0, y + 0.3, 0))
		"radio":
			_box(Vector3(0.07, 0.04, 0.17), Color(0.06, 0.06, 0.07), at + Vector3.UP * 0.02, Vector3(0, y + 0.6, 0))
			_box(Vector3(0.012, 0.012, 0.16), Color(0.06, 0.06, 0.07), at + Vector3.UP * 0.02 - Vector3.BACK.rotated(Vector3.UP, y + 0.6) * 0.16 + side * 0.02, Vector3(0, y + 0.6, 0))
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.2, 0.1)
			l.omni_range = 0.5
			_things[-1].add_child(l)
			l.position = Vector3(0, 0.08, 0.1)
		"umbrella":
			var u := Node3D.new()
			u.top_level = true
			add_child(u)
			_things.append(u)
			u.add_child(PedAnimator.thing(&"umbrella"))
			u.global_position = at + Vector3.UP * 0.35
			u.rotation = Vector3(0.25, y, 0.0)
		"paper":
			_box(Vector3(0.21, 0.004, 0.3), Color(0.94, 0.93, 0.88), at + Vector3.UP * 0.004, Vector3(0, y + 0.4, 0))
		"hand":   # fingers round the edge of the door
			var skin := Color(0.86, 0.66, 0.54)
			var m := at + Vector3.UP * 1.35
			var door: Crack = stage._cracks[-1] if not stage._cracks.is_empty() and is_instance_valid(stage._cracks[-1]) else null
			var mine := _things.size()
			if door != null:
				door.rotation.y = y
				m = door.global_position + side * 0.56 + Vector3.UP * 1.35 + back * 0.03
			_box(Vector3(0.05, 0.1, 0.1), skin, m, Vector3(0, y, 0))
			for i in 4:
				_box(Vector3(0.09, 0.019, 0.022), skin, m + side * 0.055 + Vector3.UP * (0.038 - i * 0.025) + back * 0.035, Vector3(0, y, 0))
			_box(Vector3(0.022, 0.075, 0.024), skin, m + Vector3.UP * 0.07 + back * 0.05, Vector3(0, y, -0.5))
			_box(Vector3(0.024, 0.02, 0.004), Color(0.95, 0.85, 0.8), m + Vector3.UP * 0.075 + back * 0.063, Vector3(0, y, -0.2))
			if door != null:   # it holds on to the edge, wherever that goes
				for n: Node3D in _things.slice(mine):
					n.top_level = false
					n.reparent(door)

func word(w: PackedStringArray) -> void:
	match w[0]:
		"put":
			put(w[1], spot(float(w[2]), float(w[3])) + Vector3.UP * 0.045)   # the paving lies a little over its collision
		"see":
			var p := _who(w[1])
			if p != null:
				see(p)
		"lamp":
			if w[1] == "off":
				for n in _things.filter(func(x: Node3D) -> bool: return is_instance_valid(x) and x is OmniLight3D):
					n.queue_free()
				return
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.82, 0.5)
			l.light_energy = 0.0
			l.omni_range = 9.0
			l.top_level = true
			add_child(l)
			l.global_position = stage._at + Vector3.UP * 2.6
			l.create_tween().tween_property(l, "light_energy", 3.2, 0.5)
			_things.append(l)
		"door":
			stage._cracks.append(Crack.open_at(stage.player.get_parent(), spot(0, -4.4), 1.7))
		"rope":
			_ends = [_who(w[1]), _who(w[2])]
			var c := CylinderMesh.new()
			c.top_radius = 0.014
			c.bottom_radius = 0.014
			c.height = 1.0
			_rope = _thing(c, Color(0.75, 0.62, 0.42))
		"crowd":
			for i in int(w[1]):
				_to_come.append([i, int(w[1]), w[2]])

## A picture of one person alone, from the front.
func see(p: CharacterPawn) -> void:
	if stage._shot == null:
		return
	stage.ease_to(0.9)
	stage._shot.setup(stage.player, p)
	stage._shot.solo = true
	stage._held_shot = false

const FOLK: Array[String] = ["medical_female_01", "male_adult_13", "female_adult_09", "construction_male_08", "male_adult_17", "female_adult_14", "male_adult_14", "sports_male_04"]

## One a frame, so that nothing stutters: behind the others, half round them.
func _bring_one() -> void:
	var c: Array = _to_come.pop_front()
	var deg: float = lerpf(-62.0, 62.0, (c[0] + 0.5) / c[1])
	var far: float = 4.6 + 1.3 * (int(c[0]) % 2)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, stage._yaw + deg_to_rad(deg))
	if _free(stage._at, dir, far) < far - 0.1:
		return
	var at := stage.floor_at(stage._at + dir * far)
	var yaw := atan2(dir.x, dir.z)
	var p: CharacterPawn
	if c[2] == "people":
		if population == null:
			return
		p = population.spawn_person(FOLK[c[0] % FOLK.size()], at, yaw)
	else:
		p = Shades.body(stage.player.get_parent(), at, yaw)
		PedAnimator.borrow(p)
	stage._hold(p, true)
	p.teleport(at, yaw)
	_extras.append(p)
	_anim(p).play("crouch_idle" if c[2] == "kneel" else ("idle_waiting_01" if c[0] % 3 == 0 else "idle_neutral_02"), randf())
	if c[2] == "hands":   # like at school
		_reach(p).palm = &"front"
		_reach(p).one("Right", _before(p, 0.12, 2.05, 0.24))

# --- running ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not stage.playing:
		return
	_t += delta
	_coins = _coins.filter(func(c: Dictionary) -> bool: return _step_coin(c, delta))
	if not _to_come.is_empty() and not stage.flying():
		_bring_one()
	if is_instance_valid(_rope) and _ends.size() == 2 and _ends.all(func(p: Variant) -> bool: return is_instance_valid(p)):
		var a := _before(_ends[0], 0.3, 1.05, 0.1) + Vector3.UP * 0.012 * sin(_t * 31.0)
		var b := _before(_ends[1], 0.02, 1.0)
		_reach(_ends[0]).both(a + _ends[0].global_basis.x * -0.05, a + _ends[0].global_basis.x * 0.05)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.UP).normalized()
		_rope.global_transform = Transform3D(Basis(x, (b - a), x.cross(y)), (a + b) * 0.5)
	elif is_instance_valid(_rope):
		_rope.visible = false

func _physics_process(delta: float) -> void:
	if stage.playing and not stage.flying():
		_going = _going.filter(func(g: Dictionary) -> bool: return _step_away(g, delta))
		_touch = _touch.filter(func(c: Dictionary) -> bool: return _step_touch(c, delta))

## The scene is over: nothing of it stays behind.
func clear() -> void:
	_coins.clear()
	_going.clear()
	_touch.clear()
	_to_come.clear()
	low.clear()
	for h in _hugs:
		if is_instance_valid(h):
			h.kind = Closeness.Kind.NONE
	_hugs.clear()
	for m: Variant in _lying:
		if is_instance_valid(m):
			(m as Node3D).transform = _lying[m]
	_lying.clear()
	for p: Variant in _hidden:
		if is_instance_valid(p):
			(p as Node3D).visible = true
	_hidden.clear()
	for p: Variant in _reaches:
		if is_instance_valid(p) and is_instance_valid(_reaches[p]):
			(_reaches[p] as Reach).rest()
			Shades.gone_in(_reaches[p], 0.5)
	_reaches.clear()
	for n: Variant in _things:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_things.clear()
	_rope = null
	_ends.clear()
	for p in _extras:
		if not is_instance_valid(p):
			continue
		if p.has_meta(&"person"):
			stage._hold(p, false)   # the people go on with their evening
		else:
			Burst.spawn(p.get_parent(), p.global_position + Vector3.UP, 1.2, Color(0.7, 0.3, 1.0))
			p.queue_free()
	_extras.clear()
