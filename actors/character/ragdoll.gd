class_name Ragdoll
extends SkeletonModifier3D
## A body that physics has: killed, run over or hurled by a power, somebody falls the way he was
## hit, over kerbs and down stairs. Who still lives gets up again: his own pose runs over into the
## getting-up clip. Built of rigid bodies from the skeleton as he stands at that moment (any size of
## person); after all clips, so nothing else has to know about it. While he is down the pawn
## goes where the body goes. A dead one that lies still costs nothing: only its pose is kept.

signal up                      ## he stands again

enum Phase { NONE, DOWN, LYING, RISE }

## bone, joint where the piece ends, piece it hangs on, radius (m), mass (kg), joint: cone swing and
## twist (degrees), or hinge range; and the middle of the cone: how far the piece is turned out of
## the skeleton's own stance (about its x, y, z in degrees; the left side, mirrored for the right)
const PARTS := [
	["Hips", "Spine1", -1, 0.13, 15.0, [], Vector3.ZERO],
	["Spine1", "Neck", 0, 0.14, 24.0, [24.0, 20.0], Vector3(19, 0, 0)],
	["Head", "", 1, 0.105, 5.0, [28.0, 45.0], Vector3(17, 0, 0)],
	["LeftArm", "LeftForeArm", 1, 0.05, 2.6, [72.0, 50.0], Vector3(0, -40, -45)],
	["LeftForeArm", "LeftHand", 3, 0.042, 2.2, [135.0], Vector3(0, -1, 0)],
	["RightArm", "RightForeArm", 1, 0.05, 2.6, [72.0, 50.0], Vector3(0, -40, -45)],
	["RightForeArm", "RightHand", 5, 0.042, 2.2, [135.0], Vector3(0, -1, 0)],
	["LeftUpLeg", "LeftLeg", 0, 0.075, 9.0, [48.0, 22.0], Vector3(-32, 0, 6)],
	["LeftLeg", "LeftFoot", 7, 0.055, 5.0, [130.0], Vector3(1, 0, 0)],
	["RightUpLeg", "RightLeg", 0, 0.075, 9.0, [48.0, 22.0], Vector3(-32, 0, 6)],
	["RightLeg", "RightFoot", 9, 0.055, 5.0, [130.0], Vector3(1, 0, 0)],
]
const LOOSE: Array[StringName] = [&"Spine", &"Spine2", &"Neck", &"Neck1", &"Neck2", &"LeftShoulder", &"RightShoulder", &"LeftFoot", &"RightFoot", &"LeftHand", &"RightHand"]
const MOST := 7                ## bodies moving at once: more fall with a clip
const TOP_SPEED := 17.0
const SLAM := 6.5              ## m/s into something hard: it hurts
const STILL := 0.45            ## m/s: he has come to rest
const DOWN_FOR := 0.9          ## s a living one stays down at least
const CLIP := &"KnockedDownQuick"
## Getting up in CLIP: where it starts, how fast, which way the head lies then and where the hips are
## (the model's own x and z), on his back and on his front.
const FROM_BACK := [2.9, 1.75, Vector2(-0.3, -0.35), Vector2(-0.14, -0.3)]
const FROM_FRONT := [4.55, 1.45, Vector2(-0.5, 0.15), Vector2(-0.05, -0.16)]
const STANDS := 6.35
const INTO := 0.5              ## s from the lying pose into the clip
const OUT_OF := 0.3            ## s from the clip into whatever he does next

static var live := 0

var pawn: CharacterPawn
var phase := Phase.NONE
var held := Vector3.INF        ## a power holds him there
var thrower: CharacterPawn     ## who hurled him: he answers for what the wall does
var slammed := false
var bodies: Array[RigidBody3D] = []
var _bones: PackedInt32Array = []
var _loose: PackedInt32Array = []
var _joints: Array[RID] = []
var _box: Node3D
var _pose := {}                ## bone -> its rotation as he lies
var _begin := {}               ## the loose bones' rotation when he fell
var _hips := Transform3D.IDENTITY          ## the hips in the world
var _t := 0.0
var _calm := 0.0
var _secs := DOWN_FOR
var _was := Vector3.ZERO
var _hurled := 0.0             ## s in which he can still knock somebody over
var _floor := 0.0
var _layers := Vector2i.ZERO
var _corpse := false
var _clip: Animation
var _tracks := {}              ## bone -> track of the clip
var _hip_track := -1
var _how: Array = FROM_BACK
var _counted := false

func _ready() -> void:
	active = false
	set_physics_process(false)

func _exit_tree() -> void:
	_drop()

func down() -> bool:
	return phase == Phase.DOWN or phase == Phase.LYING

func busy() -> bool:
	return phase != Phase.NONE

## He falls at `v` (m/s), hit at `at`; one who is down already is hurled again. False if he
## can't just now (too many, no floor): then somebody has to do it with a clip.
func fall(v: Vector3, at := Vector3.INF, secs := DOWN_FOR) -> bool:
	v = v.limit_length(TOP_SPEED)
	_secs = secs
	if phase == Phase.DOWN:
		_corpse = pawn.health.dead
		_push(v, at)
		return true
	if phase == Phase.LYING or live >= MOST or not _floor_near():
		return false
	var sk := get_skeleton()
	if sk == null:
		return false
	if phase == Phase.NONE:
		_layers = Vector2i(pawn.collision_layer, pawn.collision_mask)
	_corpse = pawn.health.dead
	_build(sk)
	pawn.suspended = true
	pawn.velocity = Vector3.ZERO
	pawn.collision_layer = 0
	if pawn.weapons != null:
		pawn.weapons.break_off()
	phase = Phase.DOWN
	active = true
	set_physics_process(true)
	_t = 0.0
	_calm = 0.0
	held = Vector3.INF
	slammed = false
	_push(v, at)
	return true

func _push(v: Vector3, at: Vector3) -> void:
	var near := 1
	if at != Vector3.INF:
		for i in bodies.size():
			if bodies[i].global_position.distance_to(at) < bodies[near].global_position.distance_to(at):
				near = i
	for i in bodies.size():
		bodies[i].sleeping = false
		bodies[i].linear_velocity = v * (0.85 if i != near else 1.0)
	# struck off centre he turns
	var arm := (at if at != Vector3.INF else pawn.global_position + Vector3.UP * 1.3) - bodies[0].global_position
	var spin := (arm.limit_length(0.6).cross(v) * 1.6).limit_length(6.0)
	for i: int in [0, 1, 2]:
		bodies[i].angular_velocity = spin
	var across := get_skeleton().global_basis.x.normalized()
	for i: int in [7, 9]:   # his knees give way, one before the other
		var k := randf_range(2.0, 5.5)
		bodies[i].angular_velocity = -across * k
		bodies[i + 1].angular_velocity = across * k * 1.4
	_t = 0.0
	_calm = 0.0
	_was = v
	slammed = false
	_hurled = 1.2 if v.length() > 8.0 else 0.0

func _floor_near() -> bool:
	if not pawn.is_inside_tree() or pawn.motor.swimming():
		return false
	var p := pawn.global_position + Vector3.UP
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 40.0, Layers.WORLD_STATIC | Layers.TERRAIN, [pawn.get_rid()]))
	if hit.is_empty():
		return false
	_floor = hit.position.y
	return true

# --- building ---------------------------------------------------------------------------------------

func _build(sk: Skeleton3D) -> void:
	var world := sk.global_transform
	var size := world.basis.get_scale().x
	_bones.resize(PARTS.size())
	_loose.clear()
	_begin.clear()
	for n in LOOSE:
		var b := sk.find_bone(n)
		if b >= 0:
			_loose.append(b)
			_begin[b] = _pose[b] if phase == Phase.RISE and _pose.has(b) else sk.get_bone_pose_rotation(b)
	_box = Node3D.new()
	_box.name = "Fallen"
	_box.top_level = true
	pawn.get_parent().add_child(_box)
	bodies.clear()
	var stance: Array[Transform3D] = []    # as the skeleton was made, in metres
	var poses := _now(sk)
	for i in PARTS.size():
		var row: Array = PARTS[i]
		var bone := sk.find_bone(row[0])
		_bones[i] = bone
		var g := sk.get_bone_global_rest(bone)
		stance.append(Transform3D(g.basis.orthonormalized(), g.origin * size))
		var b := RigidBody3D.new()
		b.name = row[0]
		b.mass = row[4]
		b.collision_layer = 0
		b.collision_mask = Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
		b.linear_damp = 0.05
		b.angular_damp = 1.4
		b.continuous_cd = i < 2
		b.physics_material_override = _skin()
		_shapes(sk, b, i, stance[i], size)
		_box.add_child(b)
		b.global_transform = Transform3D((world.basis * (poses[bone] as Transform3D).basis).orthonormalized(), world * (poses[bone] as Transform3D).origin)
		b.reset_physics_interpolation()
		bodies.append(b)
	for i in range(1, PARTS.size()):
		_join(sk, i, stance, size)
	live += 1
	_counted = true

static var _mat: PhysicsMaterial
static func _skin() -> PhysicsMaterial:
	if _mat == null:
		_mat = PhysicsMaterial.new()
		_mat.friction = 0.85
		_mat.bounce = 0.05
	return _mat

## Every bone as it is shown now (getting up, that is this node's own doing).
func _now(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for i in sk.get_bone_count():
		var p := sk.get_bone_pose(i)
		if phase == Phase.RISE and _pose.has(i):
			p.basis = Basis(_pose[i] as Quaternion)
		var up_ := sk.get_bone_parent(i)
		if phase == Phase.RISE and up_ < 0:
			out[i] = sk.global_transform.affine_inverse() * _hips
		else:
			out[i] = (out[up_] as Transform3D) * p if up_ >= 0 else p
	return out

func _shapes(sk: Skeleton3D, b: RigidBody3D, i: int, at: Transform3D, size: float) -> void:
	var row: Array = PARTS[i]
	var inv := at.affine_inverse()
	if row[1] == "":
		var ball := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = row[3] * size
		ball.shape = s
		ball.position = inv * (at.origin + Vector3(0, 0.09, 0.02) * size)
		b.add_child(ball)
		return
	var end := sk.get_bone_global_rest(sk.find_bone(row[1])).origin * size
	if String(row[0]).ends_with("ForeArm"):   # with the hand
		end += (end - at.origin).normalized() * 0.11 * size
	_capsule(b, inv, at.origin, end, row[3] * size)
	if row[0] == "Hips":   # as wide as he is
		_capsule(b, inv, at.origin + Vector3(-0.09, -0.02, 0) * size, at.origin + Vector3(0.09, -0.02, 0) * size, 0.1 * size)
	elif row[0] == "Spine1":
		_capsule(b, inv, at.origin + Vector3(-0.11, 0.14, 0) * size, at.origin + Vector3(0.11, 0.14, 0) * size, 0.09 * size)
	elif String(row[1]).ends_with("Foot"):
		_capsule(b, inv, end + Vector3(0, -0.02, 0), sk.get_bone_global_rest(sk.find_bone(String(row[1]).replace("Foot", "ToeBase"))).origin * size + Vector3(0, 0, 0.05), 0.035 * size)

static func _capsule(b: RigidBody3D, inv: Transform3D, from: Vector3, to: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = r
	var a := inv * from
	var e := inv * to
	c.height = maxf(a.distance_to(e) + r, r * 2.02)
	cs.shape = c
	var y := (e - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	cs.transform = Transform3D(Basis(x, y, x.cross(y)), (a + e) * 0.5)
	b.add_child(cs)

func _join(sk: Skeleton3D, i: int, stance: Array[Transform3D], size: float) -> void:
	var row: Array = PARTS[i]
	var on: int = row[2]
	var at := stance[i].origin
	var right := String(row[0]).begins_with("Right")
	var turn: Vector3 = row[6]
	var limits: Array = row[5]
	var j := PhysicsServer3D.joint_create()
	var end := sk.get_bone_global_rest(sk.find_bone(row[1])).origin * size if row[1] != "" else at + Vector3.UP * 0.1
	var along := (end - at).normalized()
	var a := bodies[on].get_rid()
	var b := bodies[i].get_rid()
	if limits.size() == 1:   # elbow, knee: a hinge about `turn`, straight as the skeleton stands
		var axis := turn * (Vector3(1, -1, 1) if right else Vector3.ONE)
		axis = (axis - along * axis.dot(along)).normalized()
		var f := Transform3D(Basis(along, axis.cross(along), axis), at)
		PhysicsServer3D.joint_make_hinge(j, a, stance[on].affine_inverse() * f, b, stance[i].affine_inverse() * f)
		PhysicsServer3D.hinge_joint_set_flag(j, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, -deg_to_rad(limits[0]))
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, deg_to_rad(3.0))
	else:
		if right:
			turn = Vector3(turn.x, -turn.y, -turn.z)
		var mid := Basis.from_euler(turn * PI / 180.0, EULER_ORDER_ZYX)
		var x := mid * along
		var y := x.cross(Vector3.BACK if absf(x.z) < 0.9 else Vector3.UP).normalized()
		var f := Transform3D(Basis(x, y, x.cross(y)), at)
		var turned := Transform3D(mid * stance[i].basis, at)
		PhysicsServer3D.joint_make_cone_twist(j, a, stance[on].affine_inverse() * f, b, turned.affine_inverse() * f)
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, deg_to_rad(limits[0]))
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, deg_to_rad(limits[1]))
	PhysicsServer3D.joint_disable_collisions_between_bodies(j, true)
	_joints.append(j)

## Takes the rigid bodies out of the world; the pose stays.
func _drop() -> void:
	for j in _joints:
		PhysicsServer3D.free_rid(j)
	_joints.clear()
	if is_instance_valid(_box):
		_box.queue_free()
	_box = null
	bodies.clear()
	if _counted:
		live -= 1
		_counted = false

# --- while he is down -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _corpse and pawn.health.dead:
		_corpse = true
	if _corpse and not pawn.health.dead:   # brought back to life somewhere else
		stop()
		return
	_t += delta
	if phase == Phase.RISE:
		if _t >= _rise_time() + OUT_OF:
			stop()
			up.emit()
		return
	if phase != Phase.DOWN:
		return
	var hips := bodies[0]
	if held != Vector3.INF:
		for b in bodies:
			b.sleeping = false
		hips.linear_velocity = ((held - hips.global_position) * 7.0).limit_length(15.0)
		bodies[1].linear_velocity = bodies[1].linear_velocity.lerp(hips.linear_velocity, 0.3)
		_t = 0.0
		_was = hips.linear_velocity
		_follow()
		return
	for b in bodies:
		b.angular_damp = lerpf(1.4, 5.0, clampf(_t - 0.8, 0.0, 1.0))   # (he doesn't roll for ever)
	_hurled -= delta
	_hard_landing()
	_follow()
	_calm = _calm + delta if hips.linear_velocity.length() < STILL and bodies[2].linear_velocity.length() < STILL * 2.0 else 0.0
	if hips.global_position.y < _floor - 60.0:   # out of the world
		stop()
	elif _corpse:
		if _calm > 0.6 or _t > 8.0:
			_settle()
	elif _calm > 0.2 and _t > _secs or _t > 5.0:
		_rise()

func _follow() -> void:
	var h := bodies[0].global_position
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h + Vector3.UP * 0.15, h + Vector3.DOWN * 0.95, Layers.WORLD_STATIC | Layers.TERRAIN))
	pawn.global_position = Vector3(h.x, hit.position.y if not hit.is_empty() else h.y - 0.95, h.z)
	pawn.velocity = Vector3.ZERO

## Against a wall, or into somebody.
func _hard_landing() -> void:
	var v := bodies[1].linear_velocity
	var lost := (_was - v).length()
	if not slammed and _was.length() > SLAM and lost > _was.length() * 0.5 and _t > 0.04:
		slammed = true
		var at := bodies[1].global_position
		var fx := pawn.get_parent()
		Sfx.play(fx, &"kick_hit", at, 3.0, 0.1)
		Burst.spawn(fx, at, 0.7, Color(0.75, 0.7, 0.62))
		if thrower != null and is_instance_valid(thrower) and not pawn.health.dead:
			pawn.health.apply_damage(DamageEvent.make(clampf(_was.length() * 1.6, 8.0, 28.0), DamageEvent.Type.FALL, thrower, at, _was.normalized() * 3.0))
	_was = _was.lerp(v, 0.5) if _t < 0.05 else v
	if _hurled > 0.0 and v.length() > 5.0 and thrower != null and is_instance_valid(thrower) and thrower.weapons != null:
		for hb in thrower.weapons.hurtboxes_near(bodies[1].global_position, 0.55):
			var other := hb.health.actor() as CharacterPawn if hb.health != null else null
			if other == null or other == pawn or other == thrower or other.health.dead or thrower.weapons.is_ally(hb) or other.fallen():
				continue
			other.health.apply_damage(DamageEvent.make(12.0, DamageEvent.Type.EXPLOSION, thrower, hb.global_position, v.normalized() * 4.0))
			other.fall(v * 0.6 + Vector3.UP, hb.global_position, thrower)
			_hurled = 0.0
			return

## Lies still: only the pose stays.
func _settle() -> void:
	phase = Phase.LYING
	_drop()

func stop() -> void:
	_drop()
	if phase == Phase.NONE:
		return
	phase = Phase.NONE
	active = false
	set_physics_process(false)
	pawn.suspended = false
	pawn.collision_layer = _layers.x
	pawn.collision_mask = _layers.y
	held = Vector3.INF
	thrower = null

# --- getting up -----------------------------------------------------------------------------------------

func _rise_time() -> float:
	return (STANDS - float(_how[0])) / float(_how[1])

func _rise() -> void:
	var sk := get_skeleton()
	_clip = CharacterAnimator.clip(CLIP)
	if _clip == null:
		stop()
		return
	if _tracks.is_empty():
		for t in _clip.get_track_count():
			var b := sk.find_bone(_clip.track_get_path(t).get_concatenated_subnames())
			if b < 0:
				continue
			if _clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				_tracks[b] = t
			elif _clip.track_get_type(t) == Animation.TYPE_POSITION_3D and sk.get_bone_parent(b) < 0:
				_hip_track = t
	var hips := bodies[0].global_transform
	var front := hips.basis * (sk.get_bone_global_rest(_bones[0]).basis.orthonormalized().inverse() * Vector3.BACK)
	_how = FROM_BACK if front.y > -0.1 else FROM_FRONT
	var head := (bodies[2].global_position - hips.origin) * Vector3(1, 0, 1)
	if head.length() < 0.2:   # sits against a wall
		head = -front * Vector3(1, 0, 1)
	var lies: Vector2 = _how[2]
	var yaw := atan2(head.x, head.z) - atan2(lies.x, lies.y) - PI
	var off: Vector2 = _how[3]
	var at := hips.origin - Basis(Vector3.UP, yaw + PI) * Vector3(off.x, 0, off.y)
	at.y = pawn.global_position.y
	_hips = hips
	pawn.collision_layer = _layers.x
	pawn.collision_mask = _layers.y
	if not _room(at):
		at = pawn.global_position
	pawn.teleport(at + Vector3.UP * 0.02, yaw)
	_drop()
	phase = Phase.RISE
	_t = 0.0

func _room(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := pawn.get_node(^"Shape") as CollisionShape3D
	q.shape = shape.shape
	q.transform = Transform3D(Basis(), at + shape.position + Vector3.UP * 0.15)
	q.collision_mask = Layers.WORLD_STATIC
	return pawn.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# --- what is shown ----------------------------------------------------------------------------------------

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or phase == Phase.NONE:
		return
	var world := sk.get_global_transform_interpolated()
	match phase:
		Phase.DOWN:
			if bodies.is_empty() or not bodies[0].is_inside_tree():
				return
			var back := world.basis.orthonormalized().inverse()
			var easy := smoothstep(0.0, 0.5, _t) if held == Vector3.INF else 1.0
			for b in _loose:
				var r := (_begin[b] as Quaternion).slerp(sk.get_bone_rest(b).basis.get_rotation_quaternion(), easy)
				_pose[b] = r
				sk.set_bone_pose_rotation(b, r)
			for i in bodies.size():
				var bone := _bones[i]
				var g := bodies[i].get_global_transform_interpolated()
				var up_ := sk.get_bone_parent(bone)
				var over := sk.get_bone_global_pose(up_).basis.orthonormalized() if up_ >= 0 else Basis.IDENTITY
				_pose[bone] = (over.inverse() * back * g.basis).orthonormalized().get_rotation_quaternion()
				sk.set_bone_pose_rotation(bone, _pose[bone])
				if i == 0:
					_hips = g
					sk.set_bone_pose_position(bone, world.affine_inverse() * g.origin)
		Phase.LYING:
			_show_pose(sk, world, 1.0)
		Phase.RISE:
			var ct := minf(float(_how[0]) + _t * float(_how[1]), STANDS)
			var into := smoothstep(0.0, INTO, _t)
			var out := 1.0 - smoothstep(0.0, OUT_OF, _t - _rise_time())
			for b: int in _tracks:
				var q := _clip.rotation_track_interpolate(_tracks[b], ct)
				if _pose.has(b) and into < 1.0:
					var from: Quaternion = _pose[b]
					if b == _bones[0]:
						from = (world.basis.orthonormalized().inverse() * _hips.basis).get_rotation_quaternion()
					q = from.slerp(q, into)
				sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, out))
			if _hip_track >= 0:
				var p := _clip.position_track_interpolate(_hip_track, ct) * sk.motion_scale
				p = (world.affine_inverse() * _hips.origin).lerp(p, into)
				sk.set_bone_pose_position(_bones[0], sk.get_bone_pose_position(_bones[0]).lerp(p, out))

func _show_pose(sk: Skeleton3D, world: Transform3D, w: float) -> void:
	for b: int in _pose:
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(_pose[b], w))
	sk.set_bone_pose_rotation(_bones[0], (world.basis.orthonormalized().inverse() * _hips.basis).orthonormalized().get_rotation_quaternion())
	sk.set_bone_pose_position(_bones[0], world.affine_inverse() * _hips.origin)
