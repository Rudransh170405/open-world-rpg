class_name MusicPlayer
extends Node
## Background music (M3 placeholder): a calm exploring loop that crossfades to a tense fight loop
## while a living enemy is near the player. Tracks come from tools/audio/make_music.py.

const DIR := "res://assets/audio/music/"
const NEAR := 28.0
const FADE := 1.6          # seconds for a full crossfade
const CALM_DB := -17.0
const TENSE_DB := -15.0
const SILENT_DB := -60.0

var target: Node3D
var tense := false
var special := ""          ## a place's own music ("club", "slow")
var tender := false        ## a love scene: its own theme
var _calm: AudioStreamPlayer
var _tense: AudioStreamPlayer
var _tender: AudioStreamPlayer
var _club: AudioStreamPlayer
var _boss: AudioStreamPlayer
var _duck := 0.0           ## quieter while somebody speaks
var _check := 0.0

static func loop_of(name: String) -> AudioStream:
	var path := DIR + name + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var w := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = w.data.size() / 2
	return w

func _ready() -> void:
	_calm = _player(loop_of("city_calm"), CALM_DB)
	_tense = _player(loop_of("city_tense"), SILENT_DB)
	_club = _player(loop_of("club"), SILENT_DB)
	_boss = _player(loop_of("boss"), SILENT_DB)
	_tender = _player(loop_of("city_tender"), SILENT_DB)

func _player(st: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = db
	p.bus = Settings.music_bus()
	add_child(p)
	if st != null:
		p.play()
	return p

## True when a living enemy stands within NEAR of the target.
func enemies_near() -> bool:
	if target == null:
		return false
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var n := e as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var h := n.get_node_or_null("Health") as HealthComponent
		if h != null and h.dead:
			continue
		if n.global_position.distance_to(target.global_position) < NEAR:
			return true
	return false

func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		tense = enemies_near()
	var step := (CALM_DB - SILENT_DB) / FADE * delta
	_calm.volume_db = move_toward(_calm.volume_db, SILENT_DB if tense or tender or special != "" else CALM_DB, step)
	_tense.volume_db = move_toward(_tense.volume_db, TENSE_DB if tense and not tender and special != "boss" else SILENT_DB, step)
	_tender.volume_db = move_toward(_tender.volume_db, CALM_DB if tender and special == "" or special == "slow" else SILENT_DB, step)
	_boss.volume_db = move_toward(_boss.volume_db, TENSE_DB + 1.0 if special == "boss" else SILENT_DB, step * 2.0)
	_club.volume_db = move_toward(_club.volume_db, -13.0 if special == "club" else SILENT_DB, step)
	_duck = move_toward(_duck, -7.0 if Voice.speaking() else 0.0, 14.0 * delta)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music"), _duck + Settings.music_db())
