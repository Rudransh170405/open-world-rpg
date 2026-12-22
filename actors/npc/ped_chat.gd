class_name PedChat
extends RefCounted
## A conversation between two to four pedestrians standing in a ring: one talks, the others
## listen, nod or laugh, and the turn passes on.

const TALK := ["gestic_talk_neutral_01", "gestic_talk_neutral_02", "gestic_talk_relaxed_01", "gestic_talk_excited_01"]
const LISTEN := ["gestic_listen_neutral_01", "gestic_listen_neutral_02", "gestic_listen_relaxed_01"]
const RING := 0.75   ## m from the middle to each member

var centre := Vector3.ZERO
var members: Array[PedController] = []
var time_left := 40.0
var _speaker := 0
var _turn := 0.0
var _clips := {}
var _rng := RandomNumberGenerator.new()

func _init(at: Vector3, secs: float) -> void:
	centre = at
	time_left = secs
	_rng.randomize()

## Standing place of member `i` of `n`, and the way it faces (toward the middle).
func place(i: int, n: int, turn: float) -> Vector3:
	var a := turn + TAU * i / maxi(n, 1)
	return centre + Vector3(cos(a), 0, sin(a)) * (RING if n < 3 else RING * 1.15)

func join(p: PedController) -> void:
	members.append(p)
	p.chat = self

func leave(p: PedController) -> void:
	members.erase(p)
	p.chat = null
	if members.size() == 1:
		var last := members[0]
		members.clear()
		last.chat = null

## Called by the first member only, so the group moves on together.
func tick(delta: float) -> void:
	time_left -= delta
	_turn -= delta
	if _turn > 0.0 or members.is_empty():
		return
	_turn = _rng.randf_range(4.0, 11.0)
	_speaker = (_speaker + 1 + _rng.randi() % maxi(1, members.size() - 1)) % members.size()
	for i in members.size():
		var c: String = TALK[_rng.randi() % TALK.size()] if i == _speaker else LISTEN[_rng.randi() % LISTEN.size()]
		if i != _speaker and _rng.randf() < 0.15:
			c = "gestic_laugh_low"
		_clips[members[i]] = c

## He or she has the word now.
func speaks(p: PedController) -> void:
	var i := members.find(p)
	if i < 0:
		return
	_speaker = i
	_turn = 6.0
	for m in members:
		_clips[m] = TALK[_rng.randi() % 3] if m == p else LISTEN[_rng.randi() % LISTEN.size()]

func clip_for(p: PedController) -> String:
	return _clips.get(p, LISTEN[0])
