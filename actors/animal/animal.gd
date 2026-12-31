class_name Animal
extends CharacterBody3D
## A cow, a horse, a deer, a dog ... It grazes and wanders round its home, looks up when somebody
## comes near, runs when that is too near or something hurts it; a bull and a stag may charge
## instead. It has health and can be hit by everything that hits people. Its feet stay on the
## terrain by the terrain's own height, so it needs no collision with the ground.

enum State { GRAZE, WALK, ALERT, FLEE, ATTACK, DEAD, RIDDEN, COME }

## scale of the model, half width, half length, height, health, walk and run m/s, sees him at, runs at, tame, hits for
const KINDS := {
	&"cow": {scale = 0.36, wide = 0.38, long = 1.05, tall = 1.5, health = 160.0, walk = 0.9, run = 6.5, alert = 0.0, flee = 0.0, tame = true, hurt = 0.0, mass = 550.0},
	&"bull": {scale = 0.39, wide = 0.44, long = 1.15, tall = 1.6, health = 260.0, walk = 0.9, run = 8.5, alert = 15.0, flee = 0.0, tame = false, hurt = 24.0, mass = 800.0},
	&"horse": {scale = 0.42, wide = 0.32, long = 1.1, tall = 1.75, health = 180.0, walk = 1.3, run = 12.0, alert = 0.0, flee = 0.0, tame = true, hurt = 0.0, mass = 500.0},
	&"deer": {scale = 0.33, wide = 0.24, long = 0.75, tall = 1.2, health = 60.0, walk = 1.0, run = 12.0, alert = 34.0, flee = 19.0, tame = false, hurt = 0.0, mass = 80.0},
	&"stag": {scale = 0.38, wide = 0.28, long = 0.85, tall = 1.4, health = 90.0, walk = 1.0, run = 12.5, alert = 32.0, flee = 15.0, tame = false, hurt = 14.0, mass = 160.0},
	&"dog": {scale = 0.22, wide = 0.16, long = 0.42, tall = 0.62, health = 45.0, walk = 1.3, run = 8.0, alert = 0.0, flee = 0.0, tame = true, hurt = 0.0, mass = 30.0},
	&"fox": {scale = 0.16, wide = 0.12, long = 0.36, tall = 0.36, health = 25.0, walk = 1.1, run = 9.0, alert = 26.0, flee = 15.0, tame = false, hurt = 0.0, mass = 8.0},
}
const CLIPS := {
	State.GRAZE: ["Eating", "Eating", "Idle", "Idle_2"],
	State.WALK: ["Walk"], State.ALERT: ["Idle"], State.FLEE: ["Gallop"], State.ATTACK: ["Gallop"], State.DEAD: ["Death"], State.RIDDEN: ["Idle"], State.COME: ["Gallop"],
}
const LOOPED := ["Eating", "Idle", "Idle_2", "Walk", "Gallop"]
const CHARGE := 9.0           ## m: a bull lets nobody come nearer
const LIES := 40.0            ## s a dead one stays

var kind := &"cow"
var land: Countryside
var home := Vector3.ZERO
var roam := 13.0              ## m from home it walks to
var penned := false           ## stays inside, whatever happens
var state := State.GRAZE
var health: HealthComponent
var spec := {}
var _model: Node3D
var _anim: AnimationPlayer
var _goal := Vector3.ZERO
var _from := Vector3.ZERO     ## what it runs from
var _t := 0.0
var _speed := 0.0
var _angry := false
var _hit_wait := 0.0
var _held := 0.0              ## s it keeps still, being stroked
var _rng := RandomNumberGenerator.new()

static func make(k: StringName, l: Countryside) -> Animal:
	var a := Animal.new()
	a.kind = k
	a.land = l
	a.spec = KINDS[k]
	return a

func _init() -> void:
	collision_layer = Layers.NPC
	collision_mask = Layers.WORLD_STATIC | Layers.WORLD_DYNAMIC | Layers.VEHICLE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

func _ready() -> void:
	_rng.randomize()
	health = HealthComponent.new()
	health.name = "Health"
	health.max_health = spec.health
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_model = (load("res://assets/animals/%s.gltf" % kind) as PackedScene).instantiate()
	_model.scale = Vector3.ONE * float(spec.scale) * _rng.randf_range(0.93, 1.07)
	_model.rotation.y = PI   # the models look along +z
	add_child(_model)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for c: String in LOOPED:
		_anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	for m: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		m.visibility_range_end = 220.0
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var clear := 0.34 * float(spec.tall)   # above low stones and kerbs
	box.size = Vector3(spec.wide * 2.0, spec.tall - clear, spec.long * 2.0)
	body.shape = box
	body.position.y = clear + box.size.y * 0.5
	add_child(body)
	_hurtbox(Hurtbox.Part.TORSO, Vector3(spec.wide * 2.0 + 0.1, spec.tall * 0.8, spec.long * 1.7), Vector3(0, spec.tall * 0.55, 0.15 * spec.long))
	_hurtbox(Hurtbox.Part.HEAD, Vector3.ONE * float(spec.tall) * 0.32, Vector3(0, spec.tall * 0.95, -float(spec.long) * 1.1))
	_go(State.GRAZE)
	_t = _rng.randf_range(0.5, 6.0)
	_settle(1.0)

func _hurtbox(part: Hurtbox.Part, size: Vector3, at: Vector3) -> void:
	var h := Hurtbox.new()
	h.part = part
	h.health = health
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	h.add_child(c)
	h.position = at
	add_child(h)

func _go(s: State) -> void:
	state = s
	var clips: Array = CLIPS[s]
	_play(clips[_rng.randi() % clips.size()])

func _play(clip: String, fade := 0.3) -> void:
	if _anim.has_animation(clip) and (_anim.current_animation != clip or clip not in LOOPED):
		_anim.play(clip, fade)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func gone() -> bool:
	return state == State.DEAD and _t > LIES

## Stands still for a moment and lets itself be stroked.
func hold(secs: float) -> void:
	_held = secs
	if state == State.WALK:
		_go(State.GRAZE)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		_t += delta
		return
	if state == State.RIDDEN:   # Riding moves it
		return
	_t -= delta
	_hit_wait -= delta
	_held -= delta
	_dodge -= delta
	_sense()
	var want := 0.0
	var dir := Vector3.ZERO
	match state:
		State.GRAZE:
			if _t <= 0.0 and _held <= 0.0 and roam > 0.0:
				_goal = home + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * roam
				if _dry(_goal):
					_t = 25.0
					_go(State.WALK)
		State.WALK:
			dir = _flat(_goal - global_position)
			want = spec.walk
			if dir.length() < 0.8 or _t <= 0.0:
				_t = _rng.randf_range(5.0, 18.0)
				_go(State.GRAZE)
		State.FLEE:
			dir = _flat(_goal - global_position)
			want = spec.run
			if dir.length() < 3.0:
				_run_on()
			if _t <= 0.0:
				if not penned:
					home = global_position
				_t = _rng.randf_range(3.0, 8.0)
				_go(State.GRAZE)
		State.COME:   # he whistled, or there is hay
			dir = _flat(_goal - global_position)
			want = spec.run * 0.8 if dir.length() > 7.0 else spec.walk * 1.6
			if want < 3.0:
				_play("Walk")
			if dir.length() < 1.2 or _t <= 0.0:
				home = global_position
				_t = _rng.randf_range(6.0, 14.0)
				_go(State.GRAZE)
		State.ATTACK:
			dir = _flat(land.player.global_position - global_position)
			want = spec.run if dir.length() > float(spec.long) + 0.9 else 0.0
			if want == 0.0 and _hit_wait <= 0.0:
				_butt(dir.normalized())
			if _t <= 0.0 or land.player.health.dead or penned and _flat(land.player.global_position - home).length() > roam + 6.0:
				_angry = false
				_t = 4.0
				_go(State.GRAZE)
	_speed = move_toward(_speed, want, (6.0 if want > _speed else 9.0) * delta)
	if dir.length() > 0.1:
		var yaw := atan2(-dir.x, -dir.z)
		rotation.y = rotate_toward(rotation.y, yaw, (4.5 if want > 3.0 else 1.6) * delta)
	if _speed > 0.05:
		var ahead := -_flat(global_basis.z).normalized()
		velocity = ahead * _speed
		var was := global_position
		move_and_slide()
		if penned:   # a fence it can't jump
			global_position.x = clampf(global_position.x, home.x - roam, home.x + roam)
			global_position.z = clampf(global_position.z, home.z - roam, home.z + roam)
		if not _dry(global_position):
			global_position = was
			_turn_away()
		elif _flat(global_position - was).length() < _speed * delta * 0.3 and state != State.ATTACK:
			_turn_away()
		if _anim.current_animation == "Gallop":
			_anim.speed_scale = clampf(_speed / float(spec.run), 0.5, 1.2)
		elif _anim.current_animation == "Walk":
			_anim.speed_scale = clampf(_speed / float(spec.walk), 0.6, 1.3)
	else:
		_anim.speed_scale = 1.0
	_settle(delta)

var _dodge := 0.0
var _side := 1.0
var _bumps := 0

func _dry(p: Vector3) -> bool:
	return land.ground(p) > Land.WATER + 0.4

## Feet on the ground, body along the slope.
func _settle(delta: float) -> void:
	var y := land.ground(global_position)
	global_position.y = y
	var f := -_flat(global_basis.z).normalized() * float(spec.long)
	var pitch := atan2(land.ground(global_position + f) - land.ground(global_position - f), float(spec.long) * 2.0)
	_model.rotation.x = lerp_angle(_model.rotation.x, -clampf(pitch, -0.5, 0.5), clampf(delta * 6.0, 0.0, 1.0))

func _turn_away() -> void:
	if state == State.COME:   # round what is in the way
		var on := _flat(_goal - global_position).normalized()
		global_position += on.rotated(Vector3.UP, PI * 0.5 * _side) * 0.12
		_bumps += 1
		if _bumps % 90 == 0:
			_side = -_side
	elif state == State.FLEE:
		if penned:
			_run_on()
		elif _dodge <= 0.0:   # round the tree, still away from what scared it
			_dodge = 0.45
			_side = -_side if _bumps % 2 == 1 else _side
			_bumps += 1
			var away := _flat(global_position - _from).normalized()
			_goal = global_position + away.rotated(Vector3.UP, _side * minf(0.9 + 0.25 * _bumps, 1.9)) * 9.0
			if not _dry(_goal):
				_run_on()
	elif state == State.WALK:
		_t = 0.0

## Who is near?
func _sense() -> void:
	if state in [State.ATTACK, State.FLEE, State.COME]:
		return
	var me := land.focus()
	if me == null:
		return
	var to := _flat(me.global_position - global_position)
	var d := to.length()
	var loud := 1.0
	if me is VehiclePawn:
		loud = 1.4 if (me as VehiclePawn).linear_velocity.length() > 3.0 else 0.6
	elif me is CharacterPawn:
		loud = 0.45 if (me as CharacterPawn).motor.crouched else (1.25 if (me as CharacterPawn).velocity.length() > 5.0 else 1.0)
	if spec.tame:
		if me is VehiclePawn and d < 9.0 and (me as VehiclePawn).linear_velocity.length() > 5.0:
			scare(me.global_position, 3.0)
		return
	if float(spec.hurt) > 0.0 and me == land.player and kind == &"bull" and d < CHARGE and absf(me.global_position.y - global_position.y) < 2.0 and (not penned or _flat(me.global_position - home).length() < roam + 2.0):
		_charge()
	elif d < float(spec.flee) * loud:
		scare(me.global_position, 7.0)
	elif d < float(spec.alert) * loud:
		if state != State.ALERT:
			_go(State.ALERT)
			_speed = 0.0
		rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), 0.03)
		_t = 2.0
	elif state == State.ALERT and _t <= 0.0:
		_t = _rng.randf_range(2.0, 6.0)
		_go(State.GRAZE)

func scare(from: Vector3, secs := 7.0) -> void:
	if state == State.DEAD or state == State.RIDDEN or roam <= 0.0:
		return
	_from = from
	_t = secs + _rng.randf_range(0.0, 3.0)
	if state != State.FLEE:
		_go(State.FLEE)
		_run_on()

func _run_on() -> void:
	_bumps = 0
	if penned:
		_goal = home + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * roam
		return
	var away := _flat(global_position - _from).normalized()
	if away == Vector3.ZERO:
		away = -global_basis.z
	for i in 8:
		_goal = global_position + away.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6) * (1.0 + i * 0.4)) * 45.0
		if _dry(_goal) and maxf(absf(_goal.x), absf(_goal.z)) > Land.CITY:
			return

func _charge() -> void:
	_angry = true
	_t = 12.0
	_go(State.ATTACK)
	for other in land.wildlife.herd:
		if other != self and is_instance_valid(other) and other.spec.tame and other.global_position.distance_to(global_position) < 12.0:
			other.scare(land.player.global_position, 4.0)

func _butt(dir: Vector3) -> void:
	_hit_wait = 1.6
	_play("Attack_Headbutt" if _anim.has_animation("Attack_Headbutt") else "Attack", 0.1)
	await get_tree().create_timer(0.35).timeout
	if state != State.ATTACK or not is_inside_tree():
		return
	var p := land.player
	if _flat(p.global_position - global_position).length() < float(spec.long) + 1.5 and absf(p.global_position.y - global_position.y) < 1.8:
		p.health.apply_damage(DamageEvent.make(spec.hurt, DamageEvent.Type.MELEE, self, p.global_position + Vector3.UP * 0.9, dir * 260.0))
		Sfx.play(self, &"kick_hit", p.global_position + Vector3.UP, 0.0, 0.1)
	await get_tree().create_timer(0.5).timeout
	if state == State.ATTACK and is_inside_tree():
		_play("Gallop")

func _on_damaged(e: DamageEvent, _dealt: float) -> void:
	if health.dead:
		return
	var who := e.source as Node3D
	if float(spec.hurt) > 0.0 and who == land.player:
		_charge()
	else:
		scare(who.global_position if who != null else e.hit_point)
	land.wildlife.alarm(global_position, who.global_position if who != null else e.hit_point)

func _on_died(e: DamageEvent) -> void:
	_go(State.DEAD)
	_t = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	for h in find_children("*", "Hurtbox", true, false):
		(h as Hurtbox).set_deferred(&"monitorable", false)
	land.wildlife.fell(self, e.source)

## Comes to `at` (a whistle, a heap of hay) and stays about there.
func come(at: Vector3, secs := 14.0) -> void:
	if state in [State.DEAD, State.RIDDEN, State.ATTACK]:
		return
	_goal = at
	_t = secs
	_bumps = 0
	_go(State.COME)

# --- ridden ---------------------------------------------------------------------------------------

const TROT := 6.5
const JUMP := 6.0                 ## m/s upwards: over a fence of 1.25 m
const FALL := 13.0

var _up := 0.0
var _air := false
var _pull := 0.0                  ## how the slope before it slows it down

func saddle(on: bool) -> void:
	if state == State.DEAD:
		return
	_speed = 0.0
	_air = false
	penned = penned and not on
	_go(State.RIDDEN if on else State.GRAZE)
	if not on:
		home = global_position
		roam = 4.0
		_t = 20.0

func pace() -> float:
	return _speed

func airborne() -> bool:
	return _air

## The top of whatever it would stand on at p: the land, a bridge, a quay, the street (not a rail:
## that is narrower than a stride).
func floor_at(p: Vector3) -> float:
	var y := land.ground(p)
	var space := get_world_3d().direct_space_state
	var low := INF
	for q: Vector3 in [p, p - _flat(global_basis.z).normalized() * 0.6]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x, global_position.y + 1.1, q.z), Vector3(q.x, global_position.y - 3.0, q.z), Layers.WORLD_STATIC, [get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.6:
			return y
		low = minf(low, hit.position.y)
	return maxf(y, low)

## One tick under a rider: `to` = where he wants to go (length 0..1), `top` m/s.
func ride(delta: float, to: Vector3, top: float, jump: bool) -> void:
	var ahead := -_flat(global_basis.z).normalized()
	var want := top * minf(to.length(), 1.0)
	if to.length() > 0.1:
		var off := absf(ahead.signed_angle_to(to, Vector3.UP))
		if off > 1.7:
			want = minf(want, 2.0)
		elif off > 0.8:
			want *= 0.6
		if not _air:
			rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), lerpf(3.2, 1.7, clampf(_speed / 13.0, 0.0, 1.0)) * delta)
	var here := global_position.y
	var rise := floor_at(global_position + ahead * (float(spec.long) + 0.5)) - here
	_pull = lerpf(_pull, clampf(rise / 1.6, -0.3, 1.0), 6.0 * delta)
	want *= 1.0 - 0.75 * maxf(_pull, 0.0)
	if not _air:
		_speed = move_toward(_speed, want, (4.5 if want > _speed else 9.0) * delta)
		if jump:
			_air = true
			_up = JUMP
			_speed = maxf(_speed, 5.0)
			_play("Gallop_Jump", 0.1)
			_anim.speed_scale = 1.0
	var was := global_position
	if _speed > 0.05:
		velocity = -_flat(global_basis.z).normalized() * _speed
		move_and_slide()
		var wet := land.ground(global_position) < Land.WATER - 0.7 and floor_at(global_position) < Land.WATER - 0.7
		if wet or not _air and floor_at(global_position + ahead * float(spec.long)) - here > 1.35:   # too deep, too steep
			global_position = was
			_speed = 0.0
		elif not _air:
			_speed = minf(_speed, _flat(global_position - was).length() / delta + 0.6)
	var y := floor_at(global_position)
	if _air:
		_up -= FALL * delta
		here += _up * delta
		if here <= y and _up < 0.0:
			_air = false
			here = y
			_go(State.RIDDEN)
			Sfx.play(self, &"land_hard", global_position, -14.0, 0.1)
	elif y < here - 0.7:   # off an edge
		_air = true
		_up = 0.0
	else:
		here = lerpf(here, y, 1.0 - exp(-22.0 * delta))
	global_position.y = here
	if not _air:
		if _speed < 0.25:
			_play("Idle", 0.35)
			_anim.speed_scale = 1.0
		elif _speed < 2.6:
			_play("Walk", 0.3)
			_anim.speed_scale = clampf(_speed / float(spec.walk), 0.6, 1.9)
		else:
			_play("Gallop", 0.25)
			_anim.speed_scale = clampf(_speed / float(spec.run), 0.55, 1.15)
	var f := ahead * float(spec.long)
	var pitch := 0.0 if _air else atan2(floor_at(global_position + f) - floor_at(global_position - f), float(spec.long) * 2.0)
	_model.rotation.x = lerp_angle(_model.rotation.x, -clampf(pitch if not _air else _up * 0.05, -0.5, 0.5), clampf(delta * 6.0, 0.0, 1.0))

## Where the saddle is now, with the back's own movement.
func saddle_at() -> Vector3:
	if _back < 0:
		_bones = _model.find_children("*", "Skeleton3D", true, false)[0]
		_back = _bones.find_bone("Torso2")
		_seat = _bones.to_local(global_transform * Vector3(0, 1.45 * _model.scale.y / 0.42, 0.02)) - _bones.get_bone_global_rest(_back).origin
	return _bones.global_transform * (_bones.get_bone_global_pose(_back).origin + _seat)

func mouth() -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone("Head")).origin if _bones != null else global_position + Vector3.UP * 1.6

var _bones: Skeleton3D
var _back := -1
var _seat := Vector3.ZERO
