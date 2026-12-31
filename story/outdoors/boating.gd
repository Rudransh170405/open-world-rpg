class_name Boating
extends Activity
## In a boat. W and S pull and back water (or give gas), A and D turn it, F gets out: up the ladder,
## onto the bank, or into the water where there is nothing else.
## Rowing: he sits with his back to where he goes, as everybody does who rows.

const CLIMB := 1.5                ## s

var boat: Boat
var _way := PackedVector3Array()  ## the way in or out
var _k := 0.0
var _out := false
var _ladder := false
var _stroke := 0.0
var _pull := 0.0
var _oars: Array[Node3D] = []
var _seen := 0.0
var _engine: AudioStreamPlayer3D
var _orbit: OrbitFollow
var _view := Vector2.ZERO
var _idle := 0.0
var _asked := false
var _swims := false
var _side := {}

func roams() -> bool:
	return true

func steps_away() -> bool:
	return false

func start() -> void:
	boat = now.boat
	him.set_meta(&"riding", true)
	him.motor.state = CharacterMotor.State.GROUNDED   # (he may have come swimming)
	him.add_collision_exception_with(boat)
	_ladder = him.global_position.y > Land.WATER + 1.0
	_way = PackedVector3Array([him.global_position, boat.seat().origin])
	anim.play("idle_neutral_01", -1.0, 0.3)
	pose.palm = &"front"
	pose.grip = 0.9
	if boat.kind == &"row":
		for s: float in [-1.0, 1.0]:
			var o := Node3D.new()
			boat.body.add_child(o)
			var shaft := rod(0.022, 0.026, 2.35, Color(0.62, 0.46, 0.28))
			shaft.rotation.x = PI * 0.5
			shaft.position.z = -0.45
			o.add_child(shaft)
			var blade := box(Vector3(0.15, 0.022, 0.55), Color(0.68, 0.52, 0.33))
			blade.position.z = -1.72
			o.add_child(blade)
			_oars.append(o)
	else:
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = _looped()
		_engine.unit_size = 5.0
		_engine.volume_db = -20.0
		boat.add_child(_engine)
		_engine.play()
	var rig := life.story.rig
	if rig != null:
		_orbit = rig.behaviour_named("OrbitFollow") as OrbitFollow
		if _orbit != null:
			_view = Vector2(_orbit.distance, _orbit.fov)
			rig.set_behaviour(_orbit)
	_row_pose(0.0)

static func _looped() -> AudioStream:
	var s := Sfx.stream("engine_loop")
	if s is AudioStreamWAV:
		s = s.duplicate()
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = (s as AudioStreamWAV).data.size() / 2
	return s

func _aboard() -> bool:
	return _way.is_empty()

func hint() -> String:
	if not _aboard():
		return ""
	var c := outdoors().course_here(&"boat")
	if c != "":
		return "E   " + c
	if boat.aground():
		return "Too shallow      S   back      F   get out"
	if _seen > 14.0:
		return ""
	return "W S   row      A D   turn      F   get out" if boat.kind == &"row" else "W S   gas      A D   steer      F   get out"

func press() -> void:
	if _aboard():
		outdoors().begin_course(&"boat")

func leave() -> bool:
	if not _aboard() or absf(boat.speed) > 3.5:
		return false
	_go_out()
	return false

## The nearest place where he can stand, or the water beside the boat.
func _landing() -> Array:
	var here := boat.global_position
	var space := boat.get_world_3d().direct_space_state
	var side := boat.global_basis.x
	for far: float in [1.5, 2.2, 3.0]:
		for i in 12:
			var a := PI * 0.5 * (1.0 if i % 2 == 0 else -1.0) + (i / 2) * PI / 6.0 * (1.0 if i % 4 < 2 else -1.0)
			var d := -boat.global_basis.z.rotated(Vector3.UP, a)
			var p := here + d * (far + 0.25 * absf(d.dot(boat.global_basis.z)) * float(boat.spec.long))
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, Land.WATER + 2.9, p.z), Vector3(p.x, Land.WATER - 0.75, p.z), Layers.WORLD_STATIC | Layers.TERRAIN, [boat.get_rid()])
			var hit := space.intersect_ray(q)
			var at := Vector3(p.x, Land.WATER - 9.0, p.z)
			if not hit.is_empty() and hit.normal.y > 0.7:
				at = hit.position
			elif Water.depth(boat.terrain, p) < 0.7:
				at.y = Land.WATER - Water.depth(boat.terrain, p)
			if at.y > Land.WATER - 0.8 and Footing.room(him, at + Vector3.UP * 0.02):
				return [at + Vector3.UP * 0.03, false]
	return [Vector3(here.x, Land.WATER - 1.2, here.z) + side * (float(boat.spec.wide) * 0.5 + 0.8), true]

func _go_out() -> void:
	var l := _landing()
	_out = true
	_k = 0.0
	_swims = l[1]
	_ladder = (l[0] as Vector3).y > Land.WATER + 1.0
	_way = PackedVector3Array([him.global_position, l[0]])
	boat.speed = 0.0
	pose.feet = {}
	pose.rest()
	anim.play("idle_neutral_01", -1.0, 0.3)

func frame(delta: float) -> void:
	if not _aboard():
		return
	_seen += delta
	if Input.is_action_just_pressed("enter_exit_vehicle"):
		_asked = true
	if _orbit != null:
		var fast := clampf(boat.speed / 15.0, 0.0, 1.0)
		var k := 1.0 - exp(-3.0 * delta)
		_orbit.distance = lerpf(_orbit.distance, 5.0 + 2.2 * fast, k)
		_orbit.fov = lerpf(_orbit.fov, 62.0 + 10.0 * fast, k)
		var rig := life.story.rig
		_idle = 0.0 if Input.get_last_mouse_velocity().length() > 20.0 or Input.get_vector("look_left", "look_right", "look_up", "look_down").length() > 0.2 else _idle + delta
		if _idle > 1.5 and absf(boat.speed) > 1.2:   # the camera comes round behind it again
			rig.yaw = lerp_angle(rig.yaw, boat.rotation.y, 1.0 - exp(-1.6 * delta))
	if _engine != null:
		_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.7 + 1.1 * clampf(boat.speed / 15.0, 0.0, 1.0) + 0.25 * _pull, 1.0 - exp(-4.0 * delta))
		_engine.volume_db = lerpf(_engine.volume_db, -14.0 + 8.0 * _pull, 1.0 - exp(-4.0 * delta))

func tick(delta: float) -> void:
	if not is_instance_valid(boat):
		life.quit()
		return
	t += delta
	if not _aboard():
		_move(delta)
		return
	var stick := InputContexts.move_vector() if InputContexts.is_active(InputContexts.Context.PASTIME) else Vector2.ZERO
	if _asked:
		stick = Vector2.ZERO
		if absf(boat.speed) < 2.0:
			_asked = false
			_go_out()
			return
	var gas := -stick.y
	if boat.kind == &"row":   # it only gets on while the blades are in the water
		_pull = move_toward(_pull, 1.0 if stick.length() > 0.1 else 0.0, delta * 3.0)
		var before := _stroke
		_stroke += delta * 2.6 * _pull
		if fposmod(before, TAU) > fposmod(_stroke, TAU):
			sound(&"splash", boat.global_position, -13.0, 0.15)
		gas *= 0.55 + 0.75 * maxf(sin(_stroke), 0.0)
		boat.steer(delta, gas, -stick.x)
	else:
		_pull = absf(gas)
		boat.steer(delta, gas, -stick.x)
	_row_pose(delta)

func _move(delta: float) -> void:
	_k += delta / CLIMB
	var k := minf(_k, 1.0)
	if not _out:
		_way[1] = boat.seat().origin
	var a := _way[0]
	var b := _way[1]
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var deck := a if a.y > b.y else b
	var low := b if a.y > b.y else a
	var down := k if a.y > b.y else 1.0 - k
	if _ladder:   # backwards down the ladder, hand under hand
		var out := (low - deck).slide(Vector3.UP).normalized()
		var rung := deck + out * 0.42
		var on := smoothstep(0.0, 0.25, down)
		var off := smoothstep(0.78, 1.0, down)
		var y := lerpf(deck.y, low.y, smoothstep(0.12, 0.85, down))
		var p := deck.lerp(rung, on).lerp(low, off)
		him.global_position = Vector3(p.x, y, p.z)
		him.rotation.y = lerp_angle(him.rotation.y, atan2(out.x, out.z) if off < 0.5 else boat.seat().basis.get_euler().y, 1.0 - exp(-9.0 * delta))
		var step := sin(down * TAU * 2.0)
		var hands := him.global_position - out * 0.38 + Vector3.UP * 1.35
		var right := Vector3.UP.cross(out)
		var w := on * (1.0 - off) if y < deck.y - 0.25 else 0.0
		pose.both(hands + right * 0.2 + Vector3.UP * 0.16 * step, hands - right * 0.2 - Vector3.UP * 0.16 * step, w)
	else:
		him.global_position = a.lerp(b, smoothstep(0.0, 1.0, k)) + Vector3.UP * sin(k * PI) * (0.25 if not _swims else 0.45)
		him.rotation.y = lerp_angle(him.rotation.y, boat.seat().basis.get_euler().y if not _out else atan2(-flat.x, -flat.z), 1.0 - exp(-8.0 * delta))
	if k < 1.0:
		return
	if _out:
		life.quit()
		return
	_way.clear()
	anim.play("sit_chair_idle_neutral_01", -1.0, 0.4)
	pose.rest()
	life.tell(&"row" if boat.kind == &"row" else &"boat")

func _row_pose(delta: float) -> void:
	if _aboard():
		var s := boat.seat()
		him.global_position = s.origin
		him.rotation.y = s.basis.get_euler().y
	var g := boat.body.global_transform
	if boat.kind == &"motor":
		var w := g * Boat.WHEEL
		var turn := boat.turning * 1.1
		var hub := boat.body.get_node(^"Wheel") as Node3D
		hub.rotation = Vector3(1.15, 0, 0)
		var plane := (g.basis * Basis(Vector3.RIGHT, 1.15)).orthonormalized()
		if _aboard():
			pose.palm = &"in"
			pose.both(w + plane * (Vector3(-0.165, 0, 0).rotated(Vector3.UP, turn)), w + plane * (Vector3(0.165, 0, 0).rotated(Vector3.UP, turn)))
			pose.plant(g * Vector3(-0.16, 0.16, -0.02), g * Vector3(0.16, 0.16, -0.02))
			pose.knees = 0.25
		return
	# The oars turn in their locks; the hands go round with the ends.
	var phase := _stroke
	var lock_y := float(boat.spec.side) + 0.07
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var lock := Vector3(sg * float(boat.spec.wide) * 0.5, lock_y, 0.5)
		var fore := cos(phase) * 0.42 * _pull               # the blade: ahead -> astern in the water
		var dip := lerpf(0.0, -0.22 if sin(phase) > 0.0 else 0.16, _pull * minf(absf(sin(phase)) * 2.0, 1.0)) - 0.06
		var dir := Vector3(sg * cos(fore), dip, -sin(fore)).normalized()
		_oars[i].transform = Transform3D(Basis.looking_at(dir), lock)
		var grip := g * (lock - dir * 0.6)
		_side["Right" if i == 0 else "Left"] = grip          # he looks astern: his right hand is on its left side
	if _aboard():
		pose.palm = &"down"
		pose.both(_side["Left"], _side["Right"])
		pose.plant(g * Vector3(0.17, 0.17, 0.78), g * Vector3(-0.17, 0.17, 0.78))
		pose.knees = 0.3
		pose.lean = lerpf(pose.lean, (0.1 + 0.3 * cos(phase)) * _pull + 0.05, 1.0 - exp(-8.0 * delta))

func finish() -> void:
	outdoors().drop_course()
	him.remove_meta(&"riding")
	for o in _oars:
		if is_instance_valid(o):
			o.queue_free()
	if is_instance_valid(_engine):
		_engine.queue_free()
	if _orbit != null:
		_orbit.distance = _view.x
		_orbit.fov = _view.y
	if is_instance_valid(boat):
		boat.speed = 0.0
		if not (_out and _k >= 1.0):
			var l := _landing()
			him.global_position = l[0]
			_swims = l[1]
		him.get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if is_instance_valid(boat) and is_instance_valid(him):
				him.remove_collision_exception_with(boat))
	if _swims:
		life.splash.call_deferred()
