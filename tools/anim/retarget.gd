class_name Retarget
extends RefCounted
## Retargets skeletal animation between humanoid rigs (used by the tools in tools/anim/).
## Every rig is described by a map canonical bone -> rig bone. For each mapped target bone the
## source bone's model-space rotation away from its rest is applied on top of the target's rest,
## after a per-bone rest correction that turns the target's rest bone direction onto the source's
## (so T-pose and A-pose rigs mix). Unmapped target bones keep their rest. Only the hips move:
## the source hips position scaled by the hips-height ratio. Everything is computed in model
## space (the skeleton node's own transform inside the scene is undone, scale included).

const CANON := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LShoulder", "LUpperArm", "LLowerArm", "LHand", "RShoulder", "RUpperArm", "RLowerArm", "RHand",
	"LUpperLeg", "LLowerLeg", "LFoot", "LToes", "RUpperLeg", "RLowerLeg", "RFoot", "RToes"]

## canonical bone -> canonical child whose rest origin gives the bone's direction
const CHILD := {"Hips": "Spine", "Spine": "Chest", "Chest": "UpperChest", "UpperChest": "Neck",
	"Neck": "Head", "LShoulder": "LUpperArm", "LUpperArm": "LLowerArm", "LLowerArm": "LHand",
	"RShoulder": "RUpperArm", "RUpperArm": "RLowerArm", "RLowerArm": "RHand",
	"LUpperLeg": "LLowerLeg", "LLowerLeg": "LFoot", "LFoot": "LToes",
	"RUpperLeg": "RLowerLeg", "RLowerLeg": "RFoot", "RFoot": "RToes"}

static func _lr(spec: Dictionary, l: String, r: String) -> Dictionary:
	## spec: canonical-without-side -> rig name with {S} for the side word
	var out := {}
	for k: String in spec:
		var v: String = spec[k]
		if v.contains("{S}"):
			out["L" + k] = v.replace("{S}", l)
			out["R" + k] = v.replace("{S}", r)
		else:
			out[k] = v
	return out

static func mixamo(prefix := "mixamorig_") -> Dictionary:
	return _lr({"Hips": prefix + "Hips", "Spine": prefix + "Spine", "Chest": prefix + "Spine1",
		"UpperChest": prefix + "Spine2", "Neck": prefix + "Neck", "Head": prefix + "Head",
		"Shoulder": prefix + "{S}Shoulder", "UpperArm": prefix + "{S}Arm",
		"LowerArm": prefix + "{S}ForeArm", "Hand": prefix + "{S}Hand",
		"UpperLeg": prefix + "{S}UpLeg", "LowerLeg": prefix + "{S}Leg",
		"Foot": prefix + "{S}Foot", "Toes": prefix + "{S}ToeBase"}, "Left", "Right")

static func xsens() -> Dictionary:
	return _lr({"Hips": "Hips", "Spine": "Spine", "Chest": "Spine2", "UpperChest": "Spine3",
		"Neck": "Neck", "Head": "Head", "Shoulder": "{S}Shoulder", "UpperArm": "{S}Arm",
		"LowerArm": "{S}ForeArm", "Hand": "{S}Hand", "UpperLeg": "{S}UpLeg", "LowerLeg": "{S}Leg",
		"Foot": "{S}Foot", "Toes": "{S}ToeBase"}, "Left", "Right")

static func rokoko() -> Dictionary:
	return _lr({"Hips": "Hips", "Spine": "Spine1", "Chest": "Spine3", "UpperChest": "Spine4",
		"Neck": "Neck", "Head": "Head", "Shoulder": "{S}Shoulder", "UpperArm": "{S}Arm",
		"LowerArm": "{S}ForeArm", "Hand": "{S}Hand", "UpperLeg": "{S}Thigh", "LowerLeg": "{S}Shin",
		"Foot": "{S}Foot", "Toes": "{S}Toe"}, "Left", "Right")

static func quaternius() -> Dictionary:
	# Feet are IK targets parented to the root: they sit at the ankles (good for the shin
	# direction) but their rotation is not a foot's, so it is not copied ("_skip").
	# No toes and no separate upper chest.
	var m := _lr({"Hips": "Hips", "Spine": "Abdomen", "UpperChest": "Torso", "Neck": "Neck",
		"Head": "Head", "Shoulder": "Shoulder.{S}", "UpperArm": "UpperArm.{S}",
		"LowerArm": "LowerArm.{S}", "Hand": "Fist.{S}", "UpperLeg": "UpperLeg.{S}",
		"LowerLeg": "LowerLeg.{S}", "Foot": "Foot.{S}"}, "L", "R")
	m["_skip"] = ["LFoot", "RFoot"]
	return m

## Picks the map that matches `sk` best: the most of its bones exist (rigs share names, e.g.
## Xsens and plain Mixamo differ only in the upper chest), the earlier map on a tie.
static func detect(sk: Skeleton3D) -> Dictionary:
	var best := {}
	var best_n := 0
	for m: Dictionary in [mixamo(), xsens(), rokoko(), quaternius(), mixamo("mixamorig:"), mixamo("")]:
		if sk.find_bone(m["Hips"]) < 0 or sk.find_bone(m["LUpperArm"]) < 0:
			continue
		var n := 0
		for k: String in m:
			if k != "_skip" and sk.find_bone(m[k]) >= 0:
				n += 1
		if n > best_n:
			best_n = n
			best = m
	return best

## Model-space transform of a skeleton (its node chain up to `scene_root`).
static func skeleton_xform(sk: Skeleton3D, scene_root: Node) -> Transform3D:
	var t := Transform3D()
	var n: Node = sk
	while n != null and n != scene_root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

class Rig:
	var root: Node
	var sk: Skeleton3D
	var ap: AnimationPlayer
	var map: Dictionary         # canonical -> bone index
	var skip: Array = []        # canonical bones used for directions only, never copied
	var xf: Transform3D         # skeleton -> model
	var rot: Basis              # xf rotation only
	var rest_g: Array = []      # model-space rest basis per bone (orthonormal)
	var rest_o: Array = []      # model-space rest origin per bone
	var hips_h := 1.0           # model-space hips rest height
	var gp: Array = []          # skeleton-space global pose per bone, set by pose()

	func _init(scene: PackedScene, names: Dictionary = {}) -> void:
		root = scene.instantiate()
		sk = root.find_children("*", "Skeleton3D", true, false)[0]
		var aps := root.find_children("*", "AnimationPlayer", true, false)
		ap = aps[0] if not aps.is_empty() else null
		if names.is_empty():
			names = Retarget.detect(sk)
		skip = names.get("_skip", [])
		for k: String in names:
			if k == "_skip":
				continue
			var i := sk.find_bone(names[k])
			if i >= 0:
				map[k] = i
		xf = Retarget.skeleton_xform(sk, root)
		rot = xf.basis.orthonormalized()
		for i in sk.get_bone_count():
			var g := sk.get_bone_global_rest(i)
			rest_g.append(rot * g.basis.orthonormalized())
			rest_o.append(xf * g.origin)
		hips_h = (rest_o[map["Hips"]] as Vector3).y

	func dir(canon: String) -> Vector3:
		var c: String = Retarget.CHILD.get(canon, "")
		if c == "" or not map.has(c) or not map.has(canon):
			return Vector3.ZERO
		return ((rest_o[map[c]] as Vector3) - (rest_o[map[canon]] as Vector3)).normalized()

	## Puts the skeleton in the pose of `anim` at `t` (rest for untracked bones).
	func pose(anim: Animation, t: float) -> void:
		sk.reset_bone_poses()
		for i in anim.get_track_count():
			var p := anim.track_get_path(i)
			var b := sk.find_bone(p.get_concatenated_subnames())
			if b < 0:
				continue
			match anim.track_get_type(i):
				Animation.TYPE_ROTATION_3D:
					sk.set_bone_pose_rotation(b, anim.rotation_track_interpolate(i, t))
				Animation.TYPE_POSITION_3D:
					sk.set_bone_pose_position(b, anim.position_track_interpolate(i, t))
				Animation.TYPE_SCALE_3D:
					sk.set_bone_pose_scale(b, anim.scale_track_interpolate(i, t))
		# The skeleton is outside the tree, so its global pose cache never refreshes: compute it.
		gp.resize(sk.get_bone_count())
		var done := PackedByteArray()
		done.resize(sk.get_bone_count())
		for b in sk.get_bone_count():
			_gp(b, done)

	func _gp(b: int, done: PackedByteArray) -> Transform3D:
		if done[b] == 1:
			return gp[b]
		var p := sk.get_bone_parent(b)
		var local := sk.get_bone_pose(b)
		var g := _gp(p, done) * local if p >= 0 else local
		gp[b] = g
		done[b] = 1
		return g

	func global_basis(b: int) -> Basis:
		return rot * (gp[b] as Transform3D).basis.orthonormalized()

	func global_origin(b: int) -> Vector3:
		return xf * (gp[b] as Transform3D).origin

	func free_scene() -> void:
		root.free()

enum { GROUND_NONE, GROUND_EACH_FRAME, GROUND_FIRST_FRAME }
const GROUND_FLOAT := 0.06   ## m: a lowest joint above this is floating
const GROUND_CLEAR := 0.03   ## m: where a floating lowest joint is put back
const GROUND_SMOOTH := 0.15  ## per-frame smoothing of the grounding offset

static func _align(from: Vector3, to: Vector3) -> Basis:
	if from == Vector3.ZERO or to == Vector3.ZERO:
		return Basis()
	var axis := from.cross(to)
	var d := clampf(from.dot(to), -1.0, 1.0)
	if axis.length_squared() < 1e-10:
		return Basis() if d > 0.0 else Basis(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT, PI)
	return Basis(axis.normalized(), acos(d))

## Retargets `anim` (played on `src`) to `dst`. Returns an Animation with rotation tracks for the
## mapped target bones and a position track for the hips, keyed at `fps`, with track paths
## `<skeleton path in dst>:<bone>`.
## `ground`: GROUND_EACH_FRAME keeps the lowest joint between the floor and GROUND_FLOAT every
## frame (mocap drift); GROUND_FIRST_FRAME shifts the whole clip by frame 0's correction (jumps).
## `in_place`: hips XZ start at the origin and the clip is turned so the hips face +Z at t=0.
static func retarget(anim: Animation, src: Rig, dst: Rig, fps := 30.0, in_place := false, ground := GROUND_NONE) -> Animation:
	var corr := {}   # canonical -> rest correction
	for k: String in CANON:
		if not dst.map.has(k) or not src.map.has(k) or k in src.skip:
			continue
		var c := _align(dst.dir(k), src.dir(k))
		if dst.dir(k) == Vector3.ZERO:
			# end bones: same correction as the parent chain bone
			var parent := ""
			for pk: String in CHILD:
				if CHILD[pk] == k:
					parent = pk
			c = corr.get(parent, Basis())
		corr[k] = c
	var scale := dst.hips_h / src.hips_h
	var sk_path := String(dst.root.get_path_to(dst.sk))
	var out := Animation.new()
	out.length = anim.length
	out.loop_mode = anim.loop_mode
	var order: Array = []   # target bones in hierarchy order (parents first)
	for i in dst.sk.get_bone_count():
		order.append(i)
	var canon_of := {}
	for k: String in dst.map:
		canon_of[dst.map[k]] = k
	var tracks := {}
	var same := {}   # unmapped target bone -> same-named source bone (fingers on twin rigs)
	for b: int in order:
		var bn := dst.sk.get_bone_name(b)
		var mapped: bool = canon_of.has(b) and corr.has(canon_of[b])
		if not mapped and src.sk.find_bone(bn) >= 0:
			same[b] = src.sk.find_bone(bn)
		if mapped or same.has(b):
			var j := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(j, NodePath("%s:%s" % [sk_path, bn]))
			tracks[b] = j
	var hips_b: int = dst.map["Hips"]
	var pos_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_track, NodePath("%s:%s" % [sk_path, dst.sk.get_bone_name(hips_b)]))
	var frames := maxi(int(ceil(anim.length * fps)), 1)
	var start_off := Vector3.ZERO
	var start_turn := Basis()
	var bone_scale := dst.xf.basis.get_scale().x
	var keys: Array = []   # per frame: [t, {bone: local quat}, hips model pos, lowest joint y]
	for f in frames + 1:
		var t := minf(f / fps, anim.length)
		src.pose(anim, t)
		var model_g := {}   # target bone -> model-space basis
		for b: int in order:
			var p := dst.sk.get_bone_parent(b)
			var pg: Basis = model_g[p] if p >= 0 else dst.rot
			var g: Basis
			if same.has(b):
				g = pg * Basis(src.sk.get_bone_pose_rotation(same[b]))
			elif tracks.has(b):
				var k: String = canon_of[b]
				var sb: int = src.map[k]
				var delta := src.global_basis(sb) * (src.rest_g[sb] as Basis).inverse()
				g = delta * (corr[k] as Basis) * (dst.rest_g[b] as Basis)
			else:
				g = pg * dst.sk.get_bone_rest(b).basis.orthonormalized()
			model_g[b] = g
		var hp := src.global_origin(src.map["Hips"]) * scale
		if in_place and f == 0:
			start_off = Vector3(hp.x, 0, hp.z)
			var fwd: Vector3 = (model_g[hips_b] as Basis) * ((dst.rest_g[hips_b] as Basis).inverse() * Vector3.BACK)
			fwd.y = 0.0
			if fwd.length_squared() > 1e-6:
				start_turn = Basis(Vector3.UP, -atan2(fwd.x, fwd.z))
		if in_place:
			hp = start_turn * (hp - start_off)
		var locals := {}
		var turned := {}
		var pos := {}
		var lowest := INF
		for b: int in order:
			var p := dst.sk.get_bone_parent(b)
			var g: Basis = start_turn * (model_g[b] as Basis) if in_place else model_g[b]
			turned[b] = g
			if p >= 0:
				pos[b] = (pos[p] as Vector3) + (turned[p] as Basis) * (dst.sk.get_bone_rest(b).origin * bone_scale)
			else:
				pos[b] = hp
			lowest = minf(lowest, (pos[b] as Vector3).y)
			if tracks.has(b):
				var pg: Basis = turned[p] if p >= 0 else dst.rot
				locals[b] = (pg.inverse() * g).orthonormalized().get_rotation_quaternion()
		keys.append([t, locals, hp, lowest])
	# Grounding: the lowest joint stays near the floor (no floating, no sinking), smoothed.
	var off := PackedFloat32Array()
	off.resize(keys.size())
	for i in keys.size():
		var lo: float = keys[i][3] if ground == GROUND_EACH_FRAME else keys[0][3]
		off[i] = 0.0
		if ground != GROUND_NONE and lo > GROUND_FLOAT:
			off[i] = GROUND_CLEAR - lo
		elif ground != GROUND_NONE and lo < 0.0:
			off[i] = -lo
	for pass_dir in [1, -1]:
		var acc := 0.0
		for n in keys.size():
			var i: int = n if pass_dir == 1 else keys.size() - 1 - n
			acc = off[i] if n == 0 else lerpf(acc, off[i], GROUND_SMOOTH)
			off[i] = acc
	for i in keys.size():
		var k: Array = keys[i]
		for b: int in k[1]:
			out.rotation_track_insert_key(tracks[b], k[0], k[1][b])
		var hp: Vector3 = k[2] + Vector3(0, off[i], 0)
		# hips local position: model space -> skeleton space -> parent space
		var hs := dst.xf.affine_inverse() * hp
		var hp_parent := dst.sk.get_bone_parent(hips_b)
		if hp_parent >= 0:
			hs = dst.sk.get_bone_global_rest(hp_parent).affine_inverse() * hs
		out.position_track_insert_key(pos_track, k[0], hs)
	return out
