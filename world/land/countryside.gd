class_name Countryside
extends Node3D
## What the country needs while the game runs, round whoever is played: tree trunks and rocks to
## bump into (Trunks), grass (Greenery), animals (Wildlife), the things that move by themselves
## (turbines, the lighthouse, the fire, gulls), and the rules of the water.

const NEAR := 2               ## squares of 16 m round him whose trunks are solid
const SINK := 1.1             ## m of water a car drives through; deeper and it is lost

var controller: PlayerController
var player: CharacterPawn
var streamer: WorldStreamer
var terrain: Node3D
var say := Callable()         ## (text) -> shows a short note
var greenery: Greenery
var wildlife: Wildlife
var _tick := 0.0
var _bodies := {}             ## Vector3i-like key -> StaticBody3D
var _shapes := {}
var _reach: Reach
var _stroke := 0.0
var _hint := 0.0
var _sinking: Array[VehiclePawn] = []
var _rotors: Array[Node3D] = []
var _beam: Node3D
var _gulls: Array[MultiMeshInstance3D] = []
var _fire: OmniLight3D

func _ready() -> void:
	CharacterMotor.water = func(p: Vector3) -> float: return Water.depth(terrain, p)
	player.motor.dived_in.connect(_on_dived)
	greenery = Greenery.new()
	greenery.name = "Greenery"
	greenery.terrain = terrain
	greenery.focus = focus
	add_child(greenery)
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	wildlife.land = self
	add_child(wildlife)
	_build_bits()

func _exit_tree() -> void:
	CharacterMotor.water = Callable()

func focus() -> Node3D:
	return controller.pawn as Node3D if controller != null and is_instance_valid(controller.pawn) else player

func ground(p: Vector3) -> float:
	var y: float = terrain.data.get_height(p)
	return 0.0 if is_nan(y) else y

func _physics_process(delta: float) -> void:
	var me := focus()
	if me == null:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_solid(me.global_position)
	_swim(delta)
	_sink(delta)
	_edge(me)

func _process(delta: float) -> void:
	for r in _rotors:
		r.rotate_z(delta * 1.25)
	if _beam != null:
		_beam.rotate_y(delta * 0.7)
	if _fire != null:
		_fire.light_energy = 2.2 + 0.7 * sin(Time.get_ticks_msec() * 0.013) + 0.5 * sin(Time.get_ticks_msec() * 0.031)
	_fly_gulls()

# --- trunks ---------------------------------------------------------------------------------------

func _solid(here: Vector3) -> void:
	var side := 16.0
	var want := {}
	for dz in range(-NEAR, NEAR + 1):
		for dx in range(-NEAR, NEAR + 1):
			var p := Vector3(here.x + dx * side, 0, here.z + dz * side)
			var c := WorldGrid.cell_of(p)
			var cell := streamer.cell_node(c)
			if cell == null or cell.trunks.is_empty():
				continue
			var o := WorldGrid.cell_origin(c)
			var k := Vector2i(floori((p.x - o.x) / side), floori((p.z - o.z) / side))
			var key := Vector4i(c.x, c.y, k.x, k.y)
			want[key] = true
			if not _bodies.has(key) and cell.trunks.has(k):
				_bodies[key] = _body(cell.trunks[k], o)
	for key: Vector4i in _bodies.keys():
		if not want.has(key):
			(_bodies[key] as Node).queue_free()
			_bodies.erase(key)

func _body(rows: PackedFloat32Array, o: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = o
	b.collision_layer = Layers.WORLD_DYNAMIC   # as solid as the rest, but it doesn't push the camera about
	b.collision_mask = 0
	for i in range(0, rows.size(), 4):
		var r := rows[i + 3]
		var s := snappedf(absf(r), 0.05) + (0.0 if absf(r) > 0.05 else 0.06)
		var tall := 4.0 if r > 0.0 else s * 1.7
		var key := Vector2(s, tall)
		if not _shapes.has(key):
			var c := CylinderShape3D.new()
			c.radius = s
			c.height = tall
			_shapes[key] = c
		var cs := CollisionShape3D.new()
		cs.shape = _shapes[key]
		cs.position = Vector3(rows[i], rows[i + 1] + tall * 0.5 - (0.3 if r > 0.0 else 0.0), rows[i + 2])
		b.add_child(cs)
	add_child(b)
	return b

# --- water ----------------------------------------------------------------------------------------

func _on_dived(speed: float) -> void:
	Sfx.play(player, &"dodge", player.global_position + Vector3.UP * 1.3, clampf(speed * 1.5 - 14.0, -14.0, 2.0), 0.1)
	_splash(player.global_position, clampf(speed * 0.12, 0.5, 2.5))

func _splash(at: Vector3, big: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 40
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = 2.0 * big
	p.initial_velocity_max = 5.0 * big
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var q := SphereMesh.new()
	q.radius = 0.06
	q.height = 0.12
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.96, 1.0, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	q.material = m
	p.mesh = q
	add_child(p)
	p.global_position = Vector3(at.x, Land.WATER, at.z)
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

## His arms: a crawl when he swims, small circles when he treads water.
func _swim(delta: float) -> void:
	if not player.motor.swimming():
		if _reach != null:
			_reach.queue_free()
			_reach = null
		return
	if _reach == null:
		_reach = Reach.of(player)
		_reach.palm = &"down"
		_reach.grip = 0.05
	var v := player.motor.horizontal_speed()
	_stroke += delta * (2.2 + v * 0.75)
	var f := -player.global_basis.z
	var r := player.global_basis.x
	var chest := Vector3(player.global_position.x, Land.WATER - 0.12, player.global_position.z)
	var hands: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		var a := _stroke + (PI if s > 0.0 else 0.0)
		if v > 0.6:   # over the water forward, under it back
			hands.append(chest + f * (0.62 + 0.55 * cos(a)) + r * s * (0.24 + 0.1 * absf(sin(a))) + Vector3.UP * (0.42 * maxf(sin(a), 0.0) - 0.4 * maxf(-sin(a), 0.0)))
		else:
			hands.append(chest + f * (0.42 + 0.12 * cos(a * 1.3)) + r * s * (0.5 + 0.14 * sin(a * 1.3)) - Vector3.UP * 0.18)
	_reach.both(hands[0], hands[1])
	if v > 0.6 and fposmod(_stroke, PI) < delta * (2.2 + v * 0.75):
		Sfx.play(player, &"dodge", chest + f, -20.0, 0.2)
		_splash(chest + f * 0.9, 0.35)
	_hint -= delta
	if _hint <= 0.0:
		_hint = 0.5
		if player.motor.way_out(f) != Vector3.INF and say.is_valid():
			say.call("C   climb out")

## A car in deep water: he gets out of it, and it goes down.
func _sink(delta: float) -> void:
	var car := controller.vehicle if controller != null else null
	if car != null and car.global_position.y < Land.WATER + 0.1 and Water.depth(terrain, car.global_position) > SINK:
		car.linear_velocity *= 1.0 - 1.8 * delta
		if car.global_position.y < Land.WATER - 0.35 and controller.try_exit_vehicle(Vector3(car.global_position.x, Land.WATER - 1.0, car.global_position.z) + car.global_basis.x * 1.9):
			_splash(car.global_position, 2.0)
			Sfx.play(player, &"car_crash", car.global_position, -12.0, 0.1)
			_sinking.append(car)
			car.collision_layer = 0
	for c: Variant in _sinking.duplicate():
		if not is_instance_valid(c):
			_sinking.erase(c)
			continue
		var v := c as VehiclePawn
		v.linear_velocity = v.linear_velocity.lerp(Vector3(0, -0.9, 0), 2.0 * delta)
		v.angular_velocity *= 1.0 - 2.0 * delta
		if v.global_position.y < Land.WATER - 5.0 or v.linear_velocity.length() < 0.05 and v.global_position.distance_to(player.global_position) > 60.0:
			_sinking.erase(v)
			v.queue_free()

## The end of the world is open sea: the current takes him back.
func _edge(me: Node3D) -> void:
	var p := me.global_position
	if maxf(absf(p.x), absf(p.z)) < Land.SWIM_OUT:
		return
	var back := Vector3(clampf(p.x, -Land.SWIM_OUT, Land.SWIM_OUT), p.y, clampf(p.z, -Land.SWIM_OUT, Land.SWIM_OUT))
	me.global_position = p.move_toward(back, 0.6)
	if _hint <= 0.0 and say.is_valid():
		_hint = 4.0
		say.call("There's nothing out there but water")
	_hint -= 0.016

# --- what moves by itself ----------------------------------------------------------------------------

func _build_bits() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.91, 0.92)
	white.roughness = 0.5
	var hub := LandPlaces.named_place(&"turbines")
	for t: Vector3 in LandPlaces.TURBINES:
		var rotor := Node3D.new()
		add_child(rotor)
		rotor.position = hub.at(t + Vector3(0, 42.2, 3.0))
		rotor.rotation.z = t.x
		for i in 3:
			var blade := MeshInstance3D.new()
			var m := PrismMesh.new()
			m.size = Vector3(2.0, 18.0, 0.25)
			m.left_to_right = 0.2
			m.material = white
			blade.mesh = m
			blade.transform = Transform3D(Basis(Vector3.BACK, i * TAU / 3.0), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 9.4, 0))
			rotor.add_child(blade)
		_rotors.append(rotor)
	var light := LandPlaces.named_place(&"lighthouse")
	_beam = Node3D.new()
	add_child(_beam)
	_beam.position = light.at(Vector3(4, 25.6, -4))
	for s: float in [0.0, PI]:
		var cone := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.7
		c.bottom_radius = 9.0
		c.height = 130.0
		c.radial_segments = 12
		c.rings = 6
		var sm := ShaderMaterial.new()
		sm.shader = load("res://world/land/materials/beam.gdshader")
		c.material = sm
		cone.mesh = c
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.transform = Transform3D(Basis(Vector3.UP, s) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, -65, 0))
		_beam.add_child(cone)
	var camp := LandPlaces.named_place(&"camp")
	_fire = OmniLight3D.new()
	_fire.light_color = Color(1.0, 0.55, 0.22)
	_fire.omni_range = 9.0
	_fire.distance_fade_enabled = true
	_fire.distance_fade_begin = 60.0
	add_child(_fire)
	_fire.position = camp.at(Vector3(0, 0.7, 4))
	var flames := MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(0.9, 1.2)
	fm.center_offset = Vector3(0, 0.6, 0)
	var fs := ShaderMaterial.new()
	fs.shader = load("res://world/land/materials/flame.gdshader")
	fm.material = fs
	flames.mesh = fm
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.visibility_range_end = 150.0
	add_child(flames)
	flames.position = camp.at(Vector3(0, 0.15, 4))
	if DisplayServer.get_name() == "headless":
		return
	for k: StringName in [&"harbour", &"beach", &"lighthouse"]:
		var g := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _gull()
		mm.instance_count = 9
		g.multimesh = mm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c := Land.place(k)
		g.position = Vector3(c.x + (40.0 if k == &"harbour" else 0.0), Land.level(k) + 16.0, c.y)
		g.custom_aabb = AABB(Vector3(-60, -15, -60), Vector3(120, 30, 120))
		g.visibility_range_end = 380.0
		add_child(g)
		_gulls.append(g)

## Two wings and a body; the shader flaps them (UV.x = how far out on the wing).
func _gull() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, out: float) -> void:
		st.set_uv(Vector2(out, 0))
		st.set_normal(Vector3.UP)
		st.add_vertex(p)
	for s: float in [-1.0, 1.0]:
		for t: Array in [[Vector3(0, 0, -0.16), 0.0, Vector3(s * 0.4, 0, -0.14), 0.5, Vector3(0, 0, 0.14), 0.0], [Vector3(s * 0.4, 0, -0.14), 0.5, Vector3(s * 0.38, 0, 0.1), 0.5, Vector3(0, 0, 0.14), 0.0],
				[Vector3(s * 0.4, 0, -0.14), 0.5, Vector3(s * 0.85, 0, 0.08), 1.0, Vector3(s * 0.38, 0, 0.1), 0.5]]:
			for i in 3:
				put.call(t[i * 2], t[i * 2 + 1])
	for t: Vector3 in [Vector3(0, 0.02, -0.34), Vector3(0.07, 0, 0.05), Vector3(-0.07, 0, 0.05), Vector3(0.07, 0, 0.05), Vector3(0.05, 0, 0.36), Vector3(-0.07, 0, 0.05), Vector3(0.05, 0, 0.36), Vector3(-0.05, 0, 0.36), Vector3(-0.07, 0, 0.05)]:
		put.call(t, 0.0)
	var m := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://world/land/materials/gull.gdshader")
	m.surface_set_material(0, mat)
	return m

func _fly_gulls() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	for g in _gulls:
		if g.global_position.distance_to(cam.global_position) > 400.0:
			continue
		for i in 9:
			var r := 12.0 + i * 4.3
			var a := t * (5.5 + (i % 3)) / r * (1.0 if i % 2 else -1.0) + i * 2.1
			var p := Vector3(cos(a) * r, sin(t * 0.4 + i) * 3.0 + (i % 4) * 2.0, sin(a) * r * 0.8)
			var d := Vector3(-sin(a), 0.08 * cos(t * 0.4 + i), cos(a) * 0.8) * (1.0 if i % 2 else -1.0)
			var b := Basis.looking_at(d) * Basis(Vector3.BACK, 0.35 * (1.0 if i % 2 else -1.0))
			g.multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * 0.8), p))
