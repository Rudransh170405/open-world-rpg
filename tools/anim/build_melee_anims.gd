extends SceneTree
## Keyframes the martial-arts moves on the avatar (Mixamo skeleton, no bone prefix) into an AnimationLibrary
## "melee" (actors/character/anims/melee_anims.res). The owner's mocap has no strikes or kicks
## usable as game moves, so these are authored here: IK for hands and feet, FK for the spine.
##
## A move is a list of keys [time, pose]. A pose may set, all in model space (+Z forward,
## +X the character's left, +Y up; the loco Idle pose at t=0 is the base):
##   "body":  Vector3 deg (pitch, yaw, roll) on the hips: turns everything (legs are re-solved)
##   "lift":  Vector3 m, hips offset (hops, dips)
##   "hips":  Vector3 deg, extra pelvis turn
##   "abdomen", "torso", "neck", "head": Vector3 deg, each relative to its parent
##            pitch + leans forward, yaw + turns left (brings the right shoulder forward),
##            roll + leans to the character's right. "torso" is shared by Spine1 and Spine2.
##   "hand_r"/"hand_l": Vector3 m target of the wrist (2-bone IK), turned with the body's yaw
##   "elbow_r"/"elbow_l": Vector3 direction the elbow bends toward (pole), turned likewise
##   "foot_r"/"foot_l": Vector3 m target of the ankle (2-bone IK); GUARD plants them in stance
##   "knee_r"/"knee_l": pole for the knee
## A key holds every value from the previous key unless it sets it again; frames between keys
## ease in and out.
##   godot --headless --path . -s tools/anim/build_melee_anims.gd   (after build_mocap_anims.gd)

const MODEL := "res://assets/characters/avatar/avatar.fbx"
const LOCO := "res://actors/character/anims/loco_anims.res"
const OUT := "res://actors/character/anims/melee_anims.res"
const SKEL_PATH := "AvatarRoot/Skeleton3D"
const P := ""
## The key positions below were authored on the 1.7 m mannequin (hips 0.89 m): positions are
## scaled by the body's hips height over this, so the moves fit any Mixamo-proportioned body.
const AUTHORED_HIPS := 0.89
const FPS := 30.0
const ANKLE := 0.075   ## m: ankle joint height with the foot flat

const FL := Vector3(0.14, ANKLE, 0.17)    # stance spots: orthodox, left foot forward
const FR := Vector3(-0.14, ANKLE, -0.16)
# Fighting stance: knees soft, hands at the chin, elbows in.
const GUARD := {
	"lift": Vector3(0, -0.05, 0), "torso": Vector3(10, -8, 0), "head": Vector3(-8, 8, 0),
	"hand_r": Vector3(-0.12, 1.47, 0.2), "elbow_r": Vector3(-0.4, -1, 0.1),
	"hand_l": Vector3(0.12, 1.5, 0.3), "elbow_l": Vector3(0.4, -1, 0.1),
	"foot_l": FL, "foot_r": FR, "knee_l": Vector3(0.2, 0, 1), "knee_r": Vector3(-0.2, 0, 1),
}

## name -> {len, keys}
static func moves() -> Dictionary:
	var g := GUARD
	var back := {"torso": g.torso, "head": g.head, "hips": Vector3.ZERO, "body": Vector3.ZERO,
		"lift": g.lift, "hand_r": g.hand_r, "hand_l": g.hand_l, "elbow_r": g.elbow_r,
		"elbow_l": g.elbow_l, "foot_r": FR, "foot_l": FL, "knee_r": g.knee_r, "knee_l": g.knee_l}
	var m := {}
	# --- punches -------------------------------------------------------------------------
	# Jab: lead (left) hand snaps straight out, shoulder turns in, right hand stays home.
	m["Jab"] = {"len": 0.4, "keys": [
		[0.0, {}],
		[0.07, {"torso": Vector3(10, -16, 0), "hand_l": Vector3(0.1, 1.5, 0.42)}],
		[0.14, {"torso": Vector3(12, -28, 0), "hips": Vector3(0, -6, 0),
			"hand_l": Vector3(0.02, 1.5, 0.72), "elbow_l": Vector3(1, -0.4, 0)}],
		[0.2, {}],
		[0.4, back]]}
	# Cross: rear hand straight down the middle, rear hip and heel turn over.
	m["Cross"] = {"len": 0.46, "keys": [
		[0.0, {}],
		[0.08, {"torso": Vector3(10, -14, 0), "hips": Vector3(0, -6, 0)}],
		[0.17, {"hips": Vector3(0, 22, 0), "torso": Vector3(14, 34, 0), "body": Vector3(4, 8, 0),
			"lift": Vector3(0, -0.07, 0.04), "hand_r": Vector3(0.0, 1.5, 0.76), "elbow_r": Vector3(-1, -0.3, 0),
			"hand_l": Vector3(0.14, 1.46, 0.18), "foot_r": FR + Vector3(0.03, 0.03, 0)}],
		[0.25, {}],
		[0.46, back]]}
	# Lead hook: the elbow comes up level with the fist, the forearm horizontal, and the hips
	# and chest swing it round in an arc from the left side across to the centre line.
	m["Hook"] = {"len": 0.5, "keys": [
		[0.0, {}],
		[0.09, {"torso": Vector3(10, 18, 4), "hips": Vector3(0, 12, 0), "lift": Vector3(0, -0.08, 0),
			"hand_l": Vector3(0.42, 1.44, 0.22), "elbow_l": Vector3(0.3, 0.2, -1)}],
		[0.15, {"torso": Vector3(10, -10, -2), "hips": Vector3(0, -4, 0),
			"hand_l": Vector3(0.36, 1.47, 0.5), "elbow_l": Vector3(1, 0.9, -0.2)}],
		[0.21, {"torso": Vector3(12, -46, -6), "hips": Vector3(0, -22, 0), "body": Vector3(0, -12, 0),
			"hand_l": Vector3(-0.08, 1.48, 0.52), "elbow_l": Vector3(1, 1, 0.1),
			"foot_l": FL + Vector3(0, 0.02, 0)}],
		[0.29, {}],
		[0.5, back]]}
	# Rear uppercut: dip and load the right side, then drive up from the legs, the fist rising
	# close to the body to chin height, elbow under the fist.
	m["Uppercut"] = {"len": 0.6, "keys": [
		[0.0, {}],
		[0.14, {"lift": Vector3(0, -0.15, 0), "torso": Vector3(24, 18, 10), "body": Vector3(6, -6, 0),
			"hand_r": Vector3(-0.2, 1.06, 0.24), "elbow_r": Vector3(-0.6, -1, -0.4)}],
		[0.26, {"lift": Vector3(0, 0.03, 0.03), "torso": Vector3(-12, 34, -8), "body": Vector3(-4, 14, 0),
			"hand_r": Vector3(-0.02, 1.66, 0.42), "elbow_r": Vector3(-0.2, -1, -0.1), "head": Vector3(-16, 10, 0)}],
		[0.36, {}],
		[0.6, back]]}
	# --- kicks (right leg; each with its own chamber, hip turn and foot path) ---------------
	# Front kick (teep): the knee rises straight in front, the hips push through and the sole
	# drives straight forward at the stomach, body leaning back.
	m["FrontKick"] = {"len": 0.62, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-6, 0, 0), "foot_r": Vector3(-0.1, 0.55, 0.12), "knee_r": Vector3(0, 0.4, 1),
			"foot_l": FL + Vector3(0, 0, -0.08)}],
		[0.25, {"body": Vector3(-18, 0, 0), "lift": Vector3(0, -0.02, 0.06), "foot_r": Vector3(-0.08, 1.02, 0.86),
			"knee_r": Vector3(0, 1, 0.2), "hand_r": Vector3(-0.22, 1.3, 0.05)}],
		[0.34, {}],
		[0.46, {"body": Vector3(-6, 0, 0), "lift": g.lift, "foot_r": Vector3(-0.1, 0.5, 0.15),
			"knee_r": Vector3(0, 0.4, 1), "hand_r": g.hand_r}],
		[0.62, back]]}
	# Side kick: the knee pulls up to the chest, the hips turn a full 90° so the side faces the
	# target, and the heel thrusts out in a straight line with the leaning body.
	m["SideKick"] = {"len": 0.7, "keys": [
		[0.0, {}],
		[0.16, {"body": Vector3(0, 70, 0), "foot_r": Vector3(-0.25, 0.65, 0.12), "knee_r": Vector3(0.3, 1, 0.6),
			"foot_l": FL + Vector3(0.04, 0, -0.04), "hand_r": Vector3(-0.25, 1.42, 0.1)}],
		[0.3, {"body": Vector3(0, 92, -36), "lift": Vector3(0, 0.02, 0), "torso": Vector3(0, -12, 0),
			"foot_r": Vector3(-0.04, 1.1, 0.95), "knee_r": Vector3(0, 1, 0)}],
		[0.4, {}],
		[0.54, {"body": Vector3(0, 70, -6), "lift": g.lift, "torso": g.torso,
			"foot_r": Vector3(-0.25, 0.6, 0.12), "knee_r": Vector3(0.3, 1, 0.6)}],
		[0.7, back]]}
	# Roundhouse: pivot on the lead foot, the knee chambers out to the side, then the shin
	# swings round horizontally through the ribs and on past the centre line.
	m["Roundhouse"] = {"len": 0.75, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(0, 30, -6), "foot_r": Vector3(-0.45, 0.72, -0.05), "knee_r": Vector3(-1, 0.6, 0.3),
			"foot_l": FL + Vector3(0.02, 0, -0.04)}],
		[0.25, {"body": Vector3(0, 75, -28), "torso": Vector3(0, -30, 10), "hand_r": Vector3(-0.35, 1.2, -0.15),
			"foot_r": Vector3(-0.45, 1.2, 0.55), "knee_r": Vector3(-0.3, 1, 0.4)}],
		[0.33, {"body": Vector3(0, 100, -30), "foot_r": Vector3(0.05, 1.25, 0.95)}],
		[0.42, {"body": Vector3(0, 112, -26), "foot_r": Vector3(0.45, 1.15, 0.7)}],
		[0.58, {"body": Vector3(0, 40, -6), "torso": g.torso, "hand_r": g.hand_r,
			"foot_r": Vector3(-0.3, 0.55, 0.0), "knee_r": Vector3(-0.6, 0.5, 0.6)}],
		[0.75, back]]}
	# Question-mark kick: chambers like a front kick, then the hip turns over and the shin whips
	# in from above to the side of the head.
	m["QuestionMark"] = {"len": 0.85, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-8, 0, 0), "foot_r": Vector3(-0.1, 0.6, 0.2), "knee_r": Vector3(0, 0.5, 1)}],
		[0.26, {"body": Vector3(-12, 18, 0), "foot_r": Vector3(-0.15, 0.85, 0.45), "knee_r": Vector3(0, 0.6, 1)}],
		[0.38, {"body": Vector3(0, 88, -44), "lift": Vector3(0, 0.04, 0), "torso": Vector3(0, -36, 16),
			"hand_r": Vector3(-0.35, 1.2, -0.15), "foot_r": Vector3(-0.15, 1.72, 0.7), "knee_r": Vector3(-0.3, 1, 0.3)}],
		[0.47, {"body": Vector3(0, 104, -42), "foot_r": Vector3(0.25, 1.62, 0.7)}],
		[0.66, {"body": Vector3(0, 40, -8), "lift": g.lift, "torso": g.torso, "hand_r": g.hand_r,
			"foot_r": Vector3(-0.3, 0.55, 0.0), "knee_r": Vector3(-0.6, 0.5, 0.6)}],
		[0.85, back]]}
	# Spinning back kick: the body spins right with the back to the target, the head looks over
	# the shoulder, the right heel drives straight back into it, then the spin completes.
	m["SpinningBackKick"] = {"len": 0.9, "keys": [
		[0.0, {}],
		[0.16, {"body": Vector3(0, -110, 0), "head": Vector3(-8, -50, 0), "foot_l": FL + Vector3(-0.04, 0, -0.04),
			"foot_r": Vector3(-0.12, 0.5, 0.1), "knee_r": Vector3(0, 0.5, -1)}],
		[0.32, {"body": Vector3(28, -172, 0), "head": Vector3(-30, -60, 0),
			"foot_r": Vector3(0.0, 1.08, 0.95), "knee_r": Vector3(0, -1, 0)}],
		[0.42, {}],
		[0.62, {"body": Vector3(4, -290, 0), "head": g.head, "lift": g.lift,
			"foot_r": Vector3(-0.2, 0.4, -0.05), "knee_r": Vector3(0, 0.4, 1)}],
		[0.9, back.merged({"body": Vector3(0, -360, 0)}, true)]]}
	# Axe kick: the straight leg swings up outside the target to above head height, then chops
	# straight down through the collarbone.
	m["AxeKick"] = {"len": 0.85, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-6, 10, 0), "foot_r": Vector3(-0.4, 0.6, 0.2), "knee_r": Vector3(-0.3, 0.2, 1)}],
		[0.3, {"body": Vector3(-24, 16, -8), "lift": Vector3(0, 0.03, 0), "foot_r": Vector3(-0.3, 1.88, 0.55),
			"knee_r": Vector3(0, 0, 1), "hand_r": Vector3(-0.3, 1.3, 0.1), "head": Vector3(-14, 4, 0)}],
		[0.4, {"body": Vector3(-12, 6, 0), "foot_r": Vector3(-0.06, 1.75, 0.72)}],
		[0.5, {"body": Vector3(14, 0, 0), "lift": Vector3(0, -0.06, 0.04), "foot_r": Vector3(-0.08, 0.85, 0.85),
			"head": Vector3(6, 0, 0)}],
		[0.62, {"body": Vector3(4, 0, 0), "foot_r": Vector3(-0.1, 0.25, 0.55)}],
		[0.85, back]]}
	# --- clinch (close range) -------------------------------------------------------------
	# Rear horizontal elbow: the forearm folds flat and the point of the elbow leads across.
	m["Elbow"] = {"len": 0.5, "keys": [
		[0.0, {}],
		[0.1, {"torso": Vector3(8, -22, 0), "hand_r": Vector3(-0.32, 1.48, 0.05), "elbow_r": Vector3(-1, 0.3, -0.3)}],
		[0.2, {"torso": Vector3(14, 46, -4), "hips": Vector3(0, 18, 0), "body": Vector3(0, 10, 0),
			"hand_r": Vector3(0.18, 1.5, 0.12), "elbow_r": Vector3(-0.2, 0.4, 1)}],
		[0.3, {}],
		[0.5, back]]}
	# Knee: both hands pull the head down while the rear knee drives up into the body.
	m["Knee"] = {"len": 0.55, "keys": [
		[0.0, {}],
		[0.1, {"body": Vector3(-4, 0, 0), "hand_r": Vector3(-0.1, 1.5, 0.42), "hand_l": Vector3(0.1, 1.5, 0.42),
			"elbow_r": Vector3(-1, -0.5, 0), "elbow_l": Vector3(1, -0.5, 0)}],
		[0.22, {"body": Vector3(-16, 0, 0), "lift": Vector3(0, 0.03, 0.04), "hand_r": Vector3(-0.08, 1.25, 0.46),
			"hand_l": Vector3(0.08, 1.25, 0.46), "foot_r": Vector3(-0.1, 0.62, 0.02), "knee_r": Vector3(0, 1, 1)}],
		[0.32, {}],
		[0.55, back]]}
	m["Headbutt"] = {"len": 0.55, "keys": [
		[0.0, {}],
		[0.14, {"body": Vector3(-10, 0, 0), "torso": Vector3(-10, 0, 0), "head": Vector3(-16, 0, 0),
			"hand_r": Vector3(-0.12, 1.5, 0.42), "hand_l": Vector3(0.12, 1.5, 0.42)}],
		[0.24, {"body": Vector3(10, 0, 0), "lift": Vector3(0, -0.06, 0.06), "torso": Vector3(24, 0, 0),
			"head": Vector3(16, 0, 0), "hand_r": Vector3(-0.12, 1.36, 0.5), "hand_l": Vector3(0.12, 1.36, 0.5)}],
		[0.33, {}],
		[0.55, back]]}
	# --- running moves --------------------------------------------------------------------
	m["SupermanPunch"] = {"len": 0.68, "keys": [
		[0.0, {}],
		[0.14, {"lift": Vector3(0, 0.1, 0), "body": Vector3(0, -10, 0), "foot_l": Vector3(0.14, 0.55, -0.45),
			"knee_l": Vector3(0, -0.2, 1), "hand_r": Vector3(-0.3, 1.3, -0.15)}],
		[0.3, {"lift": Vector3(0, 0.2, 0.05), "body": Vector3(12, 22, 0), "torso": Vector3(14, 25, 0),
			"hand_r": Vector3(-0.02, 1.58, 0.8), "elbow_r": Vector3(-1, 0, 0),
			"foot_l": Vector3(0.14, 0.55, -0.55), "foot_r": Vector3(-0.14, 0.25, 0.05)}],
		[0.4, {}],
		[0.68, back]]}
	m["FlyingKnee"] = {"len": 0.75, "keys": [
		[0.0, {}],
		[0.12, {"lift": Vector3(0, -0.1, 0), "body": Vector3(6, 0, 0)}],
		[0.3, {"lift": Vector3(0, 0.38, 0.2), "body": Vector3(-14, 0, 0),
			"foot_r": Vector3(-0.1, 0.95, 0.2), "knee_r": Vector3(0, 0.7, 1),
			"foot_l": Vector3(0.14, 0.45, -0.3), "knee_l": Vector3(0, -0.3, 1),
			"hand_r": Vector3(-0.1, 1.7, 0.5), "hand_l": Vector3(0.1, 1.7, 0.5)}],
		[0.42, {}],
		[0.6, {"lift": Vector3(0, 0.02, 0), "body": Vector3(-4, 0, 0), "foot_r": FR + Vector3(0, 0.1, 0.1),
			"foot_l": FL}],
		[0.75, back]]}
	m["Guard"] = {"len": 0.1, "loop": true, "keys": [[0.0, {}]]}
	return m

# --- pose solver ------------------------------------------------------------------------------

var sk: Skeleton3D
var idle_local := {}     # bone index -> Transform3D
var idle_global := {}    # bone index -> Transform3D
var bi := {}             # short name (no prefix) -> index
var S := 1.0             # body scale vs the authoring mannequin (hips height ratio)

func _init() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	sk = model.get_node(SKEL_PATH)
	var loco: AnimationLibrary = load(LOCO)
	_sample_idle(loco.get_animation("Idle"))
	S = sk.get_bone_global_rest(sk.find_bone(P + "Hips")).origin.y / AUTHORED_HIPS
	print("body scale vs mannequin: %.3f" % S)
	var lib := AnimationLibrary.new()
	var specs := moves()
	for name: String in specs:
		var spec: Dictionary = specs[name]
		lib.add_animation(StringName(name), _build(spec))
		_report(name, spec)
	model.free()
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("melee anims: %d clips -> %s %s" % [specs.size(), OUT, error_string(err)])
	quit(0 if err == OK else 1)

func _sample_idle(idle: Animation) -> void:
	for i in sk.get_bone_count():
		bi[sk.get_bone_name(i).trim_prefix(P)] = i
		idle_local[i] = sk.get_bone_rest(i)
	for t in idle.get_track_count():
		var bone := str(idle.track_get_path(t)).get_slice(":", 1)
		var i := sk.find_bone(bone)
		if i < 0:
			continue
		var x: Transform3D = idle_local[i]
		match idle.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				x.origin = idle.position_track_interpolate(t, 0.0)
			Animation.TYPE_ROTATION_3D:
				x.basis = Basis(idle.rotation_track_interpolate(t, 0.0))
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
			cur[key] = p[key]
		out.append([k[0], cur.duplicate()])
	return out

static func _lerp_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in a:
		out[key] = a[key].lerp(b[key], t) if b.has(key) else a[key]
	for key: String in b:
		if not a.has(key):
			out[key] = b[key]
	return out

func pose_at(keys: Array, t: float) -> Dictionary:
	return _scaled(_pose_at(keys, t))

## Positions (hand/foot targets, hips lift) scaled to this body; angles and poles unchanged.
func _scaled(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for k: String in p:
		if k.begins_with("hand_") or k.begins_with("foot_") or k == "lift":
			out[k] = (p[k] as Vector3) * S
	return out

func _pose_at(keys: Array, t: float) -> Dictionary:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var f := _ease((t - keys[i - 1][0]) / maxf(keys[i][0] - keys[i - 1][0], 0.0001))
			return _lerp_pose(keys[i - 1][1], keys[i][1], f)
	return keys[keys.size() - 1][1]

static func _rot(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))

## Local transforms of every bone for one pose.
func solve(pose: Dictionary) -> Dictionary:
	var local := {}
	var glob := {}
	var yaw: float = (pose.get("body", Vector3.ZERO) as Vector3).y
	var yb := _rot(Vector3(0, yaw, 0))
	var fk := {"Spine": ["abdomen", 1.0], "Spine1": ["torso", 0.5], "Spine2": ["torso", 0.5],
		"Neck": ["neck", 1.0], "Head": ["head", 1.0]}
	var hips_o: Vector3 = (idle_global[bi["Hips"]] as Transform3D).origin
	for i in sk.get_bone_count():
		var name := sk.get_bone_name(i).trim_prefix(P)
		var p := sk.get_bone_parent(i)
		var l: Transform3D = idle_local[i]
		if name == "Hips":
			var d := _rot(pose.get("body", Vector3.ZERO)) * _rot(pose.get("hips", Vector3.ZERO))
			l.basis = d * l.basis
			l.origin += pose.get("lift", Vector3.ZERO) as Vector3
		elif fk.has(name) and pose.has(fk[name][0]):
			var gpi: Basis = (idle_global[p] as Transform3D).basis
			var d := Basis().slerp(_rot(pose[fk[name][0]]), fk[name][1])
			l.basis = gpi.inverse() * d * gpi * l.basis
		local[i] = l
		glob[i] = (glob[p] as Transform3D) * l if p >= 0 else l
		# IK chains are solved when their root bone is reached so children inherit them.
		if name == "RightArm" or name == "LeftArm":
			var s := "r" if name.begins_with("Right") else "l"
			var side := "Right" if s == "r" else "Left"
			if pose.has("hand_" + s):
				# Hand targets turn with the body's yaw and ride its lift.
				var hand: Vector3 = hips_o + yb * ((pose["hand_" + s] as Vector3) - hips_o) + (pose.get("lift", Vector3.ZERO) as Vector3)
				_ik(local, glob, i, bi[side + "ForeArm"], bi[side + "Hand"], hand,
						yb * (pose.get("elbow_" + s, Vector3(0, -1, 0)) as Vector3), p, Vector3(0, 0, -1))
		elif name in ["RightForeArm", "LeftForeArm", "RightLeg", "LeftLeg"]:
			if local.has(-1000 - i):
				local[i] = local[-1000 - i]
				glob[i] = (glob[p] as Transform3D) * (local[i] as Transform3D)
		elif name == "RightUpLeg" or name == "LeftUpLeg":
			var s2 := "r" if name.begins_with("Right") else "l"
			var side2 := "Right" if s2 == "r" else "Left"
			var foot: int = bi[side2 + "Foot"]
			var target: Vector3 = pose.get("foot_" + s2, (idle_global[foot] as Transform3D).origin)
			_ik(local, glob, i, bi[side2 + "Leg"], foot, target,
					pose.get("knee_" + s2, yb * Vector3(0, 0.2, 1)), p, Vector3(0, 0, 1))
		elif name == "RightFoot" or name == "LeftFoot":
			# a planted foot lies flat, turned with the body; a kicking foot follows the shin
			var s3 := "r" if name.begins_with("Right") else "l"
			var planted: bool = not pose.has("foot_" + s3) or (pose["foot_" + s3] as Vector3).y < ANKLE * S + 0.04
			if planted:
				var want := yb * sk.get_bone_global_rest(i).basis   # rest: flat, toes forward
				l.basis = (glob[p] as Transform3D).basis.inverse() * want
				local[i] = l
				glob[i] = (glob[p] as Transform3D) * l
	return {"local": local, "global": glob}

## Two-bone IK in model space. Writes the upper bone's local and global now, and stashes the
## lower bone's local under key -1000-lower.
func _ik(local: Dictionary, glob: Dictionary, upper: int, lower: int, end: int, target: Vector3,
		pole: Vector3, parent: int, idle_pole: Vector3) -> void:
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
	var gu_new := _aim(s_i, m_i, s_i + idle_pole, s, m, s + pl) * (idle_global[upper] as Transform3D).basis
	var gp: Transform3D = glob[parent]
	var lu: Transform3D = local[upper]
	lu.basis = gp.basis.inverse() * gu_new
	local[upper] = lu
	glob[upper] = gp * lu
	var gl_new := _aim(m_i, e_i, m_i + idle_pole, m, e, m + pl) * (idle_global[lower] as Transform3D).basis
	var ll: Transform3D = idle_local[lower]
	ll.basis = (glob[upper] as Transform3D).basis.inverse() * gl_new
	local[-1000 - lower] = ll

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

const TRACK_BONES := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
		"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm",
		"RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg",
		"RightFoot", "RightToeBase"]

func _build(spec: Dictionary) -> Animation:
	var keys := resolve_keys(spec)
	var a := Animation.new()
	a.length = spec.len
	if spec.get("loop", false):
		a.loop_mode = Animation.LOOP_LINEAR
	var rot := {}
	for b: String in TRACK_BONES:
		rot[b] = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rot[b], NodePath("%s:%s%s" % [SKEL_PATH, P, b]))
	var hips_pos := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hips_pos, NodePath("%s:%sHips" % [SKEL_PATH, P]))
	var n := int(ceil(spec.len * FPS))
	for f in n + 1:
		var t := minf(f / FPS, spec.len)
		var sol := solve(pose_at(keys, t))
		for b: String in TRACK_BONES:
			var x: Transform3D = sol.local[bi[b]]
			a.rotation_track_insert_key(rot[b], t, x.basis.get_rotation_quaternion())
		a.position_track_insert_key(hips_pos, t, (sol.local[bi["Hips"]] as Transform3D).origin)
	return a

## Prints where the striking parts are at each key, to check heights and reach.
func _report(name: String, spec: Dictionary) -> void:
	var keys := resolve_keys(spec)
	var s := name + ":"
	var low := INF
	for k: Array in keys:
		var g: Dictionary = solve(_scaled(k[1])).global
		var fr: Vector3 = (g[bi["RightFoot"]] as Transform3D).origin
		var fl: Vector3 = (g[bi["LeftFoot"]] as Transform3D).origin
		low = minf(low, minf((g[bi["RightToeBase"]] as Transform3D).origin.y, (g[bi["LeftToeBase"]] as Transform3D).origin.y))
		low = minf(low, minf(fr.y, fl.y))
		s += "\n   t=%.2f handR %s handL %s footR %s footL %s head %s" % [k[0],
				_v((g[bi["RightHand"]] as Transform3D).origin), _v((g[bi["LeftHand"]] as Transform3D).origin),
				_v(fr), _v(fl), _v((g[bi["Head"]] as Transform3D).origin)]
	print(s, "\n   lowest foot joint %.3f" % low)

static func _v(v: Vector3) -> String:
	return "(%.2f %.2f %.2f)" % [v.x, v.y, v.z]
