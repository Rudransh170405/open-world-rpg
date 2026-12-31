class_name Painting
extends Activity
## A roller on a stick, up and down the wall. Every stroke does a bit more of the room.

const STROKES := 9
const WIDE := 11.0                ## m: the whole room

var roller: Node3D
var _was := Color.WHITE
var _fresh := Color.WHITE
var _k := -1.0
var _far := 0.0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	_was = FlatThings.PAINTS[life.home.wall()][1] if FlatThings.PAINTS.has(life.home.wall()) else Flat.PAPER
	_fresh = FlatThings.PAINTS[now.color][1]
	roller = Node3D.new()
	var stick := rod(0.012, 0.012, 1.2, Color(0.6, 0.42, 0.25))
	stick.rotation.x = -PI * 0.5
	stick.position.z = 0.6
	roller.add_child(stick)
	var drum := rod(0.045, 0.045, 0.26, _fresh)
	drum.rotation.z = PI * 0.5
	roller.add_child(drum)
	put(roller)
	pose.palm = &"in"
	pose.grip = 1.0

func hint() -> String:
	return "E   roll      %d of %d      W A S D   enough" % [life.count, STROKES]

func press() -> void:
	if _k < 0.0 and life.count < STROKES:
		_k = 0.0
		sound(&"roller", _at(0.5), -6.0, 0.15)

func _at(k: float) -> Vector3:
	return by(0.25 * sin(life.count * 2.4), lerpf(0.75, 2.2, k), 0.86)

func frame(delta: float) -> void:
	t += delta
	if _k < 0.0 and life.count > 0 and Input.is_action_pressed("interact"):
		press()
	if _k >= 0.0:
		_k += delta / 0.95
		if _k >= 1.0:
			_k = -1.0
			life.count += 1
			life._sweat(1.0)
			if life.count >= STROKES:
				life.home.painted(now.color)
				life._soothe(3.0)
				note("It smells of paint, and of a new week")
				life.tell(&"paint")
				life.leave()
				return
	_far = move_toward(_far, WIDE * pow(life.count / float(STROKES), 1.5) + 0.4 * life.count, delta * 3.0)
	life.home.things.roll(_was, _fresh, _at(0.5), _far)
	var up := sin(maxf(_k, 0.0) * PI)
	var head := _at(up)
	var foot := by(0.12, 0.85 + 0.35 * up, 0.12)
	roller.global_transform = Transform3D(Basis.looking_at((head - foot).normalized(), him.global_basis.x), head)
	var d := (foot - head).normalized()
	pose.both(head + d * 0.62, head + d * 0.95)
	pose.lean = 0.08

func finish() -> void:
	if life.home.wall() == now.color:
		life.home.things.paint_walls(now.color)
	else:
		life.home.things.paint_walls(life.home.wall())   # half done: he wipes it off
