class_name CharacterPawn
extends CharacterBody3D
## A walking character (player or NPC). A controller possesses it and writes `intent`
## each physics tick; the CharacterMotor child does the movement and the WeaponHolder child the
## fighting (Architecture §3.2, §3.7). Health and hurtboxes come from the scene.

@onready var motor: CharacterMotor = $Motor
@onready var weapons: WeaponHolder = get_node_or_null("Weapons")
@onready var health: HealthComponent = get_node_or_null("Health")
@onready var animator: CharacterAnimator = get_node_or_null("AnimationTree")

const EYE_HEIGHT := 1.78   ## m, eye level of the avatar (1.91 m)
const BLOCK_FACTOR := 0.2  ## damage let through by the guard from the front (bare hands)
const BLOCK_ARC := 0.25    ## cos of the half-angle the guard covers (about 75 degrees either side)
const GUARD_FACE_RANGE := 6.0   ## m: with the guard up he turns to the nearest target this close

var intent := PawnIntent.new()
var controller: Node = null
var faction := &""   ## same non-empty faction = allies: their attacks don't hurt each other
@onready var fight: FightState = get_node_or_null("FightState")
var parkour: Parkour   ## climb, vault, jump down (on the jump key)
var cover: Cover       ## taking cover at a wall (on the crouch key)
var rage: RageMeter    ## fills from hits dealt and taken
var carry: Carry       ## picking up and throwing props (E, then attack)
var rift: Rift          ## Rift Eye: blink, swap places, slow time (on its own meter)
var ultimate: Ultimate  ## the one-punch ultimate on a full rage meter
var focus: Focus       ## the Focus affinity: meter, Ultra Instinct auto-dodge and counter
var powers: Powers     ## supernatural powers on an energy meter (hold R, attack; G picks)
var bystander := false ## a calm pedestrian: only walks (no fighting parts run)
var pinned := false    ## a calm person at a fixed place (on a chair, on a bar): not moved at all
var ragdoll: Ragdoll   ## made when he falls for the first time
var _dodge_wait := 0.0
var _guard_since := 0.0         ## s the guard has been up
var _guard_rest := 0.0          ## s until a new guard can be a perfect one (no hammering the key)
var ordinary := false             ## no powers, no weapons yet (the story's first day)
var suspended := false ## held in the air by a power (telekinesis): no motor, no fighting

func _ready() -> void:
	parkour = Parkour.new()
	parkour.name = "Parkour"
	add_child(parkour)
	cover = Cover.new()
	cover.name = "Cover"
	add_child(cover)
	rage = RageMeter.new()
	rage.name = "Rage"
	add_child(rage)
	rage.bind(health, weapons)
	carry = Carry.new()
	carry.name = "Carry"
	carry.pawn = self
	add_child(carry)
	powers = Powers.new()
	powers.name = "Powers"
	powers.pawn = self
	add_child(powers)
	rift = Rift.new()
	rift.name = "Rift"
	rift.pawn = self
	add_child(rift)
	ultimate = Ultimate.new()
	ultimate.name = "Ultimate"
	ultimate.pawn = self
	add_child(ultimate)
	focus = Focus.new()
	focus.name = "Focus"
	focus.pawn = self
	add_child(focus)
	if health != null:
		health.damage_filter = _guard_filter

## The guard: hits from the front do the weapon's block_factor of their damage while blocking
## (a shield stops nearly all of it), with its block sound.
## `parried` = blocked in the first PERFECT s of the guard: nothing gets through, and who struck from
## close by is thrown off his feet's rhythm.
signal parried(e: DamageEvent)
const PERFECT := 0.24
const PERFECT_AGAIN := 0.55

## In the frames of a dodge in which nothing hits him.
func dodging() -> bool:
	return animator != null and animator.dodging()

func guard_is_fresh() -> bool:
	return motor != null and motor.guarding and _guard_since < PERFECT and _guard_rest <= 0.0

func guards_against(from: Vector3) -> bool:
	var to := (from - global_position) * Vector3(1, 0, 1)
	return motor != null and motor.guarding and to.length_squared() > 0.0001 and to.normalized().dot(-global_basis.z) >= BLOCK_ARC

func _tick_guard(delta: float) -> void:
	if motor == null:
		return
	if motor.guarding:
		_guard_since += delta
	else:
		if _guard_since > 0.0:
			_guard_rest = PERFECT_AGAIN
		_guard_since = 0.0
		_guard_rest = maxf(_guard_rest - delta, 0.0)

func _guard_filter(e: DamageEvent) -> float:
	if focus != null and focus.try_evade(e):
		return 0.0
	if powers != null and powers.shielded() and e.type != DamageEvent.Type.FALL:
		powers.shield_hit(e)
		return 0.0
	if e.unblockable:
		return 1.0
	if motor == null or e.type == DamageEvent.Type.FALL:
		return 1.0
	var from := e.hit_point
	if is_instance_valid(e.source) and e.source is Node3D:
		from = (e.source as Node3D).global_position
	var shelter := cover.damage_scale(from) if cover != null else 1.0
	if not motor.guarding:
		return shelter
	var to := from - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001 or to.normalized().dot(-global_basis.z) < BLOCK_ARC:
		return 1.0
	if guard_is_fresh() and is_in_group(&"player"):
		if animator != null:
			animator.blocked_hit()
		if weapons != null and weapons.effects and is_inside_tree():
			Sfx.play(self, &"parry", e.hit_point, 2.0, 0.03)
			Burst.spawn(get_parent(), global_position - global_basis.z * 0.6 + Vector3.UP * 1.2, 0.5, Color(1.0, 0.85, 0.5))
		parried.emit(e)
		return 0.0
	if animator != null:
		animator.blocked_hit()
	var w := weapons.current() if weapons != null else null
	if weapons != null and weapons.effects and is_inside_tree():
		Sfx.play(self, w.block_sound if w != null and w.block_sound != null else &"shield_block",
				e.hit_point, -2.0 if w == null or w.block_sound == null else 0.0)
	return (w.block_factor if w != null else BLOCK_FACTOR) * shelter

const TOUGH := 220.0       ## more health than this: only a very strong push throws him down

## Thrown down at `v` m/s (hit at `at`, by `by`): physics has the body until he gets up (or not).
## The player only falls when he dies. False: he stands (or there is no room for one more body).
func fall(v: Vector3, at := Vector3.INF, by: CharacterPawn = null) -> bool:
	if health == null or animator == null or not is_inside_tree() or not visible:
		return false
	if not health.dead and (is_in_group(&"player") or is_in_group(&"companions") or health.max_health > TOUGH and v.length() < 12.0):
		return false
	if ragdoll == null:
		var found := find_children("*", "Skeleton3D", true, false)
		if found.is_empty() or (found[0] as Skeleton3D).find_bone("LeftUpLeg") < 0:
			return false
		var light := get_node_or_null(^"PedAnimator") as PedAnimator
		if light != null:
			light.wake()
		pinned = false
		ragdoll = Ragdoll.new()
		ragdoll.name = "Ragdoll"
		ragdoll.pawn = self
		found[0].add_child(ragdoll)
	if not ragdoll.fall(v, at):
		return false
	ragdoll.thrower = by
	return true

## Lies on the ground, flies through the air or is getting up.
func fallen() -> bool:
	return ragdoll != null and ragdoll.busy()

## The nearest living target within `radius`, or null.
func nearest_target(radius: float) -> Node3D:
	if fight == null:
		return null
	var best: Node3D = null
	var best_d := INF
	for t in fight.living_targets(radius):
		var d := t.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = t
	return best

func possess(by: Node) -> void:
	controller = by

func release() -> void:
	controller = null
	intent = PawnIntent.new()

func _physics_process(delta: float) -> void:
	if weapons != null:
		weapons.forget_gone()
	_tick_guard(delta)
	if suspended:   # a power moves the body
		intent.clear_edges()
		return
	if bystander:
		if pinned:
			velocity = Vector3.ZERO
			intent.clear_edges()
			return
		motor.tick(delta, intent)
		intent.clear_edges()
		return
	if ordinary:
		intent.only_human()
	parkour.tick(delta)
	if parkour.active:   # the move drives the body
		intent.clear_edges()
		return
	# A melee swing turns the body to its target and steps in. This overrides the controller for
	# this tick only: the controller's own values are put back afterwards.
	var saved_move := intent.move
	var saved_face := intent.face_direction
	var saved_sprint := intent.sprint
	var down := animator != null and animator.input_locked()
	motor.strafing = intent.strafe and not intent.sprint and intent.face_direction != Vector3.ZERO
	var swinging := weapons != null and weapons.is_swinging()
	_dodge_wait = maxf(_dodge_wait - delta, 0.0)
	if weapons != null and weapons.buffer > 0.0:   # a dodge breaks off the rush in, or comes right after the blow
		if intent.dodge_pressed and weapons.approaching():
			weapons.break_off()
			swinging = false
		elif intent.dodge_pressed and swinging:
			_dodge_wait = weapons.buffer
		elif _dodge_wait > 0.0 and not swinging:
			_dodge_wait = 0.0
			intent.dodge_pressed = true
	if animator != null and not down:
		_actions(swinging)
		down = animator.input_locked()
	cover.steer(intent)
	if down:   # knocked down, dead or committed to an action: no moving or fighting
		intent.move = Vector3.ZERO
		intent.sprint = false
		intent.jump_pressed = false
		intent.jump_held = false
		intent.face_direction = Vector3.ZERO
	if weapons != null and weapons.is_swinging() and weapons.swing_dir != Vector3.ZERO:
		intent.face_direction = weapons.swing_dir
		if weapons.lunging():
			intent.move = weapons.swing_dir * weapons.lunge_amount()
			intent.sprint = weapons.approaching()
	if weapons != null and weapons.is_swinging() and weapons.swing_move != null and not weapons.approaching():
		_plant_before(weapons.swing_target, weapons.swing_move.contact, delta)
	motor.tick(delta, intent)
	intent.move = saved_move
	intent.face_direction = saved_face
	intent.sprint = saved_sprint
	carry.tick(delta, intent, down)
	powers.tick_input(intent)
	focus.tick_input(intent)
	ultimate.tick_input(intent)
	rift.tick_input(intent)
	if weapons != null and (health == null or not health.dead) and not down:
		var aim := intent.aim
		if carry.holding() or carry.throwing():
			intent.aim = false   # the aim is the throw's, not the weapon's
		weapons.tick(delta, intent)
		intent.aim = aim
	var free := animator != null and not down and (weapons == null or not weapons.is_swinging()) \
			and not motor.guarding and not motor.crouched
	if intent.taunt_pressed and free:
		animator.context_taunt()
	if intent.browse_clip_pressed and free:
		animator.next_emote()
	intent.clear_edges()

## Dodge, crouch, guard and turns, before the motor moves (not while locked).
func _actions(swinging: bool) -> void:
	var airborne := motor.state != CharacterMotor.State.GROUNDED
	# flight (step 2e-3): H takes off or drops; jumping again in the air takes off too
	if not ordinary and (intent.fly_pressed or (intent.jump_pressed and motor.state == CharacterMotor.State.AIRBORNE \
			and not motor.coyote())) and not carry.holding():
		if motor.flying():
			motor.stop_flight()
		else:
			motor.start_flight()
		intent.jump_pressed = false
		return
	if intent.jump_pressed and not airborne and not swinging and not motor.crouched and not carry.holding():
		var dir := intent.move if intent.move.length_squared() > 0.04 else -global_basis.z
		if parkour.start(parkour.probe(dir)):
			intent.jump_pressed = false
			return
	if intent.crouch_pressed and not airborne and cover.active:
		cover.leave()
		intent.crouch_pressed = false
	elif intent.crouch_pressed and not airborne and not motor.crouched and not swinging:
		var at := intent.move if intent.move.length_squared() > 0.04 else -global_basis.z
		if cover.enter(at):
			intent.crouch_pressed = false
	if intent.crouch_pressed and not airborne:
		var want := not motor.crouched
		if motor.set_crouched(want):
			animator.on_crouch(want)
	if intent.sprint and motor.crouched and intent.move.length() > 0.2 and motor.set_crouched(false):
		animator.on_crouch(false)
	motor.guarding = intent.block and not airborne and not swinging
	var target: Node3D = nearest_target(GUARD_FACE_RANGE) if motor.guarding and not motor.strafing else null
	if target != null:
		var to := target.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.01:
			intent.face_direction = to.normalized()
	if intent.dodge_pressed and not swinging:
		var face := Vector3.ZERO
		var t: Node3D = weapons.lock_target if weapons != null and is_instance_valid(weapons.lock_target) else nearest_target(GUARD_FACE_RANGE)
		if t != null:
			face = t.global_position - global_position
		if animator.dodge(intent.move, face):
			return
	# turn clips: reversing the move direction, or the guard turning to a target (not while
	# aiming a gun: then he strafes and backpedals facing the aim)
	if not swinging and not cover.active and not motor.strafing and (target != null or intent.face_direction == Vector3.ZERO):
		var want_dir := intent.face_direction if target != null else intent.move
		animator.try_turn(want_dir)

## During a move, don't slide into the target closer than the move's contact distance: the
## speed toward it is capped so this tick ends exactly at contact.
func _plant_before(target: Node3D, contact: float, delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return
	var dir := to.normalized()
	var toward := velocity.dot(dir)
	var allowed := maxf(to.length() - contact, 0.0) / maxf(delta, 0.0001)
	if toward > allowed:
		velocity -= dir * (toward - allowed)

## Teleport without the camera or interpolation swooping across the map.
func teleport(to: Vector3, yaw := rotation.y) -> void:
	global_position = to
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()

## Point above the pawn the aim ray and eyes start from.
func eye_position() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT
