class_name Ultimate
extends Node
## The one-punch ultimate (step 2e-5): the rage meter full, U spends all of it. A short wind-up
## (he is untouchable, a red-gold aura swells around him), then one punch: a huge shockwave that
## hits everything around him for far more than any other move and throws it away.

signal started
signal struck                      ## the punch lands (the camera shakes and time stops a moment)

const WINDUP := 0.75               ## s (game time)
const RADIUS := 22.0
const DAMAGE := 180.0
const PUSH := 30.0
const LIFT := 6.0
const CLIP := &"Boxing"             ## stance and cock-back (0 to 0.45 s), then the lunging punch
const GOLD := Color(1.0, 0.72, 0.28)

var pawn: CharacterPawn
var winding := false
var _left := 0.0
var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _light: OmniLight3D

func ready_to_use() -> bool:
	return pawn.rage != null and pawn.rage.value >= RageMeter.MAX and not winding \
			and pawn.health != null and not pawn.health.dead and not pawn.suspended \
			and not (pawn.focus != null and pawn.focus.cinematic)

func tick_input(intent: PawnIntent) -> void:
	if intent.ultimate_pressed and ready_to_use():
		start()

func start() -> void:
	if not ready_to_use():
		return
	pawn.rage.spend(RageMeter.MAX)
	winding = true
	_left = WINDUP
	started.emit()
	_sound(&"ultimate_charge", 0.0)
	if pawn.animator != null:
		pawn.animator.play_action(CLIP, 0.6, WINDUP + 0.4, 0.0, 0.45, true)   # the wind-up, held on its last frame
		pawn.animator.grant_iframes(WINDUP + 0.35)
	_show_aura(true)

func _physics_process(delta: float) -> void:
	if not winding:
		return
	if pawn.health != null and pawn.health.dead:
		winding = false
		_show_aura(false)
		return
	_left -= delta
	if _left <= 0.0:
		winding = false
		_strike()

func _process(_delta: float) -> void:
	if _aura != null and _aura.visible:
		var k := clampf(1.0 - _left / WINDUP, 0.0, 1.0) if winding else 1.0
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
		_aura.scale = Vector3.ONE * lerpf(0.6, 1.5, k)
		_aura_mat.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, (0.08 + 0.18 * k) * (0.7 + 0.3 * pulse))
		_light.light_energy = (0.5 + 3.0 * k) * (0.8 + 0.2 * pulse)
		_aura.global_position = pawn.global_position + Vector3.UP * 0.98

func _strike() -> void:
	var centre := pawn.global_position
	if pawn.animator != null:
		pawn.animator.play_action(CLIP, 1.4, 0.45, 0.4, 0.8)   # the punch itself
	var m: MeleeMove = pawn.powers.moves[&"shockwave"]
	var seen := {}
	for hb in pawn.weapons.hurtboxes_near(centre + Vector3.UP, RADIUS):
		if hb.health == null or seen.has(hb.health):
			continue
		seen[hb.health] = true
		var away := hb.global_position - centre
		away.y = 0.0
		var dir := away.normalized() if away.length_squared() > 0.0001 else -pawn.global_basis.z
		var k := lerpf(1.0, 0.55, clampf(away.length() / RADIUS, 0.0, 1.0))
		pawn.powers._hit(hb, DAMAGE, dir * 14.0 * k, m)
		pawn.powers._shove_actor(hb, dir * PUSH * k + Vector3.UP * LIFT)
	for n in pawn.get_tree().get_nodes_in_group(&"throwable"):
		var p := n as ThrowableProp
		if p == null or p.freeze:
			continue
		var away := p.global_position - centre
		if away.length() < RADIUS:
			p.apply_central_impulse((away.normalized() * 16.0 + Vector3.UP * 7.0) * p.mass * 0.5)
	if _fx():
		var w := pawn.get_parent()
		RingFx.spawn(w, centre + Vector3.UP * 0.1, RADIUS, GOLD)
		RingFx.spawn(w, centre + Vector3.UP * 0.1, RADIUS * 0.6, Color(1, 0.4, 0.2))
		Burst.spawn(w, centre + Vector3.UP * 0.4, 3.0, GOLD)
		Burst.spawn(w, centre + Vector3.UP * 1.2, 2.0, Color(1, 0.5, 0.25))
	_sound(&"ultimate_punch", 3.0)
	_show_aura(false)
	struck.emit()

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
		_light.light_color = GOLD
		_light.omni_range = 7.0
		_aura.add_child(_light)
	if _aura != null:
		_aura.visible = on

func _fx() -> bool:
	return pawn.weapons != null and pawn.weapons.effects and pawn.is_inside_tree()

func _sound(s: StringName, volume := 0.0) -> void:
	if _fx():
		Sfx.play(pawn.get_parent(), s, pawn.global_position + Vector3.UP * 1.2, volume, 0.02)
