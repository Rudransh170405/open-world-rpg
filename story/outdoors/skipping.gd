class_name Skipping
extends Activity
## Flat stones over the water. His arm swings back and forward; E lets go. The flatter and the
## faster the arm at that moment, the more often the stone jumps.

const SWING := 2.6

var stone: Node3D
var _path: Array[Vector3] = []    ## where it touches the water
var _i := 0
var _k := 0.0
var _far := 0.0
var _throw := -1.0
var _good := 0.0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	_new()
	pose.palm = &"up"
	pose.grip = 0.6

func _new() -> void:
	stone = put(ball(0.045, Color(0.42, 0.42, 0.44)))
	stone.scale = Vector3(1, 0.4, 1)

func hint() -> String:
	var best := int(book().get("hops", 0))
	return "E   let go when the arm comes forward" + ("      best: %d" % best if best > 0 else "") + "      W A S D   enough"

## 0 the arm is right back, 1 right forward; best a little before the middle of the way forward.
func _arm() -> float:
	return 0.5 - 0.5 * cos(t * SWING)

func press() -> void:
	if _throw >= 0.0 or stone == null:
		return
	var speed := sin(t * SWING)       # > 0: on its way forward
	_good = clampf(speed, 0.0, 1.0)
	_throw = 0.0
	var ahead := -him.global_basis.z
	var here := him.global_position
	var d := 3.0
	while d < 60.0 and Water.depth(outdoors().country.terrain, here + ahead * d) < 0.12:
		d += 1.0
	_path = [stone.global_position]
	var hops := 0
	if _good > 0.15:
		hops = int(round(pow(_good, 5.0) * 9.0 + randf_range(-0.4, 0.8)))
	var gap := 4.5 + 2.5 * _good
	var at := d + 1.5
	for i in hops + 1:
		var p := here + ahead * at
		p.y = Land.WATER + 0.02
		_path.append(p)
		at += gap
		gap *= 0.78
	_i = 0
	_k = 0.0
	_far = _path[0].distance_to(_path[1])
	sound(&"throw", stone.global_position, -12.0, 0.1)

func frame(delta: float) -> void:
	t += delta
	var a := _arm()
	if _throw >= 0.0:
		_throw += delta
		a = minf(1.0, a + delta * 6.0) if _throw < 0.3 else 1.0
	var swing := lerpf(-1.5, 0.55, a)   # sidearm, round his right side
	var h := by(0.12 + 0.55 * cos(swing), 1.0 - 0.12 * cos(swing), 0.55 * sin(swing) + 0.12)
	pose.one("Right", h, 1.0 if _throw < 0.5 else maxf(0.0, 1.5 - _throw))
	pose.turn = lerpf(-0.55, 0.35, a) * (1.0 if _throw < 0.5 else maxf(0.0, 1.5 - _throw))
	pose.lean = 0.22
	if _throw < 0.0:
		if stone != null:
			stone.global_position = h + Vector3.UP * 0.03
		return
	if stone != null and _i < _path.size() - 1:
		_k += delta * (17.0 if _i == 0 else 11.0) / maxf(_far, 0.5)
		var p := _path[_i].lerp(_path[_i + 1], minf(_k, 1.0))
		stone.global_position = p + Vector3.UP * sin(minf(_k, 1.0) * PI) * (0.25 if _i == 0 else _far * 0.09)
		stone.rotate_y(delta * 22.0)
		if _k >= 1.0:
			_i += 1
			_k = 0.0
			outdoors().country._splash(_path[_i], 0.35 if _i < _path.size() - 1 else 0.6)
			sound(&"splash", _path[_i], -10.0 - _i, 0.3)
			if _i < _path.size() - 1:
				_far = _path[_i].distance_to(_path[_i + 1])
			else:
				_sunk()
	elif _throw > 2.0 and stone == null:
		_throw = -1.0
		t = 0.0
		_new()

func _sunk() -> void:
	props.erase(stone)
	stone.queue_free()
	stone = null
	_throw = 1.2
	life.count += 1
	var hops := _path.size() - 2
	var best := int(book().get("hops", 0))
	if hops > best:
		book()["hops"] = hops
	note("Plop" if hops == 0 else "%d jump%s%s" % [hops, "" if hops == 1 else "s", ", his best" if hops > best and best > 0 else ""])
	life._soothe(0.5)
	if hops >= 5:
		life.tell(&"stones")
