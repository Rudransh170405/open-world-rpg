extends SceneTree
## Keyframes the martial-arts moves on the Quaternius rig into an AnimationLibrary "melee"
## (actors/character/anims/melee_anims.tres). The pack has no kick, knee or elbow clips.
##
## A move is a list of keys [time, pose]. A pose may set, all in model space (+Z forward,
## +X the character's left, +Y up; the Idle pose at t=0 is the base):
##   "body":  Vector3 deg (pitch, yaw, roll) on Body_2 (everything: legs and spine)
##   "lift":  Vector3 m, Body_2 offset (hops, dips)
##   "hips", "abdomen", "torso", "neck", "head": Vector3 deg, each relative to its parent
##            pitch + leans forward, yaw + turns left (brings the right shoulder forward),
##            roll + leans to the character's right
##   "hand_r"/"hand_l": Vector3 m target of the wrist, solved with 2-bone IK
##   "elbow_r"/"elbow_l": Vector3 direction the elbow bends toward (pole)
##   "foot_r"/"foot_l": Vector3 m target of the ankle (2-bone IK), else the foot stays planted
##   "knee_r"/"knee_l": pole for the knee
## A key holds every value from the previous key unless it sets it again; frames between keys
## ease in and out. Run after build_character_tree.gd is unaffected (it only reads the clips):
##   godot --headless --path . -s tools/anim/build_melee_anims.gd

const MODEL := "res://assets/characters/quaternius/casual_male.gltf"
const OUT := "res://actors/character/anims/melee_anims.tres"
const SKEL_PATH := "CharacterArmature/Skeleton3D"
const FPS := 30.0

# Guard: hands up in front of the chin, elbows down and in, slight crouch forward.
const GUARD := {
	"torso": Vector3(8, 0, 0), "head": Vector3(-6, 0, 0),
	"hand_r": Vector3(-0.13, 0.98, 0.2), "elbow_r": Vector3(-0.4, -1, 0.1),
	"hand_l": Vector3(0.12, 1.0, 0.24), "elbow_l": Vector3(0.4, -1, 0.1),
}

## name -> {len, keys}
static func moves() -> Dictionary:
	var m := {}
	# --- punches (left jab, right cross, left hook, right uppercut) ---
	m["Jab"] = {"len": 0.42, "keys": [
		[0.0, {}],
		[0.08, {"torso": Vector3(8, -12, 0)}],
		[0.16, {"torso": Vector3(10, -22, 0), "hand_l": Vector3(0.05, 1.02, 0.55), "elbow_l": Vector3(1, -0.5, 0)}],
		[0.24, {}],
		[0.42, {"torso": Vector3(8, 0, 0), "hand_l": GUARD.hand_l, "elbow_l": GUARD.elbow_l}]]}
	m["Cross"] = {"len": 0.46, "keys": [
		[0.0, {}],
		[0.08, {"torso": Vector3(8, -10, 0), "hips": Vector3(0, -8, 0)}],
		[0.18, {"hips": Vector3(0, 18, 0), "torso": Vector3(14, 30, 0), "body": Vector3(4, 10, 0),
			"hand_r": Vector3(-0.02, 1.02, 0.58), "elbow_r": Vector3(-1, -0.4, 0)}],
		[0.27, {}],
		[0.46, {"hips": Vector3.ZERO, "torso": Vector3(8, 0, 0), "body": Vector3.ZERO,
			"hand_r": GUARD.hand_r, "elbow_r": GUARD.elbow_r}]]}
	m["Hook"] = {"len": 0.52, "keys": [
		[0.0, {}],
		[0.1, {"torso": Vector3(8, 20, 4), "hips": Vector3(0, 10, 0), "hand_l": Vector3(0.34, 0.98, 0.2), "elbow_l": Vector3(0, 0.2, -1)}],
		[0.2, {"torso": Vector3(10, -40, -4), "hips": Vector3(0, -15, 0), "body": Vector3(0, -10, 0),
			"hand_l": Vector3(-0.08, 1.0, 0.42), "elbow_l": Vector3(1, 0.5, 0)}],
		[0.3, {}],
		[0.52, {"torso": Vector3(8, 0, 0), "hips": Vector3.ZERO, "body": Vector3.ZERO,
			"hand_l": GUARD.hand_l, "elbow_l": GUARD.elbow_l}]]}
	m["Uppercut"] = {"len": 0.62, "keys": [
		[0.0, {}],
		[0.14, {"lift": Vector3(0, -0.07, 0), "torso": Vector3(20, 15, 8), "body": Vector3(6, 0, 0),
			"hand_r": Vector3(-0.16, 0.7, 0.22), "elbow_r": Vector3(-1, -0.3, 0)}],
		[0.26, {"lift": Vector3(0, 0.06, 0), "torso": Vector3(-14, 30, -6), "body": Vector3(-6, 12, 0),
			"hand_r": Vector3(-0.03, 1.22, 0.4), "elbow_r": Vector3(-0.3, -1, 0.3), "head": Vector3(-14, 0, 0)}],
		[0.36, {}],
		[0.62, {"lift": Vector3.ZERO, "torso": Vector3(8, 0, 0), "body": Vector3.ZERO, "head": Vector3(-6, 0, 0),
			"hand_r": GUARD.hand_r, "elbow_r": GUARD.elbow_r}]]}
	# --- kicks (right leg) ---
	m["FrontKick"] = {"len": 0.62, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-6, 0, 0), "foot_r": Vector3(-0.12, 0.3, 0.22), "knee_r": Vector3(0, 0.3, 1)}],
		[0.25, {"body": Vector3(-20, 0, 0), "lift": Vector3(0, 0.04, 0), "foot_r": Vector3(-0.1, 0.72, 0.6), "knee_r": Vector3(0, 1, 0.3)}],
		[0.34, {}],
		[0.46, {"body": Vector3(-6, 0, 0), "lift": Vector3.ZERO, "foot_r": Vector3(-0.12, 0.3, 0.2)}],
		[0.62, {"body": Vector3.ZERO, "foot_r": null}]]}
	m["Roundhouse"] = {"len": 0.75, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(0, 35, -8), "foot_r": Vector3(-0.3, 0.35, 0.0), "knee_r": Vector3(-1, 0.4, 0.2)}],
		[0.28, {"body": Vector3(0, 80, -26), "torso": Vector3(0, -30, 10), "hand_r": Vector3(-0.3, 0.7, -0.1),
			"foot_r": Vector3(-0.15, 0.82, 0.55), "knee_r": Vector3(0, 1, 0)}],
		[0.38, {"body": Vector3(0, 95, -26), "foot_r": Vector3(0.12, 0.8, 0.55)}],
		[0.56, {"body": Vector3(0, 40, -6), "torso": Vector3(8, 0, 0), "hand_r": GUARD.hand_r,
			"foot_r": Vector3(-0.25, 0.3, 0.1), "knee_r": Vector3(0, 0.3, 1)}],
		[0.75, {"body": Vector3.ZERO, "foot_r": null}]]}
	# Question-mark kick: chambers like a low front kick, then the hip turns over and the
	# shin whips in high to the head.
	m["QuestionMark"] = {"len": 0.85, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-8, 0, 0), "foot_r": Vector3(-0.12, 0.34, 0.3), "knee_r": Vector3(0, 0.5, 1)}],
		[0.26, {"body": Vector3(-10, 20, 0), "foot_r": Vector3(-0.15, 0.45, 0.45), "knee_r": Vector3(0, 0.6, 1)}],
		[0.38, {"body": Vector3(0, 85, -42), "lift": Vector3(0, 0.14, 0), "torso": Vector3(0, -35, 16),
			"hand_r": Vector3(-0.3, 0.7, -0.1), "foot_r": Vector3(-0.05, 1.2, 0.45), "knee_r": Vector3(0, 1, 0)}],
		[0.48, {"body": Vector3(0, 100, -42), "foot_r": Vector3(0.15, 1.15, 0.45)}],
		[0.66, {"body": Vector3(0, 40, -8), "lift": Vector3.ZERO, "torso": Vector3(8, 0, 0), "hand_r": GUARD.hand_r,
			"foot_r": Vector3(-0.25, 0.3, 0.1), "knee_r": Vector3(0, 0.3, 1)}],
		[0.85, {"body": Vector3.ZERO, "foot_r": null}]]}
	# --- clinch (close range) ---
	m["Elbow"] = {"len": 0.5, "keys": [
		[0.0, {}],
		[0.1, {"torso": Vector3(8, -18, 0), "hand_r": Vector3(-0.3, 1.0, 0.0), "elbow_r": Vector3(-1, 0, 0)}],
		[0.2, {"torso": Vector3(14, 40, -4), "hips": Vector3(0, 15, 0), "body": Vector3(0, 10, 0),
			"hand_r": Vector3(0.12, 1.04, 0.08), "elbow_r": Vector3(0, 0.1, 1)}],
		[0.3, {}],
		[0.5, {"torso": Vector3(8, 0, 0), "hips": Vector3.ZERO, "body": Vector3.ZERO, "hand_r": GUARD.hand_r, "elbow_r": GUARD.elbow_r}]]}
	m["Knee"] = {"len": 0.55, "keys": [
		[0.0, {}],
		[0.1, {"body": Vector3(-4, 0, 0), "hand_r": Vector3(-0.1, 1.05, 0.4), "hand_l": Vector3(0.1, 1.05, 0.4),
			"elbow_r": Vector3(-1, -0.5, 0), "elbow_l": Vector3(1, -0.5, 0)}],
		[0.22, {"body": Vector3(-14, 0, 0), "lift": Vector3(0, 0.04, 0), "hand_r": Vector3(-0.08, 0.85, 0.42),
			"hand_l": Vector3(0.08, 0.85, 0.42), "foot_r": Vector3(-0.12, 0.48, 0.05), "knee_r": Vector3(0, 1, 0.6)}],
		[0.32, {}],
		[0.55, {"body": Vector3.ZERO, "lift": Vector3.ZERO, "foot_r": null, "hand_r": GUARD.hand_r,
			"hand_l": GUARD.hand_l, "elbow_r": GUARD.elbow_r, "elbow_l": GUARD.elbow_l}]]}
	m["Headbutt"] = {"len": 0.55, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-10, 0, 0), "torso": Vector3(-10, 0, 0), "head": Vector3(-16, 0, 0),
			"hand_r": Vector3(-0.12, 1.05, 0.42), "hand_l": Vector3(0.12, 1.05, 0.42)}],
		[0.24, {"body": Vector3(12, 0, 0), "lift": Vector3(0, -0.03, 0.02), "torso": Vector3(24, 0, 0), "head": Vector3(14, 0, 0),
			"hand_r": Vector3(-0.12, 0.98, 0.5), "hand_l": Vector3(0.12, 0.98, 0.5)}],
		[0.33, {}],
		[0.55, {"body": Vector3.ZERO, "lift": Vector3.ZERO, "torso": Vector3(8, 0, 0), "head": Vector3(-6, 0, 0),
			"hand_r": GUARD.hand_r, "hand_l": GUARD.hand_l}]]}
	# --- running moves ---
	m["SupermanPunch"] = {"len": 0.68, "keys": [
		[0.0, {}],
		[0.14, {"lift": Vector3(0, 0.08, 0), "body": Vector3(0, -10, 0), "foot_l": Vector3(0.14, 0.32, -0.25),
			"knee_l": Vector3(0, -0.2, 1), "hand_r": Vector3(-0.25, 0.9, -0.12)}],
		[0.3, {"lift": Vector3(0, 0.16, 0.0), "body": Vector3(10, 22, 0), "torso": Vector3(14, 25, 0),
			"hand_r": Vector3(-0.02, 1.08, 0.6), "elbow_r": Vector3(-1, 0, 0),
			"foot_l": Vector3(0.14, 0.32, -0.3), "foot_r": Vector3(-0.14, 0.12, 0.05)}],
		[0.4, {}],
		[0.68, {"lift": Vector3.ZERO, "body": Vector3.ZERO, "torso": Vector3(8, 0, 0), "hand_r": GUARD.hand_r,
			"elbow_r": GUARD.elbow_r, "foot_l": null, "foot_r": null}]]}
	m["FlyingKnee"] = {"len": 0.75, "keys": [
		[0.0, {}],
		[0.12, {"lift": Vector3(0, -0.05, 0), "body": Vector3(6, 0, 0)}],
		[0.3, {"lift": Vector3(0, 0.3, 0.15), "body": Vector3(-12, 0, 0),
			"foot_r": Vector3(-0.12, 0.62, 0.15), "knee_r": Vector3(0, 0.7, 1),
			"foot_l": Vector3(0.14, 0.2, -0.2), "knee_l": Vector3(0, -0.3, 1),
			"hand_r": Vector3(-0.1, 1.18, 0.42), "hand_l": Vector3(0.1, 1.18, 0.42)}],
		[0.42, {}],
		[0.6, {"lift": Vector3(0, 0.05, 0), "body": Vector3(-4, 0, 0), "foot_r": Vector3(-0.15, 0.12, 0.1), "foot_l": Vector3(0.15, 0.08, 0)}],
		[0.75, {"lift": Vector3.ZERO, "body": Vector3.ZERO, "foot_r": null, "foot_l": null,
			"hand_r": GUARD.hand_r, "hand_l": GUARD.hand_l}]]}
	m["Guard"] = {"len": 0.1, "loop": true, "keys": [[0.0, {}]]}
	return m

# --- pose solver ------------------------------------------------------------------------------

var sk: Skeleton3D
var idle_local := {}     # bone index -> Transform3D
var idle_global := {}    # bone index -> Transform3D
var bi := {}             # name -> index

func _init() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	root.add_child(model)
	sk = model.get_node(SKEL_PATH)
	var ap: AnimationPlayer = model.get_node("AnimationPlayer")
	_sample_idle(ap.get_animation("Idle"))
	var lib := AnimationLibrary.new()
	var specs := moves()
	for name: String in specs:
		var spec: Dictionary = specs[name]
		var anim := _build(spec)
		lib.add_animation(StringName(name), anim)
		_report(name, spec)
	model.free()
	var err := ResourceSaver.save(lib, OUT)
	print("melee anims: %d clips -> %s %s" % [specs.size(), OUT, error_string(err)])
	quit(0 if err == OK else 1)

func _sample_idle(idle: Animation) -> void:
	for i in sk.get_bone_count():
		bi[sk.get_bone_name(i)] = i
		idle_local[i] = sk.get_bone_rest(i)
	for t in idle.get_track_count():
		var bone := str(idle.track_get_path(t)).get_slice(":", 1)
		if not bi.has(bone):
			continue
		var i: int = bi[bone]
		var x: Transform3D = idle_local[i]
		match idle.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				x.origin = idle.position_track_interpolate(t, 0.0)
			Animation.TYPE_ROTATION_3D:
				x.basis = Basis(idle.rotation_track_interpolate(t, 0.0)).scaled(x.basis.get_scale())
		idle_local[i] = x
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		idle_global[i] = (idle_global[p] as Transform3D) * (idle_local[i] as Transform3D) if p >= 0 else idle_local[i]

static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

## The resolved pose (every value carried forward) at each key, GUARD as the start.
static func resolve_keys(spec: Dictionary) -> Array:
	var out := []
	var cur := GUARD.duplicate()
	for k: Array in spec.keys:
		var p: Dictionary = k[1]
		for key: String in p:
			if p[key] == null:
				cur.erase(key)
			else:
				cur[key] = p[key]
		out.append([k[0], cur.duplicate()])
	return out

static func _lerp_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in a:
		out[key] = a[key].lerp(b[key], t) if b.has(key) else a[key]
	for key: String in b:
		if not a.has(key):
			out[key] = b[key]   # appears: snap in (only used for targets that start where they are)
	# A target that exists on one side only blends to/from the limb's planted spot
	return out

func pose_at(keys: Array, t: float) -> Dictionary:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var a: Dictionary = keys[i - 1][1]
			var b: Dictionary = keys[i][1]
			var f := _ease((t - keys[i - 1][0]) / maxf(keys[i][0] - keys[i - 1][0], 0.0001))
			var aa := _with_planted(a, b)
			var bb := _with_planted(b, a)
			return _lerp_pose(aa, bb, f)
	return keys[keys.size() - 1][1]

## Gives a foot target that only one side has its planted (idle) spot, so it eases on and off.
func _with_planted(p: Dictionary, other: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for side in ["r", "l"]:
		var key: String = "foot_" + side
		if other.has(key) and not p.has(key):
			out[key] = idle_global[bi["Foot." + side.to_upper()]].origin
	return out

static func _rot(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))

## Local transforms of every bone for one pose.
func solve(pose: Dictionary) -> Dictionary:
	var local := {}
	var glob := {}
	var fk_names := {"Body_2": "body", "Hips": "hips", "Abdomen": "abdomen", "Torso": "torso", "Neck": "neck", "Head": "head"}
	for i in sk.get_bone_count():
		var name := sk.get_bone_name(i)
		var p := sk.get_bone_parent(i)
		var l: Transform3D = idle_local[i]
		if fk_names.has(name) and pose.has(fk_names[name]):
			var gp: Basis = (idle_global[p] as Transform3D).basis if p >= 0 else Basis()
			var d := _rot(pose[fk_names[name]])
			l.basis = gp.inverse() * d * gp * l.basis
		if name == "Body_2" and pose.has("lift"):
			var gp0: Basis = (idle_global[p] as Transform3D).basis
			l.origin += gp0.inverse() * (pose["lift"] as Vector3)
		local[i] = l
		glob[i] = (glob[p] as Transform3D) * l if p >= 0 else l
		# IK chains are solved when their root bone is reached so children inherit them.
		if name == "UpperArm.R" or name == "UpperArm.L":
			var s := name.right(1).to_lower()
			if pose.has("hand_" + s):
				# Hand targets turn with the body's yaw (and ride its lift) so guards follow spins.
				var yb := _rot(Vector3(0, (pose.get("body", Vector3.ZERO) as Vector3).y, 0))
				var b2: Vector3 = (idle_global[bi["Body_2"]] as Transform3D).origin
				var hand: Vector3 = b2 + yb * ((pose["hand_" + s] as Vector3) - b2) + (pose.get("lift", Vector3.ZERO) as Vector3)
				_ik(local, glob, i, bi["LowerArm." + s.to_upper()], bi["Fist." + s.to_upper()],
						hand, yb * (pose.get("elbow_" + s, Vector3(0, -1, 0)) as Vector3), p)
		elif name == "LowerArm.R" or name == "LowerArm.L":
			local[i] = local.get(-1000 - i, l)
			glob[i] = (glob[p] as Transform3D) * (local[i] as Transform3D)
		elif name == "UpperLeg.R" or name == "UpperLeg.L":
			var s2 := name.right(1).to_lower()
			var foot: int = bi["Foot." + s2.to_upper()]
			var target: Vector3 = pose.get("foot_" + s2, (idle_global[foot] as Transform3D).origin)
			_ik(local, glob, i, bi["LowerLeg." + s2.to_upper()], foot, target,
					pose.get("knee_" + s2, _rot(Vector3(0, (pose.get("body", Vector3.ZERO) as Vector3).y, 0)) * Vector3(0, 0.2, 1)), p)
		elif name == "LowerLeg.R" or name == "LowerLeg.L":
			local[i] = local.get(-1000 - i, l)
			glob[i] = (glob[p] as Transform3D) * (local[i] as Transform3D)
	# Feet hang off the root (baked IK targets): put each at the end of its shin. A planted foot
	# keeps its idle orientation turned by the body's yaw; a kicking foot follows the shin.
	for s3 in ["R", "L"]:
		var f: int = bi["Foot." + s3]
		var lower: int = bi["LowerLeg." + s3]
		var g: Transform3D = idle_global[f]
		var end: Vector3 = glob[-2000 - lower] if glob.has(-2000 - lower) else g.origin
		if pose.has("foot_" + s3.to_lower()):
			var off: Basis = (idle_global[lower] as Transform3D).basis.inverse() * g.basis
			g.basis = (glob[lower] as Transform3D).basis * off
		else:
			var yaw: float = (pose.get("body", Vector3.ZERO) as Vector3).y
			g.basis = _rot(Vector3(0, yaw, 0)) * g.basis
		g.origin = end
		var root_g: Transform3D = glob[sk.get_bone_parent(f)]
		local[f] = root_g.affine_inverse() * g
		glob[f] = g
	return {"local": local, "global": glob}

## Two-bone IK in model space. Writes the upper bone's local and global now, and stashes the
## lower bone's local under key -1000-lower and the chain end under glob key -2000-lower.
func _ik(local: Dictionary, glob: Dictionary, upper: int, lower: int, end: int, target: Vector3,
		pole: Vector3, parent: int) -> void:
	var s_i: Vector3 = (idle_global[upper] as Transform3D).origin
	var m_i: Vector3 = (idle_global[lower] as Transform3D).origin
	var e_i: Vector3 = (idle_global[end] as Transform3D).origin
	var l1 := s_i.distance_to(m_i)
	var l2 := m_i.distance_to(e_i)
	var s: Vector3 = (glob[upper] as Transform3D).origin
	var to := target - s
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.005)
	var dir := to.normalized()
	var pl := (pole - dir * pole.dot(dir))
	if pl.length_squared() < 1e-6:
		pl = Vector3(0, 0, 1) - dir * dir.z
	pl = pl.normalized()
	var a := (l1 * l1 + d * d - l2 * l2) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var m := s + dir * a + pl * h
	var e := s + dir * d
	# Rotate the idle upper bone so its segment points s->m, with its bend plane on the pole side.
	var ip := Vector3(0, 0, 1) if upper == bi["UpperLeg.R"] or upper == bi["UpperLeg.L"] else Vector3(0, 0, -1)
	var gu_new := _aim(s_i, m_i, s_i + ip, s, m, s + pl) * (idle_global[upper] as Transform3D).basis
	var gp: Transform3D = glob[parent]
	var lu: Transform3D = local[upper]
	lu.basis = gp.basis.inverse() * gu_new
	local[upper] = lu
	glob[upper] = gp * lu
	var gl_new := _aim(m_i, e_i, m_i + ip, m, e, m + pl) * (idle_global[lower] as Transform3D).basis
	var ll: Transform3D = idle_local[lower]
	ll.basis = (glob[upper] as Transform3D).basis.inverse() * gl_new
	local[-1000 - lower] = ll
	glob[-2000 - lower] = e

## The rotation taking segment a0->b0 (with c0 fixing the roll) onto a1->b1 (with c1).
static func _aim(a0: Vector3, b0: Vector3, c0: Vector3, a1: Vector3, b1: Vector3, c1: Vector3) -> Basis:
	return _frame(a1, b1, c1) * _frame(a0, b0, c0).inverse()

static func _frame(a: Vector3, b: Vector3, c: Vector3) -> Basis:
	var x := (b - a).normalized()
	var n := x.cross(c - a)
	if n.length_squared() < 1e-8:
		n = x.cross(Vector3(0, 0, 1)) if absf(x.z) < 0.9 else x.cross(Vector3(1, 0, 0))
	n = n.normalized()
	return Basis(x, n, x.cross(n)).orthonormalized()

# --- clip output ------------------------------------------------------------------------------

const TRACK_BONES := ["Body_2", "Hips", "Abdomen", "Torso", "Neck", "Head", "Shoulder.L", "UpperArm.L",
		"LowerArm.L", "Fist.L", "Shoulder.R", "UpperArm.R", "LowerArm.R", "Fist.R", "UpperLeg.L",
		"LowerLeg.L", "UpperLeg.R", "LowerLeg.R", "Foot.L", "Foot.R"]

func _build(spec: Dictionary) -> Animation:
	var keys := resolve_keys(spec)
	var a := Animation.new()
	a.length = spec.len
	if spec.get("loop", false):
		a.loop_mode = Animation.LOOP_LINEAR
	var rot := {}
	var pos := {}
	for b: String in TRACK_BONES:
		rot[b] = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rot[b], NodePath("%s:%s" % [SKEL_PATH, b]))
		if b in ["Body_2", "Foot.L", "Foot.R"]:
			pos[b] = a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(pos[b], NodePath("%s:%s" % [SKEL_PATH, b]))
	var n := int(ceil(spec.len * FPS))
	for f in n + 1:
		var t := minf(f / FPS, spec.len)
		var sol := solve(pose_at(keys, t))
		for b: String in TRACK_BONES:
			var x: Transform3D = sol.local[bi[b]]
			a.rotation_track_insert_key(rot[b], t, x.basis.get_rotation_quaternion())
			if pos.has(b):
				a.position_track_insert_key(pos[b], t, x.origin)
	return a

## Prints where the striking parts are at each key, to check heights and reach.
func _report(name: String, spec: Dictionary) -> void:
	var keys := resolve_keys(spec)
	var s := name + ":"
	var low := INF
	for k: Array in keys:
		var g: Dictionary = solve(k[1]).global
		var fr: Vector3 = (g[bi["Foot.R"]] as Transform3D).origin
		var fl: Vector3 = (g[bi["Foot.L"]] as Transform3D).origin
		low = minf(low, minf(fr.y, fl.y))
		s += "\n   t=%.2f handR %s handL %s footR %s kneeR %s elbowR %s head %s" % [k[0],
				_v((g[bi["Fist.R"]] as Transform3D).origin), _v((g[bi["Fist.L"]] as Transform3D).origin), _v(fr),
				_v((g[bi["LowerLeg.R"]] as Transform3D).origin), _v((g[bi["LowerArm.R"]] as Transform3D).origin),
				_v((g[bi["Head"]] as Transform3D).origin)]
	print(s, "\n   lowest foot %.3f" % low)

static func _v(v: Vector3) -> String:
	return "(%.2f %.2f %.2f)" % [v.x, v.y, v.z]
