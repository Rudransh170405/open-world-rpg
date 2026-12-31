class_name Powers
extends Node
## Supernatural powers (M3 step 2e-2, owner's plan of 2026-12-20). With bare hands (or any weapon
## without its own aimed attack), hold aim (R / LT) and attack fires the selected power at the
## crosshair; G (pad D-pad down) selects the next one. Each costs energy from a meter that refills
## a second after the last use.
##   Fireball      a fast fire bolt that bursts on impact
##   Laser eyes    a quick beam from his eyes
##   Energy blast  charges while aiming (a ball of light grows in his hands), then a beam that
##                 goes through everyone in its path and bursts where it lands
##   Telekinesis   lifts the enemy (or crate) under the crosshair into the air and hurls it
##   Shockwave     slams the ground: knocks back and hurts everyone around him
##   Magic shield  a dome that stops all damage for a few seconds
## The moves are MeleeMoves played by the WeaponHolder (its aim, crosshair and charge); the effect
## happens here when the move reaches its hit time (WeaponHolder.power_fired).

signal selected(id: StringName)
signal used(id: StringName)

const ORDER: Array[StringName] = [&"fireball", &"laser_eyes", &"energy_blast", &"telekinesis", &"shockwave", &"shield"]
const MAX_ENERGY := 100.0
const REGEN := 14.0            ## energy per s
const REGEN_DELAY := 1.0       ## s after a use before it refills

const FIRE := Color(1.0, 0.5, 0.15)
const LASER := Color(1.0, 0.12, 0.08)
const BLAST := Color(0.35, 0.75, 1.0)
const MIND := Color(0.75, 0.35, 1.0)
const SHIELD := Color(0.35, 0.85, 1.0)

const FIREBALL_SPEED := 34.0
const FIREBALL_DAMAGE := 30.0
const FIREBALL_BLAST := 2.6
const LASER_DAMAGE := 16.0
const BLAST_DAMAGE := 22.0     ## + BLAST_CHARGE_DAMAGE at full charge
const BLAST_CHARGE_DAMAGE := 48.0
const TK_LIFT := 2.2           ## m up
const TK_LIFT_TIME := 0.6
const TK_DAMAGE := 18.0        ## and what he is thrown against does the rest (Ragdoll)
const TK_THROW := 15.0         ## m/s
const TK_HOLD := 4.0           ## s somebody can be held up while aiming (R)
const TK_NEAR := 9.0           ## degrees beside the crosshair that still catch somebody
const TK_REACH := 24.0         ## m
const TK_DRAIN := 9.0          ## energy per s meanwhile
const SHOCK_RADIUS := 7.0
const SHOCK_DAMAGE := 24.0
const SHIELD_TIME := 5.0

var pawn: CharacterPawn
var energy := MAX_ENERGY
var max_energy := MAX_ENERGY   ## grows with training (Profile)
var index := 0
var moves := {}                ## id -> MeleeMove
var stolen := {}               ## id -> s: taken from him by a boss, he can't do it meanwhile
var _regen_wait := 0.0
var _shield_left := 0.0
var _dome: MeshInstance3D
var _dome_mat: StandardMaterial3D
var _dome_flash := 0.0
var _orb: MeshInstance3D       ## the energy ball while charging
var _orb_mat: StandardMaterial3D
var _tk := {}                  ## the body being lifted: node, start, t, dir, prop
var _tk_spark := 0.0
var _leap := 0.0               ## s until he jumps for the shockwave
const LEAP := 5.2              ## m/s

func _ready() -> void:
	_build_moves()
	var w := pawn.weapons
	if w != null:
		w.aim_provider = current_move
		w.aim_gate = can_fire
		w.power_fired.connect(_on_fired)
		w.swung.connect(_on_swung)
	if pawn.motor != null:
		pawn.motor.landed.connect(_on_landed)

func current() -> StringName:
	return ORDER[index]

## The selected power's move, with bare hands only (weapons keep their own attacks).
func current_move() -> MeleeMove:
	return moves.get(current()) as MeleeMove if bare_hands() else null

func bare_hands() -> bool:
	var w := pawn.weapons.current() if pawn.weapons != null else null
	return w != null and w.id == &"fists"

func display_name(id := &"") -> String:
	var m := moves.get(id if id != &"" else current()) as MeleeMove
	return m.display_name if m != null else ""

func fraction() -> float:
	return energy / max_energy

func select_next() -> void:
	index = (index + 1) % ORDER.size()
	selected.emit(current())

func select_prev() -> void:
	index = (index + ORDER.size() - 1) % ORDER.size()
	selected.emit(current())

func select(id: StringName) -> void:
	var i := ORDER.find(id)
	if i >= 0:
		index = i
		selected.emit(id)

## The WeaponHolder's gate: enough energy (and nothing already held by telekinesis).
func can_fire(m: MeleeMove) -> bool:
	if m.power == &"telekinesis" and not _tk.is_empty():
		return false
	return energy >= m.energy and not stolen.has(m.power)

## Telekinesis has something in the air.
func holding() -> bool:
	return not _tk.is_empty()

func shielded() -> bool:
	return _shield_left > 0.0

## A hit stopped by the shield: the dome flashes.
func shield_hit(e: DamageEvent) -> void:
	_dome_flash = 1.0
	if pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree():
		Sfx.play(pawn, &"shield_block", e.hit_point, -2.0)

## From the pawn each physics tick, before the intent's edges are cleared.
func tick_input(intent: PawnIntent) -> void:
	if intent.power_next:
		select_next()
	elif intent.power_prev:
		select_prev()
	if not _tk.is_empty():
		_tk.aim = intent.aim
		if intent.aim:
			_tk.dir = intent.aim_direction.normalized()
			_tk.eye = intent.aim_origin
		if intent.fire_pressed and float(_tk.t) > 0.15:   # (while he still rises: as soon as he is up)
			_tk.now = true
	if intent.cast_pressed:
		cast(intent)

const CAST_CONE := 50.0        ## degrees: Q casts at the nearest enemy this close to where he looks

## Q (The Witcher 3's sign key): casts the selected power now, with any weapon. Aiming, it goes to
## the crosshair; else at the nearest enemy ahead (where the camera looks), else straight ahead.
func cast(intent: PawnIntent) -> void:
	var w := pawn.weapons
	if w == null or w.is_swinging():
		return
	var m := moves.get(current()) as MeleeMove
	w.forced_aim_move = m
	intent.fire_pressed = true
	if intent.aim:
		return   # aiming: it goes to the crosshair
	var eye := pawn.eye_position()
	var look := intent.aim_direction if intent.aim_direction.length_squared() > 0.0001 else -pawn.global_basis.z
	var flat := Vector3(look.x, 0, look.z).normalized()
	var at := eye + flat * minf(m.ranged, 30.0)
	var best := INF
	if pawn.fight != null:
		for t in pawn.fight.living_targets(minf(m.ranged, 40.0)):
			var to := t.global_position - pawn.global_position
			to.y = 0.0
			var d := to.length()
			if d < 0.3 or to.normalized().dot(flat) < cos(deg_to_rad(CAST_CONE)):
				continue
			var score := d * (2.0 - to.normalized().dot(flat))
			if score < best:
				best = score
				at = t.global_position + Vector3.UP * 1.2
	intent.aim = true
	intent.aim_origin = eye
	intent.aim_direction = (at - eye).normalized()

func _on_swung(m: MeleeMove, _step: int) -> void:
	if m.power == &"":
		return
	energy = maxf(energy - m.energy, 0.0)
	_regen_wait = REGEN_DELAY
	if m.power == &"shockwave" and pawn.motor.state == CharacterMotor.State.GROUNDED:   # up, and down with both hands
		_leap = maxf(m.hit_start - 2.0 * LEAP / pawn.motor.def.gravity, 0.05)
	used.emit(m.power)

func _physics_process(delta: float) -> void:
	if pawn.weapons != null:
		pawn.weapons.forced_aim_move = null   # a Q cast lasts one tick (the pawn ran before this)
	if _leap > 0.0:
		_leap -= delta
		if _leap <= 0.0 and pawn.motor.state == CharacterMotor.State.GROUNDED and not pawn.health.dead:
			pawn.velocity.y = LEAP
	for id: StringName in stolen.keys():
		stolen[id] -= delta
		if stolen[id] <= 0.0:
			stolen.erase(id)
	_regen_wait = maxf(_regen_wait - delta, 0.0)
	if _regen_wait <= 0.0:
		energy = minf(energy + REGEN * delta, max_energy)
	if _shield_left > 0.0:
		_shield_left -= delta
		if _shield_left <= 0.0:
			_drop_dome()
	if not _tk.is_empty():
		_tick_tk(delta)

func _process(delta: float) -> void:
	if _dome != null:
		_dome_flash = maxf(_dome_flash - delta * 4.0, 0.0)
		var fade := clampf(_shield_left / 0.6, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		_dome_mat.albedo_color = Color(SHIELD.r, SHIELD.g, SHIELD.b, (0.14 + 0.06 * pulse + 0.4 * _dome_flash) * fade)
	_tick_orb()

# --- the moves ------------------------------------------------------------------------------

func _build_moves() -> void:
	# id, name, clip, speed, clip time of the release, recover (s), range, energy, charge time, full body
	var rows := [
		[&"fireball", "Fireball", &"Standing 1H Magic Attack 02", 1.5, 0.85, 0.75, 60.0, 12.0, 0.0, false],
		[&"laser_eyes", "Laser Eyes", &"Spell Cast", 1.2, 0.45, 0.6, 40.0, 10.0, 0.0, false],
		[&"energy_blast", "Energy Blast", &"Standing 2H Magic Attack 04", 1.4, 1.05, 1.3, 70.0, 25.0, 1.2, true],
		[&"telekinesis", "Telekinesis", &"Standing 1H Cast Spell 01", 1.3, 0.9, 1.1, 30.0, 20.0, 0.0, true],
		[&"shockwave", "Shockwave", &"Standing 2H Magic Area Attack 01", 1.4, 1.2, 1.4, 8.0, 30.0, 0.0, true],
		[&"shield", "Magic Shield", &"Standing 2H Cast Spell 01", 1.6, 1.4, 1.0, 8.0, 35.0, 0.0, true],
	]
	for r: Array in rows:
		var m := MeleeMove.new()
		m.id = r[0]
		m.power = r[0]
		m.display_name = r[1]
		m.anim = r[2]
		m.speed = r[3]
		m.hit_start = float(r[4]) / float(r[3])
		m.hit_end = m.hit_start + 0.05
		m.recover = r[5]
		m.ranged = r[6]
		m.energy = r[7]
		m.gather_time = r[8]
		m.full_body = r[9]
		m.lunge = 0.0
		m.damage_mult = 0.0
		m.hit_stop = 0.08
		m.shake = 0.5
		m.projectile = &""
		moves[m.id] = m

func _on_fired(m: MeleeMove, from: Vector3, to: Vector3, hit: Hurtbox, charge: float) -> void:
	match m.power:
		&"fireball":
			_fireball(m, from, to)
		&"laser_eyes":
			_laser(m, to)
		&"energy_blast":
			_blast(m, from, to, charge)
		&"telekinesis":
			_telekinesis(m, to, hit)
		&"shockwave":
			_shockwave(m)
		&"shield":
			_raise_shield()

func _world() -> Node:
	return pawn.get_parent()

func _fx() -> bool:
	return pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree()

func _sound(s: StringName, at: Vector3, volume := 0.0) -> void:
	if _fx():
		Sfx.play(_world(), s, at, volume)

## The first thing on the line from `a` to `b` (world or a body), excluding him.
func _ray(a: Vector3, b: Vector3, bodies := true) -> Dictionary:
	var mask := Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	if bodies:
		mask |= Layers.HURTBOX
	var ex: Array[RID] = [pawn.get_rid()]
	for hb in pawn.find_children("*", "Hurtbox", true, false):
		ex.append((hb as Hurtbox).get_rid())
	if pawn.carry != null and pawn.carry.holding():
		ex.append(pawn.carry.held.get_rid())
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, ex)
	q.collide_with_areas = bodies
	return pawn.get_world_3d().direct_space_state.intersect_ray(q)

func _hit(hb: Hurtbox, amount: float, push: Vector3, m: MeleeMove) -> void:
	pawn.weapons.projectile_hit(hb, amount, push, m)

## Throws a body (not his own or an ally's) along `v`.
func _shove_actor(hb: Hurtbox, v: Vector3) -> void:
	var a := hb.health.actor() if hb.health != null else null
	if a is CharacterPawn and a != pawn and not pawn.weapons.is_ally(hb):
		var c := a as CharacterPawn
		if c.motor != null and (v.length() < 5.5 or not c.fall(v, c.global_position + Vector3.UP * 1.2, pawn)) and not c.suspended:
			c.motor.shove(v, 0.4)

func _fireball(m: MeleeMove, from: Vector3, to: Vector3) -> void:
	var dir := (to - from).normalized()
	var p := Projectile.launch(_world(), null, from, dir * FIREBALL_SPEED, pawn.weapons)
	p.gravity = 0.0
	p.blast = FIREBALL_BLAST
	p.damage = FIREBALL_DAMAGE
	p.impulse = 6.0
	p.move = m
	p.element = &"fire"
	p.fuse = 60.0 / FIREBALL_SPEED + 0.2
	p.exclude = _exclusions()
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.44
	ball.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4)
	mat.emission_enabled = true
	mat.emission = FIRE
	mat.emission_energy_multiplier = 4.0
	ball.material_override = mat
	p.add_child(ball)
	var halo := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.4
	hs.height = 0.8
	halo.mesh = hs
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_color = Color(FIRE.r, FIRE.g * 0.8, FIRE.b, 0.5)
	halo.material_override = hm
	p.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = FIRE
	light.light_energy = 3.0
	light.omni_range = 4.0
	p.add_child(light)
	_sound(&"whoosh", from, 2.0)

func _exclusions() -> Array[RID]:
	var ex: Array[RID] = [pawn.get_rid()]
	for hb in pawn.find_children("*", "Hurtbox", true, false):
		ex.append((hb as Hurtbox).get_rid())
	return ex

func _eyes() -> Vector3:
	var sk := _skeleton()
	if sk != null:
		var b := sk.find_bone("Head")
		if b >= 0:
			return sk.global_transform * sk.get_bone_global_pose(b).origin + Vector3.UP * 0.08 - pawn.global_basis.z * 0.1
	return pawn.eye_position() - pawn.global_basis.z * 0.1

var _sk: Skeleton3D
func _skeleton() -> Skeleton3D:
	if _sk == null or not is_instance_valid(_sk):
		var found := pawn.find_children("*", "Skeleton3D", true, false)
		_sk = found[0] as Skeleton3D if not found.is_empty() else null
	return _sk

func _laser(m: MeleeMove, to: Vector3) -> void:
	var eyes := _eyes()
	var dir := (to - eyes).normalized()
	var end := eyes + dir * m.ranged
	var hit := _ray(eyes, end)
	if not hit.is_empty():
		end = hit.position
		var hb := hit.collider as Hurtbox
		if hb != null and hb.health != null and not hb.health.dead:
			_hit(hb, LASER_DAMAGE, dir * 2.0, m)
	if _fx():
		var side := pawn.global_basis.x * 0.035
		for s: float in [-1.0, 1.0]:
			BeamFx.spawn(_world(), eyes + side * s, end, 0.03, LASER, 0.28)
		Burst.spawn(_world(), end, 0.35, LASER)
	_sound(&"lightning", eyes, -4.0)

func _blast(m: MeleeMove, from: Vector3, to: Vector3, charge: float) -> void:
	var dir := (to - from).normalized()
	var end := from + dir * m.ranged
	var wall := _ray(from, end, false)
	if not wall.is_empty():
		end = wall.position
	var dmg := BLAST_DAMAGE + BLAST_CHARGE_DAMAGE * charge
	var width := 0.6 + 0.6 * charge
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var done := {}
	var length := from.distance_to(end)
	var d := 0.5
	while d <= length + 0.01:
		for hb in pawn.weapons.hurtboxes_near(from + dir * d, width):
			if done.has(hb.health):
				continue
			done[hb.health] = true
			_hit(hb, dmg, dir * 6.0, m)
			_shove_actor(hb, flat * (9.0 + 7.0 * charge) + Vector3.UP * 3.0)
		d += 0.75
	var burst := 1.5 + 2.0 * charge
	for hb in pawn.weapons.hurtboxes_near(end, burst):
		if done.has(hb.health):
			continue
		done[hb.health] = true
		_hit(hb, dmg * 0.6, (hb.global_position - end).normalized() * 6.0, m)
		_shove_actor(hb, ((hb.global_position - end) * Vector3(1, 0, 1)).normalized() * 8.0 + Vector3.UP * 3.0)
	if _fx():
		BeamFx.spawn(_world(), from, end, 0.12 + 0.25 * charge, BLAST, 0.45)
		Burst.spawn(_world(), end, burst, BLAST)
	if pawn.motor.state == CharacterMotor.State.GROUNDED:   # it pushes him back
		pawn.motor.burst(-flat * (2.0 + 4.5 * charge), 0.12 + 0.12 * charge)
	_sound(&"thunder_strike", from, 1.0 + 3.0 * charge)

## Lifts the enemy under the crosshair (or a crate, barrel or tyre near it), then hurls it.
func _telekinesis(m: MeleeMove, to: Vector3, hit: Hurtbox) -> void:
	var fwd := Vector3(to.x - pawn.global_position.x, 0, to.z - pawn.global_position.z).normalized()
	if fwd.length_squared() < 0.0001:
		fwd = -pawn.global_basis.z
	if hit == null or hit.health == null or hit.health.dead:
		hit = _person_near(to)
	if hit != null and hit.health != null and not hit.health.dead and not pawn.weapons.is_ally(hit):
		var c := hit.health.actor() as CharacterPawn
		if c != null and c != pawn:
			c.velocity = Vector3.ZERO
			if not c.fall(Vector3.UP * 2.0, Vector3.INF, pawn):   # limp in the air (a boss stays stiff)
				c.suspended = true
			_tk = {node = c, start = c.global_position, t = 0.0, dir = fwd, hb = hit, move = m}
			_sound(&"whoosh", c.global_position, 2.0)
			return
	var prop := _prop_near(to)
	if prop != null:
		prop.hold()
		_tk = {node = prop, start = prop.global_position, t = 0.0, dir = fwd, move = m}
		_sound(&"whoosh", prop.global_position, 2.0)
		return
	energy = minf(energy + m.energy * 0.5, max_energy)   # nothing to lift: half back

## Close to the crosshair will do: who is nearest to the line of aim (within TK_NEAR degrees, in sight).
func _person_near(to: Vector3) -> Hurtbox:
	var eye := pawn.eye_position()
	var line := (to - eye).normalized()
	var from := eye
	if pawn.intent.aim and pawn.intent.aim_direction.length_squared() > 0.5:   # as he sees it on the screen
		from = pawn.intent.aim_origin
		line = pawn.intent.aim_direction.normalized()
	var best: Hurtbox = null
	var best_a := deg_to_rad(TK_NEAR)
	for hb in pawn.weapons.hurtboxes_near(from + line * TK_REACH * 0.5, TK_REACH * 0.55):
		var c := hb.health.actor() as CharacterPawn
		if c == null or c == pawn:
			continue
		var a := INF
		for h: float in [0.2, 0.7, 1.2, 1.7]:   # whatever part of him is nearest
			a = minf(a, line.angle_to(c.global_position + Vector3.UP * h - from))
		if a < best_a and _ray(eye, c.global_position + Vector3.UP * 1.3, false).is_empty():
			best_a = a
			best = hb
	return best

func _prop_near(to: Vector3) -> ThrowableProp:
	var best: ThrowableProp = null
	var best_d := 2.5
	for n in pawn.get_tree().get_nodes_in_group(&"throwable"):
		var p := n as ThrowableProp
		if p == null or p.freeze:
			continue
		var d := p.global_position.distance_to(to)
		if d < best_d:
			best_d = d
			best = p
	return best

func _tick_tk(delta: float) -> void:
	var n: Node3D = _tk.node
	if not is_instance_valid(n):
		_tk = {}
		return
	_tk.t += delta
	var f := clampf(_tk.t / TK_LIFT_TIME, 0.0, 1.0)
	var lift := Vector3.UP * TK_LIFT * (1.0 - pow(1.0 - f, 2.0))
	var wobble := Vector3(sin(_tk.t * 23.0), 0, cos(_tk.t * 19.0)) * 0.04
	var limp := n is CharacterPawn and (n as CharacterPawn).fallen()
	var to: Vector3 = (_tk.start as Vector3) + lift
	if _tk.t > TK_LIFT_TIME and _tk.get("aim", false):   # held up, he goes where the crosshair goes
		var far := clampf(Vector2(_tk.start.x - pawn.global_position.x, _tk.start.z - pawn.global_position.z).length(), 4.0, 9.0)
		var aim: Vector3 = _tk.dir
		var want := pawn.global_position + Vector3(aim.x, 0, aim.z).normalized() * far + Vector3.UP * clampf(TK_LIFT + aim.y * far, 1.2, 6.0)
		_tk.at = (_tk.get("at", to) as Vector3).lerp(want, 1.0 - exp(-5.0 * delta))
		to = _tk.at
		energy = maxf(energy - TK_DRAIN * delta, 0.0)
		_regen_wait = REGEN_DELAY
	elif _tk.has("at"):
		to = _tk.at
	if limp:
		(n as CharacterPawn).ragdoll.held = to + Vector3.UP * 0.95 + wobble
	else:
		n.global_position = to + wobble
		if n is CharacterPawn:
			(n as CharacterPawn).velocity = Vector3.ZERO
	_tk_spark -= delta
	if _tk_spark <= 0.0 and _fx():
		_tk_spark = 0.08
		LightningFx.strike(_world(), pawn.weapons.hand_position(), n.global_position + Vector3.UP * (1.0 if n is CharacterPawn else 0.0), MIND, 0.03, 0.12, 1)
	if _tk.t < TK_LIFT_TIME + 0.15:
		return
	if _tk.get("aim", false) and not _tk.get("now", false) and _tk.t < TK_LIFT_TIME + TK_HOLD and energy > 0.0:
		return
	var dir: Vector3 = _tk.dir
	if _tk.has("eye") and _tk.has("at"):   # at whatever the crosshair is on
		var end: Vector3 = (_tk.eye as Vector3) + dir * 60.0
		var on := _ray(_tk.eye, end)
		if not on.is_empty() and (on.position as Vector3).distance_to(n.global_position) > 2.5:
			end = on.position
		dir = (end - n.global_position - Vector3.UP * 0.9).normalized()
	var m: MeleeMove = _tk.move
	if n is CharacterPawn:
		var c := n as CharacterPawn
		var v := dir * TK_THROW + Vector3.UP * 2.0
		if limp:
			c.ragdoll.held = Vector3.INF
			c.fall(v, Vector3.INF, pawn)
		else:
			c.suspended = false
			c.motor.shove(v, 0.5)
		var hb: Hurtbox = _tk.hb
		if is_instance_valid(hb) and hb.health != null and not hb.health.dead:
			_hit(hb, TK_DAMAGE, dir * 10.0, m)
	else:
		var target := _throw_target(n.global_position, dir)
		var v := dir * ThrowableProp.THROW_SPEED + Vector3.UP * 2.0
		if target != Vector3.INF:
			v = (target - n.global_position).normalized() * ThrowableProp.THROW_SPEED
			v.y += 0.5 * 9.8 * n.global_position.distance_to(target) / ThrowableProp.THROW_SPEED
		(n as ThrowableProp).throw(v, pawn.weapons)
	_sound(&"whoosh", n.global_position, 3.0)
	_tk = {}

## The chest of the nearest enemy ahead of `from` along `dir`, or INF.
func _throw_target(from: Vector3, dir: Vector3) -> Vector3:
	if pawn.fight == null:
		return Vector3.INF
	var best := Vector3.INF
	var best_d := INF
	for t in pawn.fight.living_targets(30.0):
		var to := t.global_position - from
		to.y = 0.0
		if to.length() < 0.5 or to.normalized().dot(dir) < 0.8:
			continue
		if to.length() < best_d:
			best_d = to.length()
			best = t.global_position + Vector3.UP * 1.1
	return best

func _shockwave(m: MeleeMove) -> void:
	var centre := pawn.global_position
	for hb in pawn.weapons.hurtboxes_near(centre + Vector3.UP, SHOCK_RADIUS):
		var away := hb.global_position - centre
		away.y = 0.0
		var k := lerpf(1.0, 0.4, clampf(away.length() / SHOCK_RADIUS, 0.0, 1.0))
		var dir := away.normalized() if away.length_squared() > 0.0001 else -pawn.global_basis.z
		_hit(hb, SHOCK_DAMAGE * k, dir * 8.0 * k, m)
		_shove_actor(hb, dir * 11.0 * k + Vector3.UP * 5.0 * k)
	for n in pawn.get_tree().get_nodes_in_group(&"throwable"):
		var p := n as ThrowableProp
		if p == null or p.freeze:
			continue
		var away := p.global_position - centre
		if away.length() < SHOCK_RADIUS:
			p.apply_central_impulse((away.normalized() * 8.0 + Vector3.UP * 4.0) * p.mass * 0.5)
	if _fx():
		RingFx.spawn(_world(), centre, SHOCK_RADIUS, BLAST)
		Burst.spawn(_world(), centre + Vector3.UP * 0.3, 1.2, BLAST)
	_sound(&"explosion", centre, 2.0)

## Slamming into the ground out of flight: a small shockwave (no energy).
const HERO_LAND_SPEED := 12.0   ## m/s down at least
const HERO_LAND_RADIUS := 4.5
const HERO_LAND_DAMAGE := 12.0

func _on_landed(fall_speed: float) -> void:
	if not pawn.motor.from_flight or fall_speed < HERO_LAND_SPEED:
		return
	var centre := pawn.global_position
	var m: MeleeMove = moves[&"shockwave"]
	for hb in pawn.weapons.hurtboxes_near(centre + Vector3.UP, HERO_LAND_RADIUS):
		var away := hb.global_position - centre
		away.y = 0.0
		var dir := away.normalized() if away.length_squared() > 0.0001 else -pawn.global_basis.z
		_hit(hb, HERO_LAND_DAMAGE, dir * 6.0, m)
		_shove_actor(hb, dir * 8.0 + Vector3.UP * 3.0)
	if _fx():
		RingFx.spawn(_world(), centre, HERO_LAND_RADIUS, Color(0.85, 0.8, 0.7))
		Burst.spawn(_world(), centre + Vector3.UP * 0.2, 0.9, Color(0.85, 0.8, 0.7))
	_sound(&"explosion", centre, 1.0)

func _raise_shield() -> void:
	_shield_left = SHIELD_TIME
	if _dome == null:
		_dome = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.35
		s.height = 2.7
		s.radial_segments = 32
		s.rings = 16
		_dome.mesh = s
		_dome_mat = StandardMaterial3D.new()
		_dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dome_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_dome_mat.albedo_color = Color(SHIELD.r, SHIELD.g, SHIELD.b, 0.2)
		_dome.material_override = _dome_mat
		_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dome.position = Vector3(0, 1.0, 0)
		var light := OmniLight3D.new()
		light.light_color = SHIELD
		light.light_energy = 1.5
		light.omni_range = 3.0
		_dome.add_child(light)
		pawn.add_child(_dome)
	_dome_flash = 1.0
	_sound(&"shield_block", pawn.global_position + Vector3.UP, 2.0)

func _drop_dome() -> void:
	if _dome != null:
		_dome.queue_free()
		_dome = null

## A ball of light between his hands while the energy blast charges.
func _tick_orb() -> void:
	var w := pawn.weapons
	var cm := current_move()
	var charging := w != null and w.aiming and w.gather > 0.0 and cm != null and cm.gather_time > 0.0
	if not charging:
		if _orb != null:
			_orb.queue_free()
			_orb = null
		return
	if _orb == null:
		_orb = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		_orb.mesh = s
		_orb_mat = StandardMaterial3D.new()
		_orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_orb_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_orb.material_override = _orb_mat
		_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = BLAST
		light.omni_range = 3.0
		_orb.add_child(light)
		pawn.add_child(_orb)
	var g := w.gather
	var pulse := 1.0 + 0.08 * sin(Time.get_ticks_msec() * (0.02 + 0.02 * g))
	_orb.global_position = w.hand_position() - pawn.global_basis.z * 0.15
	_orb.scale = Vector3.ONE * lerpf(0.1, 0.45, g) * pulse
	_orb_mat.albedo_color = Color(BLAST.r, BLAST.g, BLAST.b, 0.55 + 0.4 * g)
	(_orb.get_child(0) as OmniLight3D).light_energy = 1.0 + 4.0 * g
