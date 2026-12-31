class_name Milking
extends Activity
## On a stool beside the cow: E, and he pulls, left and right in turn. The bucket fills.

const FULL := 14
const PAID := 6

var cow: Animal
var bucket: Node3D
var milk: MeshInstance3D
var jet: Node3D
var _k := -1.0
var _left := true
var _have := 0

func start() -> void:
	cow = now.cow
	put(rod(0.17, 0.17, 0.05, Color(0.55, 0.4, 0.25)), by(0, Venues.SEAT - 0.035, 0))
	for i in 3:
		put(rod(0.02, 0.016, 0.42, Color(0.45, 0.32, 0.2)), by(0.11 * sin(i * TAU / 3.0), 0.21, 0.11 * cos(i * TAU / 3.0)))
	bucket = put(_bucket(), by(0, 0.0, 0.62))
	milk = rod(0.15, 0.15, 0.01, Color(0.98, 0.97, 0.93))
	milk.position.y = 0.03
	bucket.add_child(milk)
	milk.visible = false
	jet = put(rod(0.006, 0.004, 1.0, Color(0.99, 0.98, 0.95)))
	jet.visible = false
	pose.palm = &"in"
	pose.grip = 0.8
	pose.knees = 0.7

static func _bucket() -> Node3D:
	var n := Node3D.new()
	var m := CylinderMesh.new()
	m.bottom_radius = 0.13
	m.top_radius = 0.175
	m.height = 0.3
	m.cap_top = false
	var b := part(m, Color(0.72, 0.74, 0.76), 0.8)
	(m.material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	b.position.y = 0.15
	n.add_child(b)
	return n

func hint() -> String:
	return "E   pull      %d of %d      W A S D   enough" % [_have, FULL]

func press() -> void:
	if _k < 0.0:
		_k = 0.0

func frame(delta: float) -> void:
	t += delta
	if not is_instance_valid(cow) or cow.state in [Animal.State.DEAD, Animal.State.FLEE]:
		life.quit()
		return
	cow.hold(2.0)
	if _k < 0.0 and Input.is_action_pressed("interact") and life.count > 0:
		press()
	var pull := 0.0
	if _k >= 0.0:
		_k += delta / 0.55
		pull = sin(clampf(_k, 0.0, 1.0) * PI)
		if _k >= 1.0:
			_k = -1.0
			_left = not _left
			life.count += 1
			_have += 1
			life._sweat(0.4)
			sound(&"milk", bucket.global_position, -9.0, 0.2)
			if _have == 4:
				life.tell(&"milk")
			if _have >= FULL:
				_have = 0
				if life.may_earn():
					life.story.profile.pay(PAID)
					note("A full bucket   +$%d" % PAID)
				else:
					note("A full bucket. She has no more for today")
	var teat := by(0, 0.66, 0.6)
	var l := teat + him.global_basis * Vector3(-0.075, 0.0, 0) + Vector3.DOWN * (0.1 * pull if _left else 0.0)
	var r := teat + him.global_basis * Vector3(0.075, 0.0, 0) + Vector3.DOWN * (0.1 * pull if not _left else 0.0)
	pose.both(l, r)
	pose.plant(by(-0.34, 0.09, 0.42), by(0.34, 0.09, 0.42))
	pose.lean = 0.42 + 0.05 * pull
	var level := 0.03 + 0.24 * _have / float(FULL)
	milk.visible = _have > 0
	milk.position.y = level
	jet.visible = pull > 0.3
	if jet.visible:
		span(jet, (l if _left else r) + Vector3.DOWN * 0.07, bucket.global_position + Vector3.UP * level)
