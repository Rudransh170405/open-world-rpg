class_name DebugOverlay
extends CanvasLayer
## F3 overlay (M1): FPS, frame time with rolling p95 over 300 frames, physics time, draw calls,
## primitives, memory and the speed of what the player controls. Debug tool: reads F3 directly.

const WINDOW := 300

@export var start_visible := false
var speed_source: Callable = Callable()   # returns m/s, set by game.gd
var streamer: WorldStreamer               # optional: adds a streaming line (M2)

var _times := PackedFloat32Array()
var _label: Label
var _next := 0.0

func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.position = Vector2(12, 60)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	visible = start_visible

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		visible = not visible

## Rolling p95 of frame time in ms over the last WINDOW frames.
func p95_ms() -> float:
	return percentile(_times, 0.95)

static func percentile(values: PackedFloat32Array, q: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(int(ceil(q * sorted.size())) - 1, 0, sorted.size() - 1)]

func _process(delta: float) -> void:
	_times.append(delta * 1000.0)
	if _times.size() > WINDOW:
		_times.remove_at(0)
	_next -= delta
	if not visible or _next > 0.0:
		return
	_next = 0.25
	var speed := 0.0
	if speed_source.is_valid():
		speed = speed_source.call()
	_label.text = "FPS %d   frame %.1f ms   p95 %.1f ms\nphysics %.1f ms   process %.1f ms\ndraw calls %d   primitives %dk   objects %d\nRAM %.0f MiB   VRAM %.0f MiB\nspeed %.1f m/s (%.0f km/h)   renderer %s" % [
		Engine.get_frames_per_second(), delta * 1000.0, p95_ms(),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		speed, speed * 3.6, RenderingServer.get_current_rendering_method()] + streaming_line(streamer)

## "cells 25 (+1 pending) in (0,0)  stream 0.31 ms, max 1.20 ms  loads 40 / unloads 15", or "".
static func streaming_line(s: WorldStreamer) -> String:
	if s == null:
		return ""
	var st := s.stats()
	var fc := s.focus_cell()
	return "\ncells %d (+%d pending) in (%d,%d)   stream %.2f ms, max %.2f ms   loads %d / unloads %d" % [
		st.loaded, st.pending, fc.x, fc.y, st.work_ms, st.max_work_ms, st.loads, st.unloads]
