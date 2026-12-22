class_name Closeness
extends SkeletonModifier3D
## Two people who touch: a kiss, a hug, hand in hand. It works after the animation, from the two
## real bodies, whatever their heights: the lips meet, arms go round the other, hands hold hands.
## pair() puts one on each of them; both ease in and out with `weight`.

enum Kind { NONE, KISS, HUG, HANDS }

## Where the lips are from the head joint, before the model's scale (measured on the meshes):
## the avatar's, and the city people's (they share one head layout).
const LIPS_AVATAR := Vector3(0.0, 0.0, 0.153)
const LIPS_PEOPLE := Vector3(0.0, 0.034, 0.131)
const SPINE: Array[String] = ["Spine", "Spine1", "Spine2", "Neck", "Neck1", "Neck2"]
const EASE_IN := 1.6
const EASE_OUT := 2.4
## How far apart they stand (between the two bodies' middles), m.
const GAP := {Kind.KISS: 0.35, Kind.HUG: 0.27}

var kind := Kind.NONE: set = _set_kind
var other: Closeness
var weight := 0.0
var taller := false
var lips := LIPS_PEOPLE
var right_hand := true          ## holding hands: with which one
var _use := Kind.NONE
var _t := 0.0
var _b := {}

static func pair(a: CharacterPawn, b: CharacterPawn) -> Array[Closeness]:
	var x := on(a)
	var y := on(b)
	x.other = y
	y.other = x
	x.taller = x.mouth_height() >= y.mouth_height()
	y.taller = not x.taller
	return [x, y]

## The one on this body (made when it isn't there yet).
static func on(p: CharacterPawn) -> Closeness:
	var sk := p.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var c := sk.get_node_or_null(^"Closeness") as Closeness
	if c == null:
		c = Closeness.new()
		c.name = "Closeness"
		if sk.get_node_or_null(^"Body") == null:
			c.lips = LIPS_AVATAR
		c.active = false
		sk.add_child(c)
	return c

func _set_kind(k: Kind) -> void:
	kind = k
	if k != Kind.NONE:
		_use = k
		active = true

func _bone(n: String) -> int:
	if not _b.has(n):
		_b[n] = get_skeleton().find_bone(n)
	return _b[n]

func mouth_height() -> float:
	var sk := get_skeleton()
	return (sk.global_basis * (sk.get_bone_global_rest(_bone("Head")).origin + lips)).y

func _process(delta: float) -> void:
	if not active:
		return
	if kind != Kind.NONE and not is_instance_valid(other):
		kind = Kind.NONE
	_t += delta
	weight = move_toward(weight, 0.0 if kind == Kind.NONE else 1.0, delta * (EASE_OUT if kind == Kind.NONE else EASE_IN))
	if weight <= 0.0 and kind == Kind.NONE:
		_use = Kind.NONE
		active = false

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(other) or not other.is_inside_tree():
		return
	var k := weight * weight * (3.0 - 2.0 * weight)
	match _use:
		Kind.KISS: _kiss(sk, k)
		Kind.HUG: _hug(sk, k)
		Kind.HANDS: _hands(sk, k)

# --- the three of them -----------------------------------------------------------------------------

## The point between them, `y` high, in this skeleton's space, and the way to the other.
func _middle(sk: Skeleton3D, y: float) -> Array:
	var a := sk.global_position
	var b := other.get_skeleton().global_position
	var m := (a + b) * 0.5
	m.y = y + (a.y + b.y) * 0.5
	var to := (b - a) * Vector3(1, 0, 1)
	var inv := sk.global_transform.affine_inverse()
	return [inv * m, (inv.basis * to).normalized() if to.length() > 0.01 else Vector3.BACK]

func _kiss(sk: Skeleton3D, k: float) -> void:
	# half of the difference each: she goes up on her toes, he bends his knees and his neck
	var mine := mouth_height()
	var theirs := other.mouth_height()
	var y := lerpf(minf(mine, theirs), maxf(mine, theirs), 0.45)
	var breath := sin(_t * 1.3) * 0.004
	var mid := _middle(sk, y + breath)
	var scale := sk.global_basis.get_scale().y
	var lift := clampf((y - mine) / scale, -0.07, 0.065)
	_stand(sk, lift * k, k, 0.0)
	# faces lean to opposite sides, so the noses pass
	var fwd: Vector3 = mid[1]
	var roll := (0.36 + 0.05 * sin(_t * 0.9)) * (-1.0 if taller else -1.0)
	var pitch := 0.16 if taller else -0.2
	_head_to(sk, mid[0] + fwd * 0.007, fwd, pitch, roll, k)
	_arms(sk, k, false)

func _hug(sk: Skeleton3D, k: float) -> void:
	var mine := mouth_height()
	var theirs := other.mouth_height()
	var scale := sk.global_basis.get_scale().y
	var diff := (theirs - mine) / scale
	_stand(sk, clampf(diff * 0.35, -0.05, 0.05) * k, k, 0.0)
	# cheek to cheek: his head beside hers, both turned in a little
	var y := lerpf(minf(mine, theirs), maxf(mine, theirs), 0.6 if taller else 0.42)
	var mid := _middle(sk, y + sin(_t * 1.1) * 0.004)
	var fwd: Vector3 = mid[1]
	var side := fwd.cross(Vector3.UP)
	_head_to(sk, mid[0] + side * 0.105 + fwd * 0.05, (fwd + side * -0.25).normalized(), 0.22 if taller else 0.05, 0.12, k)
	_arms(sk, k, true)

## Lowers or lifts the body with the feet where they are (heels up when he or she stretches).
func _stand(sk: Skeleton3D, up: float, k: float, back: float) -> void:
	var hips := _bone("Hips")
	var feet := {}
	for s: String in ["Left", "Right"]:
		feet[s] = sk.get_bone_global_pose(_bone(s + "Foot"))
	var p := sk.get_bone_global_pose(hips)
	p.origin += Vector3(0, up, -back)
	_put(sk, hips, p)
	for s: String in ["Left", "Right"]:
		var f: Transform3D = feet[s]
		var toes := maxf(up, 0.0) * 1.15
		_limb(sk, _bone(s + "UpLeg"), _bone(s + "Leg"), _bone(s + "Foot"), f.origin + Vector3(0, toes, toes * 0.35), Vector3(0.12 if s == "Left" else -0.12, 0, 1), 1.0)
		var fb := Basis(Vector3.RIGHT, clampf(toes * 6.5, 0.0, 0.6)) * f.basis
		_turn_to(sk, _bone(s + "Foot"), fb)
		if toes > 0.0:   # the toes stay flat on the ground
			_turn_to(sk, _bone(s + "ToeBase"), sk.get_bone_global_rest(_bone(s + "ToeBase")).basis)

## Bends spine and neck until the lips are at `at`, the face looking along `look`.
func _head_to(sk: Skeleton3D, at: Vector3, look: Vector3, pitch: float, roll: float, k: float) -> void:
	var head := _bone("Head")
	var was := sk.get_bone_global_pose(head).basis.orthonormalized()
	var yaw := atan2(look.x, look.z)
	var want := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch) * sk.get_bone_global_rest(head).basis.orthonormalized()
	var turn := Basis(was.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k))
	var rest := sk.get_bone_global_rest(head)
	var lip_local := rest.basis.inverse() * lips
	var start := sk.get_bone_global_pose(head).origin + turn * lip_local
	var goal := start.lerp(at, k)
	for pass_i in 10:
		for i in range(SPINE.size() - 1, -1, -1):
			var b := _bone(SPINE[i])
			if b < 0:
				continue
			var o := sk.get_bone_global_pose(b).origin
			var now := sk.get_bone_global_pose(head).origin + turn * lip_local
			var u := now - o
			var v := goal - o
			if u.length_squared() < 1e-6 or v.length_squared() < 1e-6 or (now - goal).length() < 0.0008:
				continue
			var q := Quaternion(u.normalized(), v.normalized())
			var share := 0.55 if i < 3 else 0.4
			_turn(sk, b, Quaternion().slerp(q, share))
	_turn_to(sk, head, turn)

## His arms round her waist and back, hers round his neck (a hug: closer, hands on the back).
func _arms(sk: Skeleton3D, k: float, hug: bool) -> void:
	var o := other.get_skeleton()
	var to_me := sk.global_transform.affine_inverse() * o.global_transform
	var s := o.global_basis.get_scale().y / sk.global_basis.get_scale().y
	var spots: Array   # bone, offset in the other's body (x = the other's left, y up, z forward), for my left and right hand
	if taller:
		spots = [["Spine1", Vector3(-0.05, 0.03, -0.12)], ["Spine2" if hug else "Spine", Vector3(0.05, 0.03 if hug else 0.02, -0.125)]]
	elif hug:
		spots = [["Spine2", Vector3(-0.06, 0.13, -0.14)], ["Spine2", Vector3(0.05, 0.0, -0.155)]]
	else:
		spots = [["Neck", Vector3(-0.045, 0.03, -0.09)], ["Neck", Vector3(0.06, -0.015, -0.115)]]
	for i in 2:
		var side: String = ["Left", "Right"][i]
		var sg := 1.0 if i == 0 else -1.0
		var bone := o.find_bone(spots[i][0])
		var bg := o.get_bone_global_pose(bone)   # the spot turns with the back it is on
		var at := to_me * (bg.origin + bg.basis.orthonormalized() * o.get_bone_global_rest(bone).basis.orthonormalized().inverse() * (spots[i][1] as Vector3))
		at.y += sin(_t * 1.1 + i) * 0.006
		var hand := _bone(side + "Hand")
		var over := not taller   # her elbows go up over his shoulders
		var pole := Vector3(sg * 1.0, 0.25 if over else -0.45, 0.1)
		# the palm lies on the other: fingers inward and a little up, the wrist in front of them
		var fwd: Vector3 = (to_me.basis * Vector3.BACK).normalized() * -1.0   # my way to the other's back
		fwd.y = 0.0
		fwd = fwd.normalized()
		var side_v := Vector3.UP.cross(fwd) * sg
		var fingers := (-side_v + Vector3.UP * (0.45 if over else 0.2)).normalized()
		var wrist := at - fingers * 0.09 * s
		var from := sk.get_bone_global_pose(hand).origin
		_limb(sk, _bone(side + "Arm"), _bone(side + "ForeArm"), hand, from.lerp(wrist, k), pole, k)
		_palm(sk, side, fingers, -fwd, k)
		_curl(sk, side, 0.22 * k)

## His right hand and her left (or the other way about) meet between them and swing a little.
func _hands(sk: Skeleton3D, k: float) -> void:
	var side := "Right" if right_hand else "Left"
	var o := other.get_skeleton()
	var hand := _bone(side + "Hand")
	var a := sk.global_transform * sk.get_bone_global_pose(_bone(side + "Arm")).origin
	var b := o.global_transform * o.get_bone_global_pose(o.find_bone(("Right" if other.right_hand else "Left") + "Arm")).origin
	var gap := (a - b) * Vector3(1, 0, 1)
	if gap.length() > 1.05:   # too far apart: they let go
		k *= clampf(1.0 - (gap.length() - 1.05) * 5.0, 0.0, 1.0)
	if k <= 0.0:
		return
	var low := minf(a.y, b.y) - 0.52
	var walk := sk.global_basis * Vector3.BACK
	var mid := (a + b) * 0.5
	var swing := sin(Time.get_ticks_msec() * 0.0042) * 0.05 * clampf(_speed() / 1.2, 0.0, 1.0)
	mid.y = low + absf(swing) * 0.15
	mid += walk.normalized() * (0.04 + swing)
	var inv := sk.global_transform.affine_inverse()
	var to_other := (inv.basis * ((b - a) * Vector3(1, 0, 1))).normalized()
	var at := inv * mid
	var sg := -1.0 if right_hand else 1.0
	var fingers := (Vector3.DOWN + Vector3.BACK * 0.35 + to_other * 0.12).normalized()
	var wrist := at - fingers * 0.075 - to_other * 0.018 + Vector3.BACK * (0.012 if taller else -0.012)
	_limb(sk, _bone(side + "Arm"), _bone(side + "ForeArm"), hand, sk.get_bone_global_pose(hand).origin.lerp(wrist, k), Vector3(sg * 0.45, 0, -1), k)
	_palm(sk, side, fingers, to_other, k)
	_curl(sk, side, 0.85 * k)

func _speed() -> float:
	var n: Node = get_skeleton()
	while n != null and not n is CharacterPawn:
		n = n.get_parent()
	return (n as CharacterPawn).velocity.length() if n != null and not (n as CharacterPawn).pinned else 1.2

# --- bones ---------------------------------------------------------------------------------------

## Sets a bone's pose from skeleton space (its children follow).
func _put(sk: Skeleton3D, b: int, g: Transform3D) -> void:
	var p := sk.get_bone_parent(b)
	var local := (sk.get_bone_global_pose(p).affine_inverse() * g) if p >= 0 else g
	sk.set_bone_pose_position(b, local.origin)
	sk.set_bone_pose_rotation(b, local.basis.get_rotation_quaternion())

func _turn_to(sk: Skeleton3D, b: int, basis_now: Basis) -> void:
	var p := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pg.inverse() * basis_now.orthonormalized()).get_rotation_quaternion())

func _turn(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	_turn_to(sk, b, Basis(q) * sk.get_bone_global_pose(b).basis)

## Two bones that reach for `at`, the joint between them towards `pole`.
func _limb(sk: Skeleton3D, a: int, b: int, c: int, at: Vector3, pole: Vector3, k: float) -> void:
	var o := sk.get_bone_global_pose(a).origin
	var j := sk.get_bone_global_pose(b).origin
	var e := sk.get_bone_global_pose(c).origin
	var la := o.distance_to(j)
	var lb := j.distance_to(e)
	var to := at - o
	var d := clampf(to.length(), absf(la - lb) + 0.01, la + lb - 0.003)
	var dir := to.normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var now_pole := (j - o) - dir * (j - o).dot(dir)
	var want := (pole - dir * pole.dot(dir)).normalized()
	var p := (now_pole.normalized().lerp(want, k) if now_pole.length() > 0.01 else want).normalized()
	var mid := o + dir * x + p * sqrt(maxf(la * la - x * x, 0.0))
	_turn(sk, a, Quaternion((j - o).normalized(), (mid - o).normalized()))
	j = sk.get_bone_global_pose(b).origin
	e = sk.get_bone_global_pose(c).origin
	_turn(sk, b, Quaternion((e - j).normalized(), (o + dir * d - j).normalized()))

## Fingers along `fingers`, the palm looking along `palm` (skeleton space).
func _palm(sk: Skeleton3D, side: String, fingers: Vector3, palm: Vector3, k: float) -> void:
	var hand := _bone(side + "Hand")
	var sg := 1.0 if side == "Left" else -1.0
	var pn := (palm - fingers * palm.dot(fingers)).normalized()
	var out := Vector3(sg, 0, 0)   # at rest: fingers out to the side, palm down
	var was := Basis(out, Vector3.DOWN, out.cross(Vector3.DOWN))
	var want := Basis(fingers, pn, fingers.cross(pn)) * was.inverse() * sk.get_bone_global_rest(hand).basis.orthonormalized()
	var now := sk.get_bone_global_pose(hand).basis.orthonormalized()
	_turn_to(sk, hand, Basis(now.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k)))

## Closes the fingers by `by` rad a joint.
func _curl(sk: Skeleton3D, side: String, by: float) -> void:
	var hand := _bone(side + "Hand")
	var sg := 1.0 if side == "Left" else -1.0
	var rest := sk.get_bone_global_rest(hand).basis.orthonormalized()
	var axis_rest := Vector3(sg, 0, 0).cross(Vector3.DOWN)
	var axis := (sk.get_bone_global_pose(hand).basis.orthonormalized() * (rest.inverse() * axis_rest)).normalized()
	for f: String in ["Index", "Middle", "Ring", "Pinky"]:
		for i in range(1, 4):
			var b := _bone("%sHand%s%d" % [side, f, i])
			_turn(sk, b, Quaternion(axis, by))
