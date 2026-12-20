class_name Sfx
extends RefCounted
## Plays a one-shot 3D sound at a point (placeholder audio, M3 rule 3). The player frees itself
## when done. Sounds live in assets/audio/sfx (tools/audio/make_sfx.py).

const DIR := "res://assets/audio/sfx/"
static var _cache := {}

## The sound `name`; when variants exist (name_2.wav, name_3.wav…) one of them at random.
static func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var all: Array[AudioStream] = []
		var path := DIR + name + ".wav"
		var i := 1
		while ResourceLoader.exists(path):
			all.append(load(path))
			i += 1
			path = DIR + "%s_%d.wav" % [name, i]
		_cache[name] = all
	var list: Array[AudioStream] = _cache[name]
	return null if list.is_empty() else list.pick_random()

## Plays `s` (an AudioStream or a sound name) at `pos` under `parent`. Pitch varies a little.
static func play(parent: Node, s: Variant, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.08) -> AudioStreamPlayer3D:
	var st: AudioStream = s if s is AudioStream else stream(String(s))
	if st == null or parent == null or not parent.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.unit_size = 6.0
	p.max_distance = 80.0
	p.attenuation_filter_cutoff_hz = 12000.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p
