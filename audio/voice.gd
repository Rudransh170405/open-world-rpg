class_name Voice
extends RefCounted
## Spoken lines. Every line of the story has a recording (assets/audio/voice, made by
## tools/audio/make_voices.py), found by who speaks and the words. A line without one has
## the short voice sounds instead (never the computer's own robot voices).
## The folder has a .gdignore: thousands of small files that Godot needn't import, read when they
## are spoken (an exported game needs the folder copied beside its pack).
## Off with `enabled` (the settings have the switch).

const DIR := "res://assets/audio/voice/"
const NARRATOR := &"NARRATOR"

static var enabled := true
static var missing := {}        ## lines somebody said without a recording (tests look at it)
static var length := 0.0         ## s, of the line spoken last
static var _out: AudioStreamPlayer
static var _near: AudioStreamPlayer3D

## The file with `text` spoken by `who` (a NAME of Cast, NARRATOR, STRANGER, or a voice of the street: f_warm, m_sour ... f_one, m_two).
static func path(who: StringName, text: String) -> String:
	return DIR + ("%s|%s" % [who, text.strip_edges()]).md5_text().left(16) + ".ogg"

static func has(who: StringName, text: String) -> bool:
	return FileAccess.file_exists(path(who, text))

## Speaks a recorded line; `at` = from that person's mouth instead of close to the ear. False when
## there is no recording (or voices are off).
static func play(who: StringName, text: String, at: Node3D = null) -> bool:
	if not has(who, text):
		missing["%s|%s" % [who, text.strip_edges()]] = true
		return false
	if not enabled:
		return false
	hush()
	var tree := Engine.get_main_loop() as SceneTree
	var st := AudioStreamOggVorbis.load_from_file(path(who, text))
	if st == null:
		return false
	length = st.get_length()
	if at == null:
		_out = AudioStreamPlayer.new()
		_out.name = "Voice"
		_out.stream = st
		_out.volume_db = 2.0
		tree.root.add_child(_out)
		_out.play()
	else:
		_near = AudioStreamPlayer3D.new()
		_near.stream = st
		_near.unit_size = 7.0
		_near.max_distance = 40.0
		_near.volume_db = 3.0
		_near.position = Vector3.UP * 1.6
		at.add_child(_near)
		_near.play()
	return true

static func speaking() -> bool:
	return is_instance_valid(_out) and _out.playing or is_instance_valid(_near) and _near.playing

static func hush() -> void:
	for p: Variant in [_out, _near]:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_out = null
	_near = null
