class_name Focus
extends Node
## The Focus affinity (step 2e-4): a meter that fills from landing hits and dodging at the last
## moment (a hit that lands on his dodge frames). Full, Y starts Ultra Instinct: a short cinematic
## (time slows, the camera pushes in, a silver aura builds), then about 20 s in which every attack
## aimed at him is dodged on its own (time slows for a beat), and attacking right after a dodge
## counters: he flashes to the attacker and hits back hard. The meter drains while it lasts.

signal full
signal started
signal ended

const MAX := 100.0
const PER_DAMAGE_DEALT := 0.35
const KILL_BONUS := 8.0
const PERFECT_DODGE := 28.0       ## meter for a hit that lands on his dodge frames
const DURATION := 20.0            ## s of Ultra Instinct
const CINEMATIC := 1.1            ## s of the start scene
const CINEMATIC_SCALE := 0.25
const EVADE_COOLDOWN := 0.3       ## s between auto-dodges (his i-frames cover the next hits)
const EVADE_IFRAMES := 0.55
const EVADE_SPEED := 8.0          ## m/s sideways
const PULSE_SCALE := 0.35         ## time scale for a beat on each auto-dodge
const PULSE_TIME := 0.32          ## real s
const COUNTER_WINDOW := 1.6       ## s after a dodge in which an attack counters
const COUNTER_DAMAGE := 45.0
const COUNTER_PUSH := 12.0
const COUNTER_REACH := 1.1        ## m: where he appears next to the attacker
const SILVER := Color(0.82, 0.9, 1.0)
const COUNTER_CLIP := &"Boxing"   ## the cross: the stance, then the lunging punch (0.3 s on)

var pawn: CharacterPawn
var value := 0.0
var active := false               ## Ultra Instinct on (after the opening scene)
var cinematic := false            ## the opening scene is playing
var left := 0.0                   ## s of Ultra Instinct left
var counter_target: CharacterPawn
var counter_left := 0.0
var _cooldown := 0.0
var _pulse_id := 0
var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _light: OmniLight3D
var _fov0 := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pawn != null and pawn.health != null:
		pawn.health.evaded.connect(_on_evaded)
	if pawn != null and pawn.weapons != null:
		pawn.weapons.hit_landed.connect(_on_hit_landed)

func fraction() -> float:
	return value / MAX

func ready_to_start() -> bool:
	return value >= MAX and not active and not cinematic

func add(amount: float) -> void:
	if amount <= 0.0 or active or cinematic:
		return
	var was := value
	value = minf(value + amount, MAX)
	if was < MAX and value >= MAX:
		full.emit()
		_sound(&"focus_ready", -4.0)

func reset() -> void:
	_finish(false)
	value = 0.0

func _on_hit_landed(_hb: Hurtbox, dealt: float, _melee: bool, _fin: bool, killed: bool) -> void:
	add(dealt * PER_DAMAGE_DEALT + (KILL_BONUS if killed else 0.0))

## A hit landed on his dodge frames: the last-moment dodge that fills the meter.
func _on_evaded(e: DamageEvent) -> void:
	if e.source != null and e.source != pawn and not (e.source is CharacterPawn and (e.source as CharacterPawn).faction == pawn.faction):
		add(PERFECT_DODGE)
		_sound(&"focus_evade", -8.0)

func tick_input(intent: PawnIntent) -> void:
	if intent.focus_pressed and ready_to_start():
		start()
	if counter_left > 0.0 and active and (intent.fire_pressed or intent.kick_pressed):
		if counter():
			intent.fire_pressed = false
			intent.kick_pressed = false

## Starts Ultra Instinct: the opening scene, then the powered state.
func start() -> void:
	if not ready_to_start():
		return
	cinematic = true
	started.emit()
	_sound(&"focus_on", 0.0)
	_show_aura(true)
	if pawn.animator != null:
		pawn.animator.grant_iframes(CINEMATIC * CINEMATIC_SCALE + 0.1)   # game time: the scene runs slowed
	_time_scale(CINEMATIC_SCALE, CINEMATIC)
	var cam := pawn.get_viewport().get_camera_3d() if pawn.is_inside_tree() else null
	if cam != null:
		_fov0 = cam.fov
		var tw := cam.create_tween().set_ignore_time_scale(true)
		tw.tween_property(cam, "fov", _fov0 - 14.0, CINEMATIC * 0.45 * CINEMATIC_SCALE).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tw.tween_property(cam, "fov", _fov0, CINEMATIC * 0.55 * CINEMATIC_SCALE).set_trans(Tween.TRANS_SINE)
	if _fx():
		RingFx.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP * 0.1, 5.0, SILVER)
	var t := pawn.get_tree().create_timer(CINEMATIC, true, false, true)
	t.timeout.connect(_begin_active)

func _begin_active() -> void:
	if not cinematic:
		return
	cinematic = false
	active = true
	left = DURATION

func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	counter_left = maxf(counter_left - delta, 0.0)
	if counter_left <= 0.0:
		counter_target = null
	if (active or cinematic) and pawn.health != null and pawn.health.dead:
		_finish(false)
	elif active:
		left -= delta
		value = maxf(MAX * left / DURATION, 0.0)
		if left <= 0.0:
			_finish(true)

func _process(_delta: float) -> void:
	if _aura != null and _aura.visible:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)
		_aura_mat.albedo_color = Color(SILVER.r, SILVER.g, SILVER.b, 0.07 + 0.06 * pulse)
		_light.light_energy = 0.9 + 0.6 * pulse
		_aura.global_position = pawn.global_position + Vector3.UP * 0.98

func _finish(sound: bool) -> void:
	var was := active or cinematic
	active = false
	cinematic = false
	left = 0.0
	counter_left = 0.0
	counter_target = null
	_show_aura(false)
	if was:
		if sound:
			_sound(&"focus_off", -2.0)
		ended.emit()
		if not pawn.get_tree().paused:
			_pulse_id += 1
			Engine.time_scale = 1.0

## Called from his damage filter for each incoming hit: true when Ultra Instinct dodges it.
func try_evade(e: DamageEvent) -> bool:
	if not active or e.type == DamageEvent.Type.FALL or pawn.health == null or pawn.health.dead:
		return false
	if _cooldown > 0.0:
		return true   # still inside the dodge: the follow-up hits of the same flurry miss too
	_cooldown = EVADE_COOLDOWN
	var from := e.hit_point
	var attacker: CharacterPawn = null
	if e.source is CharacterPawn:
		attacker = e.source as CharacterPawn
		from = attacker.global_position
	else:
		attacker = pawn.nearest_target(8.0) as CharacterPawn
	var away := pawn.global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = pawn.global_basis.z
	var side := away.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var dir := (side + away.normalized() * 0.35).normalized()
	var face := (from - pawn.global_position)
	face.y = 0.0
	if pawn.animator != null:
		if not pawn.animator.dodge(dir, face.normalized() if face.length_squared() > 0.0001 else Vector3.ZERO):
			pawn.motor.burst(dir * EVADE_SPEED, 0.25)
		pawn.animator.grant_iframes(EVADE_IFRAMES)
	_time_scale(PULSE_SCALE, PULSE_TIME)
	counter_target = attacker if attacker != null and not attacker.health.dead else null
	counter_left = COUNTER_WINDOW if counter_target != null else 0.0
	_sound(&"focus_evade", 0.0)
	if _fx():
		Burst.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP, 0.8, SILVER)
	return true

## The counter: he flashes to the attacker he just dodged and hits back hard.
func counter() -> bool:
	var t := counter_target
	if t == null or not is_instance_valid(t) or t.health == null or t.health.dead or pawn.weapons == null:
		counter_left = 0.0
		return false
	counter_left = 0.0
	counter_target = null
	var from := pawn.global_position
	var out := from - t.global_position
	out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.0001 else t.global_basis.z
	var spot := t.global_position + out * COUNTER_REACH
	if _fx():
		Burst.spawn(pawn.get_parent(), from + Vector3.UP, 0.7, SILVER)
	pawn.teleport(spot, atan2(out.x, out.z))   # faces him (Godot forward is -z)
	if pawn.animator != null:
		pawn.animator.play_action(COUNTER_CLIP, 1.6, 0.4, 0.3, 0.8, false, false)
		pawn.animator.grant_iframes(0.5)
	var m: MeleeMove = pawn.powers.moves[&"shockwave"]
	var push := -out * COUNTER_PUSH + Vector3.UP * 3.0
	for hb in pawn.weapons.hurtboxes_near(t.global_position + Vector3.UP * 1.1, 0.9):
		pawn.powers._hit(hb, COUNTER_DAMAGE, push * 0.5, m)
		pawn.powers._shove_actor(hb, push)
	_time_scale(PULSE_SCALE, PULSE_TIME)
	_sound(&"focus_counter", 0.0)
	if _fx():
		RingFx.spawn(pawn.get_parent(), t.global_position + Vector3.UP * 0.1, 2.5, SILVER)
		Burst.spawn(pawn.get_parent(), t.global_position + Vector3.UP * 1.1, 1.0, SILVER)
	return true

# --- looks and sound -------------------------------------------------------------------------

func _show_aura(on: bool) -> void:
	if on and _aura == null and pawn.is_inside_tree():
		_aura = MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.62
		cap.height = 2.15
		_aura.mesh = cap
		_aura_mat = StandardMaterial3D.new()
		_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_aura.material_override = _aura_mat
		_aura.top_level = true
		_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aura)
		_light = OmniLight3D.new()
		_light.light_color = SILVER
		_light.omni_range = 5.0
		_aura.add_child(_light)
	if _aura != null:
		_aura.visible = on

func _fx() -> bool:
	return pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree()

func _sound(s: StringName, volume := 0.0) -> void:
	if _fx():
		Sfx.play(pawn.get_parent(), s, pawn.global_position + Vector3.UP * 1.2, volume, 0.02)

## Slows time to `scale` for `real_seconds`, then back to normal (unless another change took over).
func _time_scale(scale: float, real_seconds: float) -> void:
	_pulse_id += 1
	var id := _pulse_id
	Engine.time_scale = scale
	var t := pawn.get_tree().create_timer(real_seconds, true, false, true)
	t.timeout.connect(func() -> void:
		if id == _pulse_id:
			Engine.time_scale = 1.0)
