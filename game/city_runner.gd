class_name CityRunner
extends Node
## M2 perf harness (DECISIONS §5: drive the city core at top speed, p99 < 33 ms; memory flat
## over 20 minutes). The player is put in the car and an autopilot drives a fixed loop of city
## streets at full throttle, braking only for the corners, so cells load and unload all the way.
##   --perf-route=core   one lap (≈ 3.7 km), then a PERF line
##   --perf-route=land   from the harbour through the city to the west coast (LandRunner)
##   --perf-soak=N       laps for N minutes, memory sampled every second, then a SOAK line
## Both print their line and append it to user://perf/summary.txt; per-frame (route) or
## per-second (soak) CSVs go to user://perf/. Exit 0 = completed and passed, 1 = failed.
## Run on the dev laptop at 720p (see docs/PROGRESS.md, M2 step 8).

enum Mode { ROUTE, SOAK, LAND }   ## LAND: LandRunner, which extends this

const CORNER_SPEED := 9.0       # m/s through the 90° city corners
const BRAKE_DECEL := 8.0        # m/s² assumed when planning the braking point (car does ~11)
const SWITCH_DIST := 7.0
const STUCK_TIME := 30.0        # s without getting BACK_OFF_ROOM further = stuck for good
const BACK_OFF_ROOM := 10.0
const BACK_OFF := 1.6           # s backwards after standing in front of a car for as long (there is traffic)
const KNOCK := 2.5              # m/s lost or won in one step: a collision
const OFF_ROAD_LIMIT := CityLayout.ROAD_WIDTH * 0.5
const SKIP_S := 2.0             # first seconds left out of frame stats (shader compiles)
const ROUTE_TIMEOUT := 420.0
const SOAK_BAND := 0.05         # each whole lap's mean memory within ±5 % of the first whole lap's
const SOAK_GROWTH := 0.025      # and the trend over the run adds < 2.5 % of the mean

## The loop, on road centrelines (x and z = 64 + 128k), clockwise from above starting east.
const LOOP := [Vector3(576, 0, 64), Vector3(576, 0, -576), Vector3(-576, 0, -576), Vector3(-576, 0, 64)]

var game: Node
var mode := Mode.ROUTE
var soak_minutes := 20.0
var label := "core"

var _t := 0.0
var _drive_t := 0.0
var _started := false
var _done := false
var _wp := 0
var _laps := 0
var _odometer := 0.0
var _last_pos := Vector3.INF
var _slow_t := 0.0
var _stand_t := 0.0
var _back_t := -BACK_OFF
var _back_side := 1.0
var _bumps := 0
var _last_v := 0.0
var _tries := 0
var _round_until := 0.0
var _mark := Vector3.INF         # where it last got on
var _max_off_road := 0.0
var _top_speed := 0.0
var _frame_ms := PackedFloat32Array()
var _stream_frame_ms := PackedFloat32Array()   # frames in which a cell was added or freed
var _rows := PackedStringArray()
var _mem_rows := PackedStringArray()
var _mem_t := PackedFloat32Array()
var _mem_mib := PackedFloat32Array()
var _mem_lap := PackedInt32Array()
var _next_sample := 0.0
var _last_ops := 0

static func from_args(args: PackedStringArray) -> Dictionary:
	for a in args:
		if a == "--perf-route=core":
			return {mode = Mode.ROUTE}
		if a == "--perf-route=land":
			return {mode = Mode.LAND}
		if a.begins_with("--perf-soak"):
			var m := 20.0
			if a.contains("="):
				m = maxf(a.get_slice("=", 1).to_float(), 0.1)
			return {mode = Mode.SOAK, minutes = m}
	return {}

func _ready() -> void:
	var c: PlayerController = game.controller
	c.set_physics_process(false)   # the autopilot owns the intents
	_rows.append("frame,time_s,frame_ms,speed_ms,cells,stream_ms,stream_ops,physics_ms,draw_calls")
	_mem_rows.append("time_s,lap,static_mib,video_mib,nodes,objects,cells,occluders,fps")

func _physics_process(delta: float) -> void:
	if _done:
		return
	var car: VehiclePawn = game.car
	if not _started:
		# Into the car right away: this harness measures driving through the city.
		var p: CharacterPawn = game.player
		p.teleport(car.global_position + car.global_basis.x * 1.6 + Vector3(0, -0.5, 0), 0.0)
		if game.controller.try_enter_vehicle():
			_started = true
			_last_pos = car.global_position
		elif _t > 2.0:
			_finish("could not enter the car")
		return
	_drive_t += delta
	_odometer += car.global_position.distance_to(_last_pos)
	_last_pos = car.global_position
	var v := car.forward_speed()
	_top_speed = maxf(_top_speed, v)
	if absf(v - _last_v) > KNOCK and _against(car).any(func(o: String) -> bool: return o.begins_with("car")):
		if _drive_t > _round_until:
			print("KNOCK t=%.0fs at %s: %s" % [_drive_t, car.global_position.snapped(Vector3.ONE), _against(car)])
		_round_until = _drive_t + 10.0   # another car threw it off its line: time to get back
	_last_v = v
	if _drive_t > _round_until:   # going round a car it ran into may take it over the pavement
		_max_off_road = maxf(_max_off_road, _off(car.global_position))
	if _drive_t < 5.0 or car.global_position.distance_to(_mark) > BACK_OFF_ROOM:
		_mark = car.global_position
		_slow_t = 0.0
		_tries = 0
	_slow_t += delta
	_stand_t = _stand_t + delta if absf(v) < 1.0 and _drive_t > 5.0 and _back_t <= 0.0 else 0.0
	if _slow_t > STUCK_TIME:
		_finish("stuck (no way on for %.0f s at %s)" % [STUCK_TIME, car.global_position.snapped(Vector3.ONE)])
		return
	if _stand_t > BACK_OFF:   # somebody stands in the way: back, and round them
		_stand_t = 0.0
		_tries += 1
		_back_t = BACK_OFF * (0.6 + 0.4 * _tries)   # further each time
		_back_side = -_back_side
		_bumps += 1
		print("BUMP t=%.0fs at %s, %.1f m off the route: %s" % [_drive_t, car.global_position.snapped(Vector3.ONE), _off(car.global_position), _against(car)])
		_round_until = _drive_t + 10.0
	_autopilot(car, v)
	if _back_t > -BACK_OFF:
		_back_t -= delta
		car.intent.steer = _back_side * (0.7 if _back_t > 0.0 else -0.6)
		car.intent.brake = 1.0 if _back_t > 0.0 else 0.0
		car.intent.throttle = 0.0 if _back_t > 0.0 else 0.4

## What touches the car or nearly does (for the log).
func _against(car: VehiclePawn) -> Array[String]:
	var box := BoxShape3D.new()
	box.size = Vector3(3.5, 1.5, 7.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(car.global_basis.orthonormalized(), car.global_position + Vector3.UP * 0.8)
	q.collision_mask = Layers.SOLID
	q.exclude = [car.get_rid()]
	var out: Array[String] = []
	for hit in car.get_world_3d().direct_space_state.intersect_shape(q):
		var o := hit.collider as Node3D
		out.append("%s at %s" % ["car" if o is VehiclePawn else String(o.name), o.global_position.snapped(Vector3.ONE)])
	return out

func _autopilot(car: VehiclePawn, v: float) -> void:
	var target: Vector3 = LOOP[_wp]
	var to := target - car.global_position
	to.y = 0.0
	if to.length() < SWITCH_DIST:
		_wp = (_wp + 1) % LOOP.size()
		if _wp == 0:
			_laps += 1
			if mode == Mode.ROUTE:
				_finish("")
				return
		target = LOOP[_wp]
		to = target - car.global_position
		to.y = 0.0
	# Steer for the road's middle some way ahead, not for the far corner: knocked aside it comes back.
	var from: Vector3 = LOOP[_wp - 1] if _wp > 0 or _laps > 0 else Vector3(CityLayout.CAR_SPAWN.x, 0, LOOP[0].z)
	var line := (target - from) * Vector3(1, 0, 1)
	var along := (car.global_position - from).dot(line.normalized()) + 14.0 + absf(v) * 0.8
	var aim := from + line.normalized() * minf(along, line.length()) - car.global_position
	aim.y = 0.0
	var fwd := car.global_transform.basis.z
	fwd.y = 0.0
	var err := fwd.normalized().signed_angle_to(aim.normalized(), Vector3.UP)   # + = turn left
	car.intent.steer = clampf(err * 2.5, -1.0, 1.0)
	# Full throttle unless the corner ahead needs braking for.
	var brake_dist := (v * v - CORNER_SPEED * CORNER_SPEED) / (2.0 * BRAKE_DECEL) + 15.0
	var want := INF
	if to.length() < maxf(brake_dist, 20.0) or absf(err) > 0.35:
		want = CORNER_SPEED
	car.intent.handbrake = false
	if v > want + 1.0:
		car.intent.throttle = 0.0
		car.intent.brake = 1.0
	else:
		car.intent.brake = 0.0
		car.intent.throttle = 1.0 if want == INF else clampf((want - v) * 0.4, 0.0, 1.0)

func _off(p: Vector3) -> float:
	return off_route(p)

## Distance from the driven route: the loop rectangle plus the lead-in from the spawn.
static func off_route(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var pts: Array[Vector2] = [Vector2(CityLayout.CAR_SPAWN.x, CityLayout.CAR_SPAWN.z)]
	for w: Vector3 in LOOP:
		pts.append(Vector2(w.x, w.z))
	pts.append(Vector2(LOOP[0].x, LOOP[0].z))
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1]).distance_to(q))
	return best

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var s: WorldStreamer = game.streamer
	var st := s.stats()
	var ops: int = st.loads + st.unloads
	var did_stream := ops != _last_ops
	_last_ops = ops
	if _started and _t > SKIP_S:
		_frame_ms.append(delta * 1000.0)
		if did_stream:
			_stream_frame_ms.append(delta * 1000.0)
	if mode == Mode.ROUTE:
		_rows.append("%d,%.4f,%.3f,%.2f,%d,%.3f,%d,%.3f,%d" % [_rows.size(), _t, delta * 1000.0,
				game.car.linear_velocity.length(), st.loaded, st.work_ms, int(did_stream),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		if _t > ROUTE_TIMEOUT:
			_finish("timeout")
	else:
		if _t >= _next_sample:
			_next_sample += 1.0
			var mib := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
			_mem_t.append(_t)
			_mem_mib.append(mib)
			_mem_lap.append(_laps)
			_mem_rows.append("%.1f,%d,%.2f,%.2f,%d,%d,%d,%d,%d" % [_t, _laps, mib,
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
					st.loaded, st.occluders, Engine.get_frames_per_second()])
		if _t >= soak_minutes * 60.0:
			_finish("")

## Memory verdict for a soak. Memory follows how many cells are loaded, which changes along the
## lap, so it is judged per whole lap: `lap[i]` is the number of laps finished when sample i was
## taken. Lap 0 (from the spawn, warming caches) is left out, as is the unfinished last lap.
##  - each complete lap's mean is within ±SOAK_BAND of the first complete lap's mean,
##  - the least-squares trend over those whole laps adds less than SOAK_GROWTH of the mean.
## Returns {ok, evaluated, laps, mean, band, growth}; not evaluated before one complete lap.
static func memory_verdict(t: PackedFloat32Array, mib: PackedFloat32Array, lap: PackedInt32Array) -> Dictionary:
	var last := 0
	for k in lap:
		last = maxi(last, k)
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var sums := {}
	var counts := {}
	for i in t.size():
		if lap[i] >= 1 and lap[i] < last:
			xs.append(t[i])
			ys.append(mib[i])
			sums[lap[i]] = sums.get(lap[i], 0.0) + mib[i]
			counts[lap[i]] = counts.get(lap[i], 0) + 1
	if counts.is_empty() or xs.size() < 10:
		return {ok = true, evaluated = false, laps = 0, mean = 0.0, band = 0.0, growth = 0.0}
	var first: float = sums[1] / counts[1]
	var band := 0.0
	for k in sums:
		band = maxf(band, absf(sums[k] / counts[k] - first) / first)
	var n := float(xs.size())
	var mx := 0.0
	var my := 0.0
	for i in xs.size():
		mx += xs[i]
		my += ys[i]
	mx /= n
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	for i in xs.size():
		sxy += (xs[i] - mx) * (ys[i] - my)
		sxx += (xs[i] - mx) * (xs[i] - mx)
	var slope := sxy / sxx if sxx > 0.0 else 0.0   # MiB per second
	var growth := slope * (xs[xs.size() - 1] - xs[0]) / my
	return {ok = band <= SOAK_BAND and growth < SOAK_GROWTH, evaluated = true, laps = counts.size(),
			mean = my, band = band, growth = growth}

func _finish(failure: String) -> void:
	if _done:
		return
	_done = true
	var renderer := RenderingServer.get_current_rendering_method()
	var vsync := "on" if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED else "off"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute("user://perf")
	var kind := label if mode == Mode.ROUTE else "soak"
	var path := "user://perf/%s_%s_%s.csv" % [kind, renderer, stamp]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_rows if mode == Mode.ROUTE else _mem_rows) + "\n")
		f.close()
	var size := get_viewport().get_visible_rect().size
	var over := 0
	for ms in _frame_ms:
		if ms > 33.34:
			over += 1
	var pct := func(a: PackedFloat32Array, q: float) -> float: return DebugOverlay.percentile(a, q)
	var head := "renderer=%s vsync=%s res=%dx%d" % [renderer, vsync, size.x, size.y]
	var result := "ok" if failure.is_empty() else "FAIL: " + failure
	var line := ""
	if mode == Mode.ROUTE:
		line = "PERF " + label + " %s frames=%d p50=%.2f p95=%.2f p99=%.2f max=%.2f over33=%d stream_frames=%d stream_p99=%.2f stream_max=%.2f stream_work_max=%.2f km=%.2f top=%.0fkmh off_road_max=%.1fm bumps=%d time=%.1fs result=%s csv=%s" % [
			head, _frame_ms.size(), pct.call(_frame_ms, 0.5), pct.call(_frame_ms, 0.95), pct.call(_frame_ms, 0.99),
			pct.call(_frame_ms, 1.0), over, _stream_frame_ms.size(), pct.call(_stream_frame_ms, 0.99), pct.call(_stream_frame_ms, 1.0),
			game.streamer.max_work_ms, _odometer / 1000.0, _top_speed * 3.6, _max_off_road, _bumps, _t, result, ProjectSettings.globalize_path(path)]
		if failure.is_empty() and _max_off_road > OFF_ROAD_LIMIT:
			line = line.replace("result=ok", "result=FAIL: left the road (%.1f m)" % _max_off_road)
			failure = "off road"
	else:
		var v := memory_verdict(_mem_t, _mem_mib, _mem_lap)
		var mem := "memory=n/a (needs 2+ laps)"
		if v.evaluated:
			mem = "memory=%s laps_judged=%d mean=%.1fMiB lap_spread=±%.1f%% trend=%+.2f%%" % ["flat" if v.ok else "NOT FLAT", v.laps, v.mean, v.band * 100.0, v.growth * 100.0]
			if not v.ok and failure.is_empty():
				failure = "memory not flat"
				result = "FAIL: memory not flat"
		line = "SOAK %s minutes=%.1f laps=%d km=%.1f %s p99=%.2f max=%.2f over33=%d loads=%d result=%s csv=%s" % [
			head, _t / 60.0, _laps, _odometer / 1000.0, mem, pct.call(_frame_ms, 0.99), pct.call(_frame_ms, 1.0), over,
			game.streamer.loads_total, result, ProjectSettings.globalize_path(path)]
	print(line)
	RouteRunner.append_summary(stamp + " " + line)
	game.quit_clean(0 if failure.is_empty() else 1)
