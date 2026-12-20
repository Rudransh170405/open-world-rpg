class_name WeaponHolder
extends Node
## The weapons a pawn carries and the one in its hands (Architecture §3.7). Any controller drives
## it through PawnIntent (aim, fire, reload, switch, aim ray); the pawn calls tick() each physics
## step. Hitscan: the aim ray finds the aim point, then a ray from the muzzle to that point decides
## what is really hit, so a gun can't shoot through a wall the camera sees past.
## Melee: the MeleeSet picks a move per press (punch or kick string, clinch, running moves); a
## sphere query at the move's reach and height during its hit window hits each target once.

signal fired(muzzle: Vector3, end: Vector3, hit: Dictionary)
signal swung(move: MeleeMove, step: int)
signal hit_landed(target: Node, dealt: float, melee: bool, finisher: bool, killed: bool)
signal reload_started(time: float)
signal reload_finished
signal switched(def: WeaponDef)
signal recoil(pitch_deg: float, yaw_deg: float)
signal dry_fired

## What a shot can stop on. Hurtboxes are areas; props, cars and the world are bodies.
const SHOT_MASK := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE | Layers.HURTBOX
const COOLDOWN_EPS := 0.001   ## float slack so a 0.1 s interval is 6 ticks, not 7
const SWITCH_TIME := 0.25      ## s before a new weapon can fire
const AIM_POSE_HOLD := 1.0     ## s the arm stays raised after a hip-fire shot
## Gun placement in the right fist bone (Quaternius rig): the bone's +Y runs along the forearm,
## +Z points up out of the back of the hand. The gun model's barrel is +X, its top is +Y.
const GRIP_BASIS := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
const GRIP_OFFSET := Vector3(0.0, 0.02, 0.03)   ## m, in the bone frame (forward, up)
const HAND_BONE := "RightHand"

@export var weapons: Array[WeaponDef] = []
@export var start_index := 0
## The fighting style used by punches with fists and kicks with any weapon.
@export var melee: MeleeSet
## Chest height above the pawn origin: melee centre and fallback muzzle.
@export var chest_height := 1.13

var index := -1
var mag := PackedInt32Array()
var reserve := PackedInt32Array()
var aiming := false
var rng := RandomNumberGenerator.new()
var shots := 0                 ## total shots fired (tests, perf)

var _cooldown := 0.0
var _reload_left := -1.0
var _swing_t := -1.0
var _swing_hits: Array[HealthComponent] = []
var _combo := -1               ## step of the current/last swing in its string (0-based)
var _combo_left := 0.0         ## s left to continue the string
var swing_move: MeleeMove      ## the move being played (kept after it ends: the last move)
var swing_finisher := false
var finishers_done := 0        ## strings finished: picks the next kick finisher
var swing_dir := Vector3.ZERO  ## horizontal direction of the current swing
var swing_target: Node3D = null ## the actor the swing locked on to (or null)
var _approach_left := -1.0     ## s left to rush in to a locked target before the move starts
var _bloom := 0.0
var _pose_hold := 0.0
var _exclude: Array[RID] = []
var _hand: BoneAttachment3D
var _model: Node3D
var _muzzle: Marker3D
var _last_aim_dir := Vector3.FORWARD

func _ready() -> void:
	for w in weapons:
		mag.append(w.magazine)
		reserve.append(w.reserve_start)
	if not weapons.is_empty():
		equip(clampi(start_index, 0, weapons.size() - 1))
	var fx := ShotFx.new()
	fx.name = "ShotFx"
	add_child(fx)
	fx.bind(self)

func pawn() -> Node3D:
	return get_parent() as Node3D

func current() -> WeaponDef:
	return weapons[index] if index >= 0 and index < weapons.size() else null

func ammo() -> int:
	return mag[index] if index >= 0 else 0

func reserve_ammo() -> int:
	return reserve[index] if index >= 0 else 0

func is_reloading() -> bool:
	return _reload_left >= 0.0

func is_swinging() -> bool:
	return _swing_t >= 0.0 or _approach_left >= 0.0

## True while rushing in to a locked target, before the move's clip starts.
func approaching() -> bool:
	return _approach_left >= 0.0

## Gun raised: aiming, or just fired from the hip.
func gun_raised() -> bool:
	var w := current()
	return w != null and not w.is_melee() and (aiming or _pose_hold > 0.0) and not is_reloading()

func spread_deg() -> float:
	var w := current()
	if w == null:
		return 0.0
	return (w.aim_spread_deg if aiming else w.hip_spread_deg) + _bloom

func equip(i: int) -> void:
	if i < 0 or i >= weapons.size() or i == index:
		return
	index = i
	_reload_left = -1.0
	_swing_t = -1.0
	_approach_left = -1.0
	_cooldown = SWITCH_TIME
	_bloom = 0.0
	_pose_hold = 0.0
	_show_model()
	switched.emit(current())

func cycle(step: int) -> void:
	if weapons.size() > 1:
		equip(posmod(index + step, weapons.size()))

func give_ammo(i: int, amount: int) -> void:
	reserve[i] += amount

func tick(delta: float, intent: PawnIntent) -> void:
	var w := current()
	if w == null:
		return
	if intent.switch_weapon != 0:
		cycle(intent.switch_weapon)
		w = current()
	if intent.select_weapon >= 0:
		equip(intent.select_weapon)
		w = current()
	aiming = intent.aim
	if intent.aim_direction.length_squared() > 0.0001:
		_last_aim_dir = intent.aim_direction.normalized()
	_cooldown = maxf(_cooldown - delta, 0.0)
	_combo_left = maxf(_combo_left - delta, 0.0)
	_pose_hold = maxf(_pose_hold - delta, 0.0)
	_bloom = maxf(_bloom - w.bloom_decay_deg * delta, 0.0)

	if is_reloading():
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()
	elif intent.reload_pressed:
		start_reload()

	if is_swinging():
		_tick_swing(delta)

	var ready := _cooldown <= COOLDOWN_EPS and not is_reloading() and not is_swinging()
	if intent.kick_pressed and ready and melee != null:
		_start_swing(intent, MeleeMove.Kind.KICK)
		return
	var wants := intent.fire_pressed or (w.automatic and intent.fire_held)
	if wants and ready:
		if w.is_melee():
			if melee != null:
				_start_swing(intent, MeleeMove.Kind.PUNCH)
		elif mag[index] > 0:
			_fire_hitscan(intent)
		elif intent.fire_pressed:
			dry_fired.emit()
			start_reload()

func start_reload() -> bool:
	var w := current()
	if w == null or not w.uses_ammo() or is_reloading():
		return false
	if mag[index] >= w.magazine or reserve[index] <= 0:
		return false
	_reload_left = w.reload_time
	reload_started.emit(w.reload_time)
	return true

func _finish_reload() -> void:
	var w := current()
	var take := mini(w.magazine - mag[index], reserve[index])
	mag[index] += take
	reserve[index] -= take
	_reload_left = -1.0
	reload_finished.emit()

# --- hitscan --------------------------------------------------------------------------------

func muzzle_position() -> Vector3:
	if _muzzle != null and _muzzle.is_inside_tree():
		return _muzzle.global_position
	var p := pawn()
	return p.global_position + Vector3.UP * chest_height - p.global_basis.z * 0.4

func _fire_hitscan(intent: PawnIntent) -> void:
	var w := current()
	var p := pawn()
	var origin := intent.aim_origin
	var dir := intent.aim_direction
	if dir.length_squared() < 0.0001:   # no aim ray given: straight ahead from the chest
		origin = p.global_position + Vector3.UP * chest_height
		dir = -p.global_basis.z
	dir = _spread(dir.normalized(), deg_to_rad(spread_deg()))
	var space := p.get_world_3d().direct_space_state
	var far := origin + dir * w.max_range
	var aim_hit := _ray(space, origin, far)
	var aim_point: Vector3 = aim_hit.position if not aim_hit.is_empty() else far
	var muzzle := muzzle_position()
	var to := aim_point - muzzle
	var hit := {}
	if to.length() > 0.01:
		hit = _ray(space, muzzle, muzzle + to.normalized() * (to.length() + 0.05))
		if hit.is_empty() and not aim_hit.is_empty():
			hit = aim_hit
	var end: Vector3 = hit.position if not hit.is_empty() else aim_point
	if not hit.is_empty():
		_apply_hit(hit, (end - muzzle).normalized(), muzzle.distance_to(end))
	mag[index] -= 1
	shots += 1
	_cooldown = w.fire_interval
	_bloom = minf(_bloom + w.bloom_per_shot_deg, w.bloom_max_deg)
	_pose_hold = AIM_POSE_HOLD
	recoil.emit(w.recoil_pitch_deg, rng.randf_range(-w.recoil_yaw_deg, w.recoil_yaw_deg))
	fired.emit(muzzle, end, hit)
	Events.shot_fired.emit(muzzle, p, w.loudness)

func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, SHOT_MASK, _exclusions())
	q.collide_with_areas = true
	return space.intersect_ray(q)

func _apply_hit(hit: Dictionary, dir: Vector3, distance: float) -> void:
	var w := current()
	var c: Object = hit.collider
	var pos: Vector3 = hit.position
	if c is Hurtbox:
		var e := DamageEvent.make(w.damage_at(distance), DamageEvent.Type.BULLET, pawn(), pos, dir * w.impulse)
		var dealt := (c as Hurtbox).receive(e)
		hit_landed.emit(c, dealt, false, false, (c as Hurtbox).health != null and (c as Hurtbox).health.dead)
	elif c is RigidBody3D:
		var b := c as RigidBody3D
		b.apply_impulse(dir * w.impulse, pos - b.global_position)
	elif c is Node and (c as Node).has_method("take_hit"):
		(c as Node).call("take_hit", DamageEvent.make(w.damage_at(distance), DamageEvent.Type.BULLET, pawn(), pos, dir * w.impulse))

## A random direction inside a cone of half-angle `angle` around `dir` (uniform over the disc).
func _spread(dir: Vector3, angle: float) -> Vector3:
	if angle <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var r := tan(angle) * sqrt(rng.randf())
	var a := rng.randf() * TAU
	return (dir + side * cos(a) * r + up * sin(a) * r).normalized()

func _exclusions() -> Array[RID]:
	if _exclude.is_empty():
		var p := pawn()
		if p is CollisionObject3D:
			_exclude.append((p as CollisionObject3D).get_rid())
		for n in p.find_children("*", "Hurtbox", true, false):
			_exclude.append((n as Hurtbox).get_rid())
	return _exclude

## Call when the pawn's hurtboxes change (they are collected once).
func refresh_exclusions() -> void:
	_exclude.clear()

# --- melee ------------------------------------------------------------------------------------

func _start_swing(intent: PawnIntent, kind: MeleeMove.Kind) -> void:
	_combo = _combo + 1 if _combo_left > 0.0 and not swing_finisher else 0
	# Swing where the player is steering, else where the body already faces (aiming: the aim).
	var p := pawn()
	var want := Vector3(intent.move.x, 0, intent.move.z)
	if aiming and intent.aim_direction.length_squared() > 0.0001:
		want = Vector3(intent.aim_direction.x, 0, intent.aim_direction.z)
	if want.length_squared() < 0.01:
		want = -p.global_basis.z
	want.y = 0.0
	swing_dir = want.normalized()
	swing_target = find_melee_target(swing_dir)
	var clinch := false
	if swing_target != null:
		swing_dir = _flat_dir_to(swing_target)
		clinch = _flat_distance(swing_target) <= melee.clinch_range
	var sprinting := intent.sprint and Vector2(intent.move.x, intent.move.z).length() > 0.5
	swing_move = melee.pick(kind, _combo, clinch, sprinting, finishers_done)
	if swing_move == null:
		return
	swing_finisher = swing_move.finisher
	if swing_finisher:
		finishers_done += 1
	_swing_hits.clear()
	# Out of range of a locked target: rush in first, then play the move (Architecture §3.7).
	if swing_target != null and _flat_distance(swing_target) > swing_move.contact + 0.05:
		_approach_left = melee.approach_time
		_combo_left = _approach_left + swing_move.recover + melee.combo_window
	else:
		_begin_move()

func _begin_move() -> void:
	_approach_left = -1.0
	_swing_t = 0.0
	_cooldown = swing_move.recover
	_combo_left = _cooldown + melee.combo_window
	swung.emit(swing_move, _combo)

## The nearest living actor with hurtboxes within lock range and angle of `dir`.
func find_melee_target(dir: Vector3) -> Node3D:
	if melee == null or melee.lock_range <= 0.0:
		return null
	var p := pawn()
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = melee.lock_range
	q.shape = sphere
	q.transform = Transform3D(Basis(), p.global_position + Vector3.UP)
	q.collision_mask = Layers.HURTBOX
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = _exclusions()
	var best: Node3D = null
	var best_score := INF
	var cos_max := cos(deg_to_rad(melee.lock_angle_deg))
	for r in p.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hb := r.collider as Hurtbox
		if hb == null or hb.health == null or hb.health.dead:
			continue
		var actor := hb.health.actor() as Node3D
		if actor == null or actor == p:
			continue
		var to := actor.global_position - p.global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.01 or d > melee.lock_range:
			continue
		var c := to.normalized().dot(dir)
		if c < cos_max:
			continue
		var score := d * (2.0 - c)   # near and straight ahead wins
		if score < best_score:
			best_score = score
			best = actor
	return best

func _flat_dir_to(n: Node3D) -> Vector3:
	var to := n.global_position - pawn().global_position
	to.y = 0.0
	return to.normalized() if to.length_squared() > 0.0001 else swing_dir

func _flat_distance(n: Node3D) -> float:
	var to := n.global_position - pawn().global_position
	to.y = 0.0
	return to.length()

## Move amount while stepping into the locked target, 0 when not lunging.
func lunge_amount() -> float:
	if approaching():
		return 1.0
	return swing_move.lunge if lunging() else 0.0

## True while the swing should step toward its locked target: the rush in, then small steps
## before the hit while still out of contact range (the big heads clip closer than that).
func lunging() -> bool:
	if not is_swinging() or swing_target == null or not is_instance_valid(swing_target):
		return false
	if approaching():
		return true
	return _swing_t < swing_move.hit_start and _flat_distance(swing_target) > swing_move.contact

func _tick_swing(delta: float) -> void:
	var locked := swing_target != null and is_instance_valid(swing_target)
	if locked:
		swing_dir = _flat_dir_to(swing_target)
	if approaching():
		_approach_left -= delta
		# start a little early at speed: the body still slides a bit while it plants
		var v := pawn().get("velocity") as Vector3 if pawn().get("velocity") != null else Vector3.ZERO
		var closing := maxf(v.dot(swing_dir), 0.0) * 0.12
		if not locked or _flat_distance(swing_target) <= swing_move.contact + 0.05 + closing or _approach_left <= 0.0:
			_begin_move()
		return
	_swing_t += delta
	if _swing_t >= swing_move.hit_start and _swing_t <= swing_move.hit_end + delta:
		_melee_query()
	if _swing_t > swing_move.hit_end + delta:
		_swing_t = -1.0
		swing_target = null

func melee_centre() -> Vector3:
	var p := pawn()
	var fwd := swing_dir
	if fwd.length_squared() < 0.0001:
		fwd = -p.global_basis.z
	var m := swing_move
	var reach := m.reach
	if swing_target != null and is_instance_valid(swing_target):
		# locked: hit where the target is, even point-blank
		reach = clampf(_flat_distance(swing_target), 0.3, reach)
	return p.global_position + Vector3.UP * m.height + fwd.normalized() * reach

func _melee_query() -> void:
	var m := swing_move
	var p := pawn()
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = m.radius
	q.shape = sphere
	var centre := melee_centre()
	q.transform = Transform3D(Basis(), centre)
	q.collision_mask = Layers.HURTBOX
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = _exclusions()
	# One hit per victim per move: the head if the move goes for it, else the torso, else a limb.
	var best: Dictionary = {}   # HealthComponent -> Hurtbox
	for r in p.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var hb := r.collider as Hurtbox
		if hb == null or hb.health == null or hb.health in _swing_hits:
			continue
		if not best.has(hb.health) or _part_rank(hb.part, m) < _part_rank((best[hb.health] as Hurtbox).part, m):
			best[hb.health] = hb
	for h: HealthComponent in best:
		var hb: Hurtbox = best[h]
		_swing_hits.append(h)
		var dir := (hb.global_position - p.global_position)
		dir.y = 0.0
		var dmg := melee.base_damage * m.damage_mult
		var e := DamageEvent.make(dmg, DamageEvent.Type.MELEE, p, hb.global_position,
				dir.normalized() * melee.base_impulse * m.impulse_mult)
		e.move = m.id
		e.throw = m.throw
		var dealt := hb.receive(e)
		hit_landed.emit(hb, dealt, true, m.finisher, h.dead)

static func _part_rank(part: Hurtbox.Part, m: MeleeMove) -> int:
	match part:
		Hurtbox.Part.HEAD:
			return 0 if m.aim_head else 1
		Hurtbox.Part.TORSO:
			return 1 if m.aim_head else 0
	return 2

# --- model ------------------------------------------------------------------------------------

func _skeleton() -> Skeleton3D:
	var found := pawn().find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

func _show_model() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
		_muzzle = null
	var w := current()
	if w == null or w.model == null or not is_inside_tree():
		return
	if _hand == null:
		var sk := _skeleton()
		if sk == null or sk.find_bone(HAND_BONE) < 0:
			return
		_hand = BoneAttachment3D.new()
		_hand.name = "RightHand"
		_hand.bone_name = HAND_BONE
		sk.add_child(_hand)
	var holder := Node3D.new()
	holder.name = "Weapon"
	var gun := w.model.instantiate() as Node3D
	holder.add_child(gun)
	var box := _model_aabb(gun)
	# The skeleton's world scale (import root_scale) applies inside the attachment: undo it.
	var world_scale := _hand.get_parent_node_3d().global_basis.get_scale().x
	var s := w.model_length / maxf(box.size.x, 0.0001) / maxf(world_scale, 0.0001)
	# Grip (the model's origin) in the fist, the barrel along the forearm.
	var grip := Vector3.ZERO
	if w.grip_from_back > 0.0:
		grip = Vector3(box.position.x + box.size.x * w.grip_from_back, 0, 0)
	gun.position = -grip
	holder.transform = Transform3D(GRIP_BASIS.scaled(Vector3.ONE * s), GRIP_OFFSET / world_scale)
	_muzzle = Marker3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(box.end.x, box.position.y + box.size.y * 0.8, box.get_center().z) - grip
	holder.add_child(_muzzle)
	_hand.add_child(holder)
	_model = holder

static func _model_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := Transform3D()
		var cur: Node = mi
		while cur != root and cur is Node3D:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b := xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
