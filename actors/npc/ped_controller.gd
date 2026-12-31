class_name PedController
extends Node
## A pedestrian's brain. Each person has a habit (how they walk, whether they are on the phone,
## texting or carrying a coffee) and walks the pavements from corner to corner, stops for a
## reason, stands talking with others, walks with a friend, or does a job at a venue spot. Runs
## from trouble. Like every controller it only writes the pawn's PawnIntent. Hit by the player, the
## pedestrian becomes an enemy (PopulationManager swaps this brain for an EnemyController).

enum State { WALK, IDLE, CHAT, TASK, FLEE }

const THINK_HZ_FULL := 8.0
const THINK_HZ_CHEAP := 3.0
const ARRIVE := 1.2
const STUCK_TIME := 1.6
const RUN_SPEED := 4.6
## Walking habits: clip (without m_/f_), thing in the hand, weight.
const HABITS := [["walk_neutral_01", &"", 3.0], ["walk_neutral_02", &"", 3.0], ["walk_neutral_03", &"", 2.0],
	["walk_fast_01", &"", 1.5], ["walk_cool_01", &"", 1.0], ["walk_stroll_01", &"", 1.2],
	["walk_phone", &"phone", 2.0], ["walk_phone_talk", &"phone", 2.0], ["walk_text", &"phone", 1.6], ["walk_drink", &"cup", 1.5]]
## What a walker stops for: clip, thing in the hand, seconds.
const STOPS := [["idle_look_around_01", &"", 4.4], ["idle_touch_face_01", &"", 5.5], ["idle_stretch_arms_01", &"", 6.5],
	["idle_shake_leg_01", &"", 4.4], ["cell_phone_textmessage", &"phone", 14.0], ["cell_phone_talk_01", &"phone", 18.0],
	["cell_phone_listen_01", &"phone", 15.0], ["take_picture", &"phone", 8.4], ["idle_waiting_01", &"", 15.0], ["drink_idle", &"cup", 12.0]]
const IDLES := ["idle_neutral_01", "idle_neutral_02", "idle_neutral_03"]

var pawn: CharacterPawn
var anim: PedAnimator
var state := State.IDLE
var goal := Vector3.ZERO
var full := true                 ## near the player: thinks faster
var rng := RandomNumberGenerator.new()
var transitions := 0
var yelled := false
var habit := 0
var dawdles := true             ## stops now and then on the way (to text, to phone)
var umbrella := false            ## has one with him
var _rainy := false
var calling := false             ## tells Meridian about him (Hunt)
var waypoints := PackedVector3Array()   ## walk between these instead of the pavement network
var network := false             ## the city's pavement network is there to walk on
var at_node := Vector4i.ZERO     ## last corner passed
var to_node := Vector4i.ZERO     ## corner walked to
var chat: PedChat
var spot := {}                   ## the job held at a venue: {pos, yaw, clips, hold, sit}
var friend: PedController        ## walks beside this one
var side := 0.0                  ## m off the walking line (people keep right)

var laps := PackedVector3Array()   ## runs or walks round these points

var _t := 0.0
var _think := 0.0
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _last_pos := Vector3.ZERO
var _stuck_t := 0.0
var _speed := 1.2
var _clip := "idle_neutral_01"
var _hold := &""
var _face := Vector3.ZERO
var _dodge := 0.0
var _lap := 0
var _step := -1
var _wait := 0.0

func possess(p: CharacterPawn) -> void:
	pawn = p
	pawn.controller = self
	pawn.faction = &"civilian"
	pawn.add_to_group(&"peds")
	rng.randomize()
	_t = rng.randf_range(0.2, 2.0)
	_last_pos = pawn.global_position
	pawn.motor.def = pawn.motor.def.duplicate()   # its own walking pace
	pawn.motor.def.turn_rate = 5.0
	pawn.motor.def.ground_accel = 5.0
	pawn.motor.def.ground_decel = 9.0
	var w := PackedFloat32Array()
	for h: Array in HABITS:
		w.append(h[2])
	habit = rng.rand_weighted(w)
	side = rng.randf_range(0.3, 1.6)
	umbrella = rng.randf() < 0.6
	if anim != null:
		anim.pace = rng.randf_range(0.93, 1.07)

## Starts on the pavement between two corners, already walking.
func start_walk(from: Vector4i, to: Vector4i) -> void:
	at_node = from
	to_node = to
	_aim_at_corner()
	_walk()

func start_chat(c: PedChat) -> void:
	c.join(self)
	_go(State.CHAT)

func start_task(s: Dictionary) -> void:
	spot = s
	pawn.teleport(s.pos, s.yaw)
	if s.has("laps"):
		laps = s.laps
		var d := INF
		for i in laps.size():   # the next corner ahead
			var to := _flat(laps[i] - pawn.global_position)
			if to.length() < d and to.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, s.yaw)) > 0.5:
				d = to.length()
				_lap = i
		goal = laps[_lap]
		_clip = s.clips[0]
		_go(State.WALK)
		return
	_t = 0.0
	_go(State.TASK)
	_task()
	_animate()
	if anim != null:   # not everyone starts the same movement at the same moment
		anim.play(_clip, rng.randf(), 0.0)

## Walks beside `other`, talking.
func walk_with(other: PedController) -> void:
	friend = other
	_go(State.WALK)

## Runs from `from` for `secs` (a fight, a shot, a scream nearby).
func scare(from: Vector3, secs := 6.0) -> void:
	_flee_from = from
	_flee_t = maxf(_flee_t, secs + rng.randf_range(0.0, 3.0))
	if state == State.FLEE:
		return
	_leave_chat()
	friend = null
	if String(spot.get("clips", [""])[0]).begins_with("sit"):   # up and clear of the seat
		pawn.global_position += -pawn.global_basis.z * 0.45
	spot = {}
	laps = PackedVector3Array()
	_go(State.FLEE)
	if network:
		at_node = Sidewalks.nearest(pawn.global_position)
		to_node = at_node
		_run_corner()
	if not yelled and rng.randf() < 0.6:
		yelled = true
		var scream := "ped_scream" if anim != null and anim.female else "ped_yell"
		Sfx.play(pawn, scream, pawn.global_position + Vector3.UP * 1.5, -2.0, 0.12)

## Stops for somebody she likes the look of: turns to him with `clip` for `secs`.
func notice(who: Node3D, secs: float, clip: String) -> void:
	_face = _flat(who.global_position - pawn.global_position).normalized()
	_clip = clip
	_hold = &""
	_t = secs
	_go(State.IDLE)

## Has seen something strange: stops, looks at him and rings somebody up.
func report(who: Node3D, secs: float) -> void:
	_leave_chat()
	friend = null
	if String(spot.get("clips", [""])[0]).begins_with("sit"):
		pawn.global_position += -pawn.global_basis.z * 0.45
	spot = {}
	laps = PackedVector3Array()
	at_node = Sidewalks.nearest(pawn.global_position)
	to_node = at_node
	notice(who, secs, "cell_phone_talk_01")
	_hold = &"phone"
	calling = true

## Holds the group while leaving: the last one out would free it in the middle of its own call.
func _leave_chat() -> void:
	var c := chat
	if c != null:
		c.leave(self)

func _exit_tree() -> void:
	_leave_chat()

func _go(s: State) -> void:
	if s != state:
		calling = false
		state = s
		transitions += 1
		if pawn != null:
			pawn.pinned = s == State.TASK

func _walk() -> void:
	_go(State.WALK)
	_clip = HABITS[habit][0]
	_hold = HABITS[habit][1]
	_rainy = wet_through()
	if _rainy and laps.is_empty():   # under the umbrella, or quickly home
		_clip = "walk_text" if umbrella else "walk_fast_01"
		_hold = &"brolly" if umbrella else &""

## It rains hard enough to do something about it.
static func wet_through() -> bool:
	return Weather.rain_now > 0.2

## Gets up from the place he holds.
func leave_spot() -> void:
	spot = {}
	_t = 0.0

func _physics_process(delta: float) -> void:
	if pawn == null or not is_instance_valid(pawn):
		return
	var it := pawn.intent
	it.move = Vector3.ZERO
	it.sprint = false
	it.face_direction = Vector3.ZERO
	if pawn.health != null and pawn.health.dead:
		return
	_t -= delta
	_flee_t = maxf(0.0, _flee_t - delta)
	_think -= delta
	if chat != null and not chat.members.is_empty() and chat.members[0] == self:
		chat.tick(delta)
	if _think <= 0.0:
		_think = 1.0 / (THINK_HZ_FULL if full else THINK_HZ_CHEAP)
		_decide()
	var pos := pawn.global_position
	match state:
		State.WALK:
			_steer(it, goal - pos)
			if _wait > 0.0:   # letting someone past
				_wait -= delta
				it.move = Vector3.ZERO
		State.FLEE:
			var dir := (goal - pos) if network else (pos - _flee_from)
			dir.y = 0.0
			_steer(it, dir if dir.length() > 0.1 else Vector3.FORWARD)
			it.sprint = true
		State.CHAT, State.IDLE, State.TASK:
			if _face != Vector3.ZERO:
				it.face_direction = _face
	if state == State.WALK or state == State.FLEE:
		_stuck_t += delta
		if _stuck_t >= STUCK_TIME:
			_stuck_t = 0.0
			if pos.distance_to(_last_pos) < 0.4:
				_unstick()
			_last_pos = pos
	_animate()

func _steer(it: PawnIntent, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.05:
		return
	dir = dir.normalized()
	if _dodge != 0.0:   # step round someone in the way
		dir = (dir + dir.cross(Vector3.UP) * _dodge).normalized()
	it.move = dir * 0.4   # below the walk threshold: the walking pace set in _animate

func _animate() -> void:
	if anim == null or anim.awake:
		return
	var v := Vector2(pawn.velocity.x, pawn.velocity.z).length()
	match state:
		State.FLEE:
			anim.hold(&"")
			anim.play("run_fast_01" if v > 1.0 else "idle_neutral_01", -1.0, 0.2)
			pawn.motor.def.sprint_speed = RUN_SPEED * anim.pace
			anim.match_speed(v)
		State.WALK:
			var c := _clip
			if friend != null and is_instance_valid(friend) and friend.pawn != null:
				pawn.motor.def.walk_speed = clampf(_pace_with(friend), 0.4, 2.2)
			else:
				pawn.motor.def.walk_speed = anim.stride(c) * anim.pace
			anim.hold(_hold)
			if v > 0.25:
				anim.play(c)
				anim.match_speed(v)
			elif _wait > 0.0 or pawn.velocity.length() < 0.05:
				anim.play(IDLES[habit % IDLES.size()])
		State.CHAT:
			anim.hold(&"brolly" if umbrella and wet_through() else &"")
			anim.play(chat.clip_for(self) if chat != null else "idle_neutral_01", -1.0, 0.6)
		_:
			anim.hold(_hold)
			anim.play(_clip, -1.0, 0.5)

## The speed that keeps level with a friend who leads.
func _pace_with(f: PedController) -> float:
	var ahead := f.pawn.velocity
	ahead.y = 0.0
	var dir := ahead.normalized()
	var lag := (f.pawn.global_position - pawn.global_position).dot(dir)
	return ahead.length() + lag * 0.8

func _decide() -> void:
	var pos := pawn.global_position
	match state:
		State.IDLE:
			if _t <= 0.0:
				if _next_goal():
					_walk()
				else:
					_t = 2.0
					_clip = IDLES[rng.randi() % IDLES.size()]
					_hold = &""
		State.WALK:
			_dodge = _way_round()
			if _rainy != wet_through():
				_walk()
			if friend != null:
				_follow_friend()
				return
			if not laps.is_empty():
				if _flat(goal - pos).length() < 2.0:
					_lap = (_lap + 1) % laps.size()
					goal = laps[_lap]
				return
			if _flat(goal - pos).length() < ARRIVE:
				if rng.randf() < 0.22:
					_stop_for_something()
				else:
					_next_goal()
			elif dawdles and rng.randf() < 0.0012 * (THINK_HZ_CHEAP if not full else 1.0):
				_stop_for_something()
		State.CHAT:
			if chat == null or chat.time_left <= 0.0:
				_leave_chat()
				at_node = Sidewalks.nearest(pos)
				to_node = at_node
				_t = rng.randf_range(0.0, 1.5)
				_clip = "wave_01"
				_go(State.IDLE)
			else:
				_face = _flat(chat.centre - pos).normalized()
		State.TASK:
			_task()
		State.FLEE:
			if network and _flat(goal - pos).length() < ARRIVE * 1.5:
				_run_corner()
			if _flee_t <= 0.0:
				yelled = false
				_t = rng.randf_range(2.0, 4.0)
				_clip = "idle_look_around_01"
				_face = _flat(_flee_from - pos).normalized()
				at_node = Sidewalks.nearest(pos)
				to_node = at_node
				_go(State.IDLE)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

## A job: the spot's clips one after another, facing its way.
func _task() -> void:
	if spot.is_empty():
		_go(State.IDLE)
		return
	_face = Vector3.FORWARD.rotated(Vector3.UP, float(spot.yaw))
	_hold = spot.get("hold", &"")
	if _t <= 0.0:
		var clips: Array = spot.clips
		if String(clips[0]).begins_with("mocap/"):   # a routine: in order
			_step = (_step + 1) % clips.size()
			_clip = clips[_step]
		else:
			_clip = clips[rng.randi() % clips.size()]
		_t = anim.length(_clip) / anim.pace if anim != null else 5.0

func _stop_for_something() -> void:
	if _rainy:   # not in this weather
		_next_goal()
		return
	var s: Array = STOPS[rng.randi() % STOPS.size()]
	if HABITS[habit][1] == &"phone":   # already on the phone: stands still with it for a moment
		s = STOPS[4 + rng.randi() % 3]
	_clip = s[0]
	_hold = s[1]
	_t = s[2]
	_face = Vector3.ZERO
	_go(State.IDLE)

func _next_goal() -> bool:
	if not waypoints.is_empty():
		var far := -1.0
		for k in 4:
			var p := waypoints[rng.randi() % waypoints.size()]
			var d := _flat(p - pawn.global_position).length()
			if d > far:
				far = d
				goal = p
		return far > ARRIVE
	if not network:
		return false
	var n := Sidewalks.next(to_node, at_node, rng)
	at_node = to_node
	to_node = n
	_aim_at_corner()
	return true

## The goal is the next corner, `side` metres to the right of the line walked.
func _aim_at_corner() -> void:
	var a := Sidewalks.pos(at_node)
	var b := Sidewalks.pos(to_node)
	var dir := _flat(b - a).normalized()
	goal = b + dir.cross(Vector3.UP) * side

## Fleeing: the corner that leads furthest from the trouble.
func _run_corner() -> void:
	var best := to_node
	var score := -INF
	for n in Sidewalks.neighbours(to_node):
		var s := Sidewalks.pos(n).distance_to(_flee_from) + rng.randf() * 10.0
		if n == at_node:
			s -= 30.0
		if s > score:
			score = s
			best = n
	at_node = to_node
	to_node = best
	goal = Sidewalks.pos(best)

func _follow_friend() -> void:
	if not is_instance_valid(friend) or friend.pawn == null or friend.state == State.FLEE:
		friend = null
		_next_goal()
		return
	if friend.state != State.WALK:   # the other one stopped: wait together
		at_node = friend.at_node
		to_node = friend.to_node
		_wait = 0.4
		return
	var dir := _flat(friend.goal - friend.pawn.global_position).normalized()
	at_node = friend.at_node
	to_node = friend.to_node
	_dodge = 0.0
	goal = friend.pawn.global_position - dir.cross(Vector3.UP) * 0.85 + dir * 2.5
	_clip = "walk_talk"
	_hold = &""

## Someone right ahead: which way to step aside (their right, like everyone), 0 = free.
func _way_round() -> float:
	var fwd := _flat(goal - pawn.global_position).normalized()
	for o: Node3D in get_tree().get_nodes_in_group(&"peds") + get_tree().get_nodes_in_group(&"player"):
		if o == pawn or (friend != null and o == friend.pawn):
			continue
		var to := _flat(o.global_position - pawn.global_position)
		if to.length() > 2.6 or to.length() < 0.01:
			continue
		var ahead := to.dot(fwd)
		var across := to.dot(fwd.cross(Vector3.UP))
		if ahead > 0.0 and absf(across) < 0.75:
			return 0.7 if across <= 0.1 else -0.7
	return 0.0

func _unstick() -> void:
	if state == State.FLEE and network:
		_run_corner()
	elif state == State.WALK and friend == null:
		side = -side   # try the other side of whatever is in the way, or turn round
		if rng.randf() < 0.4:
			var t := at_node
			at_node = to_node
			to_node = t
		if network:
			_aim_at_corner()
		else:
			_next_goal()
