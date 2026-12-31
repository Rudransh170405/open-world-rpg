class_name Haying
extends Activity
## With the fork: into the heap, over the fence. The animals in the pen come for it.

const SECS := 2.3

var fork: Node3D
var _load: Node3D
var _k := -1.0
var _thrown := false
var _fly: Array = []              ## [node, from, to, 0..1]

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	fork = Node3D.new()
	var shaft := rod(0.017, 0.017, 1.45, Color(0.64, 0.48, 0.3))
	shaft.rotation.x = PI * 0.5
	shaft.position.z = -0.35
	fork.add_child(shaft)
	var bar := box(Vector3(0.22, 0.02, 0.02), Color(0.35, 0.35, 0.37), 0.8)
	bar.position.z = -1.08
	fork.add_child(bar)
	for i in 4:
		var tine := box(Vector3(0.012, 0.012, 0.32), Color(0.45, 0.45, 0.47), 0.8)
		tine.position = Vector3(-0.1 + i * 0.066, 0, -1.24)
		fork.add_child(tine)
	put(fork)
	_load = _hay(0.24)
	fork.add_child(_load)
	_load.position = Vector3(0, 0.1, -1.24)
	_load.visible = false
	pose.palm = &"down"
	pose.grip = 1.0
	_k = 0.0

static func _hay(r: float) -> Node3D:
	var n := Node3D.new()
	for i in 26:   # wisps, more flat than upright
		var a := i * 2.399963
		var s := box(Vector3(0.05, 0.022, r * (0.9 + 0.5 * sin(i * 1.7))), Color(0.76, 0.64, 0.36).darkened(0.07 * (i % 5)))
		s.position = Vector3(cos(a), 0.0, sin(a)) * r * 0.5 * sqrt(i / 26.0) + Vector3.UP * r * 0.35 * sin(i * 2.9)
		s.rotation = Vector3(0.35 * sin(i * 4.1), a * 1.7, 0.3 * cos(i * 3.3))
		n.add_child(s)
	var b := ball(r * 0.6, Color(0.66, 0.54, 0.29))
	b.scale.y = 0.6
	n.add_child(b)
	return n

func hint() -> String:
	return "E   another forkful      W A S D   enough"

func press() -> void:
	if _k < 0.0:
		_k = 0.0
		_thrown = false

func frame(delta: float) -> void:
	t += delta
	if _k < 0.0 and Input.is_action_pressed("interact") and life.count > 0 and t > 0.6:
		press()
	if _k >= 0.0:
		_k += delta / SECS
	var k := maxf(_k, 0.0)
	# in his frame: the fork in the heap at his right, up, and forward over the fence
	var dig := smoothstep(0.0, 0.22, k) - smoothstep(0.34, 0.55, k)
	var cast := smoothstep(0.56, 0.72, k) - smoothstep(0.82, 1.0, k)
	var turn := -0.95 * (smoothstep(0.0, 0.16, k) - smoothstep(0.42, 0.6, k))
	var pitch := lerpf(lerpf(0.1, -0.55, dig), 0.95, cast)
	var hold := Vector3(0.05, 1.08 - 0.28 * dig + 0.32 * cast, 0.42 + 0.12 * cast)
	var b := him.global_basis * Basis(Vector3.UP, turn)
	var d := b * Vector3(0, sin(pitch), -cos(pitch))
	var c := him.global_position + b * Vector3(hold.x, hold.y, -hold.z)
	fork.global_transform = Transform3D(Basis.looking_at(d), c)
	pose.both(c + d * 0.28, c - d * 0.3)
	pose.turn = turn * 0.6
	pose.lean = 0.1 + 0.4 * dig - 0.1 * cast
	_load.visible = k > 0.24 and k < 0.68 and _k >= 0.0
	if _k >= 0.68 and not _thrown:
		_thrown = true
		var h := put(_hay(0.26), _load.global_position)
		_fly.append([h, _load.global_position, now.to + Vector3(randf_range(-0.5, 0.5), 0.12, randf_range(-0.8, 0.8)), 0.0])
		sound(&"whoosh", c, -14.0, 0.1)
		life.count += 1
		life._sweat(1.0)
		_call()
	if _k >= 1.0:
		_k = -1.0
	for f: Array in _fly:
		if f[3] < 1.0:
			f[3] = minf(f[3] + delta / 0.85, 1.0)
			f[0].global_position = (f[1] as Vector3).lerp(f[2], f[3]) + Vector3.UP * sin(f[3] * PI) * 1.1
			f[0].rotate_x(delta * 3.0)
	while _fly.size() > 6:
		var old: Array = _fly.pop_front()
		props.erase(old[0])
		old[0].queue_free()

func _call() -> void:
	var i := 0
	for a in outdoors().country.wildlife.herd:
		if is_instance_valid(a) and a.penned and a.spec.tame and a.global_position.distance_to(now.to) < 40.0:
			a.come(now.to + Vector3(1.6 + 0.5 * (i % 2), 0, (i - 1) * 1.5), 16.0)
			i += 1
	if life.count == 2:
		life._soothe(2.0)
		note("They come from every corner of the field" if i > 0 else "There'll be somebody along for it")
