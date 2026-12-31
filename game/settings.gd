class_name Settings
extends RefCounted
## What the player set in the menu: sound, mouse, how full the streets are, how thick the grass is, how rich the picture (Graphics). Kept in
## user://settings.json. Command-line numbers (--peds, --traffic) win over these.

const FILE := "user://settings.json"
const DEFAULTS := {volume = 0.9, music = 0.7, mouse = 1.0, people = 40, cars = 14, grass = 1.0, picture = 0, weather = 0, hunters = true, fights = 1, minimap = true, full = false}

static var values := DEFAULTS.duplicate()
static var _read := false

static func get_value(k: String) -> Variant:
	if not _read:
		_read = true
		if DisplayServer.get_name() != "headless" and FileAccess.file_exists(FILE):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
			if d is Dictionary:
				for key: String in DEFAULTS:
					if d.has(key) and typeof(d[key]) in [TYPE_FLOAT, TYPE_BOOL, TYPE_INT]:
						values[key] = d[key]
	return values[k]

static func put(k: String, v: Variant) -> void:
	get_value(k)
	values[k] = v
	if DisplayServer.get_name() == "headless":
		return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(values))

static func music_bus() -> StringName:
	if AudioServer.get_bus_index(&"Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	return &"Music"

static func music_db() -> float:
	return linear_to_db(maxf(float(get_value("music")) / 0.7, 0.0001))

static func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(get_value("volume")), 0.0001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(get_value("full")) else DisplayServer.WINDOW_MODE_WINDOWED
		var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if is_full != bool(get_value("full")):
			DisplayServer.window_set_mode(want)
