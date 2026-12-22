class_name VehicleAudio
extends Node3D
## Car sounds (M3 placeholder audio): an engine loop that follows speed and throttle while somebody
## drives, a tyre-skid loop under the handbrake or hard slip, the horn, a crash on a sudden stop and
## the door. Built by VehiclePawn; `active` is true while a driver (player or AI) is in the car.

const IDLE_PITCH := 0.7
const TOP_PITCH := 2.2
const GEARS := 5

var car: VehiclePawn
var active := false
var _engine: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _last_speed := 0.0
var _crash_cool := 0.0
var _driver_was: Node3D = null

## A looping copy of a generated wav (the import settings can't carry the loop, so set it here).
static func looped(name: String) -> AudioStream:
	var src := Sfx.stream(name)
	if src is AudioStreamWAV:
		var w := (src as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		return w
	return src

func _ready() -> void:
	car = get_parent() as VehiclePawn
	_engine = _make(looped("engine_loop"), -4.0)
	_skid = _make(looped("tyre_skid_loop"), -8.0)
	if car != null:
		car.horn.connect(func(): Sfx.play(car, "car_horn", car.global_position, 2.0, 0.03))

func _make(st: AudioStream, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = db
	p.unit_size = 8.0
	p.max_distance = 90.0
	add_child(p)
	return p

## Simulated gearbox: the engine pitch climbs inside each gear and drops at each shift.
static func engine_pitch(speed: float, top_speed: float, throttle: float) -> float:
	var f := clampf(absf(speed) / maxf(top_speed, 1.0), 0.0, 1.0)
	var g := minf(f * GEARS, GEARS - 0.001)
	var in_gear := g - floorf(g)
	var base := lerpf(IDLE_PITCH, TOP_PITCH, 0.35 * in_gear + 0.65 * f)
	return base + 0.12 * throttle

## The engine of a car that Traffic drives.
func hum(on: bool, speed: float, throttle: float) -> void:
	if not on:
		if _engine.playing:
			_engine.stop()
		return
	_engine.pitch_scale = engine_pitch(speed, car.def.top_speed * 0.5, throttle)
	_engine.volume_db = lerpf(-15.0, -7.0, clampf(throttle * 0.5 + speed / 14.0, 0.0, 1.0))
	if not _engine.playing:
		_engine.play(randf() * 0.5)

func _physics_process(delta: float) -> void:
	if car == null:
		return
	var drv := car.driver
	if drv != _driver_was:
		Sfx.play(car, "car_door", car.global_position, 0.0, 0.05)   # got in or out
		_driver_was = drv
	active = drv != null
	var v := car.forward_speed()
	if active:
		var thr := maxf(car.intent.throttle, car.intent.brake)
		_engine.pitch_scale = engine_pitch(v, car.def.top_speed, thr)
		_engine.volume_db = lerpf(-12.0, -2.0, clampf(0.25 + thr * 0.5 + absf(v) / car.def.top_speed * 0.4, 0.0, 1.0))
		if not _engine.playing:
			_engine.play()
		var slip := car.intent.handbrake and absf(v) > 4.0
		var side := absf(car.linear_velocity.dot(car.global_transform.basis.x))
		slip = slip or side > 4.0
		if slip and not _skid.playing:
			_skid.play()
		elif not slip and _skid.playing:
			_skid.stop()
	else:
		if _engine.playing:
			_engine.stop()
		if _skid.playing:
			_skid.stop()
	# a crash: a big speed drop in one frame
	_crash_cool = maxf(0.0, _crash_cool - delta)
	var drop := absf(_last_speed) - absf(v)
	if drop > 6.0 and _crash_cool <= 0.0:
		Sfx.play(car, "car_crash", car.global_position, clampf(drop - 12.0, -6.0, 4.0), 0.05)
		_crash_cool = 0.8
	_last_speed = v
