class_name Riding
extends Activity
## On horseback. W A S D the way the camera looks, Shift gallops, Space jumps, N walks, F gets off.
## The horse moves (Animal.ride); he sits in the saddle, feet in the stirrups, hands on the reins,
## and gives with its back. The game goes on round him.

const MOUNT := 1.15               ## s
const CANTER := 7.0
const WALK := 1.7
const TACK := "Tack"
const LEATHER := Color(0.23, 0.12, 0.06)

var horse: Animal
var top := 12.5
var _side := 1.0                  ## he gets on from here: +1 its right, -1 its left
var _from := Vector3.ZERO
var _off := -1.0                  ## 0..1 while he gets off
var _to := Vector3.ZERO
var _jump := false
var _hoof := 0.0
var _seen := 0.0                  ## s the keys have been shown
var _snort := 6.0
var _reins: Array[MeshInstance3D] = []
var _orbit: OrbitFollow
var _view := Vector3.ZERO         ## the camera's own numbers, given back at the end
var _asked := false

func roams() -> bool:
	return true

func steps_away() -> bool:
	return false

func start() -> void:
	horse = now.horse
	_from = him.global_position
	_side = signf((him.global_position - horse.global_position).dot(horse.global_basis.x))
	_side = 1.0 if _side == 0.0 else _side
	him.set_meta(&"riding", true)
	outdoors().take(horse)
	horse.saddle(true)
	tack(horse)
	for i in 2:
		var r := rod(0.008, 0.008, 1.0, LEATHER)
		horse.add_child(r)
		_reins.append(r)
	anim.play("sit_chair_idle_neutral_01", -1.0, 0.7)
	pose.grip = 0.9
	pose.palm = &"in"
	var rig := life.story.rig
	if rig != null:
		_orbit = rig.behaviour_named("OrbitFollow") as OrbitFollow
		if _orbit != null:
			_view = Vector3(_orbit.distance, _orbit.fov, _orbit.pivot_height)
			rig.set_behaviour(_orbit)

## Saddle, blanket and stirrups; they stay on it.
static func tack(h: Animal) -> void:
	if h.has_node(TACK):
		return
	h.saddle_at()
	var n := BoneAttachment3D.new()
	n.name = "TackBone"
	n.bone_name = "Torso2"
	h._bones.add_child(n)
	var t0 := Node3D.new()
	t0.name = TACK
	h.add_child(t0)   # (the mark that it has one)
	var s := Node3D.new()
	n.add_child(s)
	var g := h._bones.global_transform * h._bones.get_bone_global_pose(h._back)
	s.transform = g.affine_inverse() * Transform3D(h.global_basis, h.saddle_at())
	var pad := box(Vector3(0.62, 0.05, 0.62), Color(0.45, 0.13, 0.1))
	pad.position = Vector3(0, -0.02, 0.02)
	s.add_child(pad)
	for q: Array in [[Vector3(0, 0.03, 0.0), Vector3(0.34, 0.1, 0.46)], [Vector3(0, 0.09, 0.24), Vector3(0.32, 0.14, 0.07)], [Vector3(0, 0.1, -0.21), Vector3(0.12, 0.15, 0.08)]]:
		var b := box(q[1], LEATHER)
		b.position = q[0]
		s.add_child(b)
	for e: float in [-1.0, 1.0]:
		var flap := box(Vector3(0.035, 0.46, 0.34), LEATHER.lightened(0.06))
		flap.position = Vector3(e * 0.33, -0.23, 0.02)
		s.add_child(flap)
		var strap := box(Vector3(0.02, 0.36, 0.04), LEATHER)
		strap.position = Vector3(e * 0.37, -0.55, -0.06)
		s.add_child(strap)
		var iron := box(Vector3(0.1, 0.02, 0.09), Color(0.7, 0.7, 0.72), 0.8)
		iron.position = Vector3(e * 0.39, -0.74, -0.06)
		s.add_child(iron)

func _mounted() -> bool:
	return t > MOUNT and _off < 0.0

func hint() -> String:
	if _off >= 0.0 or t < MOUNT:
		return ""
	var c := outdoors().course_here(&"horse")
	if not c.is_empty():
		return "E   %s" % c
	return "SHIFT gallop      SPACE jump      N walk      F get off" if _seen < 14.0 else ""

func press() -> void:
	if _mounted():
		outdoors().begin_course(&"horse")

func leave() -> bool:
	if _off >= 0.0:
		return false
	if horse.pace() > 3.0 or horse.airborne():
		return false
	_off = 0.0
	_from = him.global_position
	_to = _ground_beside()
	anim.play("idle_neutral_01", -1.0, 0.7)
	return false

func _ground_beside() -> Vector3:
	for s: float in [-1.0, 1.0]:
		var p := horse.global_position + horse.global_basis.x * s * 0.95
		p.y = horse.floor_at(p)
		if Footing.room(him, p):
			return p
	return Footing.near(him, horse.global_position + horse.global_basis.x * 0.95, 3.0)

func frame(delta: float) -> void:
	if _mounted():
		_seen += delta
		if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dodge"):
			_jump = true
		if Input.is_action_just_pressed("enter_exit_vehicle"):
			_asked = true
		if Input.is_action_just_pressed("walk"):
			life.story.controller.walking = not life.story.controller.walking
	if _orbit != null:
		var fast := clampf((horse.pace() - 6.0) / 6.0, 0.0, 1.0)
		var k := 1.0 - exp(-3.0 * delta)
		_orbit.distance = lerpf(_orbit.distance, 4.6 + 0.8 * fast, k)
		_orbit.fov = lerpf(_orbit.fov, 62.0 + 9.0 * fast, k)
		_orbit.pivot_height = lerpf(_orbit.pivot_height, 1.45, k)

func tick(delta: float) -> void:
	if not is_instance_valid(horse) or horse.state == Animal.State.DEAD:
		life.quit()
		return
	t += delta
	var stick := InputContexts.move_vector() if _mounted() and InputContexts.is_active(InputContexts.Context.PASTIME) else Vector2.ZERO
	var view: Node3D = life.story.controller.view if life.story.controller != null else null
	var to := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, view.global_rotation.y if view != null else 0.0)
	var pace := top if Input.is_action_pressed("sprint") else (WALK if life.story.controller != null and life.story.controller.walking else CANTER)
	if _asked:   # first it has to stand
		to = Vector3.ZERO
		if horse.pace() < 2.0:
			_asked = false
			leave()
	horse.ride(delta, to, pace, _jump and _mounted())
	_jump = false
	_sit(delta)
	_noises(delta)
	if _off >= 1.0:
		life.quit()

func _sit(delta: float) -> void:
	var seat := horse.saddle_at() + Vector3.UP * 0.07
	var yaw := horse.rotation.y
	var at := seat - Vector3.UP * Venues.SEAT
	var fast := clampf(horse.pace() / 12.0, 0.0, 1.0)
	var side := horse.global_basis.x
	var ahead := -horse.global_basis.z
	him.velocity = Vector3.ZERO
	if _off >= 0.0:   # over its back and down
		_off += delta / 0.85
		var k := smoothstep(0.0, 1.0, minf(_off, 1.0))
		him.global_position = _from.lerp(_to, k) + Vector3.UP * sin(minf(_off, 1.0) * PI) * 0.35
		pose.feet = {}
		pose.lean = move_toward(pose.lean, 0.0, delta * 2.0)
		pose.rest()
		return
	if t < MOUNT:   # a hand on the saddle, up, and the leg over
		var k := t / MOUNT
		var up := smoothstep(0.15, 0.7, k)
		var on := smoothstep(0.45, 1.0, k)
		var beside := horse.global_position + side * _side * 0.72
		beside.y = lerpf(_from.y, at.y + 0.3, up)
		var start_ := _from.lerp(beside, smoothstep(0.0, 0.4, k))
		start_.y = beside.y
		him.global_position = start_.lerp(at, on)
		him.rotation.y = lerp_angle(him.rotation.y, yaw, smoothstep(0.0, 0.8, k))
		pose.both(seat + ahead * 0.3, seat - ahead * 0.05 + side * _side * 0.1, 1.0 - on)
		if k > 0.45:
			pose.plant(_stirrup("Left", side), _stirrup("Right", side))
		return
	him.global_position = at
	him.rotation.y = yaw
	pose.knees = 0.75
	pose.plant(_stirrup("Left", side), _stirrup("Right", side))
	pose.lean = lerpf(pose.lean, 0.10 + 0.42 * fast * fast + (0.3 if horse.airborne() else 0.0), 1.0 - exp(-5.0 * delta))
	var hands := seat + ahead * (0.4 + 0.1 * fast) + Vector3.UP * (0.2 + 0.03 * sin(t * 9.0) * fast)
	pose.both(hands - side * 0.09, hands + side * 0.09)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var bit := horse.mouth() + ahead * 0.18 + side * s * 0.09 - Vector3.UP * 0.12
		span(_reins[i], hands + side * s * 0.08, bit)

func _stirrup(which: String, side: Vector3) -> Vector3:
	var s := -1.0 if which == "Left" else 1.0
	return horse.saddle_at() + side * s * 0.38 - Vector3.UP * 0.66 + horse.global_basis.z * -0.04

func _noises(delta: float) -> void:
	_hoof += horse.pace() * delta
	var stride := 0.85 if horse.pace() < 3.0 else 1.35
	if _hoof > stride and not horse.airborne():
		_hoof = 0.0
		sound(&"hoof", horse.global_position, -15.0 + minf(horse.pace(), 10.0) * 0.6, 0.12)
	_snort -= delta
	if _snort < 0.0:
		_snort = randf_range(9.0, 25.0)
		sound(&"snort", horse.mouth(), -12.0, 0.15)

func finish() -> void:
	outdoors().drop_course()
	him.remove_meta(&"riding")
	for r in _reins:
		if is_instance_valid(r):
			r.queue_free()
	if _orbit != null:
		_orbit.distance = _view.x
		_orbit.fov = _view.y
		_orbit.pivot_height = _view.z
	if is_instance_valid(horse):
		var p := _to if _off >= 1.0 else _ground_beside()
		him.global_position = p
		if horse.state != Animal.State.DEAD:
			horse.saddle(false)
			horse.hold(4.0)
