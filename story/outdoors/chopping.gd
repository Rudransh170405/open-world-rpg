class_name Chopping
extends Activity
## Splitting wood: each E sets a log on the block, lifts the axe over his head and brings it down.
## The halves fall beside the block. Five logs are worth something to whoever needs them.

const SECS := 2.5
const LOG := 0.36
const BLOCK := 0.5                ## m, the block's top
const AHEAD := 1.12
const EVERY := 5
const PAID := 5

var axe: Node3D
var log_: Node3D
var _k := -1.0
var _hit := false
var _bits: Array = []             ## [node, speed, spin, s]
var _heap := 0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	axe = Node3D.new()
	var shaft := rod(0.018, 0.021, 0.82, Color(0.66, 0.5, 0.3))
	shaft.rotation.x = PI * 0.5
	shaft.position.z = -0.36
	axe.add_child(shaft)
	var head := box(Vector3(0.035, 0.19, 0.1), Color(0.5, 0.51, 0.54), 0.8)
	head.position = Vector3(0, -0.045, -0.72)
	axe.add_child(head)
	put(axe)
	pose.palm = &"in"
	pose.grip = 1.0
	_k = 0.0

func hint() -> String:
	return ("E   another log      %d split" % life.count if life.count > 0 else "E   split a log") + "      W A S D   enough"

func press() -> void:
	if _k < 0.0:
		_k = 0.0
		_hit = false

func _new_log() -> void:
	log_ = put(rod(0.13, 0.13, LOG, Color(0.5, 0.36, 0.22)))

func frame(delta: float) -> void:
	t += delta
	if _k < 0.0 and Input.is_action_pressed("interact") and life.count > 0 and t > 0.6:
		press()
	if _k >= 0.0:
		_k += delta / SECS
	var k := maxf(_k, 0.0) if _k >= 0.0 else 1.0
	var top := by(0, BLOCK, AHEAD)
	# the left hand sets the log up, then goes to the axe
	var bring := smoothstep(0.02, 0.2, k) if _k >= 0.0 else 1.0
	var free := smoothstep(0.24, 0.32, k)
	if _k >= 0.0 and log_ == null and not _hit:
		_new_log()
	if log_ != null and not _hit:
		log_.global_position = by(-0.55, 0.25, 0.5).lerp(top + Vector3.UP * LOG * 0.5, bring) + Vector3.UP * sin(bring * PI) * 0.18
	var up := smoothstep(0.32, 0.6, k)
	var down := smoothstep(0.66, 0.74, k)
	var rest := smoothstep(0.86, 1.0, k)
	# hands and the way the axe points, in his frame (x right, y up, z ahead)
	var ready := [Vector3(0.12, 0.95, 0.38), Vector3(-0.1, 0.35, 0.8)]
	var high := [Vector3(0.05, 1.86, 0.1), Vector3(0.0, 0.55, -0.8)]
	var low := [Vector3(0.0, 0.98, 0.52), Vector3(0.0, -0.18, 1.0)]
	var h: Vector3 = (ready[0] as Vector3).lerp(high[0], up).lerp(low[0], down).lerp(ready[0], rest)
	var a0 := atan2(ready[1].y, ready[1].z)
	var a1 := PI - atan2(high[1].y, -high[1].z)
	var a2 := atan2(low[1].y, low[1].z)
	var a := lerpf(lerpf(lerpf(a0, a1, up), a2, down), a0, rest)   # over his head, not through him
	var d := him.global_basis * Vector3(0, sin(a), -cos(a))
	var at := by(h.x, h.y, h.z)
	axe.global_transform = Transform3D(Basis.looking_at(d, him.global_basis * Vector3(0, cos(a), sin(a))), at)
	var right := at + d * (0.05 + 0.25 * (up - down))
	if k < 0.32 and _k >= 0.0:
		pose.both(log_.global_position + him.global_basis * Vector3(-0.12, 0.05, 0) if log_ != null else at, right)
		pose.want["Left"] = 1.0 - free * 0.5
	else:
		pose.both(at - d * 0.06, right)
	pose.lean = 0.12 - 0.2 * up + 0.62 * down - 0.42 * rest + 0.25 * (1.0 - free) * bring
	if _k >= 0.725 and not _hit:
		_hit = true
		_split(top)
	if _k >= 1.0:
		_k = -1.0
	_fly(delta)

func _split(top: Vector3) -> void:
	sound(&"chop", top, 0.0, 0.1)
	life.count += 1
	life._sweat(1.5)
	var side := him.global_basis.x
	if log_ != null:
		props.erase(log_)
		log_.queue_free()
		log_ = null
	for s: float in [-1.0, 1.0]:
		var half := put(rod(0.13, 0.13, LOG, Color(0.62, 0.46, 0.28)))
		half.global_transform = Transform3D(him.global_basis * Basis.from_scale(Vector3(0.52, 1, 1)), top + side * s * 0.07 + Vector3.UP * LOG * 0.5)
		_bits.append([half, side * s * randf_range(1.0, 1.5) + Vector3.UP * randf_range(1.0, 1.7), -s * randf_range(5.0, 8.0), 0.0])
	if life.count == 3:
		life.tell(&"wood")
	if life.count % EVERY == 0:
		if life.may_earn():
			life.story.profile.pay(PAID)
			note("Five logs   +$%d" % PAID)
		else:
			note("The wood shed is full for today")

func _fly(delta: float) -> void:
	for b: Array in _bits:
		var n: Node3D = b[0]
		b[3] += delta
		if b[1] == Vector3.ZERO:
			continue
		b[1] += Vector3.DOWN * 9.8 * delta
		n.global_position += b[1] * delta
		n.global_basis = Basis(him.global_basis.z, b[2] * delta) * n.global_basis
		if n.global_position.y < him.global_position.y + 0.1 and b[1].y < 0.0:
			n.global_position.y = him.global_position.y + 0.08
			n.global_basis = him.global_basis * Basis(Vector3.UP, randf_range(-0.8, 0.8)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.52, 1, 1))
			b[1] = Vector3.ZERO
	while _bits.size() > 12:   # somebody clears the oldest away
		var old: Array = _bits.pop_front()
		props.erase(old[0])
		old[0].queue_free()
