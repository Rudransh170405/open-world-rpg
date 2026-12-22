class_name Handwork
extends Node3D
## What he does while the timing ring runs, played out for all to see and in time with it: the
## onion is in the air until the rings meet, the girder goes up when he hits the moment, the chin
## goes over the bar. MissionRunner owns the ring and the count; this shows them.

const KINDS := ["catch", "pull", "dance", "lift", "heal", "cables", "locks"]
const LOST := {"dance": "Two left feet.", "pull": "He's winning!", "catch": "Onions everywhere.", "lift": "It slipped.",
	"cables": "They won't come loose.", "locks": "They hold."}
const RESTS := {"catch": 0.75, "pull": 0.9, "dance": 0.3, "lift": 1.0, "heal": 0.6, "cables": 0.7, "locks": 0.5}
const MOMENT := 0.25              ## the ring there = now
const STEEL := Color(0.55, 0.57, 0.6)
const PATIENT := "male_adult_06"

var kind := ""
var item := ""                     ## lift: girder, slab, glass, beam
var him: CharacterPawn
var mate: CharacterPawn
var runner: MissionRunner
var count := 0
var goal := 1

var _anim: PedAnimator
var _mate_anim: PedAnimator
var _hands: Reach
var _mate_hands: Reach
var _shot: TalkShot
var _o := Vector3.ZERO             ## where he stands
var _f := Vector3.FORWARD          ## the way he looks
var _r := Vector3.RIGHT
var _rest := 0.0                   ## s until the next one begins
var _slip := 0.0                   ## s since he got it wrong, counting down
var _ring := 1.0
var _t := 0.0
var _thing: Node3D                 ## what is in his hands, or on its way there
var _from := Vector3.ZERO
var _loose: Array = []             ## [node, speed]: what has fallen and rolls
var _parts: Array[Node3D] = []     ## cables or locks still in their place
var _done_things: Array[Node3D] = []
var _light: OmniLight3D
var _bars := false

func begin(r: MissionRunner, args: Array) -> void:
	runner = r
	him = r.player
	goal = int(args[0])
	for a: String in args:
		if a in KINDS:
			kind = a
		elif a in ["slab", "glass", "beam"]:
			item = a
		elif is_instance_valid(r.actors.get(StringName(a))):
			mate = r.actors[StringName(a)]
	_anim = PedAnimator.borrow(him)
	him.pinned = true
	him.velocity = Vector3.ZERO
	_hands = Reach.of(him)
	_o = him.global_position
	var yaw := r.open_way(_o, him.rotation.y, 4.2)
	him.teleport(_o, yaw)
	_f = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	_r = _f.cross(Vector3.UP)
	if mate != null:
		_mate_anim = mate.get_node(^"PedAnimator") as PedAnimator
		r.stage._hold(mate, true)   # he stays where the work is
	call("_set_" + kind)
	if r.stage.rig != null:
		_shot = TalkShot.new()
		_shot.name = "WorkShot"
		r.stage.rig.add_child(_shot)
		_frame()
		r.stage.rig.set_behaviour(_shot)

## Everything back; what lies about goes with it.
func finish() -> void:
	for h: Reach in [_hands, _mate_hands]:
		if is_instance_valid(h):
			h.queue_free()
	if is_instance_valid(_anim):
		_anim.wake()
		_anim.queue_free()
	him.pinned = false
	if is_instance_valid(mate):
		_mate_anim.play("idle_neutral_01", -1.0, 0.3)
		runner.stage._hold(mate, false)
	if is_instance_valid(_shot):
		_shot.queue_free()
	queue_free()

func resting() -> bool:
	return _rest > 0.0

## Every frame: `ring` runs from 1 to 0, the moment is at MOMENT.
func tick(ring: float, delta: float) -> void:
	_t += delta
	var again := ring > _ring + 0.3 and _rest <= 0.0
	_ring = ring
	_slip = maxf(0.0, _slip - delta)
	_fall(delta)
	if _rest > 0.0:
		_rest = maxf(0.0, _rest - delta)
		call("_after_" + kind, 1.0 - _rest / float(RESTS[kind]))
		if _rest <= 0.0:
			_next()
	else:
		if again and kind == "catch":   # nobody caught it
			_drop(_f * -2.0)
			_next()
		# 0 when the ring begins, 1 when the rings meet, a little more after it
		call("_do_" + kind, clampf((1.0 - ring) / (1.0 - MOMENT), 0.0, 1.33), delta)
	if _shot != null:
		_frame()

func hit(n: int, _of: int) -> void:
	count = n
	_rest = RESTS[kind]
	_from = _thing.global_position if is_instance_valid(_thing) else Vector3.ZERO
	call("_hit_" + kind)

func miss() -> void:
	_slip = 0.8
	call("_miss_" + kind)

func _next() -> void:
	if count < goal and has_method("_new_" + kind):
		call("_new_" + kind)

# --- the camera ---------------------------------------------------------------------------------------

func _frame() -> void:
	var aim := _o + Vector3.UP * 1.15 + _f * 0.4
	var eye := aim
	match kind:
		"catch":
			aim = _o + _f * 1.5 + Vector3.UP * 1.15
			eye = _o - _f * 1.7 + _r * 1.9 + Vector3.UP * 1.75
		"pull":
			aim = _o + _r * 0.7 + Vector3.UP * 1.65
			eye = _o + _r * 1.9 + _f * 4.2 + Vector3.UP * 1.45
		"dance":
			var a := 0.6 + _t * 0.22
			aim = _o + _f * (0.6 if mate != null else 0.0) + Vector3.UP * 1.05
			eye = aim + (_r * cos(a) + _f * sin(a)) * 3.6 + Vector3.UP * 0.35
		"lift":
			aim = _o + _f * 0.7 + Vector3.UP * 0.95
			eye = _o + _r * 3.6 + _f * 1.9 + Vector3.UP * 1.5
		"heal":
			aim = _o + _f * 0.5 + Vector3.UP * 0.5
			eye = _o + _r * 1.7 + _f * 1.7 + Vector3.UP * 1.45
		_:
			aim = _o + _f * 0.5 + Vector3.UP * 1.2
			eye = _o + _r * 2.0 - _f * 1.1 + Vector3.UP * 1.65
	var q := PhysicsRayQueryParameters3D.create(aim, eye, Layers.WORLD_STATIC | Layers.VEHICLE)
	var wall := him.get_world_3d().direct_space_state.intersect_ray(q)
	if not wall.is_empty():
		eye = aim.lerp(wall.position, 0.88)
	_shot.fixed = true
	_shot.eye = eye
	_shot.aim = aim
	_shot._drift = 0.0

# --- small helpers --------------------------------------------------------------------------------------

func _p(right: float, up: float, ahead: float) -> Vector3:
	return _o + _r * right + Vector3.UP * up + _f * ahead

func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _mesh(m: Mesh, c: Color, at: Vector3, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mat(c, glow)
	add_child(mi)
	mi.global_position = at
	mi.global_rotation.y = him.rotation.y
	return mi

func _block(size: Vector3, c: Color, at: Vector3, glow := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, c, at, glow)

func _lamp(c: Color, at: Vector3, reach := 4.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.light_energy = 0.0
	add_child(l)
	l.global_position = at
	return l

## Lets go of what he holds.
func _drop(speed: Vector3) -> void:
	if is_instance_valid(_thing):
		_loose.append([_thing, speed])
	_thing = null

func _fall(delta: float) -> void:
	for l: Array in _loose:
		var n: Node3D = l[0]
		var low := _o.y + 0.06
		l[1] += Vector3.DOWN * 9.8 * delta
		n.global_position += l[1] * delta
		if n.global_position.y < low:
			n.global_position.y = low
			l[1] = Vector3(l[1].x * 0.6, absf(l[1].y) * 0.35 if absf(l[1].y) > 0.6 else 0.0, l[1].z * 0.6)

func _shake() -> Vector3:
	return Vector3(sin(_t * 47.0), sin(_t * 61.0), 0) * 0.02 * _slip

func _sound(s: String, db := -6.0) -> void:
	Sfx.play(him, s, _p(0, 1.0, 0.5), db)

# --- catching what Vassil throws ---------------------------------------------------------------------------

const APART := 3.3

func _set_catch() -> void:
	_anim.play("idle_neutral_01", 0.0, 0.2)
	_hands.palm = &"in"
	if mate != null:
		var at := runner.stage.stand_at(_o + _f * APART)
		mate.teleport(at, him.rotation.y + PI)
		_mate_anim.play("idle_neutral_02", 0.0, 0.2)
		_mate_hands = Reach.of(mate)
	for side: float in [-1.0, 1.0]:   # his crate, and the basket for what is caught
		var c := _p(0.62 * side, 0.2, 0.15 if side > 0.0 else APART - 0.15)
		for k in 4:
			var a := k * PI * 0.5
			var wall := _block(Vector3(0.5, 0.36, 0.03), Color(0.5, 0.34, 0.2), c + (_r * sin(a) + _f * cos(a)) * 0.25)
			wall.global_rotation.y = him.rotation.y + a
		_block(Vector3(0.48, 0.03, 0.48), Color(0.4, 0.27, 0.16), c - Vector3.UP * 0.16)
	for i in 14:
		_onion(_p(-0.62 + 0.13 * (i % 4 - 1.5), 0.3 + 0.02 * (i % 3), APART - 0.15 + 0.13 * (i / 4 - 1.5)))
	_new_catch()

func _onion(at: Vector3) -> Node3D:
	var s := SphereMesh.new()
	s.radius = 0.062
	s.height = 0.105
	s.radial_segments = 14
	s.rings = 7
	var o := _mesh(s, Color(0.78, 0.47, 0.17), at)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.004
	tip.bottom_radius = 0.02
	tip.height = 0.05
	var t := MeshInstance3D.new()
	t.mesh = tip
	t.material_override = _mat(Color(0.86, 0.68, 0.38))
	t.position.y = 0.065
	o.add_child(t)
	return o

func _new_catch() -> void:
	_thing = _onion(_p(-0.25, 0.95, APART - 0.3))

func _do_catch(u: float, _d: float) -> void:
	var ready_at := _p(0, 1.22, 0.42)
	var throws := 0.32   # the share of the time in which he swings his arm
	var hand := _p(-0.24, lerpf(0.8, 1.25, clampf((u - 0.1) / 0.2, 0, 1)), APART + lerpf(0.12, -0.5, clampf((u - 0.12) / 0.2, 0, 1)))
	if u > throws + 0.15:
		hand = _p(-0.26, 0.95, APART - 0.25)
	if _mate_hands != null:
		_mate_hands.one("Right", hand, 1.0)
	var fly := (u - throws) / (1.0 - throws)
	if is_instance_valid(_thing):
		if fly <= 0.0:
			_thing.global_position = hand + _f * -0.06
		else:
			var a := _p(-0.24, 1.25, APART - 0.55)
			_thing.global_position = a.lerp(ready_at, fly) + Vector3.UP * (4.0 * fly * (1.0 - fly) * 0.55)
			_thing.rotation.x += 0.2
	var open := lerpf(0.2, 0.1, clampf(fly, 0, 1))
	var up := lerpf(1.0, 1.22, clampf(u * 1.4, 0, 1))
	_hands.grip = 0.15
	_hands.both(_p(-open, up, 0.4) + _shake(), _p(open, up, 0.4) + _shake())

func _hit_catch() -> void:
	_sound("punch_hit", -16.0)

func _after_catch(k: float) -> void:
	var held := _p(0, 1.18, 0.38)
	var over := _p(0.55, 0.75, 0.25)
	if k < 0.75:
		var at := _from.lerp(held, clampf(k / 0.12, 0, 1)) if k < 0.3 else held.lerp(over, smoothstep(0.3, 0.75, k))
		if is_instance_valid(_thing):
			_thing.global_position = at
		_hands.grip = 0.5
		_hands.both(at - _r * 0.07, at + _r * 0.07)
	elif is_instance_valid(_thing):   # into the basket
		var o := _thing
		_thing = null
		_done_things.append(o)
		var i := _done_things.size() - 1
		var into := _p(0.62 + 0.13 * (i % 3 - 1), 0.12 + 0.09 * (i / 6), 0.15 + 0.14 * (i / 3 % 2 - 0.5))
		create_tween().tween_property(o, "global_position", into, 0.16)

func _miss_catch() -> void:
	_drop(_f * 0.7 + Vector3.UP * 0.8)

# --- pull-ups ---------------------------------------------------------------------------------------------------

func _set_pull() -> void:
	_anim.drive("pullup", 0.0)
	if mate != null:
		mate.teleport(runner.stage.stand_at(_o + _r * 1.5), him.rotation.y)
		_mate_anim.drive("pullup", 0.0)

## The bars are put up where their hands are: every body is a different height.
func _build_bars() -> void:
	_bars = true
	for p: CharacterPawn in [him, mate]:
		if p == null:
			continue
		var c := (Reach.hand(p, "Left") + Reach.hand(p, "Right")) * 0.5 + Vector3.UP * 0.07
		var rod := CylinderMesh.new()
		rod.top_radius = 0.022
		rod.bottom_radius = 0.022
		rod.height = 1.4
		_mesh(rod, STEEL, c).global_basis = Basis(Vector3.UP, him.rotation.y) * Basis(Vector3.BACK, PI * 0.5)
		for s: float in [-0.7, 0.7]:
			var high := c.y - _o.y
			var post := CylinderMesh.new()
			post.top_radius = 0.045
			post.bottom_radius = 0.045
			post.height = high + 0.08
			_mesh(post, Color(0.85, 0.6, 0.1), c + _r * s - Vector3.UP * (high * 0.5 - 0.04))

func _do_pull(u: float, _d: float) -> void:
	if not _bars and _t > 0.12:
		_build_bars()
	# he strains upwards; only the right moment takes him over the bar
	_anim.drive("pullup", 0.2 * smoothstep(0.0, 1.0, u) + (0.012 * sin(_t * 40.0) if _slip > 0.0 else 0.0))
	_jonas()

func _hit_pull() -> void:
	_sound("dodge", -16.0)

func _after_pull(k: float) -> void:
	_anim.drive("pullup", lerpf(0.2, 0.5, smoothstep(0.0, 0.35, k)) if k < 0.5 else lerpf(0.5, 1.0, smoothstep(0.5, 1.0, k)))
	_jonas()

func _miss_pull() -> void:
	_sound("pain_grunt", -14.0)

## Jonas starts far too fast, and gets lower every time.
func _jonas() -> void:
	if mate == null:
		return
	var tired := clampf(float(count) / goal, 0.0, 1.0)
	var beat := 0.5 - 0.5 * cos(_t * lerpf(4.4, 1.6, tired))
	_mate_anim.drive("pullup", 0.5 * beat * lerpf(1.0, 0.22, tired) + 0.008 * sin(_t * 38.0) * tired)

# --- dancing ------------------------------------------------------------------------------------------------------

const STEPS := ["dancing_neutral", "dancing_cool"]

func _set_dance() -> void:
	_anim.play(STEPS[1], 0.3, 0.3)   # the clips begin with standing about
	if mate != null:
		mate.teleport(runner.stage.stand_at(_o + _f * 1.25), him.rotation.y + PI)
		_mate_anim.play(STEPS[0], 0.45, 0.3)
	_light = _lamp(Color(1, 0.3, 0.7), _p(0, 2.7, 0.6), 6.0)

func _do_dance(u: float, _d: float) -> void:
	_light.light_energy = 0.8 + 3.5 * maxf(0.0, 1.0 - absf(u - 1.0) * 3.0)   # the light beats with the music

func _hit_dance() -> void:
	_light.light_color = Color.from_hsv(fposmod(count * 0.29, 1.0), 0.75, 1.0)
	_light.light_energy = 5.0
	RingFx.spawn(get_parent(), _p(0, 0.06, 0.6 if mate != null else 0.0), 1.9, _light.light_color)
	_anim.play(STEPS[(count / 2 + 1) % 2], 0.3 + 0.05 * (count % 6), 0.4)
	if mate != null:
		_mate_anim.play(STEPS[(count / 2) % 2], 0.45 + 0.05 * (count % 6), 0.4)

func _after_dance(_k: float) -> void:
	pass

func _miss_dance() -> void:
	_anim.play("dancing_silly", -1.0, 0.25)
	if mate != null:
		_mate_anim.play("gestic_laugh_loud", 0.05, 0.3)

# --- lifting --------------------------------------------------------------------------------------------------------

func _set_lift() -> void:
	_hands.palm = &"up"
	_hands.grip = 0.6
	_anim.drive("squat", 0.0)
	var wide := 1.3
	for s: float in [-1.0, 1.0]:   # what it is laid on
		_block(Vector3(0.14, 0.5, 1.2), Color(0.45, 0.33, 0.2), _p(s * wide * 0.5, 0.25, 1.35))
	_new_lift()

func _size() -> Vector3:
	return {"slab": Vector3(1.5, 0.2, 0.42), "glass": Vector3(1.5, 0.9, 0.03), "beam": Vector3(2.6, 0.17, 0.17)}.get(item, Vector3(2.5, 0.2, 0.18))

func _new_lift() -> void:
	var c: Color = {"slab": Color(0.62, 0.6, 0.57), "glass": Color(0.7, 0.9, 1.0, 0.35), "beam": Color(0.6, 0.42, 0.24)}.get(item, Color(0.6, 0.22, 0.16))
	_thing = _block(_size(), c, _p(0, 0.46 + _size().y * 0.5, 0.5))
	if item == "":   # an I-beam: two flanges
		for y: float in [-0.1, 0.1]:
			var b := BoxMesh.new()
			b.size = Vector3(2.5, 0.03, 0.26)
			var m := MeshInstance3D.new()
			m.mesh = b
			m.material_override = _mat(c)
			m.position.y = y
			_thing.add_child(m)

func _hold(at: Vector3) -> void:
	if is_instance_valid(_thing):
		_thing.global_position = at
	var low := at - Vector3.UP * (_size().y * 0.5 + 0.01)
	_hands.both(low - _r * 0.32, low + _r * 0.32)

func _do_lift(u: float, _d: float) -> void:
	_anim.drive("squat", 0.5 * smoothstep(0.0, 0.6, u))
	var strain := smoothstep(0.7, 1.0, u) * 0.05   # it comes off the ground a little, and waits for him
	_hold(_p(0, 0.46 + _size().y * 0.5 + strain, 0.5) + _shake())
	if u < 0.4:
		_hands.want = {"Left": u / 0.4, "Right": u / 0.4}

func _hit_lift() -> void:
	_sound("dodge", -14.0)

func _after_lift(k: float) -> void:
	_anim.drive("squat", lerpf(0.5, 1.0, smoothstep(0.0, 0.5, k)))
	var i := _done_things.size()
	var h := _size()
	var top := _p(0, 0.5 + h.y * 0.5 + (i / 4) * (h.y + 0.03), 1.0 + (i % 4) * (h.z + 0.06))
	var chest := _p(0, 1.2, 0.5)
	if k < 0.92:
		_hold(_from.lerp(chest, smoothstep(0.0, 0.5, k)) if k < 0.5 else chest.lerp(top, smoothstep(0.5, 0.9, k)))
	elif is_instance_valid(_thing):
		_thing.global_position = top
		_done_things.append(_thing)
		_thing = null
		_hands.rest()
		_sound("land_hard" if item != "glass" else "clue", -14.0)

func _miss_lift() -> void:
	_sound("land_hard", -12.0)
	if runner.stage.rig != null:
		runner.stage.rig.add_trauma(0.25)

# --- healing ----------------------------------------------------------------------------------------------------------

func _set_heal() -> void:
	_block(Vector3(0.75, 0.06, 2.0), Color(0.35, 0.45, 0.5), _p(0, 0.04, 0.62)).global_rotation.y = him.rotation.y + PI * 0.5
	var p := runner.population.spawn_person(PATIENT, _p(0.95, 0.08, 0.62), him.rotation.y + PI * 0.5)
	runner.population.peds.erase(p)
	p.remove_from_group(&"peds")
	p.set_meta(&"story", &"PATIENT")
	p.health.damage_filter = func(_e: DamageEvent) -> float: return 0.0
	p.collision_layer = 0
	var b := p.get_node_or_null(^"Brain")
	if b != null:
		b.set_physics_process(false)
	p.pinned = true
	p.velocity = Vector3.ZERO
	runner._own.append(p)
	(p.get_node(^"PedAnimator") as PedAnimator).drive("loco/Death", 0.99)
	mate = null
	_anim.play("crouch_idle", 0.0, 0.2)
	_hands.palm = &"down"
	_hands.grip = 0.05
	var s := SphereMesh.new()
	s.radius = 0.05
	s.height = 0.04
	_thing = _mesh(s, Color(1.0, 0.12, 0.1), _p(0, 0.34, 0.62), 1.5)
	_light = _lamp(Color(1.0, 0.72, 0.35), _p(0, 0.6, 0.6), 2.6)

func _do_heal(u: float, _d: float) -> void:
	var near := clampf(u, 0.0, 1.0)
	_light.light_energy = 0.3 + 1.6 * near * near + 0.25 * count
	var y := lerpf(0.62, 0.46, near)
	_hands.both(_p(-0.08, y, 0.55) + _shake(), _p(0.08, y, 0.55) + _shake())

func _hit_heal() -> void:
	RingFx.spawn(get_parent(), _p(0, 0.4, 0.62), 0.8, Color(1.0, 0.75, 0.35))
	_sound("magic_charge", -16.0)
	var left := 1.0 - float(count) / goal
	(_thing as MeshInstance3D).material_override = _mat(Color(1.0, 0.8, 0.4).lerp(Color(1.0, 0.12, 0.1), left), 1.5)
	_thing.scale = Vector3.ONE * maxf(0.05, left)

func _after_heal(k: float) -> void:
	_light.light_energy = lerpf(5.0, 0.5, k)

func _miss_heal() -> void:
	_light.light_energy = 0.0

# --- cables and locks ----------------------------------------------------------------------------------------------------

func _set_cables() -> void:
	_anim.play("idle_neutral_01", 0.0, 0.2)
	_hands.grip = 0.8
	_block(Vector3(1.5, 1.7, 0.45), Color(0.3, 0.33, 0.35), _p(0, 0.85, 0.95))
	_block(Vector3(1.36, 1.0, 0.03), Color(0.1, 0.11, 0.12), _p(0, 1.15, 0.72))
	for i in goal:
		var at := _p(-0.5 + 1.0 * i / maxf(goal - 1, 1), 1.38 - 0.24 * (i % 2), 0.7)
		var c := CylinderMesh.new()
		c.top_radius = 0.022
		c.bottom_radius = 0.022
		c.height = 0.34
		var cable := _mesh(c, [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.15), Color(0.2, 0.5, 0.85)][i % 3], at - _f * 0.1)
		cable.global_basis = Basis(Vector3.UP, him.rotation.y) * Basis(Vector3.RIGHT, PI * 0.5)
		_block(Vector3(0.05, 0.05, 0.02), Color(0.3, 1.0, 0.5), at + Vector3.UP * 0.1, 2.0).reparent(cable)
		_parts.append(cable)
	_light = _lamp(Color(0.5, 0.8, 1.0), _p(0, 1.3, 0.4), 3.0)

func _part() -> Node3D:
	return _parts[0] if not _parts.is_empty() else null

func _do_cables(u: float, _d: float) -> void:
	_light.light_energy = move_toward(_light.light_energy, 0.4, 0.2)
	var c := _part()
	if c == null:
		return
	if not c.has_meta(&"home"):
		c.set_meta(&"home", c.global_position)
	var pull := smoothstep(0.6, 1.0, u) * 0.05
	c.global_position = (c.get_meta(&"home") as Vector3) - _f * pull + _shake()
	var k := clampf(u * 2.5, 0, 1)
	_hands.both(c.global_position - _r * 0.02 - _f * 0.12, c.global_position + _r * 0.02 - _f * 0.03, k)

func _hit_cables() -> void:
	_thing = _parts.pop_front()
	_from = _thing.global_position
	Burst.spawn(get_parent(), _from + _f * 0.12, 0.35, Color(0.6, 0.85, 1.0))
	_light.light_energy = 6.0
	_sound("lightning", -20.0)

func _after_cables(k: float) -> void:
	_light.light_energy = lerpf(6.0, 0.4, k)
	if not is_instance_valid(_thing):
		return
	var at := _from.lerp(_p(0, 1.05, 0.28), smoothstep(0.0, 0.3, k))
	_thing.global_position = at
	_hands.both(at - _r * 0.03 - _f * 0.05, at + _r * 0.03 + _f * 0.04)
	if k > 0.5:
		_drop(_r * 1.4 - _f * 0.3)
		_hands.rest()

func _miss_cables() -> void:
	_light.light_energy = 3.0
	_sound("pain_grunt", -14.0)

func _set_locks() -> void:
	_anim.play("idle_neutral_01", 0.0, 0.2)
	_hands.palm = &"down"
	_hands.grip = 1.3
	_block(Vector3(2.8, 2.5, 0.12), Color(0.36, 0.39, 0.42), _p(0, 1.25, 0.85))
	for x: float in [-1.0, 0.0, 1.0]:
		_block(Vector3(0.08, 2.5, 0.06), Color(0.24, 0.26, 0.29), _p(x, 1.25, 0.77))
	for i in goal:
		var at := _p(-0.42 + 0.42 * (i % 3), 1.5 - 0.27 * (i / 3), 0.72)
		var lock := _block(Vector3(0.12, 0.13, 0.06), Color(0.85, 0.65, 0.2), at)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.032
		ring.outer_radius = 0.047
		var bow := MeshInstance3D.new()
		bow.mesh = ring
		bow.material_override = _mat(STEEL)
		bow.rotation.x = PI * 0.5
		bow.position.y = 0.08
		lock.add_child(bow)
		_parts.append(lock)
	_light = _lamp(Color(1.0, 0.55, 0.2), _p(0, 1.3, 0.4), 3.0)

func _do_locks(u: float, _d: float) -> void:
	var lock := _part()
	if lock == null:
		return
	var back := _p(0.3, 1.3, -0.05)
	var fist := back.lerp(lock.global_position - _f * 0.1, smoothstep(0.82, 1.0, u))   # he draws back, and strikes
	_hands.one("Right", fist + _shake(), clampf(u * 3.0, 0, 1))
	_hands.one("Left", _p(-0.2, 1.3, 0.3), clampf(u * 3.0, 0, 1))
	_light.global_position = fist
	_light.light_energy = 1.5 * u

func _hit_locks() -> void:
	_thing = _parts.pop_front()
	_from = _thing.global_position
	_hands.one("Right", _from - _f * 0.08)
	Burst.spawn(get_parent(), _from, 0.4, Color(1.0, 0.7, 0.3))
	_light.light_energy = 6.0
	_sound("shield_block", -8.0)
	_drop(-_f * 1.2 + _r * 0.6 + Vector3.UP * 1.2)
	if runner.stage.rig != null:
		runner.stage.rig.add_trauma(0.2)

func _after_locks(k: float) -> void:
	_light.light_energy = lerpf(6.0, 0.3, k)
	_hands.one("Right", _from.lerp(_p(0.3, 1.3, 0.0), smoothstep(0.3, 1.0, k)) - _f * 0.08)

func _miss_locks() -> void:
	_sound("shield_block", -14.0)
