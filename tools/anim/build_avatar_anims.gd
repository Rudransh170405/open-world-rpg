extends SceneTree
## Builds the owner's avatar animation library (M3 step 2f) from the raw Mixamo FBX files, which
## stay in the owner's Google Drive (see assets/characters/avatar/SOURCE.md). Every file is on the
## avatar's own skeleton, so the tracks are copied as they are: no retarget. Each clip is named
## from its file name. Every clip is made in place: the hips' straight-line travel from the first to
## the last frame is removed (the capsule does the moving) and kept as metas, in the clip's own
## frame (+Z forward, +X the character's left): "travel" (m), "turn" (rad, + = to the left: the
## facing change over the clip) and "turned_at" (s when 90 % of that turn is done). Feet are checked.
##
## godot --headless --path . -s tools/anim/build_avatar_anims.gd -- <raw dir> [<raw dir> ...]

const MODEL := "res://assets/characters/avatar/avatar.fbx"
const OUT := "res://actors/character/anims/avatar_anims.res"
const FEET := ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]
## clips that loop in place
const LOOPS := ["Running", "Standing Run Left", "Sword And Shield Walk", "Sword And Shield Walk 2",
	"Sword And Shield Run", "Sword And Shield Run 2", "Sword And Shield Idle", "Sword And Shield Idle 2",
	"Sword And Shield Idle 3", "Sword And Shield Idle 4", "Sword And Shield Crouch Idle",
	"Sword And Shield Block Idle", "Sword And Shield Crouch Block Idle", "Standing Block Idle",
	"Hip Hop Dancing", "Silly Dancing", "Nervously Look Around", "Great Sword Run", "Great Sword Strafe",
	"Sword And Shield Strafe", "Sword And Shield Strafe 2", "Sword And Shield Strafe 3",
	"Sword And Shield Strafe 4", "Sword And Shield Crouching", "Sword And Shield Crouching 2",
	"Sword And Shield Crouching 3", "Falling"]

func _initialize() -> void:
	var dirs := OS.get_cmdline_user_args()
	if dirs.is_empty():
		print("usage: -- <raw dir> [...]")
		quit(1)
		return
	var dst := Retarget.Rig.new(load(MODEL))
	var feet: Array[int] = []
	for n: String in FEET:
		feet.append(dst.sk.find_bone(n))
	var lib := AnimationLibrary.new()
	var files: Array[String] = []
	for d: String in dirs:
		for f in DirAccess.get_files_at(d):
			if f.get_extension().to_lower() == "fbx" and f.get_basename().to_lower() != "avatar":
				files.append(d.path_join(f))
	files.sort()
	var bad := 0
	for path in files:
		var name := clip_name(path.get_file().get_basename())
		if lib.has_animation(name):     # the same name in the loose files and the pack: both kept
			name += " Pack"
		var doc := FBXDocument.new()
		var st := FBXState.new()
		if doc.append_from_file(path, st) != OK:
			print("FAIL read %s" % path)
			bad += 1
			continue
		var scene := doc.generate_scene(st)
		var aps := scene.find_children("*", "AnimationPlayer", true, false)
		if aps.is_empty():
			print("FAIL no animation in %s" % path)
			bad += 1
			scene.free()
			continue
		var ap: AnimationPlayer = aps[0]
		var src := ap.get_animation(ap.get_animation_list()[0])
		var a := copy_tracks(src)
		scene.free()
		a.resource_name = name
		a.loop_mode = Animation.LOOP_LINEAR if name in LOOPS else Animation.LOOP_NONE
		var check := check_clip(a, dst, feet)
		a.set_meta("travel", check["travel"])
		a.set_meta("turn", check["turn"])
		a.set_meta("turned_at", check["turned_at"])
		in_place(a, check["travel"])
		print("%-44s %5.2fs travel (%5.2f %5.2f) turn %4d deg at %.2fs feet %5.2f %s" % [name, a.length, check.travel.x, check.travel.z, roundi(rad_to_deg(check.turn)), check.turned_at, check.low, check.note])
		if check.note != "":
			bad += 1
		lib.add_animation(name, a)
	dst.free_scene()
	var e := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("avatar anims: %d clips from %d files, %d problems -> %s %s" % [lib.get_animation_list().size(), files.size(), bad, OUT, error_string(e)])
	quit(0 if e == OK and bad == 0 else 1)

## "sword and shield idle (2)" -> "Sword And Shield Idle 2"
static func clip_name(base: String) -> String:
	var s := base.replace("(", "").replace(")", "").replace("_", " ").strip_edges()
	var words := PackedStringArray()
	for w in s.split(" ", false):
		words.append(w.substr(0, 1).to_upper() + w.substr(1))
	return " ".join(words)

## Rotation tracks of every bone plus the hips position; scale and other position tracks dropped.
static func copy_tracks(src: Animation) -> Animation:
	var a := Animation.new()
	a.length = src.length
	for i in src.get_track_count():
		var ty := src.track_get_type(i)
		var p := src.track_get_path(i)
		var bone := p.get_concatenated_subnames()
		if not (ty == Animation.TYPE_ROTATION_3D or (ty == Animation.TYPE_POSITION_3D and bone == "Hips")):
			continue
		var j := a.add_track(ty)
		a.track_set_path(j, p)
		a.track_set_interpolation_type(j, Animation.INTERPOLATION_LINEAR)
		for k in src.track_get_key_count(i):
			a.track_insert_key(j, src.track_get_key_time(i, k), src.track_get_key_value(i, k))
	return a

## Removes the hips' straight-line horizontal travel (sway and bounce kept).
static func in_place(a: Animation, travel: Vector3) -> void:
	var hp := a.find_track(NodePath("AvatarRoot/Skeleton3D:Hips"), Animation.TYPE_POSITION_3D)
	if hp < 0 or a.length <= 0.0:
		return
	for k in a.track_get_key_count(hp):
		var t := a.track_get_key_time(hp, k)
		var v: Vector3 = a.track_get_key_value(hp, k)
		a.track_set_key_value(hp, k, v - travel * (t / a.length))

static func _facing(dst: Retarget.Rig, hips: int) -> float:
	var f := dst.global_basis(hips) * (dst.rest_g[hips] as Basis).inverse() * Vector3(0, 0, 1)
	return atan2(f.x, f.z)

static func check_clip(a: Animation, dst: Retarget.Rig, feet: Array[int]) -> Dictionary:
	var low := INF
	var note := ""
	var hips := dst.map["Hips"] as int
	dst.pose(a, 0.0)
	var h0 := dst.global_origin(hips)
	var yaw0 := _facing(dst, hips)
	var yaws: Array = []     # [t, unwrapped yaw change]
	var turn := 0.0
	var t := 0.0
	while t <= a.length + 0.001:
		dst.pose(a, minf(t, a.length))
		turn += wrapf(_facing(dst, hips) - yaw0 - turn, -PI, PI)
		yaws.append([t, turn])
		for b in feet:
			var p := dst.global_origin(b)
			if not p.is_finite():
				note = "NaN"
			low = minf(low, p.y)
		t += 0.05
	var h1 := dst.global_origin(hips)
	if low < -0.12:
		note += " FEET UNDER FLOOR"
	var turned_at := a.length
	for y: Array in yaws:
		if absf(turn) > 0.5 and absf(y[1]) >= absf(turn) * 0.9:
			turned_at = y[0]
			break
	return {"travel": Vector3(h1.x - h0.x, 0, h1.z - h0.z), "turn": turn, "turned_at": turned_at,
		"low": low, "note": note.strip_edges()}
