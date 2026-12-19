class_name RouteRunner
extends Node
## M1 perf harness (D-13). An autopilot plays the exit-criteria route with the same inputs every
## run: spawn -> walk to the car -> get in -> drive 1 km on the road loop -> stop -> get out.
## Every rendered frame's time is recorded; at the end it writes a CSV to user://perf/ and prints
## one PERF summary line, then quits (exit 0 = route completed, 1 = failed or timed out).
##
## Lives in game/ (not tools/) because exports exclude tools/ and rpg.exe must run it too.
## Run on the dev laptop, 720p, once per renderer:
##   godot --path . --resolution 1280x720 -- --perf-route
##   godot --path . --resolution 1280x720 --rendering-method forward_plus -- --perf-route

const DRIVE_DISTANCE := 1000.0
const TIMEOUT := 240.0
const CRUISE := 25.0          # m/s on straights (90 km/h)
const CORNER_SPEED := 7.0     # m/s through the loop's corners
const BRAKE_ZONE := 50.0      # m before a corner

enum Phase { WALK, ENTER, DRIVE, STOP, EXIT, DONE }

var game: Node
var phase := Phase.WALK
var _t := 0.0
var _odometer := 0.0
var _last_pos := Vector3.INF
var _wp := 0
var _waypoints: Array[Vector3] = []
var _rows := PackedStringArray()
var _frame_ms := PackedFloat32Array()
var _failed := ""
var _max_off_road := 0.0

func _ready() -> void:
	var c: PlayerController = game.controller
	c.set_physics_process(false)   # the autopilot owns the intents
	var hx := M1Layout.ROAD_HALF.x
	var hz := M1Layout.ROAD_HALF.y
	# Clockwise seen from above, starting on the north straight heading +x.
	_waypoints = [Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]
	_rows.append("frame,time_s,frame_ms,phase,physics_ms,draw_calls,speed_ms")

func _process(delta: float) -> void:
	if phase == Phase.DONE:
		return
	_t += delta
	_frame_ms.append(delta * 1000.0)
	var speed := 0.0
	if game.car != null:
		speed = game.car.linear_velocity.length() if phase in [Phase.DRIVE, Phase.STOP] else game.player.velocity.length()
	_rows.append("%d,%.4f,%.3f,%s,%.3f,%d,%.2f" % [_frame_ms.size(), _t, delta * 1000.0, Phase.keys()[phase],
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), speed])
	if _t > TIMEOUT:
		_finish("timeout in phase %s" % Phase.keys()[phase])

func _physics_process(_delta: float) -> void:
	var c: PlayerController = game.controller
	var player: CharacterPawn = game.player
	var car: VehiclePawn = game.car
	match phase:
		Phase.WALK:
			var to := car.global_position - player.global_position
			to.y = 0.0
			player.intent.move = to.normalized()
			if c.find_vehicle() == car:
				player.intent.move = Vector3.ZERO
				phase = Phase.ENTER
		Phase.ENTER:
			if c.try_enter_vehicle():
				_last_pos = car.global_position
				phase = Phase.DRIVE
			else:
				_finish("could not enter the car")
		Phase.DRIVE:
			_odometer += car.global_position.distance_to(_last_pos)
			_last_pos = car.global_position
			_autopilot(car)
			_max_off_road = maxf(_max_off_road, off_road(car.global_position))
			if _odometer >= DRIVE_DISTANCE:
				phase = Phase.STOP
		Phase.STOP:
			car.intent.throttle = 0.0
			car.intent.steer = 0.0
			car.intent.brake = 1.0
			if car.linear_velocity.length() < 0.3:
				car.intent.brake = 0.0
				phase = Phase.EXIT
		Phase.EXIT:
			if _max_off_road > M1Layout.ROAD_WIDTH * 0.5:
				_finish("left the road (%.1f m from centreline)" % _max_off_road)
			elif c.try_exit_vehicle():
				_finish("")
			else:
				_finish("could not exit the car")

## Distance from the road loop's centreline (a rectangle), metres.
static func off_road(p: Vector3) -> float:
	var hx := M1Layout.ROAD_HALF.x
	var hz := M1Layout.ROAD_HALF.y
	var dx := absf(p.x) - hx
	var dz := absf(p.z) - hz
	if dx <= 0.0 and dz <= 0.0:
		return minf(-dx, -dz)
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()

func _autopilot(car: VehiclePawn) -> void:
	var target := _waypoints[_wp]
	var to := target - car.global_position
	to.y = 0.0
	if to.length() < 7.0:
		_wp = (_wp + 1) % _waypoints.size()
		target = _waypoints[_wp]
		to = target - car.global_position
		to.y = 0.0
	var fwd := car.global_transform.basis.z
	fwd.y = 0.0
	# Positive steering turns left (toward the car's +x side).
	var err := fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)
	car.intent.steer = clampf(err * 2.5, -1.0, 1.0)
	var want := CORNER_SPEED if to.length() < BRAKE_ZONE or absf(err) > 0.35 else CRUISE
	var v := car.forward_speed()
	car.intent.throttle = clampf((want - v) * 0.4, 0.0, 1.0)
	car.intent.brake = clampf((v - want) * 0.25, 0.0, 1.0)

## Append one line to user://perf/summary.txt (on Windows the game has no console to print to).
static func append_summary(text: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://perf")
	var summary_path := "user://perf/summary.txt"
	var sf := FileAccess.open(summary_path, FileAccess.READ_WRITE) if FileAccess.file_exists(summary_path) else FileAccess.open(summary_path, FileAccess.WRITE)
	if sf != null:
		sf.seek_end()
		sf.store_line(text)
		sf.close()

func _finish(failure: String) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	_failed = failure
	var renderer := RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute("user://perf")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://perf/route_%s_%s.csv" % [renderer, stamp]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_rows) + "\n")
		f.close()
	# Skip the first 2 s of frames (shader compile, first terrain upload).
	var steady := PackedFloat32Array()
	var skip_s := 0.0
	for ms in _frame_ms:
		skip_s += ms / 1000.0
		if skip_s > 2.0:
			steady.append(ms)
	var over := 0
	for ms in steady:
		if ms > 33.34:
			over += 1
	var size := get_viewport().get_visible_rect().size
	var line := ("PERF renderer=%s res=%dx%d frames=%d p50=%.2f p95=%.2f p99=%.2f max=%.2f over33=%d odometer=%.0fm off_road_max=%.1fm time=%.1fs result=%s csv=%s" % [
		renderer, size.x, size.y, steady.size(), DebugOverlay.percentile(steady, 0.5), DebugOverlay.percentile(steady, 0.95),
		DebugOverlay.percentile(steady, 0.99), DebugOverlay.percentile(steady, 1.0), over, _odometer, _max_off_road, _t,
		"ok" if failure.is_empty() else "FAIL: " + failure, ProjectSettings.globalize_path(path)])
	print(line)
	# Also append to a text file: on Windows the game has no console to print to.
	append_summary(stamp + " " + line)
	get_tree().quit(0 if failure.is_empty() else 1)
