extends SceneTree
## Retargets every clip the player body uses onto the mannequin (assets/characters/mannequin):
##   actors/character/anims/loco_anims.res   library "loco": the Quaternius casual_male clips
##       (Idle, Walk, Run, Jump, ...), placeholder locomotion until Mixamo locomotion arrives
##   actors/character/anims/mocap_anims.res  library "mocap": every take of the owner's mocap packs
##       (assets/anims/user_mocap/**), whole, started at the origin facing +Z, plus the named
##       segments in SEGMENTS
## Run after --import:  godot --headless --path . -s tools/anim/build_mocap_anims.gd

const BODY := "res://assets/characters/mannequin/mannequin.fbx"
const LOCO_SRC := "res://assets/characters/quaternius/casual_male.gltf"
const MOCAP_DIRS := ["res://assets/anims/user_mocap/martial_arts", "res://assets/anims/user_mocap/weapons",
	"res://assets/anims/user_mocap/eric_jacobus"]
const LOCO_OUT := "res://actors/character/anims/loco_anims.res"
const MOCAP_OUT := "res://actors/character/anims/mocap_anims.res"

## Segment clips cut out of whole takes: name -> [take, start s, end s, loop]
const SEGMENTS := {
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
}

## (The takes' walk is a slow crouched rifle walk, so Walk stays the retargeted placeholder.)
## Locomotion loops cut from whole takes: [clip, take, search from (s), elbow bend deg, arm swing
## gain, game speed m/s]. Each loop is retimed so its stride covers the game's run/sprint speed
## (CharacterMovementDef) without the feet sliding.
const LOCO_CYCLES := [
	["Run", "runForward_assultRiffle_tk01", 3.7, 85.0, 1.1, 5.0],
	["Sprint", "sprintForward_assultRiffle_tk01", 3.7, 95.0, 1.3, 7.5],
]
const LEG_BONES := ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const ARM_BONES := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]

## A looping in-place locomotion cycle from a travelling take on the mannequin: the gait cycle
## whose end pose best matches its start, travel removed, heading turned to +Z, and the arms
## (holding a rifle in the takes) replaced by a swing driven by the opposite thigh.
static func make_cycle(take: Animation, dst: Retarget.Rig, from: float, bend_deg: float, gain: float,
		game_speed: float) -> Animation:
	var fps := 30.0
	var sk := dst.sk
	var pfx := "mixamorig_"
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
	# 2. travel and heading over the cycle
	dst.pose(take, from)
	var h0 := dst.global_origin(dst.map["Hips"])
	dst.pose(take, from + period)
	var h1 := dst.global_origin(dst.map["Hips"])
	var travel := Vector3(h1.x - h0.x, 0, h1.z - h0.z)
	var turn := Basis(Vector3.UP, -atan2(travel.x, travel.z))
	var out := Animation.new()
	var natural := travel.length() / period
	var length := period * natural / game_speed    # retimed to the game speed
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR
	out.set_meta("speed", natural)
	var tracks := {}
	for b in sk.get_bone_count():
		var j := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(j, NodePath("Skeleton3D:" + sk.get_bone_name(b)))
		tracks[b] = j
	var hips_b: int = dst.map["Hips"]
	var pos_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_track, NodePath("Skeleton3D:" + sk.get_bone_name(hips_b)))
	var arm := {}
	for n: String in ARM_BONES:
		arm[sk.find_bone(pfx + n)] = true
	var frames := int(round(period * fps))
	# mean thigh angle per side, so the arms swing around hanging, not around the stride's lean
	var mean := {"Left": 0.0, "Right": 0.0}
	for f in frames:
		dst.pose(take, from + period * f / frames)
		for side: String in mean:
			var th := turn * (dst.global_origin(sk.find_bone(pfx + side + "Leg")) - dst.global_origin(sk.find_bone(pfx + side + "UpLeg")))
			mean[side] += atan2(th.z, -th.y) / frames
	for f in frames + 1:
		var k := float(f) / frames
		var tt := from + period * k
		dst.pose(take, tt)
		var g := {}
		for b in sk.get_bone_count():
			g[b] = turn * dst.global_basis(b)
		# arms: swing opposite to the thighs, elbows bent, relative to the chest
		var chest: int = dst.map["UpperChest"]
		var chest_d: Basis = (g[chest] as Basis) * (dst.rest_g[chest] as Basis).inverse()
		for side: String in ["Left", "Right"]:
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
		var hp := turn * (dst.global_origin(hips_b) - h0 - (h1 - h0) * k)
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
	for cut in ["_MIXAMO_769", "_DEFAULT_QUP"]:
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
	# real locomotion from the Eric Jacobus takes replaces the chibi Walk/Run, adds Sprint
	for spec: Array in LOCO_CYCLES:
		var made := make_cycle(lib.get_animation(spec[1]), dst, spec[2], spec[3], spec[4], spec[5])
		loco.add_animation(spec[0], made)
		print("loco %s from %s: cycle %.2fs (mocap stride %.2f m/s, played at %.1f)" % [spec[0], spec[1], made.length, made.get_meta("speed"), spec[5]])
	e1 = ResourceSaver.save(loco, LOCO_OUT, ResourceSaver.FLAG_COMPRESS)
	ok = ok and e1 == OK
	var e2 := ResourceSaver.save(lib, MOCAP_OUT, ResourceSaver.FLAG_COMPRESS)
	print("mocap anims: %d clips %s" % [lib.get_animation_list().size(), error_string(e2)])
	dst.free_scene()
	quit(0 if ok and e2 == OK else 1)
