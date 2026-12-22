class_name BossBrain
extends EnemyController
## A boss: fights like a Shade, and every few seconds does something of his own: steps through a
## crack to stand behind the player, or gathers his grief (a ring on the ground warns for a
## second) and lets it burst. A dodge at the right moment gets through it. Below half his strength
## he is faster and calls two Shades for help, once.

signal calls_help

const BURST_RANGE := 6.0
const WARN := 1.15

var burst_damage := 24.0
var human := false             ## a boxer or a man with a bat: none of the tricks
var _trick_t := 6.0
var _warn := -1.0
var _called := false

func _physics_process(delta: float) -> void:
	super(delta)
	if human or pawn == null or target == null or state == State.DEAD or not is_instance_valid(target):
		return
	var low := pawn.health.fraction() < 0.5
	if low and not _called:
		_called = true
		calls_help.emit()
	if _warn >= 0.0:
		_warn -= delta
		pawn.intent.move = Vector3.ZERO
		pawn.intent.fire_pressed = false
		pawn.intent.kick_pressed = false
		if _warn < 0.0:
			_burst()
		return
	_trick_t -= delta
	if _trick_t > 0.0 or pawn.weapons.is_swinging():
		return
	_trick_t = rng.randf_range(4.5, 7.0) if low else rng.randf_range(7.0, 10.0)
	if pawn.global_position.distance_to(target.global_position) > 7.0 or rng.randf() < 0.4:
		_step_behind()
	else:
		_warn = WARN
		RingFx.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP * 0.1, BURST_RANGE, Color(1.0, 0.15, 0.3))
		Sfx.play(pawn, "grief_charge", pawn.global_position + Vector3.UP)

func _step_behind() -> void:
	var fx := pawn.get_parent()
	Burst.spawn(fx, pawn.global_position + Vector3.UP, 1.6, Color(0.7, 0.3, 1.0))
	var back := target.global_basis.z * 2.6
	var space := pawn.get_world_3d().direct_space_state
	var eye := target.global_position + Vector3.UP
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + back, Layers.WORLD_STATIC)).is_empty():
		pawn.teleport(target.global_position + back + Vector3.UP * 0.05, target.rotation.y)
	Burst.spawn(fx, pawn.global_position + Vector3.UP, 1.6, Color(0.7, 0.3, 1.0))
	Sfx.play(pawn, "crack_close", pawn.global_position)

func _burst() -> void:
	var fx := pawn.get_parent()
	Burst.spawn(fx, pawn.global_position + Vector3.UP * 0.8, 3.5, Color(1.0, 0.2, 0.35))
	Sfx.play(pawn, "crack_open", pawn.global_position)
	var to := target.global_position - pawn.global_position
	if to.length() < BURST_RANGE:
		target.health.apply_damage(DamageEvent.make(burst_damage, DamageEvent.Type.EXPLOSION, pawn, target.global_position + Vector3.UP, to.normalized() * 4.0))
