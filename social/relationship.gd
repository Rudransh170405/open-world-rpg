class_name Relationship
extends RefCounted
## What is between him and one woman: her affection, how far their story has come, and what she
## remembers. Affection alone doesn't carry it: it stops a little above what the next story scene
## asks for, until that scene has happened.

const NEEDS := [0.0, 12.0, 30.0, 52.0, 76.0]   ## affection each story scene asks for
const HEADROOM := 10.0
const STAGES := ["a stranger", "an acquaintance", "a friend", "seeing each other", "a couple", "partners for life"]
const TALK_GAP := 60.0      ## s between talks that bring them closer
const DATING := 3           ## scenes played: they are seeing each other

var id := &""
var love := 0.0
var scene := 0              ## story scenes played (= the next one's index)
var memory := {}            ## things he said that she remembers
var small := 0              ## next small talk
var flirts := 0
var rival := &""            ## somebody else she has found out about
var apart := false           ## she needs distance from him (he hurt her)
var last := {}              ## kind of talk -> when it last brought them closer (not saved)

func _init(who := &"") -> void:
	id = who

func data() -> Dictionary:
	return Lovers.of(id)

func stage() -> String:
	return "apart" if apart else STAGES[scene]

func dating() -> bool:
	return scene >= DATING

func scenes_left() -> bool:
	return scene < NEEDS.size()

func ready_for_scene() -> bool:
	return scenes_left() and not apart and love >= NEEDS[scene]

func next_scene() -> Dictionary:
	return data().scenes[scene] if scenes_left() else {}

func change(by: float) -> float:
	var top: float = 100.0 if not scenes_left() else NEEDS[scene] + HEADROOM
	var before := love
	love = clampf(love + by, 0.0, maxf(top, love if by <= 0.0 else top))
	return love - before

## True (and remembers it) if a talk of this `kind` at `now` counts: not again and again.
func counts(kind: StringName, now: float, gap := TALK_GAP) -> bool:
	if now - float(last.get(kind, -INF)) < gap:
		return false
	last[kind] = now
	return true

## Her line: a plain one, or the version for something she remembers.
func line(l: Variant) -> String:
	if l is String:
		return l
	for k: String in l:
		if k != "" and memory.has(k):
			return l[k]
	return l.get("", "")

func finish_scene() -> void:
	scene = mini(scene + 1, NEEDS.size())

func to_dict() -> Dictionary:
	return {"love": love, "scene": scene, "memory": memory.keys(), "small": small, "flirts": flirts, "rival": String(rival), "apart": apart}

func from_dict(d: Dictionary) -> void:
	love = clampf(float(d.get("love", 0.0)), 0.0, 100.0)
	scene = clampi(int(d.get("scene", 0)), 0, NEEDS.size())
	memory = {}
	for k in d.get("memory", []):
		memory[String(k)] = true
	small = maxi(0, int(d.get("small", 0)))
	flirts = maxi(0, int(d.get("flirts", 0)))
	rival = StringName(d.get("rival", ""))
	apart = bool(d.get("apart", false))
