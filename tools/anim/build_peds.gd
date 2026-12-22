extends SceneTree
## Builds the city's people from the Microsoft Rocketbox avatars (MIT, assets/characters/peds/SOURCE.md):
## each full-detail body is posed into our avatar's T-pose and rebound to the avatar's skeleton
## (same bones and bone axes, its own proportions), so every clip of the game plays on it as is.
## Also retargets the Rocketbox everyday-life clips (walks, phone, talking, sitting...) into
## actors/npc/ped_anims.res.
##
## Needs a scratch Godot project holding the raw files (imported), because the raw library isn't
## kept in the repo:
##   godot --headless --path . -s tools/anim/build_peds.gd -- bodies|anims <raw dir>
## <raw dir>/bodies/<Name>.fbx, <raw dir>/anims/<clip>.max.fbx; textures are converted before by
## tools/anim/ped_textures.py into assets/characters/peds/<name>/.

const AVATAR := "res://assets/characters/avatar/avatar.fbx"
const OUT := "res://assets/characters/peds/"
const ANIMS := "res://actors/npc/ped_anims.res"
const FPS := 20.0
const MAX_LEN := 16.0

static func biped() -> Dictionary:
	return Retarget._lr({"Hips": "Bip01 Pelvis", "Spine": "Bip01 Spine", "Chest": "Bip01 Spine1",
		"UpperChest": "Bip01 Spine2", "Neck": "Bip01 Neck", "Head": "Bip01 Head",
		"Shoulder": "Bip01 {S} Clavicle", "UpperArm": "Bip01 {S} UpperArm", "LowerArm": "Bip01 {S} Forearm",
		"Hand": "Bip01 {S} Hand", "UpperLeg": "Bip01 {S} Thigh", "LowerLeg": "Bip01 {S} Calf",
		"Foot": "Bip01 {S} Foot", "Toes": "Bip01 {S} Toe0"}, "L", "R")

## Avatar finger bone -> Rocketbox finger bone.
static func fingers() -> Dictionary:
	var out := {}
	var names := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
	for s: Array in [["Left", "L"], ["Right", "R"]]:
		for f in 5:
			for j in 3:
				out["%sHand%s%d" % [s[0], names[f], j + 1]] = "Bip01 %s Finger%d%s" % [s[1], f, "" if j == 0 else str(j)]
	return out

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- bodies|anims <raw dir> [filter]")
		quit(1)
		return
	var filter := args[2] if args.size() > 2 else ""
	if args[0] == "bodies":
		_bodies(args[1], filter)
	else:
		_anims(args[1])
	quit()

func _load_fbx(path: String) -> Node:
	var doc := FBXDocument.new()
	var st := FBXState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("cannot read " + path)
		return null
	return doc.generate_scene(st)

func _rig(path: String, names: Dictionary) -> Retarget.Rig:
	var n := _load_fbx(path)
	for c in n.find_children("*", "Node", true, false):
		c.owner = n
	var ps := PackedScene.new()
	ps.pack(n)
	n.free()
	return Retarget.Rig.new(ps, names)

# --- bodies ---------------------------------------------------------------------------------

func _bodies(raw: String, filter: String) -> void:
	var av := Retarget.Rig.new(load(AVATAR), Retarget.mixamo(""))
	for f in DirAccess.get_files_at(raw + "/bodies"):
		if f.ends_with(".fbx") and (filter == "" or f.contains(filter)):
			_body(av, raw + "/bodies/" + f, f.get_basename().to_lower())
	av.free_scene()

func _body(av: Retarget.Rig, path: String, id: String) -> void:
	var src := _rig(path, biped())
	var sk := src.sk
	# where each source bone's rotation comes from: its own direction match, or its parent
	var turn: Array[Basis] = []
	var pos: Array[Vector3] = []
	turn.resize(sk.get_bone_count())
	pos.resize(sk.get_bone_count())
	var canon_of := {}
	for k: String in src.map:
		canon_of[src.map[k]] = k
	var fing := fingers()
	var fing_of := {}
	for a: String in fing:
		fing_of[sk.find_bone(fing[a])] = a
	for b in sk.get_bone_count():
		var p := sk.get_bone_parent(b)
		var q := turn[p] if p >= 0 else Basis()
		if canon_of.has(b):
			var k: String = canon_of[b]
			var d := av.dir(k)
			if d != Vector3.ZERO and src.dir(k) != Vector3.ZERO and k not in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "LFoot", "RFoot"]:
				q = Retarget._align(src.dir(k), d)   # limbs: into the avatar's T-pose
			elif k in ["LFoot", "RFoot", "LToes", "RToes", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]:
				q = Basis()   # trunk, head and feet stand upright in both rigs
		elif fing_of.has(b):
			var a: String = fing_of[b]
			var ai := av.sk.find_bone(a)
			var an := av.sk.find_bone(a.left(-1) + str(int(a.right(1)) + 1))
			var child := -1
			for c in sk.get_bone_children(b):
				child = c
			if ai >= 0 and an >= 0 and child >= 0:
				var sd := ((src.rest_o[child] as Vector3) - (src.rest_o[b] as Vector3)).normalized()
				var ad := ((av.rest_o[an] as Vector3) - (av.rest_o[ai] as Vector3)).normalized()
				q = Retarget._align(q * sd, ad) * q
		turn[b] = q
		pos[b] = (pos[p] + turn[p] * ((src.rest_o[b] as Vector3) - (src.rest_o[p] as Vector3))) if p >= 0 else src.rest_o[b] as Vector3
	# scale the person so its hips are at the avatar's hip height: the clips then fit exactly
	# (PedModel.height_scale brings the whole pawn back to its real size)
	var up := av.hips_h / src.hips_h
	var ground := INF
	# the new skeleton: avatar bones and axes at this person's joints
	var g: Array[Transform3D] = []
	var src_of := {}   # source bone -> avatar bone (for the weights)
	for k: String in src.map:
		if av.map.has(k):
			src_of[src.map[k]] = av.map[k]
	for a: String in fing:
		if sk.find_bone(fing[a]) >= 0 and av.sk.find_bone(a) >= 0:
			src_of[sk.find_bone(fing[a])] = av.sk.find_bone(a)
	var from := {}
	for s: int in src_of:
		from[src_of[s]] = s
	for b in av.sk.get_bone_count():
		var o: Vector3
		var p := av.sk.get_bone_parent(b)
		if from.has(b):
			o = pos[from[b]] * up
		else:
			o = g[p].origin + ((av.rest_o[b] as Vector3) - (av.rest_o[p] as Vector3))
		g.append(Transform3D(av.rest_g[b], o))
	# forearm twist helpers sit on the way to the hand
	for s: String in ["Left", "Right"]:
		var fa := g[av.sk.find_bone(s + "ForeArm")].origin
		var ha := g[av.sk.find_bone(s + "Hand")].origin
		g[av.sk.find_bone(s + "ForeArm1")].origin = fa.lerp(ha, 0.45)
		g[av.sk.find_bone(s + "ForeArm2")].origin = fa.lerp(ha, 0.77)
	var n1 := g[av.sk.find_bone("Neck")].origin
	var hd := g[av.sk.find_bone("Head")].origin
	g[av.sk.find_bone("Neck1")].origin = n1.lerp(hd, 0.33)
	g[av.sk.find_bone("Neck2")].origin = n1.lerp(hd, 0.66)
	for b in sk.get_bone_count():   # every other source bone (face, eyes, twist) follows its nearest mapped parent
		var x := b
		while x >= 0 and not src_of.has(x):
			x = sk.get_bone_parent(x)
		if not src_of.has(b):
			src_of[b] = src_of[x] if x >= 0 else av.map["Hips"]

	var mi: MeshInstance3D = null
	for m: MeshInstance3D in src.root.find_children("*", "MeshInstance3D", true, false):
		if mi == null or m.mesh.surface_get_array_len(0) > mi.mesh.surface_get_array_len(0):
			mi = m   # the most detailed one
	var bind: Array[Transform3D] = []   # per skin bind: source vertex -> posed vertex
	var bind_bone := PackedInt32Array()
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(i))
		bind_bone.append(b)
		# skin pose -> bone space -> rest place (model), then turned about the joint
		var rest := src.xf * sk.get_bone_global_rest(b)
		var place := Transform3D(turn[b], pos[b] - turn[b] * (src.rest_o[b] as Vector3))
		bind.append(place * rest * mi.skin.get_bind_pose(i))
	var out := ArrayMesh.new()
	var tris := 0
	for s in mi.mesh.get_surface_count():
		var arr: Array = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var tg: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / v.size()
		var nb := PackedInt32Array()
		var nw := PackedFloat32Array()
		for i in v.size():
			var pv := Vector3.ZERO
			var pn := Vector3.ZERO
			var pt := Vector3.ZERO
			var tv := Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2]) if not tg.is_empty() else Vector3.ZERO
			var tot := 0.0
			var acc := {}
			for j in per:
				var w := we[i * per + j]
				if w <= 0.0:
					continue
				var bi := bo[i * per + j]
				pv += bind[bi] * v[i] * w
				pn += bind[bi].basis * nr[i] * w
				pt += bind[bi].basis * tv * w
				tot += w
				var ab: int = src_of[bind_bone[bi]]
				acc[ab] = float(acc.get(ab, 0.0)) + w
			v[i] = pv / tot * up
			ground = minf(ground, v[i].y)
			nr[i] = pn.normalized()
			if not tg.is_empty():
				pt = pt.normalized()
				tg[i * 4] = pt.x; tg[i * 4 + 1] = pt.y; tg[i * 4 + 2] = pt.z
			var ks: Array = acc.keys()
			ks.sort_custom(func(x: int, y: int) -> bool: return acc[x] > acc[y])
			var sum := 0.0
			for j in mini(4, ks.size()):
				sum += acc[ks[j]]
			for j in 4:
				nb.append(ks[j] if j < ks.size() else 0)
				nw.append(float(acc[ks[j]]) / sum if j < ks.size() else 0.0)
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = v
		na[Mesh.ARRAY_NORMAL] = nr
		if not tg.is_empty():
			na[Mesh.ARRAY_TANGENT] = tg
		na[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
		na[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		na[Mesh.ARRAY_BONES] = nb
		na[Mesh.ARRAY_WEIGHTS] = nw
		# distance versions, so 40 people stay cheap; up close it is always the full mesh
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, na)
		im.generate_lods(60.0, 25.0, [])
		var lods := {}
		for l in im.get_surface_lod_count(0):
			lods[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na, [], lods)
		tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var mat_name := String(mi.mesh.surface_get_material(s).resource_name) if mi.mesh.surface_get_material(s) != null else ""
		out.surface_set_name(s, mat_name)
		out.surface_set_material(s, _material(id, mat_name))
	var model := PedModel.new()
	model.mesh = out
	model.height_scale = 1.0 / up
	model.female = id.contains("female")
	var skin := Skin.new()
	var inv := av.xf.affine_inverse()
	for b in av.sk.get_bone_count():
		skin.add_bind(b, g[b].affine_inverse())
		var p := av.sk.get_bone_parent(b)
		model.rests.append((g[p].affine_inverse() * g[b]) if p >= 0 else inv * g[b])
	model.skin = skin
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + id))
	var err := ResourceSaver.save(model, OUT + id + "/" + id + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d tris, scale %.3f, ground %.3f, %d surfaces %s" % [id, tris, model.height_scale, ground, out.get_surface_count(), error_string(err)])
	src.free_scene()

func _material(id: String, mat: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat
	var kind := "body"
	var fixed := mat.replace("equpiment", "equipment")
	for k: String in ["glasses", "helmet", "tools", "stetoskop", "equipment", "pistol", "hat", "opacity", "head"]:
		if fixed.contains(k):
			kind = k
			break
	for ext: String in ["jpg", "png"]:
		var c := OUT + "%s/%s_color.%s" % [id, kind, ext]
		if ResourceLoader.exists(c):
			m.albedo_texture = load(c)
	if m.albedo_texture == null:
		push_warning("%s: no texture for %s" % [id, mat])
	var n := OUT + "%s/%s_normal.jpg" % [id, kind]
	if ResourceLoader.exists(n):
		m.normal_enabled = true
		m.normal_texture = load(n)
	m.roughness = 0.75 if kind == "body" else 0.6
	if kind == "glasses":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.15
	if kind == "opacity":   # hair cards, lashes
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# --- clips ----------------------------------------------------------------------------------

func _anims(raw: String) -> void:
	var av := Retarget.Rig.new(load(AVATAR), Retarget.mixamo(""))
	var bodies := {}
	for s: String in ["m", "f"]:   # the library's A-pose: the clips' own rest is mid-motion
		bodies[s] = _rig(raw + "/bodies/%s.fbx" % ("Male_Adult_06" if s == "m" else "Female_Adult_01"), biped())
	var lib := AnimationLibrary.new()
	for f in DirAccess.get_files_at(raw + "/anims"):
		if not f.ends_with(".fbx"):
			continue
		var id := f.get_basename().replace(".max", "")
		var src := _rig(raw + "/anims/" + f, biped())
		var body: Retarget.Rig = bodies[id.left(1)]
		for i in src.sk.get_bone_count():
			var b := body.sk.find_bone(src.sk.get_bone_name(i))
			if b >= 0:
				src.rest_g[i] = body.rest_g[b]
				src.rest_o[i] = body.rest_o[b]
		src.hips_h = body.hips_h
		var anim: Animation = null
		for a in src.ap.get_animation_list():
			if src.ap.get_animation(a).get_track_count() > 0:
				anim = src.ap.get_animation(a)
		if anim == null:
			print("no motion in ", f)
			src.free_scene()
			continue
		var full := anim.length
		anim.length = minf(anim.length, MAX_LEN)
		var out := Retarget.retarget(anim, src, av, FPS, true, Retarget.GROUND_NONE)
		var speed := 0.0
		var hips := out.find_track(NodePath("AvatarRoot/Skeleton3D:Hips"), Animation.TYPE_POSITION_3D)
		var last := out.track_get_key_count(hips) - 1
		var travel := (out.track_get_key_value(hips, last) as Vector3) - (out.track_get_key_value(hips, 0) as Vector3)
		travel.y = 0.0
		if id.contains("walk") or id.contains("run"):   # walks in place: the pawn does the moving
			speed = travel.length() / out.length
			for k in last + 1:
				var v: Vector3 = out.track_get_key_value(hips, k)
				out.track_set_key_value(hips, k, v - travel * (out.track_get_key_time(hips, k) / out.length))
		out.loop_mode = Animation.LOOP_LINEAR
		out.set_meta(&"speed", speed)
		_close_loop(out, 0.35 if not (id.contains("walk") or id.contains("run")) else 0.1)
		lib.add_animation(id, out)
		print("%s: %.1f of %.1f s, speed %.2f, hips y %.2f" % [id, out.length, full, speed, (src.hips_h)])
		src.free_scene()
	for s: String in ["m", "f"]:   # walking while doing something with the hands
		_mix(lib, s + "_walk_phone", s + "_walk_neutral_01", "m_cell_phone_listen_01", RIGHT_ARM + HEAD)
		_mix(lib, s + "_walk_phone_talk", s + "_walk_stroll_01", "m_cell_phone_talk_01", RIGHT_ARM + HEAD)
		_mix(lib, s + "_walk_text", s + "_walk_slow_01", s + "_cell_phone_textmessage", RIGHT_ARM + LEFT_ARM + HEAD)
		_mix(lib, s + "_walk_drink", s + "_walk_stroll_01", s + "_drink_idle", RIGHT_ARM)
		_mix(lib, s + "_walk_talk", s + "_walk_stroll_01", s + "_gestic_talk_relaxed_01", RIGHT_ARM + LEFT_ARM + HEAD)
	_made_clips(av, lib)
	for id in lib.get_animation_list():
		lib.get_animation(id).compress()
	for s: String in bodies:
		(bodies[s] as Retarget.Rig).free_scene()
	av.free_scene()
	print("saved %d clips: %s" % [lib.get_animation_list().size(), error_string(ResourceSaver.save(lib, ANIMS, ResourceSaver.FLAG_COMPRESS))])

## Blends the last `sec` of a clip into its first pose so the loop has no jump.
func _close_loop(a: Animation, sec: float) -> void:
	for t in a.get_track_count():
		var n := a.track_get_key_count(t)
		if n < 3:
			continue
		var first: Variant = a.track_get_key_value(t, 0)
		for k in n:
			var w := clampf((a.track_get_key_time(t, k) - (a.length - sec)) / sec, 0.0, 1.0)
			if w <= 0.0:
				continue
			w = w * w * (3.0 - 2.0 * w)
			var v: Variant = a.track_get_key_value(t, k)
			if v is Quaternion:
				a.track_set_key_value(t, k, (v as Quaternion).slerp(first, w))
			elif v is Vector3:
				a.track_set_key_value(t, k, (v as Vector3).lerp(first, w))

const HEAD: Array[String] = ["Neck", "Head"]
const RIGHT_ARM: Array[String] = ["Right"]
const LEFT_ARM: Array[String] = ["Left"]

## A walk whose arms and head come from another clip (`parts`: bone name starts, legs excluded),
## as long as the hand clip allows in whole walk cycles.
func _mix(lib: AnimationLibrary, id: String, walk: String, hands: String, parts: Array[String]) -> void:
	if not lib.has_animation(walk) or not lib.has_animation(hands):
		push_warning("mix %s: %s or %s missing" % [id, walk, hands])
		return
	var w := lib.get_animation(walk)
	var h := lib.get_animation(hands)
	var cycles := maxi(1, int(h.length / w.length))
	var out := Animation.new()
	out.length = w.length * cycles
	out.loop_mode = Animation.LOOP_LINEAR
	out.set_meta(&"speed", w.get_meta(&"speed"))
	var n := int(out.length * FPS)
	for t in w.get_track_count():
		var bone := String(w.track_get_path(t).get_concatenated_subnames())
		var type := w.track_get_type(t)
		var use := false
		for part: String in parts:
			use = use or bone.begins_with(part)
		use = use and not (bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe"))
		var ht := h.find_track(w.track_get_path(t), type) if use else -1
		var o := out.add_track(type)
		out.track_set_path(o, w.track_get_path(t))
		for k in n + 1:
			var at := minf(k / float(FPS), out.length)
			var wt := fmod(at, w.length)
			if type == Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(o, at, w.position_track_interpolate(t, wt))
			elif ht >= 0:
				var q := h.rotation_track_interpolate(ht, at)
				var left := out.length - at
				if left < 0.4:   # close the loop
					q = h.rotation_track_interpolate(ht, 0.0).slerp(q, left / 0.4)
				out.rotation_track_insert_key(o, at, q)
			else:
				out.rotation_track_insert_key(o, at, w.rotation_track_interpolate(t, wt))
	lib.add_animation(id, out)
	print("%s: %.1f s, speed %.2f" % [id, out.length, out.get_meta(&"speed")])

# --- clips made here: exercises and embraces the library doesn't have ---------------------------
# Skeleton space of the 1.91 m avatar: y up, he faces +z, his left is +x. A frame is
# {hips: Transform3D, chest/head: Basis (turns added to the rest), hand_l/hand_r/foot_l/foot_r:
# Vector3 targets, elbow/knee: Vector3 pole directions (mirrored for the right side)}.

func _made_clips(av: Retarget.Rig, lib: AnimationLibrary) -> void:
	var up := func(t: float, secs: float) -> float: return 0.5 - 0.5 * cos(TAU * t / secs)
	_make(av, lib, "squat", 2.6, func(t: float) -> Dictionary:
		var k: float = up.call(t, 2.6)
		return {hips = Transform3D(Basis(Vector3.RIGHT, 0.45 * k), Vector3(0, 0.99 - 0.46 * k, -0.22 * k)), chest = Basis(Vector3.RIGHT, 0.12 * k), head = Basis(Vector3.RIGHT, -0.4 * k),
			foot_l = Vector3(0.19, 0.09, 0), foot_r = Vector3(-0.19, 0.09, 0), knee = Vector3(0.45, 0, 1),
			hand_l = Vector3(0.2, lerpf(0.86, 1.05, k), lerpf(0.12, 0.42, k)), hand_r = Vector3(-0.2, lerpf(0.86, 1.05, k), lerpf(0.12, 0.42, k)), elbow = Vector3(0.6, -0.6, -0.4)})
	_make(av, lib, "pushup", 2.2, func(t: float) -> Dictionary:
		var k: float = up.call(t, 2.2)   # 0 arms straight, 1 down
		var angle := lerpf(0.36, 0.1, k)   # body line above the ground
		var along := Vector3(0, sin(angle), cos(angle))
		var feet := Vector3(0, 0.17, -0.75)
		return {hips = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - angle), feet + along * 0.92), head = Basis(Vector3.RIGHT, -0.35),
			hand_l = Vector3(0.3, 0.05, 0.62), hand_r = Vector3(-0.3, 0.05, 0.62), elbow = Vector3(1.0, 0.3, -0.7), flat_hands = true})
	_make(av, lib, "pullup", 3.0, func(t: float) -> Dictionary:
		var k: float = up.call(t, 3.0)
		return {hips = Transform3D(Basis(Vector3.RIGHT, -0.08 * k), Vector3(0, lerpf(1.2, 1.66, k), -0.08 * k)), head = Basis(Vector3.RIGHT, -0.15 * k), shin = 0.7,
			hand_l = Vector3(0.32, 2.32, 0.08), hand_r = Vector3(-0.32, 2.32, 0.08), elbow = Vector3(1.0, -0.4, -0.1)})
	_make(av, lib, "jumping_jack", 1.1, func(t: float) -> Dictionary:
		var k: float = up.call(t, 1.1)
		var a := lerpf(-1.25, 1.2, k)
		var hop := 0.07 * absf(sin(TAU * t / 1.1))
		var hand := Vector3(0.2 + 0.52 * cos(a), 1.52 + hop + 0.52 * sin(a), 0.04)
		var leg := lerpf(0.1, 0.36, k)
		return {hips = Transform3D(Basis(), Vector3(0, 0.99 - 0.05 * k + hop, 0)), foot_l = Vector3(leg, 0.09 + hop, 0), foot_r = Vector3(-leg, 0.09 + hop, 0), knee = Vector3(0.2, 0, 1),
			hand_l = hand, hand_r = hand * Vector3(-1, 1, 1), elbow = Vector3(0.3, 0, -1)})
	_make(av, lib, "hug", 5.0, func(t: float) -> Dictionary:
		var k: float = up.call(t, 5.0)
		return {hips = Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0.012 * sin(TAU * t / 5.0), 0.99, 0)), chest = Basis(Vector3.RIGHT, 0.05 + 0.02 * k), head = Basis(Vector3.BACK, -0.28) * Basis(Vector3.RIGHT, 0.15),
			foot_l = Vector3(0.12, 0.09, 0), foot_r = Vector3(-0.12, 0.09, -0.06), knee = Vector3(0.2, 0, 1),
			hand_l = Vector3(0.1, 1.38 + 0.01 * k, 0.5), hand_r = Vector3(-0.1, 1.24 + 0.01 * k, 0.49), elbow = Vector3(1.0, -0.3, 0.0), hold_hands = true})
	_make(av, lib, "kiss", 5.0, func(t: float) -> Dictionary:   # he bends down to her
		var k: float = up.call(t, 5.0)
		return {hips = Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0.0, 0.97, -0.03)), chest = Basis(Vector3.RIGHT, 0.11), head = Basis(Vector3.BACK, -0.26 - 0.05 * k) * Basis(Vector3.RIGHT, 0.2),
			foot_l = Vector3(0.14, 0.09, 0), foot_r = Vector3(-0.14, 0.09, -0.08), knee = Vector3(0.2, 0, 1),
			hand_l = Vector3(0.12, 1.16, 0.42), hand_r = Vector3(-0.1, 1.3, 0.43), elbow = Vector3(1.0, -0.4, 0.0), hold_hands = true})
	_make(av, lib, "f_kiss", 5.0, func(t: float) -> Dictionary:   # she stands on her toes, face up, arms round his neck
		var k: float = up.call(t, 5.0)
		return {hips = Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(0.0, 1.05, 0.02)), chest = Basis(Vector3.RIGHT, 0.0), head = Basis(Vector3.BACK, -0.2 - 0.05 * k) * Basis(Vector3.RIGHT, -0.5),
			foot_l = Vector3(0.09, 0.15, 0), foot_r = Vector3(-0.09, 0.15, -0.05), knee = Vector3(0.2, 0, 1),
			hand_l = Vector3(0.1, 1.68, 0.41), hand_r = Vector3(-0.1, 1.64, 0.41), elbow = Vector3(1.0, -0.5, 0.2), hold_hands = true})

## Both sexes share a made clip: "m_" only, PedAnimator falls back to it (unless named "f_...").
func _make(av: Retarget.Rig, lib: AnimationLibrary, id: String, secs: float, frame: Callable) -> void:
	var sk := av.sk
	var out := Animation.new()
	out.length = secs
	out.loop_mode = Animation.LOOP_LINEAR
	out.set_meta(&"speed", 0.0)
	var hips := sk.find_bone("Hips")
	var root := NodePath("AvatarRoot/Skeleton3D:Hips")
	var ht := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(ht, root)
	var tr := {}
	for b in sk.get_bone_count():
		var r := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(r, NodePath("AvatarRoot/Skeleton3D:" + sk.get_bone_name(b)))
		tr[b] = r
	var n := int(secs * 30.0)
	for i in n + 1:
		var t := secs * i / n
		var f: Dictionary = frame.call(t)
		var g: Array[Transform3D] = []
		for b in sk.get_bone_count():
			g.append(sk.get_bone_global_rest(b))
		_turn_from(sk, g, hips, f.hips.basis, f.hips.origin)
		if f.has("chest"):
			for bn: String in ["Spine1", "Spine2"]:
				_turn_from(sk, g, sk.find_bone(bn), _about(f.hips.basis, f.chest))
		if f.has("head"):
			_turn_from(sk, g, sk.find_bone("Head"), _about(f.hips.basis, f.head))
		for s: Array in [["Left", "l", 1.0], ["Right", "r", -1.0]]:
			var m := Vector3(s[2], 1, 1)
			if f.has("foot_" + s[1]):
				var foot := sk.find_bone(s[0] + "Foot")
				var keep := sk.get_bone_global_rest(foot).basis
				_reach(sk, g, sk.find_bone(s[0] + "UpLeg"), sk.find_bone(s[0] + "Leg"), foot, f["foot_" + s[1]], (f.knee as Vector3) * m)
				_turn_from(sk, g, foot, keep * g[foot].basis.inverse())
			if f.has("shin"):
				_turn_from(sk, g, sk.find_bone(s[0] + "Leg"), Basis(Vector3.RIGHT, f.shin))
			if f.has("hand_" + s[1]):
				var hand := sk.find_bone(s[0] + "Hand")
				_reach(sk, g, sk.find_bone(s[0] + "Arm"), sk.find_bone(s[0] + "ForeArm"), hand, f["hand_" + s[1]], (f.elbow as Vector3) * m)
				if f.has("flat_hands"):   # palms down (as in the T-pose), fingers forward
					_turn_from(sk, g, hand, Basis(Vector3.UP, -PI * 0.5 * s[2]) * sk.get_bone_global_rest(hand).basis * g[hand].basis.inverse())
				if f.has("hold_hands"):   # laid on the other's back: fingers inward, palm to himself
					var fin := Vector3(-s[2], -0.15, 0.1).normalized()
					var palm := (Vector3.FORWARD - fin * Vector3.FORWARD.dot(fin)).normalized()
					var was := Basis(Vector3(s[2], 0, 0), Vector3.DOWN, Vector3(s[2], 0, 0).cross(Vector3.DOWN))
					_turn_from(sk, g, hand, Basis(fin, palm, fin.cross(palm)) * was.inverse() * sk.get_bone_global_rest(hand).basis * g[hand].basis.inverse())
		out.position_track_insert_key(ht, t, sk.get_bone_global_rest(sk.get_bone_parent(hips)).affine_inverse() * g[hips].origin if sk.get_bone_parent(hips) >= 0 else g[hips].origin)
		for b in sk.get_bone_count():
			var p := sk.get_bone_parent(b)
			var local := (g[p].basis.inverse() * g[b].basis) if p >= 0 else g[b].basis
			out.rotation_track_insert_key(tr[b], t, local.get_rotation_quaternion())
	lib.add_animation(id if id.begins_with("f_") else "m_" + id, out)
	print("made ", id)

static func _about(frame: Basis, turn: Basis) -> Basis:
	return frame * turn * frame.inverse()

## Turns bone `b` and everything under it by `turn` (skeleton space) about its joint, or moves it to `to`.
func _turn_from(sk: Skeleton3D, g: Array[Transform3D], b: int, turn: Basis, to := Vector3.INF) -> void:
	var o := g[b].origin
	var dest := o if to == Vector3.INF else to
	for x in range(b, sk.get_bone_count()):
		var y := x
		while y > b:
			y = sk.get_bone_parent(y)
		if y == b:
			g[x] = Transform3D(turn * g[x].basis, dest + turn * (g[x].origin - o))

func _reach(sk: Skeleton3D, g: Array[Transform3D], a: int, b: int, c: int, target: Vector3, pole: Vector3) -> void:
	var o := g[a].origin
	var la := o.distance_to(g[b].origin)
	var lb := g[b].origin.distance_to(g[c].origin)
	var to := target - o
	var d := clampf(to.length(), absf(la - lb) + 0.01, la + lb - 0.004)
	var dir := to.normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var side := (pole - dir * pole.dot(dir)).normalized()
	var mid := o + dir * x + side * sqrt(maxf(la * la - x * x, 0.0))
	_turn_from(sk, g, a, Basis(Quaternion((g[b].origin - o).normalized(), (mid - o).normalized())))
	_turn_from(sk, g, b, Basis(Quaternion((g[c].origin - g[b].origin).normalized(), (o + dir * d - g[b].origin).normalized())))
