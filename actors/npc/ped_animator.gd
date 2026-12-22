class_name PedAnimator
extends Node
## A bystander's light animation: plays whole-body clips of the people library straight on the
## AnimationPlayer while the fighters' AnimationTree (and the pawn's combat parts) sleep. wake()
## hands the body back to the full animator the moment something happens to it.

const LIB := preload("res://actors/npc/ped_anims.res")
const BLEND := 0.35

var pawn: CharacterPawn
var female := false
var clip := ""            ## library name without m_/f_
var awake := false        ## the full animator runs
var pace := 1.0           ## personal tempo
var body_scale := 1.0
var _player: AnimationPlayer
var _held: Node3D
var _held_kind := &""

func setup(p: CharacterPawn, model: PedModel) -> void:
	pawn = p
	female = model.female
	body_scale = model.height_scale
	_player = pawn.get_node(^"AnimPlayer") as AnimationPlayer
	if not _player.has_animation_library(&"ped"):
		_player.add_animation_library(&"ped", LIB)
	_sleep(true)

func _sleep(on: bool) -> void:
	awake = not on
	pawn.bystander = on
	pawn.animator.active = not on
	pawn.animator.set_process(not on)
	for n: Node in [pawn.powers, pawn.rift, pawn.ultimate, pawn.focus, pawn.rage, pawn.fight]:
		if n != null:
			n.set_process(not on)
			n.set_physics_process(not on)

## Back to the light animation after wake().
func rest() -> void:
	if awake:
		_sleep(true)
	clip = ""

## The player in a conversation: his own body, borrowed until wake().
static func borrow(p: CharacterPawn) -> PedAnimator:
	if p.weapons != null:
		p.weapons.break_off()
		p.weapons.put_away(true)
	var a := PedAnimator.new()
	a.name = "PedAnimator"
	p.add_child(a)
	var own := PedModel.new()
	a.setup(p, own)
	return a

func wake() -> void:
	if awake:
		return
	hold(&"")
	if pawn.weapons != null:
		pawn.weapons.put_away(false)
	_player.stop(true)
	_player.speed_scale = 1.0
	_sleep(false)
	clip = ""

func has(c: String) -> bool:
	return LIB.has_animation(full(c))

func full(c: String) -> StringName:
	var own := ("f_" if female else "m_") + c
	return StringName(own) if LIB.has_animation(own) else StringName(("m_" if female else "f_") + c)

func play(c: String, from := -1.0, blend := BLEND) -> void:
	if awake or (c == clip and _player.is_playing()):
		return
	clip = c
	var id := full(c)
	if c.contains("/"):   # a clip of the fighters' libraries: "avatar/Boxing"
		if _player.has_animation(c):
			_player.play(c, blend)
			_player.speed_scale = pace
		return
	if not LIB.has_animation(id):
		push_warning("PedAnimator: no clip " + c)
		return
	_player.play("ped/" + id, blend)
	_player.speed_scale = pace
	if from >= 0.0:
		_player.seek(from * LIB.get_animation(id).length)

## Holds clip `c` at `share` of its length: whoever calls this every frame moves the body himself.
func drive(c: String, share: float) -> void:
	if awake:
		return
	if clip != c or not _player.is_playing():
		play(c, share, 0.0)
	_player.speed_scale = 0.0
	_player.seek(clampf(share, 0.0, 0.999) * length(c), true)

func length(c: String) -> float:
	if c.contains("/"):
		return _player.get_animation(c).length if _player.has_animation(c) else 1.0
	var id := full(c)
	return LIB.get_animation(id).length if LIB.has_animation(id) else 1.0

## Ground speed (m/s) at which walking clip `c` doesn't slide on this body.
func stride(c: String) -> float:
	var id := full(c)
	return float(LIB.get_animation(id).get_meta(&"speed", 0.0)) * body_scale if LIB.has_animation(id) else 1.2

## Keeps the feet on the ground: tempo follows the real speed.
func match_speed(speed: float) -> void:
	var s := stride(clip)
	if s > 0.1 and not awake:
		_player.speed_scale = clampf(speed / s, 0.5, 1.6)

## Puts a thing in the right hand: phone, cup, note (a clipboard), box, photo, umbrella,
## trowel, hat, or nothing.
func hold(kind: StringName) -> void:
	if kind == _held_kind:
		return
	_held_kind = kind
	if _held != null:
		_held.queue_free()
		_held = null
	if kind == &"":
		return
	var sks := pawn.get_node(^"Model").find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	(sks[0] as Skeleton3D).add_child(att)
	var mi := thing(kind)
	mi.position = Vector3(0.0, 0.09, 0.035)   # in the palm (the hand bone points along the fingers)
	att.add_child(mi)
	_held = att

static func thing(kind: StringName) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	match kind:
		&"box":
			var b := BoxMesh.new()
			b.size = Vector3(0.3, 0.18, 0.22)
			mi.mesh = b
			mat.albedo_color = Color(0.72, 0.56, 0.36)
		&"photo":
			var b := BoxMesh.new()
			b.size = Vector3(0.1, 0.14, 0.004)
			mi.mesh = b
			mat.albedo_color = Color(0.92, 0.88, 0.78)
		&"umbrella":
			var c := CylinderMesh.new()
			c.top_radius = 0.012; c.bottom_radius = 0.05; c.height = 0.62
			c.radial_segments = 8; c.rings = 1
			mi.mesh = c
			mat.albedo_color = Color(0.05, 0.05, 0.06)
		&"trowel":
			var b := PrismMesh.new()
			b.size = Vector3(0.11, 0.2, 0.012)
			mi.mesh = b
			mat.albedo_color = Color(0.7, 0.72, 0.75)
			mat.metallic = 0.6
		&"hat":
			var c := CylinderMesh.new()
			c.top_radius = 0.09; c.bottom_radius = 0.15; c.height = 0.11
			mi.mesh = c
			mat.albedo_color = Color(0.2, 0.17, 0.15)
		&"cup":
			var c := CylinderMesh.new()
			c.top_radius = 0.042; c.bottom_radius = 0.032; c.height = 0.12
			c.radial_segments = 12; c.rings = 1
			mi.mesh = c
			mat.albedo_color = Color(0.93, 0.9, 0.84)
		&"note":
			var b := BoxMesh.new()
			b.size = Vector3(0.22, 0.3, 0.012)
			mi.mesh = b
			mat.albedo_color = Color(0.94, 0.93, 0.9)
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.075, 0.15, 0.01)
			mi.mesh = b
			mat.albedo_color = Color(0.05, 0.05, 0.06)
			mat.roughness = 0.2
	mi.material_override = mat
	return mi
