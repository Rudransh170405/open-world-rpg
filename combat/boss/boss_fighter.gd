class_name BossFighter
extends BossBrain
## One of the big fights (BossBook). Hand to hand he fights like the others, only longer; between
## that come his own moves, each shown before it lands (StrikeMark). His stance is a second bar:
## hits, and above all perfect blocks, wear it down, and when it breaks he is on his knees for
## some seconds, open to everything, with E for one great blow. Under certain parts of his strength
## the next stage begins: he can't be hurt for a moment, says something, and the place changes.

signal says(words: String)
signal stage_changed(index: int, what: StringName)
signal broke
signal wants(what: StringName, n: int)      ## clones, helpers, towers: the arena or the mission brings them

const KNEEL := 5.0             ## s
const KNEEL_HURT := 1.5        ## × damage meanwhile
const ONE_HIT := 0.15          ## no single hit takes more of his strength than this
const OPENING := 3.0           ## s he only talks
const FAR := 13.0

## Easier and harder (the menu's "Boss fights"): his damage, the gaps, the time the marks give.
const LEVELS := [[0.6, 1.3, 1.25], [1.0, 1.0, 1.0], [1.45, 0.78, 0.85]]
const LEVEL_NAMES := ["easier", "normal", "hard"]

var id := &"mirror"
var book: Dictionary
var stage := 0
var poise := 0.0               ## 0 .. book.poise
var arena: BossArena
var size := 1.0
var used := {}                 ## move -> how often (tests)
var _level: Array = LEVELS[1]
var _plan: Array = []          ## [[s, Callable]]: what comes next in the move that runs
var _busy := 0.0               ## s he does nothing else
var _free_t := OPENING
var _kneel := 0.0
var _safe := OPENING
var _poise_wait := 0.0
var _last := &""
var _talk := 9.0
var _taunt := 0
var _stance := 0.0
var _shield := 0.0
var _air := 0.0
var _answer: Array = []
var _filter: Callable

static func make(style: StringName) -> BossFighter:
	var b := BossFighter.new()
	b.id = style
	b.book = BossBook.ALL[style]
	b.human = true   # (BossBrain's own tricks are off)
	b.size = b.book.size
	return b

func possess(p: CharacterPawn) -> void:
	super(p)
	_level = LEVELS[clampi(int(Settings.get_value("fights")), 0, 2)]
	pawn.weapons.damage_scale = 0.85 * float(book.power) * float(_level[0])
	_filter = pawn.health.damage_filter
	pawn.health.damage_filter = _hurt_by
	pawn.health.damaged.connect(_on_hurt)
	pawn.health.died.connect(func(_e: DamageEvent) -> void: clear_things())
	string = Vector2i(book.stages[0].string[0], book.stages[0].string[1])
	pawn.set_meta(&"size", size)
	_opening.call_deferred()

func _opening() -> void:
	says.emit(book.opening)
	_play(&"Standing Taunt Battlecry", 1.0, 2.2)

func kneeling() -> bool:
	return _kneel > 0.0

func dmg(base: float) -> float:
	return base * float(book.power) * float(_level[0])

func warn(secs: float) -> float:
	return secs * float(_level[2]) * (1.0 - 0.06 * stage)

# --- what hits do to him ------------------------------------------------------------------------

func _hurt_by(e: DamageEvent) -> float:
	if _safe > 0.0 or _shield > 0.0:
		if _shield > 0.0:
			Sfx.play(pawn, "shield_block", e.hit_point, -4.0)
		return 0.0
	var k := float(_filter.call(e)) if _filter.is_valid() else 1.0
	if _stance > 0.0 and e.type == DamageEvent.Type.MELEE:   # he was waiting for that
		_stance = 0.0
		_riposte.call_deferred()
		return 0.0
	if kneeling():
		k *= KNEEL_HURT
	var raw := e.scaled_amount()
	if raw < 1000.0 and raw * k > pawn.health.max_health * ONE_HIT:
		k = pawn.health.max_health * ONE_HIT / raw
	return k

func _on_hurt(e: DamageEvent, dealt: float) -> void:
	if pawn.health.dead:
		return
	shake(dealt * (0.9 if e.type == DamageEvent.Type.MELEE else 0.55))
	var next: int = stage + 1
	if next < book.stages.size() and pawn.health.fraction() < book.stages[next].below:
		_next_stage.call_deferred(next)

## Wears his stance down; at the end of it he goes to his knees.
func shake(by: float) -> void:
	if kneeling() or _safe > 0.0 or pawn.health.dead:
		return
	poise = minf(poise + by, book.poise)
	_poise_wait = 3.5
	if poise >= float(book.poise):
		_break()

func _break() -> void:
	_drop_move()
	_kneel = KNEEL
	poise = 0.0
	_play(&"Defeated", 1.6, KNEEL, true)
	Sfx.play(pawn, "stance_break", pawn.global_position + Vector3.UP, 3.0)
	RingFx.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP * 0.1, 4.0, Color(1.0, 0.85, 0.5))
	says.emit(book.broken)
	broke.emit()
	if arena != null:
		arena.give_back()

## The great blow with E. Returns the damage it did.
func take_down(by: CharacterPawn) -> float:
	if not kneeling():
		return 0.0
	var e := DamageEvent.make(pawn.health.max_health * 0.12, DamageEvent.Type.MELEE, by, pawn.global_position + Vector3.UP * 1.2)
	var dealt := pawn.health.apply_damage(e)
	_kneel = minf(_kneel, 0.35)
	return dealt

## The player blocked at the last moment.
func on_parried(e: DamageEvent) -> void:
	if e.source != pawn:
		return
	shake(26.0)
	if not kneeling() and e.type == DamageEvent.Type.MELEE:
		_drop_move()
		_presses_left = 0
		_play(&"Shoved Reaction With Spin", 1.5, 0.9, false, 1.4)
		_busy = 1.1

func _next_stage(i: int) -> void:
	if i <= stage or pawn == null or pawn.health.dead:
		return
	stage = i
	var s: Dictionary = book.stages[i]
	_drop_move()
	clear_things()
	_kneel = 0.0
	poise = 0.0
	_safe = 3.2
	_busy = 3.0
	_free_t = 0.4
	string = Vector2i(s.string[0], s.string[1])
	pawn.animator.stop_action()
	_play(&"Sword And Shield Power Up", 1.0, 2.2)
	says.emit(s.says)
	Burst.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP, 4.0 * size, book.glow)
	RingFx.spawn(pawn.get_parent(), pawn.global_position + Vector3.UP * 0.1, 9.0, book.glow)
	Sfx.play(pawn, "boss_turn", pawn.global_position + Vector3.UP, 4.0, 0.0)
	if is_instance_valid(target) and _to().length() < 7.0:   # it throws him back, without hurting
		target.motor.burst(_to().normalized() * 11.0, 0.35)
	stage_changed.emit(i, s.get("arena", &""))

func clear_things() -> void:
	if pawn == null or not pawn.is_inside_tree():
		return
	for n in pawn.get_tree().get_nodes_in_group(&"boss_things"):
		n.queue_free()

func _drop_move() -> void:
	_plan.clear()
	_answer.clear()
	_busy = 0.0
	_stance = 0.0

# --- every tick ---------------------------------------------------------------------------------

func _end_turn() -> void:   # he waits for nobody
	_attackers.erase(self)
	_attack_cd = rng.randf_range(0.5, 1.3) * float(_level[1])

func _physics_process(delta: float) -> void:
	if pawn == null or not is_instance_valid(pawn):
		return
	super(delta)
	if state == State.DEAD or pawn.health.dead:
		return
	_safe = maxf(_safe - delta, 0.0)
	_shield = maxf(_shield - delta, 0.0)
	_stance = maxf(_stance - delta, 0.0)
	_poise_wait -= delta
	if _poise_wait <= 0.0:
		poise = maxf(poise - delta * 7.0, 0.0)
	if _kneel > 0.0:
		_kneel -= delta
		_rest()
		if _kneel <= 0.0:
			pawn.animator.stop_action()
			_free_t = 0.3
			if is_instance_valid(target) and _to().length() < 3.5:   # up again, with a push
				_circle(pawn.global_position, 3.6, 0.55, 12.0)
		return
	if not is_instance_valid(target):
		return
	if target.health.dead:
		_rest()
		return
	for p: Array in _plan.duplicate():
		p[0] -= delta
		if p[0] <= 0.0:
			_plan.erase(p)
			(p[1] as Callable).call()
	if _busy > 0.0:
		_busy -= delta
		_rest()
		return
	_chatter(delta)
	_air = _air + delta if target.global_position.y - pawn.global_position.y > 2.2 else 0.0
	_free_t -= delta
	if pawn.weapons.is_swinging() or _presses_left > 0 or pawn.fallen() or pawn.suspended:
		return
	if not _answer.is_empty():
		var a: StringName = _answer.pop_front()
		if _free_t < 1.6:
			_do(a)
			return
	if _air > 2.2:   # no use fighting from up there
		_air = 0.0
		_do(&"grasp")
		return
	if _free_t <= 0.0:
		_do(_choose())

func _rest() -> void:
	var it := pawn.intent
	it.move = Vector3.ZERO
	it.sprint = false
	it.block = false
	it.fire_pressed = false
	it.kick_pressed = false
	it.dodge_pressed = false

func _chatter(delta: float) -> void:
	_talk -= delta
	if _talk > 0.0 or Voice.speaking():
		return
	_talk = rng.randf_range(12.0, 18.0)
	says.emit(book.taunts[_taunt % book.taunts.size()])
	_taunt += 1

func _to() -> Vector3:
	return (target.global_position - pawn.global_position) * Vector3(1, 0, 1)

func _yaw() -> float:
	var t := _to()
	return atan2(-t.x, -t.z)

## Moves that make no sense from here are left out, and none comes twice in a row.
func _choose() -> StringName:
	var all: Dictionary = book.stages[stage].moves
	var d := _to().length()
	var sum := 0.0
	var fit := {}
	for m: String in all:
		var w := float(all[m])
		if StringName(m) == _last and all.size() > 1:
			continue
		if m in ["burst", "stance", "stomp", "swipe"] and d > 6.5 * maxf(1.0, size * 0.7):
			w *= 0.08
		if m in ["rush", "grasp", "bolts"] and d < 3.0:
			w *= 0.35
		if m == "topple" and (arena == null or arena.towers.is_empty()):
			continue
		if m == "clones" and arena != null and arena.clones_left() > 0:
			continue
		fit[StringName(m)] = w
		sum += w
	var r := rng.randf() * sum
	for m: StringName in fit:
		r -= fit[m]
		if r <= 0.0:
			return m
	return StringName(all.keys()[0])

func _do(m: StringName) -> void:
	_last = m
	used[m] = int(used.get(m, 0)) + 1
	_end_turn()
	pawn.intent.face_direction = _to().normalized()
	pawn.rotation.y = _yaw()
	var secs := float(call("_do_" + String(m)))
	_busy = secs
	var gap: Array = book.stages[stage].gap
	_free_t = secs + rng.randf_range(gap[0], gap[1]) * float(_level[1])

func _later(secs: float, f: Callable) -> void:
	_plan.append([secs, f])

func _play(clip: StringName, speed: float, lock: float, hold := false, length := -1.0) -> void:
	if pawn.animator != null and pawn.animator.has_clip(clip):
		pawn.animator.play_action(clip, speed, lock, 0.0, length, hold)

## He may answer a power with the same one (the half that is him).
func on_power(p: StringName) -> void:
	if not book.get("copies", false) or stage == 0 or kneeling() or _safe > 0.0 or rng.randf() > 0.6:
		return
	var same := {&"fireball": &"bolts", &"laser_eyes": &"beam", &"energy_blast": &"lance", &"shockwave": &"burst", &"telekinesis": &"grasp", &"shield": &"ward"}
	if same.has(p) and _answer.is_empty():
		_answer.append(same[p])

# --- marks --------------------------------------------------------------------------------------

func _world() -> Node:
	return pawn.get_parent()

func _floor() -> float:
	return arena.floor_y if arena != null else pawn.global_position.y

func _circle(at: Vector3, r: float, secs: float, d: float, with := {}) -> StrikeMark:
	var w := {radius = r, secs = secs, damage = dmg(d)}
	w.merge(with, true)
	var m := StrikeMark.put(_world(), StrikeMark.Shape.CIRCLE, Vector3(at.x, _floor(), at.z), 0.0, pawn, target, w)
	var col := StrikeMark.GOLD if m.gold else StrikeMark.RED
	var world := _world()
	m.struck.connect(func() -> void:
		Burst.spawn(world, m.global_position + Vector3.UP * 0.4, r * 0.7, col.lerp(book.glow, 0.5))
		Sfx.play(world, "boss_hit", m.global_position, 0.0))
	return m

func _line(at: Vector3, yaw: float, length: float, wide: float, secs: float, d: float, with := {}) -> StrikeMark:
	var w := {radius = length, width = wide, secs = secs, damage = dmg(d)}
	w.merge(with, true)
	return StrikeMark.put(_world(), StrikeMark.Shape.LINE, Vector3(at.x, _floor(), at.z), yaw, pawn, target, w)

func _ring(at: Vector3, d := 15.0) -> void:
	StrikeMark.put(_world(), StrikeMark.Shape.WAVE, Vector3(at.x, _floor(), at.z), 0.0, pawn, target, {radius = 15.0, damage = dmg(d), low = true, push = 4.0})

# --- his moves: each returns how long it takes --------------------------------------------------

## A line on the ground, and he comes down it.
func _do_rush() -> float:
	var n := 1 + stage if size < 1.4 else 1
	var one := warn(0.72) + 0.42
	for i in n:
		_later(one * i + 0.01, _rush_once)
	return one * n + 0.15

func _rush_once() -> void:
	var yaw := _yaw()
	pawn.rotation.y = yaw
	var dir := _to().normalized()
	var from := pawn.global_position
	var far := clampf(_to().length() + 3.0, 7.0, 13.0)
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP, from + Vector3.UP + dir * far, Layers.WORLD_STATIC))
	if not hit.is_empty():
		far = maxf(from.distance_to(hit.position) - 0.6, 1.0)
	var secs := warn(0.72)
	_play(&"Standing Block Idle", 1.0, secs * 0.9)
	_line(from, yaw, far, 1.9 * maxf(size, 1.0), secs + 0.12, 19.0, {gold = true})
	_later(secs, func() -> void:
		pawn.motor.burst(dir * far / 0.26, 0.26)
		_play(&"Flying Knee Punch Combo", 1.9, 0.4)
		Sfx.play(pawn, "whoosh", from, 4.0))

## Up into the air and down on him, and the ground passes it on.
func _do_slam() -> float:
	var secs := warn(1.05)
	var at := target.global_position
	_circle(at, 3.0 * maxf(size * 0.8, 1.0), secs, 26.0, {follow = 0.45})
	_play(&"Great Sword High Spin Attack", 1.3, secs + 0.3)
	_later(0.12, func() -> void: pawn.motor.shove(Vector3.UP * 9.0, 0.05))
	_later(secs * 0.5, func() -> void:
		var to := _to()
		var left := secs * 0.5
		pawn.motor.burst(to / left, left))
	_later(secs, func() -> void:
		_ring(pawn.global_position)
		Sfx.play(pawn, "land_hard", pawn.global_position, 5.0))
	return secs + 0.8

func _do_burst() -> float:
	var secs := warn(1.05)
	_play(&"Standing 2H Magic Area Attack 01", 1.2 / secs, secs + 0.5)
	Sfx.play(pawn, "grief_charge", pawn.global_position + Vector3.UP)
	_circle(pawn.global_position, 6.0, secs, 24.0)
	return secs + 0.5

## Through a crack, and out again behind him, with a blow that can be blocked.
func _do_step() -> float:
	_step_behind()
	_later(0.05, func() -> void:
		pawn.rotation.y = _yaw()
		var secs := warn(0.6)
		StrikeMark.put(_world(), StrikeMark.Shape.CONE, Vector3(pawn.global_position.x, _floor(), pawn.global_position.z), _yaw(), pawn, target, {radius = 3.6, angle = 110.0, secs = secs, damage = dmg(16.0), gold = true})
		_play(&"Martelo 2", 1.0 / secs * 0.75, secs + 0.3))
	return 1.2

## A fan of lights. They can be blocked, and sent back.
func _do_bolts() -> float:
	var volleys := 1 + stage
	_play(&"Standing 1H Magic Attack 02", 1.5, 0.5 + 0.55 * volleys)
	for v in volleys:
		_later(0.55 + 0.55 * v, func() -> void:
			var n := 3 if v % 2 == 0 else 4
			var from := pawn.global_position + Vector3.UP * 1.3 * minf(size, 1.4) + _to().normalized() * 0.6
			var dir := (target.global_position + Vector3.UP * 1.1 - from).normalized()
			for i in n:
				BossOrb.send(_world(), from, dir.rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.24) * (11.0 + stage), pawn, target, dmg(11.0), StrikeMark.GOLD)
			Sfx.play(pawn, "magic_charge", from, 0.0))
	return 0.9 + 0.55 * volleys

## Turns a beam round himself. Jump it.
func _do_beam() -> float:
	var secs := 1.7 - 0.15 * stage
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var turns := 2 if stage >= 2 else 1
	var w := warn(0.85)
	_play(&"Standing 2H Magic Attack 04", 1.1, w + secs * turns)
	Sfx.play(pawn, "ultimate_charge", pawn.global_position + Vector3.UP)
	for i in turns:
		_later(0.01 + (w * 0.6 + secs) * i, func() -> void:
			var s := side if i == 0 else -side
			SweepBeam.start(_world(), pawn, target, {from_yaw = _yaw() - s * 1.4, turn = s * 2.9, warn = w if i == 0 else w * 0.6, secs = secs, damage = dmg(20.0), color = book.glow.lerp(StrikeMark.RED, 0.6)}))
	return w + secs * turns + 0.4

## One straight thick beam: his answer to the energy blast.
func _do_lance() -> float:
	var secs := warn(1.0)
	var yaw := _yaw()
	var dir := _to().normalized()
	_play(&"Standing 2H Magic Attack 04", 1.05 / secs, secs + 0.4)
	_line(pawn.global_position, yaw, 18.0, 2.4, secs, 26.0)
	_later(secs, func() -> void:
		var a := pawn.global_position + Vector3.UP * 1.3
		BeamFx.spawn(_world(), a, a + dir * 18.0, 0.4, book.glow, 0.45)
		Sfx.play(pawn, "thunder_strike", a, 2.0))
	return secs + 0.5

func _do_ward() -> float:
	_shield = 2.6
	_play(&"Standing 2H Cast Spell 01", 1.6, 0.8)
	var dome := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.4 * size
	s.height = 2.8 * size
	dome.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(book.glow, 0.25)
	dome.material_override = m
	dome.position.y = size
	pawn.add_child(dome)
	Shades.gone_in(dome, 2.6)
	return 0.9

## The ground opens under him, again and again.
func _do_rifts() -> float:
	var n := 4 + stage
	_play(&"Standing 1H Cast Spell 01", 1.0, 1.4)
	for i in n:
		_later(0.3 + 0.42 * i, func() -> void:
			_circle(target.global_position + StrikeMark._flat(target.velocity) * 0.35, 1.9, warn(0.85), 17.0)
			Sfx.play(_world(), "crack_open", target.global_position, -8.0))
	return 0.9 + 0.42 * n * 0.5

## Everywhere at once, but never everywhere: there is always room to stand.
func _do_rain() -> float:
	var n := 9 + 3 * stage
	_play(&"Standing 2H Magic Area Attack 01", 0.9, 1.6)
	var c := arena.global_position if arena != null else pawn.global_position
	var reach := arena.radius - 2.0 if arena != null else 11.0
	for i in n:
		_later(0.25 + 0.16 * i, func() -> void:
			var at := c + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * reach * sqrt(rng.randf())
			if i % 4 == 0:
				at = target.global_position
			var m := _circle(at, 2.0, warn(1.15), 18.0)
			m.struck.connect(func() -> void: LightningFx.strike(_world(), m.global_position + Vector3.UP * 16.0, m.global_position, book.glow, 0.12, 0.3, 2)))
	return 1.7

## Six lines out of him, then six between them.
func _do_star() -> float:
	var secs := warn(1.0)
	var yaw := rng.randf() * TAU
	_play(&"Standing 2H Magic Area Attack 01", 1.2 / secs, secs + 0.6)
	for half in 2:
		_later(0.01 + (secs * 0.75) * half, func() -> void:
			for i in 6:
				var y := yaw + (i + half * 0.5) * TAU / 6.0
				var m := _line(pawn.global_position, y, 14.0, 1.7, secs, 20.0)
				var dir := Vector3.FORWARD.rotated(Vector3.UP, y)
				m.struck.connect(func() -> void:
					BeamFx.spawn(_world(), m.global_position + Vector3.UP * 0.3, m.global_position + Vector3.UP * 0.3 + dir * 14.0, 0.35, book.glow, 0.4)
					if i == 0:
						Sfx.play(_world(), "boss_hit", m.global_position, 3.0)))
	return secs * 1.75 + 0.5

## Rings along the ground, one after the other.
func _do_waves() -> float:
	var n := 2 + stage
	var step := 0.85 * float(_level[2])
	for i in n:
		_later(0.55 + step * i, func() -> void:
			_ring(pawn.global_position, 14.0)
			Sfx.play(pawn, "boss_hit", pawn.global_position, 0.0))
	_play(&"Standing 2H Magic Area Attack 01", 1.6, 0.6 + step * n)
	return 0.8 + step * n

## Drags him close, out of the air as well, and then strikes where he stands.
func _do_grasp() -> float:
	var secs := warn(0.8)
	_play(&"Standing 2H Magic Attack 03", 1.3, secs + 1.2)
	var mark := _circle(target.global_position, 1.2, secs, 0.0, {follow = 1.0, push = 0.0})
	mark.add_to_group(&"boss_grasp")
	for i in 5:
		_later(secs * i / 5.0, func() -> void:
			LightningFx.strike(_world(), pawn.global_position + Vector3.UP * 1.4 * size, target.global_position + Vector3.UP, book.glow, 0.05, 0.16, 1))
	_later(secs, func() -> void:
		if target.dodging() or target.powers.shielded():
			return
		target.motor.stop_flight()
		var to := pawn.global_position - target.global_position
		var far := maxf(to.length() - 2.2 * size, 0.0)
		target.motor.shove(Vector3(to.x, 0, to.z).normalized() * far / 0.4 + Vector3.DOWN * 0.1, 0.4)
		if to.y < -1.0:
			target.velocity.y = to.y / 0.4
		LightningFx.strike(_world(), pawn.global_position + Vector3.UP * 1.4 * size, target.global_position + Vector3.UP, book.glow, 0.12, 0.4, 3)
		Sfx.play(pawn, "rift_swap", pawn.global_position, 2.0)
		_later(0.35, func() -> void: _circle(pawn.global_position, 4.0 * maxf(size * 0.8, 1.0), warn(0.75), 24.0)))
	return secs + 1.5

## He waits. Whoever strikes him now is struck back.
func _do_stance() -> float:
	_stance = 1.7
	_play(&"Sword And Shield Crouch Block Idle", 1.0, 1.6, true)
	var glow := OmniLight3D.new()
	glow.light_color = StrikeMark.GOLD
	glow.light_energy = 5.0
	glow.omni_range = 4.0
	glow.position.y = 1.2
	pawn.add_child(glow)
	Shades.gone_in(glow, 1.7)
	RingFx.spawn(_world(), pawn.global_position + Vector3.UP * 0.1, 2.0, StrikeMark.GOLD)
	_later(1.65, func() -> void: pawn.animator.stop_action())
	return 1.75

func _riposte() -> void:
	if pawn == null or pawn.health.dead or not is_instance_valid(target):
		return
	_plan.clear()
	pawn.animator.stop_action()
	_play(&"Inverted Double Kick To Kip Up", 1.7, 0.8)
	Sfx.play(pawn, "parry", pawn.global_position + Vector3.UP, 0.0)
	_circle(pawn.global_position, 3.2, warn(0.42), 21.0, {gold = true, push = 10.0})
	_busy = 1.0

## Little charges that he laid out on the ground beforehand, one after the other (Kess).
func _do_charges() -> float:
	var n := 5 + 2 * stage
	_play(&"Grenade_Throw", 1.3, 0.9)
	var dir := _to().normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var c := target.global_position
	for i in n:
		var off := side * (i - (n - 1) * 0.5) * 2.7 if stage % 2 == 0 else Vector3.FORWARD.rotated(Vector3.UP, i * TAU / n) * (3.4 if i % 2 == 0 else 6.0)
		_later(0.35 + 0.06 * i, func() -> void:
			var m := _circle(c + off, 2.0, warn(1.0 + 0.1 * i), 19.0)
			_charge_box(m))
	return 1.3

func _charge_box(m: StrikeMark) -> void:
	var b := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.12, 0.16)
	b.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.13)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.05)
	mat.emission_energy_multiplier = 1.4
	b.material_override = mat
	m.add_child(b)

## A cloud, and he is somewhere else in the yard.
func _do_smoke() -> float:
	for i in 3:
		Burst.spawn(_world(), pawn.global_position + Vector3(rng.randf_range(-0.7, 0.7), 0.7 + 0.4 * i, rng.randf_range(-0.7, 0.7)), 1.7, Color(0.4, 0.4, 0.45))
	Sfx.play(pawn, "whoosh", pawn.global_position, 3.0)
	_step_behind()
	_later(0.1, _rush_once)
	return warn(0.72) + 0.7

func _do_clones() -> float:
	_play(&"Standing 2H Cast Spell 01", 1.4, 1.0)
	wants.emit(&"clones", 2 + (1 if stage >= 2 else 0))
	_later(0.5, _step_behind)
	return 1.1

func _do_call() -> float:
	_play(&"Standing Taunt Battlecry", 1.3, 1.2)
	calls_help.emit()
	return 1.3

func _do_topple() -> float:
	_play(&"Standing 1H Cast Spell 01", 1.1, 1.0)
	arena.topple(self, 1 + (1 if stage >= 2 else 0))
	return 1.0

func _do_steal() -> float:
	var secs := warn(1.0)
	_play(&"Standing 2H Magic Attack 03", 1.2, secs + 0.3)
	var m := _circle(target.global_position, 2.4, secs, 9.0, {follow = 0.6})
	m.struck.connect(func() -> void:
		if is_instance_valid(target) and m._reaches(target) and not target.dodging() and not target.powers.shielded() and arena != null:
			arena.steal(target))
	return secs + 0.5

# the big ones
func _do_stomp() -> float:
	var secs := warn(0.95)
	_play(&"Jumping Down", 1.3 / secs, secs + 0.4)
	_circle(pawn.global_position, 4.4 * size / 2.3 + 0.8, secs, 26.0)
	_later(secs, func() -> void: _ring(pawn.global_position))
	return secs + 0.5

func _do_swipe() -> float:
	var secs := warn(0.95)
	_play(&"Great Sword Slash", 1.25 / secs, secs + 0.5)
	for i in (2 if stage > 0 else 1):
		_later(0.01 + secs * 0.8 * i, func() -> void:
			pawn.rotation.y = _yaw()
			var m := StrikeMark.put(_world(), StrikeMark.Shape.CONE, Vector3(pawn.global_position.x, _floor(), pawn.global_position.z), _yaw(), pawn, target, {radius = 3.4 * size, angle = 130.0, secs = secs, damage = dmg(22.0), gold = i == 0, push = 10.0})
			m.struck.connect(func() -> void: Sfx.play(pawn, "whoosh", pawn.global_position, 5.0)))
	return secs * (1.8 if stage > 0 else 1.0) + 0.4

func _do_fist() -> float:
	var n := 1 + stage
	var secs := warn(0.95)
	for i in n:
		_later(0.01 + 0.75 * i, func() -> void:
			pawn.rotation.y = _yaw()
			_play(&"Standing Torch Melee Attack 04", 1.7, 0.7)
			var reach := minf(_to().length(), 3.6 * size)
			_circle(pawn.global_position + _to().normalized() * reach, 2.7, secs, 27.0))
	return 0.75 * n + secs * 0.6
