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
## A power move reached its hit time: `to` is where it was aimed, `hit` the body under the crosshair.
signal power_fired(move: MeleeMove, from: Vector3, to: Vector3, hit: Hurtbox, charge: float)
signal hit_landed(target: Node, dealt: float, melee: bool, finisher: bool, killed: bool)
signal reload_started(time: float)
signal reload_finished
signal switched(def: WeaponDef)
signal recoil(pitch_deg: float, yaw_deg: float)
signal dry_fired
## A lightning cast struck `to` (from the hand at `from`); `area` > 0: a strike from the sky.
signal cast(from: Vector3, to: Vector3, area: float)
## Lightning came down into the raised weapon at `tip` (a charged move, before its smash).
signal charged(tip: Vector3)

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
var damage_scale := 1.0         ## multiplies everything this holder deals (enemies hit softer)
var mag := PackedInt32Array()
var reserve := PackedInt32Array()
var buffer := 0.0               ## s a press waits for the running move to end (the player's)
var lock_target: Node3D = null  ## whom the player has locked on to: every blow goes there
var _waiting := 0              ## the press that waits: 1 fast, 2 strong
var _wait_left := 0.0
var _last_foe: Node3D = null    ## whom he hit at last: the next blow prefers him
var _last_foe_left := 0.0
var aiming := false             ## aim held with a weapon (or power) that fires at the crosshair
var aim_point := Vector3.ZERO    ## where the crosshair ray lands (world, a wall or a body)
var aim_hit: Hurtbox = null      ## the hurtbox under the crosshair, if any
var gather := 0.0                ## 0..1 charge built while aiming (the hammer's lightning)
## Supplies the aim move for weapons without their own (the powers, with bare hands).
var aim_provider: Callable
## A move to fire as the aimed attack this tick whatever is held (a power cast with Q).
var forced_aim_move: MeleeMove
## Allows aimed fire of a move (the powers' energy), or not; fires freely when unset.
var aim_gate: Callable
var _aim_shot := false           ## the current move was fired at the crosshair
var _shot_charge := 0.0
const LOCK_RUSH := 4.8          ## m: how far off a locked enemy is rushed at
const STAY := 1.6               ## s after a blow in which the next one prefers the same enemy
const AIM_MASK := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE | Layers.HURTBOX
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
var _offhand: Node3D
var _glow: OmniLight3D
var _cast_done := false
var _charged := false
var _crackle_t := 0.0
## Plays sounds and lightning (off in tests that count nodes).
var effects := true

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

## The fighting style in use: the weapon's own (sword, great sword, magic), else the pawn's.
func style() -> MeleeSet:
	var w := current()
	return w.moves if w != null and w.moves != null else melee

## Whoever was taken out of the world since the last tick is no target any more (a body that is
## cleared away during a talk, in the middle of a swing).
func forget_gone() -> void:
	if not is_instance_valid(swing_target):
		swing_target = null
	if not is_instance_valid(lock_target):
		lock_target = null
	if not is_instance_valid(_last_foe):
		_last_foe = null
	if not is_instance_valid(aim_hit):
		aim_hit = null

## Breaks off whatever move is on (a talk or a cut scene begins).
func break_off() -> void:
	_swing_t = -1.0
	_approach_left = -1.0
	_combo_left = 0.0
	swing_target = null
	_swing_hits.clear()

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
	if intent.aim_direction.length_squared() > 0.0001:
		_last_aim_dir = intent.aim_direction.normalized()
	var am := aim_move()
	# aiming: a gun (the old hitscan, kept for powers later) or anything with an aimed attack
	aiming = intent.aim and (am != null or not w.is_melee())
	if aiming and am != null:
		_update_aim_point(intent, am)
		_tick_gather(delta)
	elif (gather > 0.0 or _charged) and not is_swinging():
		_end_gather()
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
	_wait_left -= delta
	_last_foe_left -= delta
	var fast := intent.fire_pressed
	var strong := intent.kick_pressed
	if buffer > 0.0 and not (aiming and am != null):
		if (fast or strong) and not ready:
			_waiting = 2 if strong else 1
			_wait_left = buffer
		elif ready and _wait_left > 0.0 and not fast and not strong:
			fast = _waiting == 1
			strong = _waiting == 2
		if ready:
			_wait_left = 0.0
	if strong and ready and style() != null:
		_start_swing(intent, MeleeMove.Kind.KICK)
		return
	var wants := fast or (w.automatic and intent.fire_held)
	if wants and ready and aiming and am != null:
		if not aim_gate.is_valid() or aim_gate.call(am):
			_fire_aimed(intent, am)
		return
	if wants and ready:
		if w.is_melee():
			if style() != null:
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
	if c is Hurtbox and is_ally(c as Hurtbox):
		return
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
	if lock_target != null:
		want = _flat_dir_to(lock_target)
	want.y = 0.0
	swing_dir = want.normalized()
	swing_target = find_melee_target(swing_dir)
	var clinch := false
	if swing_target != null:
		_last_foe = swing_target
		_last_foe_left = STAY
		swing_dir = _flat_dir_to(swing_target)
		clinch = _flat_distance(swing_target) <= style().clinch_range
	var sprinting := intent.sprint and Vector2(intent.move.x, intent.move.z).length() > 0.5
	_aim_shot = false
	swing_move = style().pick(kind, _combo, clinch, sprinting, finishers_done)
	if swing_move == null:
		return
	if swing_move.ranged > style().lock_range and (swing_target == null or _flat_distance(swing_target) > style().lock_range):
		# a cast further than the style's lock (the hammer's lightning): lock at the cast's range
		var far := find_melee_target(swing_dir, swing_move.ranged)
		if far != null:
			swing_target = far
			swing_dir = _flat_dir_to(far)
	swing_finisher = swing_move.finisher
	if swing_finisher:
		finishers_done += 1
	_swing_hits.clear()
	# Out of range of a locked target: rush in first, then play the move (Architecture §3.7).
	if swing_target != null and swing_move.ranged <= 0.0 and _flat_distance(swing_target) > swing_move.contact + 0.05:
		_approach_left = maxf(style().approach_time, (_flat_distance(swing_target) - swing_move.contact) / 6.5 + 0.12)
		_combo_left = _approach_left + swing_move.recover + style().combo_window
	else:
		_begin_move()

## The move aimed fire uses now: the weapon's own, else the provider's (the selected power).
func aim_move() -> MeleeMove:
	if forced_aim_move != null:
		return forced_aim_move
	var w := current()
	if w != null and w.aim_move != null:
		return w.aim_move
	if aim_provider.is_valid():
		return aim_provider.call() as MeleeMove
	return null

## How full the charge is (0..1) when the weapon charges, else 0.
func gather_fraction() -> float:
	return gather

func _update_aim_point(intent: PawnIntent, m: MeleeMove) -> void:
	var p := pawn()
	var dir := intent.aim_direction.normalized() if intent.aim_direction.length_squared() > 0.0001 else -p.global_basis.z
	var origin := intent.aim_origin if intent.aim_origin != Vector3.ZERO else p.global_position + Vector3.UP * chest_height
	var reach := maxf(m.ranged, 8.0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * reach, AIM_MASK, _exclusions())
	q.collide_with_areas = true
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	aim_hit = null
	if hit.is_empty():
		aim_point = origin + dir * reach
	else:
		aim_point = hit.position
		var hb := hit.collider as Hurtbox
		if hb != null and hb.health != null and not hb.health.dead:
			aim_hit = hb

## Aiming with a charging weapon: the charge builds, the weapon glows brighter and crackles; full
## charge brings lightning down into it once.
func _tick_gather(delta: float) -> void:
	var w := current()
	var m := aim_move()
	if m != null and m.gather_time > 0.0:   # a power charging in his hands (Powers shows it)
		if not is_swinging():
			gather = minf(gather + delta / m.gather_time, 1.0)
		return
	if w == null or w.gather_time <= 0.0 or is_swinging():
		return
	var was := gather
	gather = minf(gather + delta / w.gather_time, 1.0)
	var tip := weapon_tip()
	if _glow != null:
		_glow.light_energy = lerpf(1.2, 6.0, gather)
		_glow.omni_range = lerpf(1.4, 4.0, gather)
	if was < 1.0 and gather >= 1.0:
		_charged = true
		charged.emit(tip)
		if effects and pawn().is_inside_tree():
			LightningFx.from_sky(pawn().get_parent(), tip, _glow_color())
			_sound(&"lightning", tip, 2.0)
	_crackle_t -= delta
	if gather > 0.15 and _crackle_t <= 0.0 and effects and pawn().is_inside_tree():
		_crackle_t = lerpf(0.2, 0.06, gather)
		var jitter := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * randf_range(0.2, 0.3 + 0.4 * gather)
		LightningFx.strike(pawn().get_parent(), tip, tip + jitter, _glow_color(), 0.02 + 0.02 * gather, 0.12, 1)

func _end_gather() -> void:
	gather = 0.0
	_charged = false
	if _glow != null:
		_glow.light_energy = 1.2
		_glow.omni_range = 1.4

## Fires the aim move at the crosshair: the body turns to it, the move plays, and its cast, shot
## or throw goes to the aim point (charged moves hit harder and, at full charge, call a strike).
func _fire_aimed(intent: PawnIntent, m: MeleeMove) -> void:
	var p := pawn()
	var flat := Vector3(aim_point.x - p.global_position.x, 0, aim_point.z - p.global_position.z)
	swing_dir = flat.normalized() if flat.length_squared() > 0.0001 else -p.global_basis.z
	swing_target = aim_hit.health.actor() as Node3D if aim_hit != null else null
	swing_move = m
	swing_finisher = false
	_combo = 0
	_swing_hits.clear()
	_aim_shot = true
	_shot_charge = gather
	_begin_move()
	_end_gather_keep_shot()

func _end_gather_keep_shot() -> void:
	gather = 0.0
	if _glow != null:
		_glow.light_energy = 1.2
		_glow.omni_range = 1.4

func _begin_move() -> void:
	_approach_left = -1.0
	_swing_t = 0.0
	_cooldown = swing_move.recover
	_combo_left = _cooldown + style().combo_window
	_cast_done = false
	_charged = false
	swung.emit(swing_move, _combo)
	var w := current()
	# Each weapon its own swing sound (sword swish, hammer whoosh; fists a light whoosh); none for
	# a lightning cast or a shot/throw (those have their own sounds).
	var cast_or_shot := swing_move.ranged > 0.0
	var s: AudioStream = w.swing_sound if w != null else null
	if not cast_or_shot and (s != null or w == null or w.id == &"fists"):
		_sound(s if s != null else (&"kick_whoosh" if swing_move.kind == MeleeMove.Kind.KICK else &"whoosh"),
				pawn().global_position + Vector3.UP * chest_height)

## The nearest living actor with hurtboxes within lock range (or `range`) and angle of `dir`.
func find_melee_target(dir: Vector3, range := -1.0) -> Node3D:
	var st := style()
	if st == null or st.lock_range <= 0.0:
		return null
	var reach := st.lock_range if range <= 0.0 else range
	var p := pawn()
	if lock_target != null and _flat_distance(lock_target) <= maxf(reach, LOCK_RUSH):
		return lock_target
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = reach
	q.shape = sphere
	q.transform = Transform3D(Basis(), p.global_position + Vector3.UP)
	q.collision_mask = Layers.HURTBOX
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = _exclusions()
	var best: Node3D = null
	var best_score := INF
	var cos_max := cos(deg_to_rad(st.lock_angle_deg))
	for r in p.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hb := r.collider as Hurtbox
		if hb == null or hb.health == null or hb.health.dead:
			continue
		var actor := hb.health.actor() as Node3D
		if actor == null or actor == p or is_ally(hb):
			continue
		var to := actor.global_position - p.global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.01 or d > reach:
			continue
		var c := to.normalized().dot(dir)
		if c < cos_max:
			continue
		var score := d * (2.0 - c)   # near and straight ahead wins
		if actor == _last_foe and _last_foe_left > 0.0:
			score *= 0.5   # stays with the one he is on
		if actor.get(&"faction") == &"civilian":
			score += 100.0   # a bystander only when nobody else is there
		if score < best_score:
			best_score = score
			best = actor
	return best

## True when `hb` belongs to an ally of this holder's pawn (same non-empty faction).
func is_ally(hb: Hurtbox) -> bool:
	if hb == null or hb.health == null:
		return false
	var mine: Variant = pawn().get(&"faction")
	if mine == null or mine == &"":
		return false
	var a := hb.health.actor()
	return a != null and a != pawn() and a.get(&"faction") == mine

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
	if swing_move.ranged > 0.0:
		if _swing_t >= swing_move.hit_start and not _cast_done:
			_cast_done = true
			if swing_move.power != &"":
				var hit := aim_hit if _aim_shot and aim_hit != null and is_instance_valid(aim_hit) else null
				var to := aim_point if _aim_shot else pawn().global_position + Vector3.UP * chest_height + swing_dir * swing_move.ranged
				power_fired.emit(swing_move, hand_position(), to, hit, _shot_charge if _aim_shot else 0.0)
			elif swing_move.projectile != &"":
				_launch()
			else:
				_cast()
	elif swing_move.charge > 0.0 and _swing_t < swing_move.hit_start:
		_tick_charge(delta)
	elif _swing_t >= swing_move.hit_start and _swing_t <= swing_move.hit_end + delta:
		_melee_query()
		if swing_move.element == &"lightning" and swing_move.area > 0.0 and not _cast_done:
			_cast_done = true
			_thunder(melee_centre())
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
		_strike(best[h], 1.0)

## Deals the current move's damage to `hb` (× `scale`), once per victim per move.
func _strike(hb: Hurtbox, scale: float) -> void:
	var m := swing_move
	var p := pawn()
	var h := hb.health
	if h == null or h in _swing_hits or is_ally(hb):
		return
	_swing_hits.append(h)
	var dir := (hb.global_position - p.global_position)
	dir.y = 0.0
	var st := style()
	var dmg := st.base_damage * m.damage_mult * scale * damage_scale
	var e := DamageEvent.make(dmg, DamageEvent.Type.MELEE, p, hb.global_position,
			dir.normalized() * st.base_impulse * m.impulse_mult * scale)
	e.move = m.id
	e.throw = m.throw
	var dealt := hb.receive(e)
	hit_landed.emit(hb, dealt, true, m.finisher, h.dead)
	var w := current()
	var snd: Variant = w.hit_sound if w != null and w.hit_sound != null else \
			(&"kick_hit" if m.kind == MeleeMove.Kind.KICK else &"punch_hit")
	if m.ranged <= 0.0:
		_sound(snd, hb.global_position)

## A lightning cast: a bolt from the hand to the locked target (or straight ahead at the move's
## range, stopped by walls), its torso hit; with `area`, a strike from the sky there that also hits
## everyone within `area` m (less with distance).
func _cast() -> void:
	var m := swing_move
	var p := pawn()
	var from := weapon_tip()
	var target: Node3D = swing_target if swing_target != null and is_instance_valid(swing_target) else null
	var to: Vector3
	var main: Hurtbox = null
	var scale := 1.0 + 1.5 * _shot_charge if _aim_shot else 1.0
	var area := m.area + (4.0 if _aim_shot and _shot_charge >= 1.0 else 0.0)
	if _aim_shot:
		to = aim_point
		main = aim_hit if aim_hit != null and is_instance_valid(aim_hit) else null
	elif target != null and _flat_distance(target) <= m.ranged + 0.5:
		main = _torso_of(target)
		to = main.global_position if main != null else target.global_position + Vector3.UP
	else:
		to = p.global_position + Vector3.UP * m.height + swing_dir * m.ranged
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE, _exclusions())
	var wall := space.intersect_ray(q)
	if not wall.is_empty() and target != null and (wall.collider == target or target.is_ancestor_of(wall.collider as Node)):
		wall = {}   # the target's own body
	if not wall.is_empty() and not _aim_shot:
		to = wall.position
		main = null
	elif not wall.is_empty() and from.distance_to(wall.position) + 0.3 < from.distance_to(to):
		to = wall.position   # aimed past a wall: the bolt stops on it
		main = null
	if main != null:
		_strike(main, scale)
	if area > 0.0:
		for hb in hurtboxes_near(to, area):
			var d := hb.global_position.distance_to(to)
			_strike(hb, scale * lerpf(1.0, 0.4, clampf(d / area, 0.0, 1.0)))
	cast.emit(from, to, area)
	if effects and p.is_inside_tree():
		var world := p.get_parent()
		var w := current()
		var col := w.glow if w != null else Color(0.6, 0.8, 1.0)
		if area > 0.0:
			LightningFx.from_sky(world, to, col)
			LightningFx.strike(world, from, to, col, 0.07 + 0.05 * _shot_charge, 0.3, 2)
			_sound(&"thunder_strike", to, 4.0)
		else:
			LightningFx.strike(world, from, to, col)
			_sound(&"lightning", to)

## A charged move: at `charge` lightning from the sky strikes the raised weapon's head, which then
## crackles and glows bright until the smash.
func _tick_charge(delta: float) -> void:
	if _swing_t < swing_move.charge:
		return
	var tip := weapon_tip()
	if not _charged:
		_charged = true
		_crackle_t = 0.0
		charged.emit(tip)
		if effects and pawn().is_inside_tree():
			LightningFx.from_sky(pawn().get_parent(), tip, _glow_color())
			_sound(&"lightning", tip, 2.0)
	if _glow != null:
		_glow.light_energy = 6.0
		_glow.omni_range = 4.0
	_crackle_t -= delta
	if _crackle_t <= 0.0 and effects and pawn().is_inside_tree():
		_crackle_t = 0.07
		var jitter := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * randf_range(0.25, 0.6)
		LightningFx.strike(pawn().get_parent(), tip, tip + jitter, _glow_color(), 0.025, 0.12, 1)

func _glow_color() -> Color:
	var w := current()
	return w.glow if w != null else Color(0.6, 0.8, 1.0)

## The head of the weapon in hand (the far end of its model), else the hand. Bolts leave from here.
func weapon_tip() -> Vector3:
	if _model != null and _model.is_inside_tree() and _model.get_child_count() > 0:
		var box := _model_aabb(_model.get_child(0) as Node3D)
		return _model.global_transform * Vector3(box.end.x - minf(box.size.x * 0.12, 0.1), 0, 0)
	return hand_position()

## The thunder hammer's spin or slam: lightning from the sky where it lands, hitting everyone
## within the move's `area` (less with distance); the one the hammer hit is not hit twice.
func _thunder(at: Vector3) -> void:
	var m := swing_move
	var p := pawn()
	var ground := at
	ground.y = p.global_position.y
	for hb in hurtboxes_near(ground, m.area):
		var d := hb.global_position.distance_to(ground)
		_strike(hb, lerpf(0.8, 0.3, clampf(d / m.area, 0.0, 1.0)))
	cast.emit(at + Vector3.UP * 12.0, ground, m.area)
	if _glow != null:
		_glow.light_energy = 1.2
		_glow.omni_range = 1.4
	if effects and p.is_inside_tree():
		LightningFx.from_sky(p.get_parent(), ground, _glow_color())
		if _charged:   # the gathered charge bursts out of the head into the ground
			LightningFx.strike(p.get_parent(), weapon_tip(), ground, _glow_color(), 0.1, 0.4, 4)
		_sound(&"thunder_strike", ground, 4.0)

## An arrow or bomb (the move's projectile) from the launching hand: an arrow straight at the
## locked target's torso (or ahead), a bomb on an arc that lands on the target (or ahead).
func _launch() -> void:
	var m := swing_move
	var w := current()
	var p := pawn()
	var from := _bone_position(w.launch_bone if w != null else HAND_BONE)
	var target: Node3D = swing_target if swing_target != null and is_instance_valid(swing_target) else null
	var to := p.global_position + Vector3.UP * m.height + swing_dir * minf(m.ranged, 12.0)
	if _aim_shot:
		to = aim_point
	elif target != null and _flat_distance(target) <= m.ranged + 0.5:
		var torso := _torso_of(target)
		to = torso.global_position if torso != null else target.global_position + Vector3.UP
	var vel: Vector3
	var gravity := 9.8
	if m.projectile == &"bomb":
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		var t := clampf(flat.length() / m.projectile_speed, 0.35, 1.6)
		vel = flat / t
		vel.y = (to.y - from.y + 0.5 * gravity * t * t) / t
	else:
		gravity = 2.0
		var d := to - from
		var t := d.length() / m.projectile_speed
		vel = d / maxf(t, 0.01) + Vector3.UP * 0.5 * gravity * t
	var proj := Projectile.launch(p.get_parent(), w.projectile_model if w != null else null, from, vel, self)
	proj.gravity = gravity
	proj.move = m
	proj.damage = style().base_damage * m.damage_mult * damage_scale
	proj.impulse = style().base_impulse * m.impulse_mult
	proj.exclude = _exclusions()
	if m.projectile == &"bomb":
		proj.blast = maxf(m.area, 1.0)
		proj.element = m.element
	_sound(&"bow_release" if m.projectile == &"arrow" else &"throw", from)

## Damage from this holder's arrow or bomb (it lands after the move may be over).
func projectile_hit(hb: Hurtbox, amount: float, push: Vector3, m: MeleeMove) -> void:
	if hb.health == null or hb.health.dead or is_ally(hb):
		return
	var kind := DamageEvent.Type.EXPLOSION if m != null and m.projectile == &"bomb" else DamageEvent.Type.MELEE
	var e := DamageEvent.make(amount, kind, pawn(), hb.global_position, push)
	if m != null:
		e.move = m.id
	var dealt := hb.receive(e)
	hit_landed.emit(hb, dealt, true, m != null and m.finisher, hb.health.dead)

func _bone_position(bone: String) -> Vector3:
	var at := _attach(bone)
	return at.global_position if at != null and at.is_inside_tree() else hand_position()

func _torso_of(actor: Node3D) -> Hurtbox:
	var best: Hurtbox = null
	for n in actor.find_children("*", "Hurtbox", true, false):
		var hb := n as Hurtbox
		if best == null or hb.part == Hurtbox.Part.TORSO:
			best = hb
			if hb.part == Hurtbox.Part.TORSO:
				break
	return best

## One hurtbox per living actor within `radius` of `point` (the torso when it is in reach).
func hurtboxes_near(point: Vector3, radius: float) -> Array[Hurtbox]:
	var p := pawn()
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	q.shape = sphere
	q.transform = Transform3D(Basis(), point)
	q.collision_mask = Layers.HURTBOX
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = _exclusions()
	var by: Dictionary = {}
	for r in p.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hb := r.collider as Hurtbox
		if hb == null or hb.health == null or hb.health.dead or is_ally(hb):
			continue
		if not by.has(hb.health) or hb.part == Hurtbox.Part.TORSO:
			by[hb.health] = hb
	var out: Array[Hurtbox] = []
	for h: HealthComponent in by:
		out.append(by[h])
	return out

## The right hand in the world (the cast point), or the chest.
func hand_position() -> Vector3:
	if _hand != null and _hand.is_inside_tree():
		return _hand.global_position
	var p := pawn()
	return p.global_position + Vector3.UP * chest_height - p.global_basis.z * 0.4

func _sound(s: Variant, at: Vector3, volume := 0.0) -> void:
	if effects and pawn() != null and pawn().is_inside_tree():
		Sfx.play(pawn(), s, at, volume)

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

func _attach(bone: String) -> BoneAttachment3D:
	var sk := _skeleton()
	if sk == null or sk.find_bone(bone) < 0:
		return null
	var n := sk.get_node_or_null(bone) as BoneAttachment3D
	if n == null:
		n = BoneAttachment3D.new()
		n.name = bone
		n.bone_name = bone
		sk.add_child(n)
	return n

## A model as it is (real size) in a bone, at a rotation (degrees) and offset (m) in bone space.
func _real_size(scene: PackedScene, at: BoneAttachment3D, rot_deg: Vector3, offset: Vector3) -> Node3D:
	var world_scale := maxf(at.get_parent_node_3d().global_basis.get_scale().x, 0.0001)
	var holder := Node3D.new()
	holder.add_child(scene.instantiate())
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(Vector3.ONE / world_scale)
	holder.transform = Transform3D(b, offset / world_scale)
	at.add_child(holder)
	return holder

## Out of sight while he talks to somebody; his hands are empty then.
func put_away(on: bool) -> void:
	for n: Node3D in [_model, _offhand, _glow]:
		if is_instance_valid(n):
			n.visible = not on

func _show_model() -> void:
	for n: Node3D in [_model, _offhand, _glow]:
		if n != null:
			n.queue_free()
	_model = null
	_offhand = null
	_glow = null
	_muzzle = null
	var w := current()
	if w == null or not is_inside_tree():
		return
	if _hand == null:
		_hand = _attach(HAND_BONE)
		if _hand == null:
			return
	if w.offhand_model != null:
		var arm := _attach(w.offhand_bone)
		if arm != null:
			_offhand = _real_size(w.offhand_model, arm, w.offhand_rotation_deg, w.offhand_offset)
			_offhand.name = "Offhand"
	if w.magic:
		_glow = OmniLight3D.new()
		_glow.name = "Glow"
		_glow.light_color = w.glow
		_glow.light_energy = 1.2
		_glow.omni_range = 1.4
		_hand.add_child(_glow)   # moved onto the weapon's head below when it has a model
	if w.model == null:
		return
	if w.real_size:
		_model = _real_size(w.model, _hand, w.hand_rotation_deg, w.hand_offset)
		_model.name = "Weapon"
		if _glow != null:   # a magic weapon glows at its head (the thunder hammer)
			var box := _model_aabb(_model.get_child(0) as Node3D)
			_glow.reparent(_model, false)
			_glow.position = Vector3(box.end.x - minf(box.size.x * 0.12, 0.1), 0, 0)
		return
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

## The model in the hand and the off-hand one (tests).
func held_models() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in [_model, _offhand]:
		if n != null:
			out.append(n)
	return out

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
