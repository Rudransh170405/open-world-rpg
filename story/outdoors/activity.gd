class_name Activity
extends RefCounted
## One thing he does out in the country, for as long as he likes. Pastimes walks him there, borrows
## his body (`anim`), gives the keys and ends it; what is seen and what comes of it is in here.
## An entry (PastimePlaces) names it by `do`; `now` is that entry.

var life: Pastimes
var now := {}
var him: CharacterPawn
var anim: PedAnimator
var pose: BodyPose
var t := 0.0
var props: Array[Node3D] = []

func setup(p: Pastimes, e: Dictionary) -> void:
	life = p
	now = e
	him = p.story.player
	anim = p._anim
	pose = BodyPose.on(him)

func start() -> void:
	pass

## Every picture, and every tick of the physics.
func frame(_delta: float) -> void:
	pass

func tick(_delta: float) -> void:
	pass

## E while he is at it.
func press() -> void:
	pass

func hint() -> String:
	return ""

## A step in any direction ends it (not for whoever steers with W A S D).
func steps_away() -> bool:
	return true

## He gets about while he does it: the world goes on round him, marks and all.
func roams() -> bool:
	return false

## He has had enough. False: it takes a moment more, and ends by itself.
func leave() -> bool:
	return true

## Always called at the end, whatever ended it.
func finish() -> void:
	pass

func over() -> void:
	finish()
	for n in props:
		if is_instance_valid(n):
			n.queue_free()
	props = []
	if is_instance_valid(pose):
		pose.queue_free()

# --- help -----------------------------------------------------------------------------------------

## A point in his own frame: x to the right, y up, z ahead.
func by(right: float, up: float, ahead: float) -> Vector3:
	return him.global_position + him.global_basis * Vector3(right, up, -ahead)

func outdoors() -> Outdoors:
	return life.outdoors

func book() -> Dictionary:
	return life.story.profile.country

func note(s: String) -> void:
	life.story.romance.ui.note(s)

func sound(what: StringName, at: Vector3, db := 0.0, jitter := 0.08) -> void:
	Sfx.play(him.get_parent(), what, at, db, jitter)

static func paint(c: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func part(mesh: PrimitiveMesh, c: Color, metal := 0.0) -> MeshInstance3D:
	mesh.material = paint(c, metal, 0.35 if metal > 0.0 else 0.75)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

static func box(size: Vector3, c: Color, metal := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return part(b, c, metal)

static func rod(r0: float, r1: float, long: float, c: Color, metal := 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = long
	m.radial_segments = 12
	m.rings = 1
	return part(m, c, metal)

static func ball(r: float, c: Color) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return part(m, c)

## Something in the world that goes when he is done.
func put(n: Node3D, at := Vector3.INF) -> Node3D:
	n.top_level = true
	life.add_child(n)
	n.global_position = him.global_position + Vector3.UP if at == Vector3.INF else at
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	props.append(n)
	return n

## Lays the thing `n` (made 1 m long along y) from a to b.
static func span(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.001:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	n.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)
