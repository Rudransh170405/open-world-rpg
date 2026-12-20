extends SceneTree
## Retargets every clip the player body uses onto the avatar (assets/characters/avatar):
##   actors/character/anims/loco_anims.res   library "loco": the Quaternius casual_male clips
##       (Idle, Walk, Run, Jump, ...), placeholder locomotion until Mixamo locomotion arrives
##   actors/character/anims/mocap_anims.res  library "mocap": every take of the owner's mocap packs
##       (assets/anims/user_mocap/**), whole, started at the origin facing +Z, plus the named
##       segments in SEGMENTS
## Run after --import:  godot --headless --path . -s tools/anim/build_mocap_anims.gd

const BODY := "res://assets/characters/avatar/avatar.fbx"
const LOCO_SRC := "res://assets/characters/quaternius/casual_male.gltf"
const MOCAP_DIRS := ["res://assets/anims/user_mocap/martial_arts", "res://assets/anims/user_mocap/weapons",
	"res://assets/anims/user_mocap/eric_jacobus", "res://assets/anims/user_mocap/magic",
	"res://assets/anims/user_mocap/superhero"]
const LOCO_OUT := "res://actors/character/anims/loco_anims.res"
const MOCAP_OUT := "res://actors/character/anims/mocap_anims.res"

## Segment clips cut out of whole takes: name -> [take, start s, end s, loop]
const SEGMENTS := {
	"KnockedDown": ["GetUp_WipeBloodfromMouth", 1.5, 17.6, false],
	# flight (step 2e-3), from the superhero takes
	"FlyTakeOff": ["SuperHeroLanding_Takeoff", 15.75, 17.4, false],   # crouch, spring up, arms out
	"FlyLand": ["SuperHeroLanding_Takeoff", 3.0, 6.6, false],         # hero landing on one knee, then up
	"FlyHover": ["SuperHeroLanding_Takeoff", 7.0, 14.5, true],        # upright, swaying
	"FlyCruise": ["SuperHeroFlying", 8.0, 16.0, true],                # the superman pose   # fall, lie, get up, wipe: one piece
	"KnockDown": ["GetUp_WipeBloodfromMouth", 1.5, 5.7, false],
	"GetUp": ["GetUp_WipeBloodfromMouth", 9.5, 13.6, false],
	"WipeBlood": ["GetUp_WipeBloodfromMouth", 13.2, 17.6, false],
	"BringIt": ["GetUp_WipeBloodfromMouth", 17.0, 21.7, false],
	"Taunt_Point": ["BattleTaunts_WithSword", 5.0, 8.8, false],
	"Taunt_RaiseFist": ["BattleTaunts_WithSword", 8.8, 12.6, false],
	"Taunt_ComeOn": ["BattleTaunts_WithSword", 12.6, 17.5, false],
	"Taunt_Swagger": ["BattleTaunts_WithSword", 17.5, 24.5, false],
	"Taunt_Finish": ["BattleTaunts_WithSword", 24.5, 30.4, false],
	"Samurai_Draw": ["Samurai_DrawSword", 12.5, 18.5, false],
	"Samurai_Slash": ["Samurai_DrawSword", 18.5, 25.5, false],
	"Kata_Bow": ["MartialArtsKata", 4.5, 8.5, false],
	"Kata_Strikes": ["MartialArtsKata", 9.0, 18.0, false],
	"Kata_Blocks": ["MartialArtsKata", 18.0, 25.3, false],
	"TaiChi_Open": ["thaichitake_12", 3.0, 12.0, false],
	"TaiChi_Push": ["thaichitake_12", 12.0, 20.0, false],
	"TaiChi_Close": ["thaichitake_12", 20.0, 32.1, false],
	# weapon moves (M3 arsenal): knife stabs, grenade throws, bow shots (release times measured)
	"Knife_Stab": ["stabTwist_Knife_tk02", 1.8, 3.0, false],
	"Knife_Stab2": ["stabTwist_Knife_tk02", 3.0, 3.9, false],
	"Knife_Stab3": ["stabTwist_Knife_tk02", 3.8, 5.0, false],
	"Knife_Twist": ["stabTwist_Knife_tk01", 3.5, 5.0, false],
	"Knife_Slash": ["stabTwist_Knife_tk01", 5.5, 6.6, false],
	"Grenade_Throw": ["leftHandThrow_grenade_tk01", 3.1, 5.4, false],
	"Grenade_Throw2": ["leftHandThrow_grenade_tk02", 1.6, 3.6, false],
	"Bow_Shot": ["hunter_bowArrow_tk01", 27.2, 31.6, false],
	"Bow_Shot2": ["hunter_bowArrow_tk01", 58.9, 63.3, false],
	"Bow_Rapid": ["Hawkeye_Archery", 5.6, 9.8, false],
}

## (The takes' walk is a slow crouched rifle walk, so Walk stays the retargeted placeholder. The
## rifle run/sprint run sideways, so Run and Sprint come from the takes whose hips face the travel.)
## Locomotion loops cut from whole takes: [clip, take, search from (s), elbow bend deg, arm swing
## gain, game speed m/s]. Each loop is retimed so its stride covers the game's run/sprint speed
## (CharacterMovementDef) without the feet sliding.
## name, take, from (s), elbow bend (deg), arm swing gain, game speed (m/s), arms from the take.
## Takes named "avatar/..." are the owner's own clips on the avatar (avatar_anims.res): their own
## arm swing is kept; the Eric Jacobus takes carry a rifle, so their arms are rebuilt.
const AVATAR_LIB := "res://actors/character/anims/avatar_anims.res"

const LOCO_CYCLES := [
	["Run", "avatar/Sword And Shield Run", -1.0, 80.0, 1.0, 5.0, false],
	["Sprint", "avatar/Sword And Shield Run", -1.0, 85.0, 1.25, 7.5, false],
]
const LEG_BONES := ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const ARM_BONES := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]

## Turn clips with their turn moved out of the hips: [loco name, owner clip].
const TURNS := [["Run Turn", "Running To Turn"], ["Walk Turn", "Change Direction"]]

## A copy of a turning clip with the turn taken out of the hips: the body stays facing one way
## and the clip's turn (the hips yaw from the first frame, sampled at 30 Hz) is saved as the
## "yaw_curve" meta (+ = left), with "turn" its last value. The game turns the model by that curve
## (root motion for yaw), so the clip blends in and out with straight hips.
static func facing_turn(src: Animation) -> Animation:
	var a := src.duplicate(true) as Animation
	var rot := -1
	var pos := -1
	for i in a.get_track_count():
		if String(a.track_get_path(i).get_concatenated_subnames()) == "Hips":
			if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				rot = i
			elif a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				pos = i
	var curve := PackedFloat32Array()
	var t := 0.0
	var first := 0.0
	var prev := 0.0
	var acc := 0.0
	while t <= a.length + 0.0001:
		var q := src.rotation_track_interpolate(rot, t)
		var tw := 2.0 * atan2(q.y, q.w)
		if t == 0.0:
			first = tw
			prev = tw
		acc += wrapf(tw - prev, -PI, PI)
		prev = tw
		curve.append(acc)
		t += 1.0 / 30.0
	var yaw_at := func(time: float) -> float:
		var f := time * 30.0
		var k := mini(int(f), curve.size() - 1)
		var k2 := mini(k + 1, curve.size() - 1)
		return lerpf(curve[k], curve[k2], f - k)
	for k in a.track_get_key_count(rot):
		var q := Quaternion(Vector3.UP, -float(yaw_at.call(a.track_get_key_time(rot, k))))
		a.track_set_key_value(rot, k, q * (a.track_get_key_value(rot, k) as Quaternion))
	if pos >= 0:
		for k in a.track_get_key_count(pos):
			var q := Quaternion(Vector3.UP, -float(yaw_at.call(a.track_get_key_time(pos, k))))
			a.track_set_key_value(pos, k, q * (a.track_get_key_value(pos, k) as Vector3))
	a.set_meta("yaw_curve", curve)
	a.set_meta("turn", curve[curve.size() - 1])
	a.loop_mode = Animation.LOOP_NONE
	return a

## A looping in-place locomotion cycle from a travelling take on the mannequin: the gait cycle
## whose end pose best matches its start, travel removed, heading turned to +Z, and the arms
## (holding a rifle in the takes) replaced by a swing driven by the opposite thigh.
## Cancels a clip's average body turn so the character faces and moves straight: the mean hips
## yaw, the mean chest twist over the hips and the mean head turn over the chest (the rifle takes
## run turned sideways looking down the sight). The sway around the mean stays.
## A relaxed standing idle built on the avatar's own rest pose (owner: stand like the avatar's
## picture, not the hunched placeholder idle): arms down by the sides, palms in, elbows and
## fingers a little bent, head level, with slow breathing and a slight weight sway. 4 s loop.
## The knockdown without the long lie on the ground (owner: the get-up took too long while the
## archers kept shooting): the fall, then straight into the get-up and blood wipe.
## The cruise take lies on the floor (it was grounded frame by frame): its hips are raised to
## the middle of the capsule, so he flies inside it.
const FLY_CRUISE_LIFT := 0.55   ## m

## `anim` with the hips moved up by `dy` (metres, in the skeleton's parent space).
static func raise_hips(anim: Animation, dy: float) -> Animation:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D \
				and String(anim.track_get_path(i).get_concatenated_subnames()).ends_with("Hips"):
			for k in anim.track_get_key_count(i):
				anim.track_set_key_value(i, k, (anim.track_get_key_value(i, k) as Vector3) + Vector3(0, dy, 0))
	return anim

const KNOCK_QUICK := "KnockedDownQuick"
const KNOCK_QUICK_RANGES := [[0.6, 3.9], [8.4, 16.1]]
const SPLICE_BLEND := 0.3   ## s crossfade at each join

## `ranges` of `src` played back to back (resampled at 30 Hz), each join crossfaded over
## SPLICE_BLEND.
static func splice(src: Animation, ranges: Array) -> Animation:
	var out := Animation.new()
	out.loop_mode = Animation.LOOP_NONE
	var total := 0.0
	for r: Array in ranges:
		total += float(r[1]) - float(r[0])
	out.length = total
	var step := 1.0 / 30.0
	for t in src.get_track_count():
		var kind := src.track_get_type(t)
		if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var nt := out.add_track(kind)
		out.track_set_path(nt, src.track_get_path(t))
		var at := 0.0
		var prev_end := -1.0
		for ri in ranges.size():
			var a: float = ranges[ri][0]
			var b: float = ranges[ri][1]
			var local := 0.0
			while local <= b - a + 0.0001:
				var v: Variant = _sample(src, t, kind, a + local)
				if ri > 0 and local < SPLICE_BLEND:
					var w := local / SPLICE_BLEND
					var held: Variant = _sample(src, t, kind, prev_end)
					v = held.slerp(v, w) if kind == Animation.TYPE_ROTATION_3D else held.lerp(v, w)
				var tt := minf(at + local, total)
				match kind:
					Animation.TYPE_POSITION_3D: out.position_track_insert_key(nt, tt, v)
					Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(nt, tt, v)
					_: out.scale_track_insert_key(nt, tt, v)
				local += step
			at += b - a
			prev_end = b
	return out

static func _sample(src: Animation, t: int, kind: int, time: float) -> Variant:
	match kind:
		Animation.TYPE_POSITION_3D: return src.position_track_interpolate(t, time)
		Animation.TYPE_ROTATION_3D: return src.rotation_track_interpolate(t, time)
	return src.scale_track_interpolate(t, time)

static func make_idle(dst: Retarget.Rig) -> Animation:
	var sk := dst.sk
	var fps := 30.0
	var length := 4.0
	var path := "AvatarRoot/Skeleton3D:"
	var toe := sk.get_bone_global_rest(sk.find_bone("LeftToeBase")).origin - sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin
	var fwd := Vector3(toe.x, 0, toe.z).normalized()
	var up := Vector3.UP
	var left_dir := (sk.get_bone_global_rest(sk.find_bone("LeftHand")).origin - sk.get_bone_global_rest(sk.find_bone("LeftArm")).origin)
	left_dir.y = 0.0
	left_dir = left_dir.normalized()   # the left arm's T-pose direction (the character's left)
	var side_axis := fwd                # arms swing down about the forward axis
	# bone -> [axis, degrees, breathing degrees] deltas in skeleton space, applied root to tip
	var deltas := {}
	# each arm from its own T-pose direction to hanging down (a little out from the hips)
	for side: String in ["Left", "Right"]:
		var arm := sk.get_bone_global_rest(sk.find_bone(side + "Arm")).origin
		var dir := sk.get_bone_global_rest(sk.find_bone(side + "ForeArm")).origin - arm
		var out := left_dir if side == "Left" else -left_dir
		var hang := (-up * 0.985 + out * 0.17).normalized()
		var axis := dir.normalized().cross(hang).normalized()
		deltas[side + "Arm"] = [axis, rad_to_deg(dir.normalized().angle_to(hang)), 0.6 * (1.0 if side == "Left" else -1.0)]
	var bend_axis := up.cross(fwd).normalized()   # turns a hanging forearm forward
	deltas["LeftForeArm"] = [bend_axis, -12.0, 0.8]
	deltas["RightForeArm"] = [bend_axis, -12.0, 0.8]
	deltas["LeftArm_fwd"] = [bend_axis, -5.0, 0.0]
	deltas["RightArm_fwd"] = [bend_axis, -5.0, 0.0]
	for side: String in ["Left", "Right"]:
		var inward := -left_dir if side == "Left" else left_dir
		var curl := (-up).cross(inward).normalized()   # turns a hanging finger toward the thigh
		for f: String in ["Index", "Middle", "Ring", "Pinky"]:
			for j in [1, 2, 3]:
				deltas["%sHand%s%d" % [side, f, j]] = [curl, 10.0 + 6.0 * j, 0.0]
	deltas["Spine1"] = [bend_axis, 0.0, -1.2]
	deltas["Spine2"] = [bend_axis, 0.0, -1.0]
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var bones: Array[int] = []
	for b in sk.get_bone_count():
		if sk.get_bone_name(b) in deltas or sk.get_bone_name(b) + "_fwd" in deltas or sk.get_bone_name(b) == "Hips":
			bones.append(b)
	var tracks := {}
	for b in bones:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(path + sk.get_bone_name(b)))
		tracks[b] = tr
	var hips := sk.find_bone("Hips")
	var hp := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hp, NodePath(path + "Hips"))
	var n := int(length * fps)
	for k in n + 1:
		var t := k / fps
		var breath := sin(TAU * t / length * 1.0)          # one slow breath per 4 s… twice below
		breath = sin(TAU * t / (length * 0.5))
		var sway := sin(TAU * t / length)
		# globals in hierarchy order (parents first)
		var g := {}
		for b in sk.get_bone_count():
			var parent := sk.get_bone_parent(b)
			var pg: Transform3D = g[parent] if parent >= 0 else Transform3D()
			var gb := pg * sk.get_bone_rest(b)
			var nm := sk.get_bone_name(b)
			if b == hips:
				gb.basis = Basis(up, deg_to_rad(1.2 * sway)) * Basis(fwd, deg_to_rad(0.8 * sway)) * gb.basis
			for key: String in [nm + "_fwd", nm]:
				if deltas.has(key):
					var d: Array = deltas[key]
					gb.basis = Basis(d[0], deg_to_rad(d[1] + d[2] * breath)) * gb.basis
			g[b] = gb
		for b in bones:
			var parent := sk.get_bone_parent(b)
			var pg: Transform3D = g[parent] if parent >= 0 else Transform3D()
			a.rotation_track_insert_key(tracks[b], t, (pg.affine_inverse() * g[b]).basis.orthonormalized().get_rotation_quaternion())
		var rest_h := sk.get_bone_rest(hips).origin
		a.position_track_insert_key(hp, t, rest_h + Vector3(0, -0.004 * (1.0 + breath), 0) + (Vector3(fwd.z, 0, -fwd.x) * 0.006 * sway))
	return a

static func straighten(anim: Animation, dst: Retarget.Rig) -> void:
	var sk := dst.sk
	var pfx := ""
	var hips := sk.find_bone(pfx + "Hips")
	var spines := [sk.find_bone(pfx + "Spine"), sk.find_bone(pfx + "Spine1"), sk.find_bone(pfx + "Spine2")]
	var neck := sk.find_bone(pfx + "Neck")
	var head := sk.find_bone(pfx + "Head")
	var rot_tracks := {}
	var pos_track := -1
	for i in anim.get_track_count():
		var b := sk.find_bone(anim.track_get_path(i).get_concatenated_subnames())
		if b < 0:
			continue
		if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rot_tracks[b] = i
		elif anim.track_get_type(i) == Animation.TYPE_POSITION_3D and b == hips:
			pos_track = i
	var key_track: int = rot_tracks[hips]
	var n := anim.track_get_key_count(key_track)
	var yh := 0.0
	var yc := 0.0
	var yd := 0.0
	for k in n:
		dst.pose(anim, anim.track_get_key_time(key_track, k))
		yh += _yaw(_g(dst, hips), sk.get_bone_global_rest(hips).basis) / n
		yc += _yaw(_g(dst, spines[2]), sk.get_bone_global_rest(spines[2]).basis) / n
		yd += _yaw(_g(dst, head), sk.get_bone_global_rest(head).basis) / n
	var twist := yc - yh
	var look := yd - yc
	# correction angle per bone (children inherit their parent's)
	var corr := {}
	for b in sk.get_bone_count():
		var p := sk.get_bone_parent(b)
		var c: float = corr[p] if p >= 0 else 0.0
		if b == hips:
			c = -yh
		elif b in spines:
			c = -yh - twist * (spines.find(b) + 1) / 3.0
		elif b == neck:
			c = -yh - twist - look * 0.5
		elif b == head:
			c = -yh - twist - look
		corr[b] = c
	var keys := []
	for k in n:
		var t := anim.track_get_key_time(key_track, k)
		dst.pose(anim, t)
		var g := {}
		for b in sk.get_bone_count():
			g[b] = Basis(Vector3.UP, corr[b]) * _g(dst, b)
		var locals := {}
		for b: int in rot_tracks:
			var p := sk.get_bone_parent(b)
			var gb: Basis = g[b]
			locals[b] = ((g[p] as Basis).inverse() * gb if p >= 0 else gb).get_rotation_quaternion()
		var hp := Vector3.ZERO
		if pos_track >= 0:
			hp = Basis(Vector3.UP, -yh) * anim.position_track_interpolate(pos_track, t)
		keys.append([t, locals, hp])
	for e: Array in keys:
		for b: int in rot_tracks:
			var i: int = rot_tracks[b]
			var ki := anim.track_find_key(i, e[0], Animation.FIND_MODE_APPROX)
			if ki >= 0:
				anim.track_set_key_value(i, ki, (e[1] as Dictionary)[b])
		if pos_track >= 0:
			var ki := anim.track_find_key(pos_track, e[0], Animation.FIND_MODE_APPROX)
			if ki >= 0:
				anim.track_set_key_value(pos_track, ki, e[2])
	print("straighten %s: hips %d, chest %d, head %d deg" % [anim.resource_name, rad_to_deg(yh), rad_to_deg(twist), rad_to_deg(look)])

## A bone's model-space basis from the rig's last pose (skeleton space, unscaled).
static func _g(dst: Retarget.Rig, b: int) -> Basis:
	return (dst.gp[b] as Transform3D).basis.orthonormalized()

## Yaw (about +Y) of a bone's rotation away from its rest, in model space.
static func _yaw(g: Basis, rest: Basis) -> float:
	var f := (g * rest.inverse()) * Vector3.FORWARD * -1.0
	return atan2(f.x, f.z)

static func make_cycle(take: Animation, dst: Retarget.Rig, from: float, bend_deg: float, gain: float,
		game_speed: float, own_arms := false) -> Animation:
	var fps := 30.0
	var sk := dst.sk
	var pfx := ""
	var whole := from < 0.0     # the take is already one cycle (the owner's loop clips)
	from = maxf(from, 0.0)
	# 1. cycle length: the first period in 0.45..1.6 s whose leg pose repeats about as well as the best
	var legs: Array[int] = []
	for n: String in LEG_BONES:
		legs.append(sk.find_bone(pfx + n))
	var ref := _leg_pose(take, dst, from, legs)
	var errs := []
	var best_e := INF
	var t := 0.45
	while t <= 1.6:
		var e := _pose_err(ref, _leg_pose(take, dst, from + t, legs))
		errs.append([t, e])
		best_e = minf(best_e, e)
		t += 1.0 / 120.0
	# the first local minimum close to the best (one stride pair, not two)
	var period := 1.0
	for i in range(1, errs.size() - 1):
		var e: float = errs[i][1]
		if e <= best_e * 1.3 + 0.05 and e <= errs[i - 1][1] and e <= errs[i + 1][1]:
			period = errs[i][0]
			break
	if whole:
		period = take.length
	# 2. travel and heading over the cycle
	dst.pose(take, from)
	var h0 := dst.global_origin(dst.map["Hips"])
	dst.pose(take, from + period)
	var h1 := dst.global_origin(dst.map["Hips"])
	var travel := Vector3(h1.x - h0.x, 0, h1.z - h0.z)
	var turn := Basis(Vector3.UP, -atan2(travel.x, travel.z))
	if whole and travel.length() < 0.05 and take.has_meta("travel"):
		# an in-place clip (the owner's library): its travel was saved when it was made in place,
		# in the clip's frame (+Z forward), so the heading is already straight
		var tv: Vector3 = take.get_meta("travel")
		travel = Vector3(tv.x, 0, tv.z)
		turn = Basis(Vector3.UP, -atan2(travel.x, travel.z))
	var out := Animation.new()
	var natural := travel.length() / period
	var length := period * natural / game_speed    # retimed to the game speed
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR
	out.set_meta("speed", natural)
	var tracks := {}
	var sk_path := String(dst.root.get_path_to(sk))
	for b in sk.get_bone_count():
		var j := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(j, NodePath("%s:%s" % [sk_path, sk.get_bone_name(b)]))
		tracks[b] = j
	var hips_b: int = dst.map["Hips"]
	var pos_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_track, NodePath("%s:%s" % [sk_path, sk.get_bone_name(hips_b)]))
	var arm := {}
	for n: String in ARM_BONES:
		arm[sk.find_bone(pfx + n)] = true
	var frames := int(round(period * fps))
	# mean thigh angle per side, so the arms swing around hanging, not around the stride's lean
	var mean := {"Left": 0.0, "Right": 0.0}
	# mean hips yaw and chest twist (a rifle carry turns the body sideways): cancelled below
	var chest_b: int = dst.map["UpperChest"]
	var hips_yaw := 0.0
	var chest_yaw := 0.0
	for f in frames:
		dst.pose(take, from + period * f / frames)
		hips_yaw += _yaw(turn * dst.global_basis(hips_b), dst.rest_g[hips_b]) / frames
		chest_yaw += _yaw(turn * dst.global_basis(chest_b), dst.rest_g[chest_b]) / frames
		for side: String in mean:
			var th := turn * (dst.global_origin(sk.find_bone(pfx + side + "Leg")) - dst.global_origin(sk.find_bone(pfx + side + "UpLeg")))
			mean[side] += atan2(th.z, -th.y) / frames
	for f in frames + 1:
		var k := float(f) / frames
		var tt := from + period * k
		dst.pose(take, tt)
		var g := {}
		var straight := Basis(Vector3.UP, -hips_yaw) * turn
		var twist := chest_yaw - hips_yaw
		var spines := [sk.find_bone(pfx + "Spine"), sk.find_bone(pfx + "Spine1"), sk.find_bone(pfx + "Spine2")]
		for b in sk.get_bone_count():
			var fix := straight
			for i in 3:   # spread the counter-twist over the three spine bones
				if b == spines[i] or (i == 2 and _under(sk, b, spines[2])):
					fix = Basis(Vector3.UP, -twist * (i + 1) / 3.0) * straight
			g[b] = fix * dst.global_basis(b)
		# arms: swing opposite to the thighs, elbows bent, relative to the chest
		var chest: int = dst.map["UpperChest"]
		var chest_d: Basis = (g[chest] as Basis) * (dst.rest_g[chest] as Basis).inverse()
		for side: String in ([] if own_arms else ["Left", "Right"]):
			var other := "Right" if side == "Left" else "Left"
			var hip_o := turn * dst.global_origin(sk.find_bone(pfx + other + "UpLeg"))
			var knee_o := turn * dst.global_origin(sk.find_bone(pfx + other + "Leg"))
			var thigh := knee_o - hip_o
			var swing := (atan2(thigh.z, -thigh.y) - (mean[other] as float)) * gain   # + = forward
			var x := 1.0 if side == "Left" else -1.0
			var up := (chest_d * Vector3(0.18 * x, -cos(swing), sin(swing))).normalized()
			var bend := swing + deg_to_rad(bend_deg)
			var fore := (chest_d * Vector3(0.12 * x, -cos(bend), sin(bend))).normalized()
			var ua := sk.find_bone(pfx + side + "Arm")
			var fa := sk.find_bone(pfx + side + "ForeArm")
			var hd := sk.find_bone(pfx + side + "Hand")
			var sh := sk.find_bone(pfx + side + "Shoulder")
			g[sh] = (g[chest] as Basis) * (dst.sk.get_bone_rest(sh).basis)
			g[ua] = _point(dst, ua, fa, up)
			g[fa] = _point(dst, fa, hd, fore)
			g[hd] = (g[fa] as Basis) * dst.sk.get_bone_rest(hd).basis
			for b in sk.get_bone_count():   # fingers: rest, relative to the hand
				var p := sk.get_bone_parent(b)
				if p >= 0 and arm.has(p) == false and _under(sk, b, hd):
					g[b] = (g[p] as Basis) * dst.sk.get_bone_rest(b).basis
		for b in sk.get_bone_count():
			var p := sk.get_bone_parent(b)
			var pg: Basis = g[p] if p >= 0 else dst.rot
			out.rotation_track_insert_key(tracks[b], length * k, (pg.inverse() * (g[b] as Basis)).orthonormalized().get_rotation_quaternion())
		# hips: travel removed linearly, sway kept
		var hp := Basis(Vector3.UP, -hips_yaw) * turn * (dst.global_origin(hips_b) - h0 - (h1 - h0) * k)
		hp.y = dst.global_origin(hips_b).y
		out.position_track_insert_key(pos_track, length * k, hp)
	return out

static func _under(sk: Skeleton3D, b: int, anc: int) -> bool:
	var p := sk.get_bone_parent(b)
	while p >= 0:
		if p == anc:
			return true
		p = sk.get_bone_parent(p)
	return false

## Model-space basis for bone `b` turned from its rest so the segment to `child` points along `dir`.
static func _point(dst: Retarget.Rig, b: int, child: int, dir: Vector3) -> Basis:
	var rest_dir := ((dst.rest_o[child] as Vector3) - (dst.rest_o[b] as Vector3)).normalized()
	return Retarget._align(rest_dir, dir) * (dst.rest_g[b] as Basis)

static func _leg_pose(take: Animation, dst: Retarget.Rig, t: float, legs: Array[int]) -> Array:
	dst.pose(take, t)
	var out := []
	for b in legs:
		out.append(dst.sk.get_bone_pose_rotation(b))
	return out

static func _pose_err(a: Array, b: Array) -> float:
	var e := 0.0
	for i in a.size():
		e += (a[i] as Quaternion).angle_to(b[i])
	return e

static func take_name(file: String) -> String:
	var n := file.get_basename()
	for cut in ["_MIXAMO_769", "_DEFAULT_QUP", "_mixamo"]:
		n = n.replace(cut, "")
	var m := RegEx.create_from_string("^\\d+_s\\d+_(.+)_ERJA-mvn\\d+$").search(n)
	if m != null:
		n = m.get_string(1)
	return n.replace("-", "_")

static func cut(src: Animation, from: float, to: float, loop: bool) -> Animation:
	var out := Animation.new()
	out.length = to - from
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var j := out.add_track(type)
		out.track_set_path(j, src.track_get_path(i))
		# the hips start the segment over the origin, as whole takes do
		var start := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D:
			start = src.position_track_interpolate(i, from)
			start.y = 0.0
		for k in src.track_get_key_count(i):
			var t := src.track_get_key_time(i, k)
			if t < from - 0.001 or t > to + 0.001:
				continue
			var v: Variant = src.track_get_key_value(i, k)
			if type == Animation.TYPE_POSITION_3D:
				v = (v as Vector3) - start
			out.track_insert_key(j, t - from, v)
	return out

func _init() -> void:
	var dst := Retarget.Rig.new(load(BODY))
	var ok := true
	# locomotion
	var qsrc := Retarget.Rig.new(load(LOCO_SRC))
	var loco := AnimationLibrary.new()
	for a: StringName in qsrc.ap.get_animation_list():
		if String(a) == "RESET":
			continue
		var airborne := String(a) in ["Jump", "Roll"]
		var clip := Retarget.retarget(qsrc.ap.get_animation(a), qsrc, dst, 30.0, false,
				Retarget.GROUND_FIRST_FRAME if airborne else Retarget.GROUND_EACH_FRAME)
		loco.add_animation(a, clip)
	qsrc.free_scene()
	var e1 := ResourceSaver.save(loco, LOCO_OUT, ResourceSaver.FLAG_COMPRESS)
	print("loco anims: %d clips %s" % [loco.get_animation_list().size(), error_string(e1)])
	ok = ok and e1 == OK
	# mocap takes
	var lib := AnimationLibrary.new()
	for dir: String in MOCAP_DIRS:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".fbx") or f.contains("_face_"):
				continue
			var src := Retarget.Rig.new(load(dir.path_join(f)))
			if src.ap == null or src.map.is_empty():
				print("skip ", f)
				src.free_scene()
				continue
			var anim := src.ap.get_animation(src.ap.get_animation_list()[0])
			var clip := Retarget.retarget(anim, src, dst, 30.0, true, Retarget.GROUND_EACH_FRAME)
			clip.loop_mode = Animation.LOOP_NONE
			lib.add_animation(take_name(f), clip)
			print("take %s %.1fs" % [take_name(f), clip.length])
			src.free_scene()
	for seg: String in SEGMENTS:
		var s: Array = SEGMENTS[seg]
		lib.add_animation(seg, cut(lib.get_animation(s[0]), s[1], s[2], s[3]))
	raise_hips(lib.get_animation("FlyCruise"), FLY_CRUISE_LIFT)
	lib.add_animation(KNOCK_QUICK, splice(lib.get_animation("KnockedDown"), KNOCK_QUICK_RANGES))
	# real locomotion from the Eric Jacobus takes replaces the chibi Walk/Run, adds Sprint
	var own: AnimationLibrary = load(AVATAR_LIB)
	for spec: Array in LOCO_CYCLES:
		var take_n := String(spec[1])
		var take := own.get_animation(take_n.trim_prefix("avatar/")) if take_n.begins_with("avatar/") else lib.get_animation(take_n)
		var made := make_cycle(take, dst, spec[2], spec[3], spec[4], spec[5], spec[6])
		loco.add_animation(spec[0], made)
		print("loco %s from %s: cycle %.2fs (mocap stride %.2f m/s, played at %.1f)" % [spec[0], spec[1], made.length, made.get_meta("speed"), spec[5]])
	loco.add_animation("Idle", make_idle(dst))
	# every locomotion clip faces straight ahead (the run/sprint takes carried a rifle sideways)
	for clip: String in ["Walk", "Run", "Sprint"]:
		var a := loco.get_animation(clip)
		a.resource_name = clip
		straighten(a, dst)
	# direction changes: the turn moved out of the hips into a yaw curve
	for pair: Array in TURNS:
		loco.add_animation(pair[0], facing_turn(own.get_animation(pair[1])))
	e1 = ResourceSaver.save(loco, LOCO_OUT, ResourceSaver.FLAG_COMPRESS)
	ok = ok and e1 == OK
	var e2 := ResourceSaver.save(lib, MOCAP_OUT, ResourceSaver.FLAG_COMPRESS)
	print("mocap anims: %d clips %s" % [lib.get_animation_list().size(), error_string(e2)])
	dst.free_scene()
	quit(0 if ok and e2 == OK else 1)
