class_name Cooking
extends Activity
## A pancake: E tosses it when it's golden, E again takes it to the table. What it is like depends
## on both sides. If one of them is there, there is enough for two.

const PALE := Color(0.93, 0.85, 0.62)
const GOLD := Color(0.76, 0.5, 0.2)
const COAL := Color(0.06, 0.05, 0.04)
const GOOD := Vector2(4.0, 8.0)   ## s on one side

var pan: Node3D
var cake: MeshInstance3D
var _side := [0.0, 0.0]
var _down := 0
var _air := -1.0
var _hiss := 0.0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	pan = Node3D.new()
	var iron := Color(0.09, 0.09, 0.1)
	pan.add_child(rod(0.12, 0.145, 0.035, iron, 0.5))
	var well := rod(0.115, 0.135, 0.004, iron.lightened(0.05), 0.3)
	well.position.y = 0.017
	pan.add_child(well)
	var handle := box(Vector3(0.026, 0.016, 0.22), iron.darkened(0.3))
	handle.position = Vector3(0, 0.012, 0.24)
	pan.add_child(handle)
	put(pan, _hob())
	cake = rod(0.11, 0.105, 0.012, PALE)
	put(cake, _hob() + Vector3.UP * 0.028)
	pose.palm = &"in"
	pose.grip = 1.0
	sound(&"sizzle", _hob(), -8.0)

func _hob() -> Vector3:
	return Flat.ORIGIN + Vector3(4.05, 0.992, -0.35)

func steps_away() -> bool:
	return _air < 0.0

func hint() -> String:
	if _air >= 0.0:
		return ""
	var s: float = _side[_down]
	return "E   %s      %s" % ["toss it" if _down == 0 else "on the plate", "still pale" if s < GOOD.x else ("golden" if s < GOOD.y else "it's burning")]

func press() -> void:
	if _air >= 0.0 or t < 1.0:
		return
	if _down == 0:
		_air = 0.0
		sound(&"throw", _hob(), -16.0)
	else:
		_serve()

func _of(s: float) -> Color:
	return PALE.lerp(GOLD, clampf(s / GOOD.x, 0.0, 1.0)).lerp(COAL, smoothstep(GOOD.y, GOOD.y + 5.0, s))

func frame(delta: float) -> void:
	t += delta
	var ahead := -him.global_basis.z
	var lift := 0.0
	if _air < 0.0:
		_side[_down] += delta
		_hiss += delta
		if _hiss > 1.3:
			_hiss = 0.0
			sound(&"sizzle", _hob(), -14.0, 0.15)
	else:
		_air += delta / 0.95
		lift = sin(clampf(_air * 3.0, 0.0, 1.0) * PI) * 0.12
		if _air >= 1.0:
			_air = -1.0
			_down = 1
			sound(&"sizzle", _hob(), -9.0)
	var at := _hob() + Vector3.UP * lift - ahead * lift * 0.4
	pan.global_transform = Transform3D(Basis(Vector3.UP, him.rotation.y), at)
	var hold := at - ahead * 0.29 + Vector3.UP * 0.012
	pose.one("Right", hold, smoothstep(0.0, 0.5, t))
	pose.lean = 0.12
	var up := Vector3.ZERO
	var turn := 0.0
	if _air >= 0.0:
		up = Vector3.UP * (0.55 * 4.0 * _air * (1.0 - _air))
		turn = _air * PI
	cake.global_transform = Transform3D(Basis(him.global_basis.x.normalized(), turn) * Basis.from_scale(Vector3.ONE * minf(1.0, 0.25 + t * 1.4)), at + Vector3.UP * 0.026 + up)
	var seen: float = _side[0] if _down == 1 or _air > 0.5 else _side[_down] * 0.35
	(cake.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = _of(seen)

func _serve() -> void:
	var good := 0
	for s: float in _side:
		good += 1 if s >= GOOD.x and s <= GOOD.y else 0
	var black: bool = _side[0] > GOOD.y + 3.0 or _side[1] > GOOD.y + 3.0
	note(["Not his best one", "One side is perfect", "Golden on both sides"][good] if not black else "The smoke alarm would have liked it")
	if good == 2:
		life.tell(&"pancake")
	life.home.cooked_for(good)
	var o := Flat.ORIGIN
	life.begin.call_deferred({do = &"eat", how = &"eat", fx = "heal+%d,hum+%d" % [[12, 25, 45][good] if not black else 5, 0 if black else 1], color = _of(maxf(_side[0], _side[1])),
		pos = o + Vector3(-0.75, 0, 1.45), seat = o + Vector3(-0.75, 0, 0.75), yaw = -PI * 0.5, plate = o + Vector3(-0.14, 0.77, 0.75), clips = ["sit_table_idle_neutral_01"], near = 1.5})
	life.quit()
