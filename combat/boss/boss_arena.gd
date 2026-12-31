class_name BossArena
extends Node3D
## The place of a boss fight: a ring of mist nobody gets out of (nor over), and what happens to the
## place as the fight goes on: flares, things out of his memory that hang in the air, towers that
## grow out of the ground and fall over, the street breaking away on the other side. Everything here
## belongs to the fight and goes when it is over.

const HEIGHT := 9.0            ## m: nobody flies higher
const HEAL := 0.35             ## of his strength, from a light
const STEAL := 14.0            ## s a power stays taken

static var _mist: Shader
static var _flame: Shader
static var _glass: ShaderMaterial

var kind := &"yard"
var radius := 14.0
var floor_y := 0.0
var player: CharacterPawn
var boss: CharacterPawn
var daylight: Daylight
var population: PopulationManager
var towers: Array[Node3D] = []
var clones: Array[CharacterPawn] = []
var glow := Color.WHITE
var note := Callable()         ## text -> shown small
var _wall: MeshInstance3D
var _wall_mat: ShaderMaterial
var _lights: Array[Node3D] = []
var _drift: Array = []         ## [node, start, speed, spin]
var _falling: Array = []       ## [tower, dir, secs, t, mark]
var _other: OtherSide
var _t := 0.0
var _seen := 0.0
var _clear := 0.0
var _mood := ""                ## the light there was before it became the other side
var _taken := &""
var _rng := RandomNumberGenerator.new()

static func open(parent: Node, at: Vector3, what: StringName, him: CharacterPawn, who: CharacterPawn, light: Color) -> BossArena:
	var a := BossArena.new()
	a.kind = what
	a.player = him
	a.boss = who
	a.floor_y = at.y
	a.glow = light
	a.name = "BossArena"
	parent.add_child(a)
	a.global_position = at
	a._begin()
	return a

## The place near `at` with the most open sky over it and the fewest walls: nobody wants to fight a
## giant under a ceiling.
static func open_ground(world: World3D, at: Vector3, r := 13.0) -> Vector3:
	var space := world.direct_space_state
	var best := at
	var top := -INF
	for i in 33:
		var c := at + (Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, (i - 1) % 8 * TAU / 8.0) * (3.5 + 3.5 * ((i - 1) / 8)))
		var score := -c.distance_to(at) * 0.2
		for k in 16:
			var p := c + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0 + (0.4 if k > 7 else 0.0)) * (r if k < 8 else r * 0.5) + Vector3.UP * 0.6
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 14.0, Layers.WORLD_STATIC)).is_empty():
				score += 2.0
			if CityLayout.on_road(p.x, p.z):   # not among the cars
				score -= 3.0
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 1.2, p + Vector3.UP * 0.6, Layers.WORLD_STATIC)).is_empty():
				score += 1.0
		if score > top:
			top = score
			best = c
	return best

## m from `from` along `dir` to the mist; INF if it isn't in the way, or he is inside already.
func gap_to(from: Vector3, dir: Vector3) -> float:
	var off := StrikeMark._flat(from - global_position)
	var along := -off.dot(dir)
	var r := radius + 1.0
	var beside := off.length_squared() - along * along
	if along <= 0.0 or off.length() <= r or beside >= r * r:
		return INF
	return along - sqrt(r * r - beside)

func _begin() -> void:
	add_to_group(&"boss_arena")
	_rng.seed = int(global_position.x * 7.0 + global_position.z)
	if _mist == null:
		_mist = load("res://combat/boss/mist_wall.gdshader")
	_wall = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 5.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 48
	c.rings = 1
	_wall.mesh = c
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = _mist
	_wall_mat.set_shader_parameter(&"tint", glow)
	_wall.material_override = _wall_mat
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.position.y = 2.5
	add_child(_wall)
	var far := (player.global_position - global_position) * Vector3(1, 0, 1)
	if far.length() > radius - 1.0:   # it closes round him from where he stands
		var full := radius
		radius = far.length() + 1.5
		create_tween().tween_property(self, "radius", full, maxf((radius - full) / 3.5, 0.5))
	match kind:
		&"other":
			_other = OtherSide.round_him(get_parent(), global_position)
		&"towers":
			_raise(3)
		&"oven":
			_fires(8, Color(1.0, 0.45, 0.12))
		&"grove":
			_fires(5, Color(0.45, 1.0, 0.4))
		&"fountain":
			_fires(4, Color(0.45, 0.7, 1.0))
		&"yard":
			_fires(4, Color(1.0, 0.7, 0.35))

## The next stage of the fight: what the place does.
func turn(what: StringName) -> void:
	give_back()
	_light()
	match what:
		&"closer":
			_shrink(10.0)
		&"flares":
			_fires(6, Color(1.0, 0.16, 0.08), 0.8)
		&"embers":
			_fires(8, Color(1.0, 0.3, 0.05), 0.6)
			_float(["bread", "bread", "bread", "tray", "bread", "tray", "bread", "bread"])
		&"memories":
			_float(["umbrella", "onion", "cup", "photo", "onion", "chair", "photo", "book", "onion", "plant", "umbrella", "photo"])
		&"across":   # they fight on, and the city round them isn't the city any more
			if daylight != null:
				_mood = daylight.mood if daylight.held else "night"
				daylight.set_mood("other", 1.5)
			_other = OtherSide.round_him(get_parent(), global_position)
			_shrink(11.5)
		&"rise":
			_raise(3 if towers.size() > 1 else 5)
		&"fall_away":
			if _other != null:
				_other.break_away()
			_shrink(12.0)

func _shrink(to: float) -> void:
	create_tween().tween_property(self, "radius", to, 2.5).set_trans(Tween.TRANS_SINE)
	Sfx.play(self, "boss_turn", global_position, -2.0)

func _process(delta: float) -> void:
	_t += delta
	_wall.scale = Vector3(radius, 1.0, radius)
	_seen = move_toward(_seen, 0.0, delta * 1.5)
	_wall_mat.set_shader_parameter(&"flash", _seen)
	for d: Array in _drift:
		var n: Node3D = d[0]
		var up := 1.0 - exp(-_t * 0.02)
		n.position = d[1] + Vector3(0, sin(_t * d[2] + d[1].x) * 0.35 + up, 0)
		n.rotate_y(delta * d[3])
		n.rotate_x(delta * d[3] * 0.4)
	for l in _lights:
		if is_instance_valid(l):
			l.position.y = 1.0 + 0.15 * sin(_t * 2.5)

func _physics_process(delta: float) -> void:
	_keep(player, delta)
	_keep(boss, delta)
	for c in clones:
		_keep(c, delta)
	_clear -= delta
	if _clear <= 0.0:
		_clear = 0.5
		_clear_people()
	_tick_lights()
	_tick_falling(delta)

## Nobody leaves: the mist gives no way, on the ground or in the air.
func _keep(p: Variant, _delta: float) -> void:
	if not is_instance_valid(p) or (p as CharacterPawn).health.dead:
		return
	var c := p as CharacterPawn
	var off := (c.global_position - global_position) * Vector3(1, 0, 1)
	var edge := radius - 0.5
	if off.length() > edge:
		var n := off.normalized()
		if off.length() < edge + 4.0:   # pushed, not through a wall
			c.move_and_collide(-n * minf(off.length() - edge, 0.5))
		else:
			c.global_position -= n * (off.length() - edge)
		var out := c.velocity.dot(n)
		if out > 0.0:
			c.velocity -= n * out
		if c == player:
			_seen = 1.0
	if c.global_position.y > floor_y + HEIGHT:
		c.global_position.y = floor_y + HEIGHT
		c.velocity.y = minf(c.velocity.y, 0.0)

## Whoever happened to stand here runs for it.
func _clear_people() -> void:
	if population == null:
		return
	for p in population.peds:
		if not is_instance_valid(p) or p.health.dead or StrikeMark._flat(p.global_position - global_position).length() > radius + 3.0:
			continue
		var b := p.get_node_or_null(^"Brain") as PedController
		if b != null:
			b.scare(boss.global_position if is_instance_valid(boss) else global_position, 8.0)

# --- light that heals ---------------------------------------------------------------------------

## Somebody out there remembers him: a warm light he can fetch.
func _light() -> void:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.2
	s.height = 0.4
	n.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.95, 0.7)
	n.material_override = m
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 4.0
	l.omni_range = 6.0
	n.add_child(l)
	add_child(n)
	var at := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * 6.0
	n.position = free_spot(at, 0.7) + Vector3.UP
	_lights.append(n)

func _tick_lights() -> void:
	for l in _lights.duplicate():
		if not is_instance_valid(l) or not is_instance_valid(player):
			continue
		var off: Vector3 = l.global_position - player.global_position
		if Vector2(off.x, off.z).length() < 1.3 and absf(off.y) < 2.2 and not player.health.dead and player.health.fraction() < 0.995:
			_lights.erase(l)
			l.queue_free()
			player.health.heal(player.health.max_health * HEAL)
			Sfx.play(player, "love_up", player.global_position + Vector3.UP, 2.0)
			RingFx.spawn(get_parent(), player.global_position + Vector3.UP * 0.1, 2.0, Color(1.0, 0.8, 0.45))

func lights() -> int:
	return _lights.size()

# --- a taken power ------------------------------------------------------------------------------

func steal(p: CharacterPawn) -> void:
	give_back()
	_taken = p.powers.current()
	p.powers.stolen[_taken] = STEAL
	Sfx.play(p, "rift_select", p.global_position + Vector3.UP, 4.0)
	if note.is_valid():
		note.call("You've forgotten how to do it: %s. Break his stance, or wait." % p.powers.display_name(_taken))

func give_back() -> void:
	if _taken != &"" and is_instance_valid(player):
		player.powers.stolen.erase(_taken)
	_taken = &""

# --- what stands and lies about -------------------------------------------------------------------

## A place near `off` (from the middle) with nothing solid within `r`.
func free_spot(off: Vector3, r: float) -> Vector3:
	var ball := SphereShape3D.new()
	ball.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = Layers.WORLD_STATIC | Layers.VEHICLE
	var space := get_world_3d().direct_space_state
	for i in 16:
		var at := off.rotated(Vector3.UP, (i + 1) / 2 * (1 if i % 2 == 0 else -1) * TAU / 16.0)
		q.transform = Transform3D(Basis(), global_position + at + Vector3.UP * (r + 0.25))
		if space.intersect_shape(q, 1).is_empty():
			return at
	return off * 0.3

func _fires(n: int, col: Color, at := 0.92) -> void:
	if _flame == null:
		_flame = load("res://combat/boss/flame.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _flame
	m.set_shader_parameter(&"tint", col)
	for i in n:
		var a := (i + 0.5) * TAU / n
		var f := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.1, 1.7)
		f.mesh = q
		f.material_override = m
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.custom_aabb = AABB(Vector3(-0.6, -0.9, -0.6), Vector3(1.2, 1.8, 1.2))
		add_child(f)
		f.position = Vector3.FORWARD.rotated(Vector3.UP, a) * radius * at + Vector3.UP * 0.82
		if i % 2 == 0:   # not more lights than the laptop likes
			var l := OmniLight3D.new()
			l.light_color = col
			l.light_energy = 2.5
			l.omni_range = 7.0
			l.position.y = 0.6
			f.add_child(l)

static func _box(size: Vector3, col: Color, shine := 0.0) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	b.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	if shine > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = shine
	b.material_override = mat
	return b

static func _round(r: float, h: float, top: float, col: Color) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = top
	m.height = h
	m.radial_segments = 12
	b.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	b.material_override = mat
	return b

## Things of his, larger than they were, hanging in the air out of everybody's way.
static func thing(what: String) -> Node3D:
	var n := Node3D.new()
	match what:
		"umbrella":
			var top := _round(0.9, 0.35, 0.02, Color(0.05, 0.05, 0.06))
			top.position.y = 0.6
			var stick := _round(0.025, 1.5, 0.025, Color(0.35, 0.2, 0.1))
			n.add_child(top)
			n.add_child(stick)
		"onion":
			var s := MeshInstance3D.new()
			var m := SphereMesh.new()
			m.radius = 0.32
			m.height = 0.58
			s.mesh = m
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.78, 0.5, 0.22)
			mat.roughness = 0.4
			s.material_override = mat
			var tip := _round(0.1, 0.3, 0.01, Color(0.7, 0.5, 0.3))
			tip.position.y = 0.38
			n.add_child(s)
			n.add_child(tip)
		"cup":
			n.add_child(_round(0.24, 0.45, 0.3, Color(0.9, 0.88, 0.82)))
		"photo":
			n.add_child(_box(Vector3(0.8, 1.0, 0.05), Color(0.3, 0.18, 0.1)))
			var p := _box(Vector3(0.66, 0.86, 0.06), Color(0.95, 0.85, 0.65), 0.35)
			n.add_child(p)
		"chair":
			for q: Array in [[Vector3(0.6, 0.06, 0.6), Vector3.ZERO], [Vector3(0.6, 0.8, 0.06), Vector3(0, 0.4, 0.27)], [Vector3(0.05, 0.6, 0.05), Vector3(0.25, -0.3, 0.25)],
					[Vector3(0.05, 0.6, 0.05), Vector3(-0.25, -0.3, 0.25)], [Vector3(0.05, 0.6, 0.05), Vector3(0.25, -0.3, -0.25)], [Vector3(0.05, 0.6, 0.05), Vector3(-0.25, -0.3, -0.25)]]:
				var b := _box(q[0], Color(0.45, 0.28, 0.14))
				b.position = q[1]
				n.add_child(b)
		"book":
			n.add_child(_box(Vector3(0.5, 0.7, 0.14), Color(0.55, 0.12, 0.12)))
		"plant":
			n.add_child(_round(0.2, 0.35, 0.28, Color(0.7, 0.35, 0.2)))
			for i in 6:
				var leaf := _box(Vector3(0.1, 0.6, 0.02), Color(0.2, 0.55, 0.2))
				leaf.position = Vector3(0, 0.4, 0)
				leaf.rotation = Vector3(0.5, i * TAU / 6.0, 0)
				n.add_child(leaf)
		"bread":
			var s := MeshInstance3D.new()
			var m := CapsuleMesh.new()
			m.radius = 0.22
			m.height = 0.8
			s.mesh = m
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.72, 0.42, 0.16)
			s.material_override = mat
			s.rotation.z = PI * 0.5
			n.add_child(s)
		"tray":
			n.add_child(_box(Vector3(1.1, 0.05, 0.7), Color(0.15, 0.15, 0.16)))
	return n

func _float(what: Array) -> void:
	for i in what.size():
		var n := thing(what[i])
		add_child(n)
		var a := i * TAU / what.size() + 0.2
		var at := Vector3.FORWARD.rotated(Vector3.UP, a) * _rng.randf_range(7.0, 13.0) + Vector3.UP * _rng.randf_range(3.2, 5.5)
		n.scale = Vector3.ONE * 0.01
		n.position = at
		n.create_tween().tween_property(n, "scale", Vector3.ONE * 1.3, 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_drift.append([n, at, _rng.randf_range(0.5, 1.0), _rng.randf_range(-0.5, 0.5)])

# --- towers -------------------------------------------------------------------------------------

const TOWER := Vector3(1.8, 7.5, 1.8)

## Lorne's towers come up through the ground. They are solid: something to stand behind, until he
## throws them over.
func _raise(n: int) -> void:
	for i in n:
		var off := free_spot(Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(6.0, radius - 2.5), 1.6)
		if off.length() < 3.0 or towers.any(func(t: Node3D) -> bool: return t.position.distance_to(off) < 3.6) or _near_somebody(off, 2.2):
			continue
		var t := StaticBody3D.new()
		t.collision_layer = Layers.WORLD_STATIC
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = TOWER
		cs.shape = bs
		cs.position.y = TOWER.y * 0.5
		t.add_child(cs)
		var b := _box(TOWER, Color.WHITE)
		if _glass == null:
			_glass = ShaderMaterial.new()
			_glass.shader = load("res://combat/boss/tower.gdshader")
		b.material_override = _glass
		b.position.y = TOWER.y * 0.5
		t.add_child(b)
		add_child(t)
		t.position = off + Vector3.DOWN * TOWER.y
		towers.append(t)
		t.create_tween().tween_property(t, "position", off, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		Sfx.play(self, "tower_rise", t.global_position + Vector3.UP * TOWER.y, 3.0)

func _near_somebody(off: Vector3, r: float) -> bool:
	for p: Variant in [player, boss]:
		if is_instance_valid(p) and StrikeMark._flat((p as Node3D).global_position - global_position - off).length() < r:
			return true
	return false

## The nearest ones fall his way.
func topple(by: BossFighter, n: int) -> void:
	var near := towers.filter(func(t: Node3D) -> bool: return t.position.y > -0.2)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	for t: Node3D in near.slice(0, n):
		towers.erase(t)
		var dir := StrikeMark._flat(player.global_position - t.global_position).normalized()
		var secs := by.warn(1.35)
		by._line(t.global_position, atan2(-dir.x, -dir.z), TOWER.y + 0.6, TOWER.x + 0.8, secs, 32.0)
		_falling.append([t, dir, secs, 0.0])
		Sfx.play(self, "tower_rise", t.global_position + Vector3.UP * 3.0, 2.0)

func _tick_falling(delta: float) -> void:
	for f: Array in _falling.duplicate():
		f[3] += delta
		var t: Node3D = f[0]
		var k := clampf(f[3] / f[2], 0.0, 1.0)
		var dir: Vector3 = f[1]
		t.basis = Basis(Vector3.UP.cross(dir).normalized(), PI * 0.5 * pow(k, 3.2))
		if k >= 1.0:
			_falling.erase(f)
			var body := t as StaticBody3D
			body.collision_layer = 0
			for i in 4:
				Burst.spawn(get_parent(), t.global_position + dir * (1.0 + i * 1.9) + Vector3.UP * 0.4, 1.7, Color(0.55, 0.5, 0.45))
			Sfx.play(self, "tower_fall", t.global_position + dir * 4.0, 7.0)
			var tw := t.create_tween()
			tw.tween_property(t, "position:y", -2.6, 1.8).set_delay(0.5)
			tw.tween_callback(t.queue_free)

# --- copies of him --------------------------------------------------------------------------------

func clones_left() -> int:
	clones = clones.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.health.dead)
	return clones.size()

func add_clone(c: CharacterPawn) -> void:
	clones.append(c)
	c.health.died.connect(func(_e: DamageEvent) -> void:
		Burst.spawn(get_parent(), c.global_position + Vector3.UP, 1.6, glow)
		c.visible = false
		Shades.gone_in(c, 0.4))

func drop_clones() -> void:
	for c in clones:
		if is_instance_valid(c) and not c.health.dead:
			Burst.spawn(get_parent(), c.global_position + Vector3.UP, 1.4, glow)
			c.queue_free()
	clones.clear()

func _exit_tree() -> void:
	give_back()
	if _mood != "" and is_instance_valid(daylight) and daylight.mood == "other":
		daylight.set_mood(_mood, 2.0)
	if is_instance_valid(_other) and (daylight == null or _mood != "" or daylight.mood != "other"):
		_other.queue_free()
	for n in get_tree().get_nodes_in_group(&"boss_things"):
		n.queue_free()
