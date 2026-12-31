class_name Boat
extends CharacterBody3D
## A small open boat on the water of the island (Land.WATER): a rowing boat or one with a motor.
## It floats where the water is deep enough, runs aground where it isn't, and bumps into quays and
## posts. Boating moves it; nobody in it: it lies there and rocks.

const KINDS := {
	&"row": {long = 3.7, wide = 1.42, side = 0.52, speed = 3.0, gain = 1.6, turn = 0.9, colour = Color(0.18, 0.36, 0.3), inside = Color(0.5, 0.36, 0.22)},
	&"motor": {long = 5.6, wide = 2.05, side = 0.78, speed = 15.0, gain = 4.0, turn = 1.15, colour = Color(0.86, 0.87, 0.88), inside = Color(0.42, 0.29, 0.17)},
}
const DRAUGHT := 0.45             ## m of water it needs
const FLOOR := 0.06               ## m over the water, or the sea would show inside

var kind := &"row"
var spec := {}
var terrain: Node3D
var speed := 0.0
var body: Node3D                  ## what is seen, and rocks
var turning := 0.0
var _t := 0.0
var _foam: CPUParticles3D
var _aground := false

static func make(k: StringName, ground: Node3D) -> Boat:
	var b := Boat.new()
	b.kind = k
	b.spec = KINDS[k]
	b.terrain = ground
	return b

func _init() -> void:
	collision_layer = Layers.WORLD_DYNAMIC
	collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

func _ready() -> void:
	_t = randf() * 9.0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(spec.wide * 0.92, spec.side + 0.35, spec.long * 0.94)
	c.shape = s
	c.position.y = spec.side * 0.5
	add_child(c)
	body = Node3D.new()
	add_child(body)
	_build()
	if DisplayServer.get_name() != "headless":
		_foam = _wake()

func _physics_process(delta: float) -> void:
	_t += delta
	var swell := 0.3 if kind == &"row" else 0.4
	body.position.y = 0.035 * sin(_t * 1.3)
	body.rotation.x = 0.018 * sin(_t * 1.05) + clampf(speed / float(spec.speed), 0.0, 1.0) * (0.075 if kind == &"motor" else 0.0)
	body.rotation.z = 0.03 * sin(_t * 0.8 + 1.0) * swell * 2.0 + turning * clampf(speed / 9.0, 0.0, 1.0) * 0.28
	if _foam != null:
		_foam.emitting = absf(speed) > 1.6
		_foam.initial_velocity_max = absf(speed) * 0.12 + 0.3

func _deep(p: Vector3) -> bool:
	return Water.depth(terrain, p) > DRAUGHT

## One tick at the oars or the wheel: gas and wheel -1..1 (wheel > 0: to the left).
func steer(delta: float, gas: float, wheel: float) -> void:
	var top: float = spec.speed * (gas if gas > 0.0 else gas * 0.35)
	speed = move_toward(speed, top, (spec.gain if absf(top) > absf(speed) else spec.gain * 0.45 + absf(speed) * 0.12) * delta)
	turning = lerpf(turning, wheel, 1.0 - exp(-4.0 * delta))
	var bite := clampf(absf(speed) / (float(spec.speed) * 0.25), 0.35 if kind == &"row" else 0.0, 1.0)
	rotation.y += turning * float(spec.turn) * bite * delta * (1.0 if speed >= -0.2 else -1.0)
	var ahead := -global_basis.z
	var was := global_position
	var nose := global_position + ahead * float(spec.long) * 0.5 * (signf(speed) if speed != 0.0 else 1.0)
	_aground = absf(speed) > 0.05 and not _deep(nose + ahead * speed * delta)
	if _aground:
		speed = 0.0
	velocity = ahead * speed
	if absf(speed) > 0.02:
		move_and_slide()
		var went := (global_position - was).length() / delta
		if went < absf(speed) * 0.6:
			if absf(speed) > 4.0:
				Sfx.play(self, &"car_crash", nose, -14.0, 0.1)
			speed = signf(speed) * went
	global_position.y = Land.WATER
	var edge := Land.SWIM_OUT - 12.0
	global_position.x = clampf(global_position.x, -edge, edge)
	global_position.z = clampf(global_position.z, -edge, edge)

func aground() -> bool:
	return _aground

## Where the hands find their work, where he sits (his feet's place) and which way he looks.
func seat() -> Transform3D:
	var y := FLOOR + (0.0 if kind == &"row" else 0.02)
	var z := 0.15 if kind == &"row" else 0.5
	return body.global_transform * Transform3D(Basis(Vector3.UP, PI if kind == &"row" else 0.0), Vector3(0, y, z))

# --- how it is made --------------------------------------------------------------------------------

## Half the width and the height of the side at `u` (0 stern, 1 bow).
func _half(u: float) -> float:
	var full: float = spec.wide * 0.5
	return full * (0.78 + 0.22 * smoothstep(0.0, 0.3, u)) * (1.0 - pow(maxf(u - 0.45, 0.0) / 0.55, 2.2)) + 0.02

func _rim(u: float) -> float:
	return float(spec.side) * (1.0 + 0.28 * pow(maxf(u - 0.4, 0.0) / 0.6, 2.0))

func _build() -> void:
	var n := 14
	var long: float = spec.long
	var outer := SurfaceTool.new()
	var inner := SurfaceTool.new()
	for st: SurfaceTool in [outer, inner]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(u: float, thin: float) -> PackedVector3Array:   # from the left rim round the keel to the right one
		var h := maxf(_half(u) - thin, 0.004)
		var z := long * (0.5 - u)
		var rim := _rim(u)
		var low := -0.3 * (1.0 - pow(maxf(u - 0.55, 0.0) / 0.45, 2.0)) + thin * 2.0
		return PackedVector3Array([Vector3(-h, rim, z), Vector3(-h * 0.93, rim * 0.35, z), Vector3(-h * 0.6, low * 0.75, z), Vector3(0, low, z),
				Vector3(h * 0.6, low * 0.75, z), Vector3(h * 0.93, rim * 0.35, z), Vector3(h, rim, z)])
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		for w in 2:
			var a: PackedVector3Array = ring.call(u0, 0.045 * w)
			var b: PackedVector3Array = ring.call(u1, 0.045 * w)
			var st: SurfaceTool = [outer, inner][w]
			for k in 6:
				for v: Vector3 in ([a[k], a[k + 1], b[k], b[k], a[k + 1], b[k + 1]] if w == 0 else [a[k], b[k], a[k + 1], b[k], b[k + 1], a[k + 1]]):
					st.add_vertex(v)
	var back: PackedVector3Array = ring.call(0.0, 0.0)   # the stern
	for k in range(1, 6):
		for v: Vector3 in [back[0], back[k + 1], back[k]]:
			outer.add_vertex(v)
		for v: Vector3 in [back[0] + Vector3(0, 0, -0.05), back[k] + Vector3(0, 0, -0.05), back[k + 1] + Vector3(0, 0, -0.05)]:
			inner.add_vertex(v)
	for i in 2:
		var st: SurfaceTool = [outer, inner][i]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := Activity.paint([spec.colour, spec.inside][i], 0.0, 0.35 if kind == &"motor" and i == 0 else 0.75)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		body.add_child(mi)
	var wood: Color = spec.inside
	for i in 7:   # the floor boards, over the water
		var u := 0.04 + i * 0.13
		var z := long * (0.5 - u - 0.065)
		_put(Activity.box(Vector3(_half(u + 0.06) * 1.84, 0.03, long * 0.128), wood.darkened(0.08 * (i % 2))), Vector3(0, FLOOR - 0.015, z))
	for i in n:   # the rim
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * _half(u0), _rim(u0), long * (0.5 - u0))
			var b := Vector3(s * _half(u1), _rim(u1), long * (0.5 - u1))
			var r := Activity.box(Vector3(0.07, 0.045, a.distance_to(b) + 0.03), wood.lightened(0.12))
			body.add_child(r)
			r.transform = Transform3D(Basis.looking_at(b - a), (a + b) * 0.5)
	var bench := Venues.SEAT - 0.03
	if kind == &"row":
		for z: float in [0.15, 1.25, -1.0]:
			var u := 0.5 - z / long
			_put(Activity.box(Vector3(_half(u) * 1.9, 0.045, 0.27), wood.lightened(0.05)), Vector3(0, FLOOR + bench - (0.0 if z == 0.15 else 0.04), z))
	else:
		_put(Activity.box(Vector3(0.62, 0.42, 0.46), Color(0.14, 0.2, 0.3)), Vector3(0, FLOOR + 0.24, 0.52))
		_put(Activity.box(Vector3(0.62, 0.42, 0.09), Color(0.14, 0.2, 0.3)), Vector3(0, FLOOR + 0.68, 0.8))
		_put(Activity.box(Vector3(1.1, 0.55, 0.34), Color(0.84, 0.85, 0.86)), Vector3(0, FLOOR + 0.42, -0.36))
		var glass := Activity.box(Vector3(1.2, 0.34, 0.02), Color(0.6, 0.75, 0.82, 0.35))
		(glass.mesh as BoxMesh).material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.rotation.x = 0.45
		_put(glass, Vector3(0, FLOOR + 0.88, -0.44))
		var wheel := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.15
		t.outer_radius = 0.18
		t.rings = 20
		t.ring_segments = 8
		t.material = Activity.paint(Color(0.07, 0.07, 0.08))
		wheel.mesh = t
		wheel.name = "Wheel"
		wheel.rotation.x = 1.15
		_put(wheel, WHEEL)
		for z: float in [1.75]:
			_put(Activity.box(Vector3(_half(0.18) * 1.8, 0.3, 0.45), Color(0.14, 0.2, 0.3)), Vector3(0, FLOOR + 0.16, z))
		_put(Activity.box(Vector3(0.36, 0.42, 0.42), Color(0.1, 0.1, 0.11)), Vector3(0, float(spec.side) + 0.12, long * 0.5 + 0.16))
		_put(Activity.box(Vector3(0.12, 0.9, 0.2), Color(0.16, 0.16, 0.17)), Vector3(0, 0.1, long * 0.5 + 0.18))

const WHEEL := Vector3(0, FLOOR + 0.8, -0.12)

func _put(n: MeshInstance3D, at: Vector3) -> void:
	n.position = at
	body.add_child(n)

## White water behind it, flat on the sea.
func _wake() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.amount = 70
	p.lifetime = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(float(spec.wide) * 0.3, 0.01, 0.2)
	p.direction = Vector3.RIGHT
	p.spread = 180.0
	p.flatness = 1.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.1
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var q := PlaneMesh.new()
	q.size = Vector2(2.0, 2.0)
	var soft := GradientTexture2D.new()   # soft at the edge, or it looks like plates
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.98, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.0)])
	soft.gradient = g
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft
	m.albedo_color = Color(0.9, 0.95, 0.96)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9
	q.material = m
	p.mesh = q
	add_child(p)
	p.position = Vector3(0, 0.05, float(spec.long) * 0.55)
	p.emitting = false
	return p
