class_name Carry
extends Node
## Picking up and throwing props (owner, 2026-12-20). E (pad X) next to a crate, barrel or tyre
## lifts it over his head; attack (punch or kick) throws it: at the crosshair while aiming (hold
## R), else straight ahead. E again puts it down. It is dropped if he is knocked down or dies.

signal picked(prop: ThrowableProp)
signal thrown(prop: ThrowableProp)

const REACH := 1.9            ## m: props this close (and not behind him) can be picked up
const POSE := &"Standing 2H Magic Attack 03"
const POSE_TIME := 0.75       ## s into POSE: both hands up by his head
const POSE_RATE := 1.4
const THROW_FROM := 0.75      ## the throw plays POSE from here (the two-handed thrust forward)
const THROW_LENGTH := 0.65
const THROW_SPEED := 1.4
const RELEASE := 0.2          ## s into the throw the prop leaves his hands (arms reaching out)
const AIM_RANGE := 60.0
const AUTO_RANGE := 22.0       ## m: an unaimed throw goes at the nearest enemy ahead this close
const AUTO_ANGLE := 35.0       ## degrees either side of straight ahead

var pawn: CharacterPawn
var held: ThrowableProp
var blocked := false          ## E means something else now (somebody to talk to)
var _release_left := -1.0
var _throw_vel := Vector3.ZERO

func holding() -> bool:
	return held != null and is_instance_valid(held)

func throwing() -> bool:
	return _release_left >= 0.0

## The nearest prop he can pick up, or null.
func find_prop() -> ThrowableProp:
	var best: ThrowableProp = null
	var best_d := INF
	var fwd := -pawn.global_basis.z
	for n in pawn.get_tree().get_nodes_in_group(&"throwable"):
		var p := n as ThrowableProp
		if p == null or p.freeze or p.flying():
			continue
		var to := p.global_position - pawn.global_position
		var dy := to.y
		to.y = 0.0
		var d := to.length()
		if d > REACH or dy > 1.2 or dy < -0.8:
			continue
		if d > 0.8 and to.normalized().dot(fwd) < -0.2:
			continue   # behind him
		if d < best_d:
			best_d = d
			best = p
	return best

func pick_up(p: ThrowableProp) -> bool:
	if p == null or holding():
		return false
	held = p
	p.hold()
	_place_held()
	picked.emit(p)
	return true

## Puts it down in front of him.
func put_down() -> void:
	if not holding():
		return
	var p := held
	held = null
	p.drop(pawn.global_position - pawn.global_basis.z * 0.9 + Vector3.UP * (p.size * 0.5 + 0.05))

## Each physics tick from the pawn: E picks up / puts down; attack throws. Returns true when the
## attack edges were used here (the weapon must not swing).
func tick(delta: float, intent: PawnIntent, locked: bool) -> bool:
	if _release_left >= 0.0:
		_release_left -= delta
		if holding():
			_place_held()
		if _release_left < 0.0 and holding():
			var p := held
			held = null
			p.throw(_throw_vel, pawn.weapons)
			thrown.emit(p)
		intent.fire_pressed = false
		intent.kick_pressed = false
		return true
	if holding() and (locked or (pawn.health != null and pawn.health.dead)):
		put_down()
		return false
	if intent.interact_pressed:
		intent.interact_pressed = false
		if holding():
			put_down()
		elif not blocked and not locked and (pawn.weapons == null or not pawn.weapons.is_swinging()):
			pick_up(find_prop())
	if not holding():
		return false
	_place_held()
	if intent.fire_pressed or intent.kick_pressed:
		intent.fire_pressed = false
		intent.kick_pressed = false
		_start_throw(intent)
	return true

func _start_throw(intent: PawnIntent) -> void:
	var from := _hold_point()
	var target := _aim_point(intent) if intent.aim else _auto_target()
	var dir: Vector3
	if target != Vector3.INF:
		dir = (target - from).normalized()
		var flat := Vector3(dir.x, 0, dir.z)
		if flat.length_squared() > 0.0001:
			intent.face_direction = flat.normalized()
			pawn.rotation.y = atan2(-flat.x, -flat.z)
	else:
		dir = -pawn.global_basis.z
	var speed := ThrowableProp.THROW_SPEED
	var v := dir * speed
	if target != Vector3.INF:
		# lift it by the drop over the flight time so it lands on the crosshair
		var t := from.distance_to(target) / speed
		v.y += 0.5 * 9.8 * t
	else:
		v.y += 0.8
	_throw_vel = v
	_release_left = RELEASE
	if pawn.animator != null:
		pawn.animator.play_action(POSE, THROW_SPEED, THROW_LENGTH / THROW_SPEED * 0.8, THROW_FROM, THROW_LENGTH)
	if pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree():
		Sfx.play(pawn, &"throw", from)

## Without aiming: the chest of the nearest enemy ahead (within AUTO_RANGE and AUTO_ANGLE).
func _auto_target() -> Vector3:
	if pawn.fight == null:
		return Vector3.INF
	var fwd := -pawn.global_basis.z
	var best := Vector3.INF
	var best_d := INF
	for t in pawn.fight.living_targets(AUTO_RANGE):
		var to := t.global_position - pawn.global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.5 or to.normalized().dot(fwd) < cos(deg_to_rad(AUTO_ANGLE)):
			continue
		if d < best_d:
			best_d = d
			best = t.global_position + Vector3.UP * 1.1
	return best

func _aim_point(intent: PawnIntent) -> Vector3:
	if intent.aim_direction.length_squared() < 0.0001:
		return Vector3.INF
	var origin := intent.aim_origin if intent.aim_origin != Vector3.ZERO else pawn.eye_position()
	var to := origin + intent.aim_direction.normalized() * AIM_RANGE
	var ex: Array[RID] = [pawn.get_rid()]
	if holding():
		ex.append(held.get_rid())
	var q := PhysicsRayQueryParameters3D.create(origin, to,
			Layers.WORLD_STATIC | Layers.TERRAIN | Layers.WORLD_DYNAMIC | Layers.VEHICLE | Layers.HURTBOX, ex)
	q.collide_with_areas = true
	for hb in pawn.find_children("*", "Hurtbox", true, false):
		q.exclude.append((hb as Hurtbox).get_rid())
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else to

## Between his raised hands, resting on them (fixed over his head if the hands can't be found).
func _hold_point() -> Vector3:
	var s := held.size if holding() else 0.7
	var sk := _skeleton()
	if sk != null:
		var l := sk.find_bone("LeftHand")
		var r := sk.find_bone("RightHand")
		if l >= 0 and r >= 0:
			var mid := sk.global_transform * ((sk.get_bone_global_pose(l).origin + sk.get_bone_global_pose(r).origin) * 0.5)
			return mid + Vector3.UP * (s * 0.5 + 0.1) - pawn.global_basis.z * 0.05
	return pawn.global_position + Vector3.UP * (2.05 + s * 0.5) - pawn.global_basis.z * 0.15

var _sk: Skeleton3D
func _skeleton() -> Skeleton3D:
	if _sk == null or not is_instance_valid(_sk):
		var found := pawn.find_children("*", "Skeleton3D", true, false)
		_sk = found[0] as Skeleton3D if not found.is_empty() else null
	return _sk

func _place_held() -> void:
	held.global_transform = Transform3D(pawn.global_basis, _hold_point())
