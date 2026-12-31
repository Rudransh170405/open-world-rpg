class_name VoiceLines
extends RefCounted
## Every line that somebody says in the game, with who says it: the list that
## tools/audio/make_voices.py records, and that a test holds against the recordings.

const TEMPER_KEYS := ["warm", "sour", "scared", "bold"]
## What Cole says from the menu when he talks to one of the women.
const HIS := ["Can we start again?", "Can we talk? Just us.", "Go out with me. The café, now.", "Go out with me. The park, now.",
	"Walk with me tonight.", "How are you today?", "Walk with me a bit.", "Come here.", "Let's not say good night.",
	"Wait here for me.", "Come on, let's go.", "Let's part here for now.", "Come with me.", "See you soon.",
	"It's true. I'm sorry.", "It's not what it looked like.", "Nothing. I just like looking at you."]
## What each of them can say (Romance).
const HERS := ["I'm fine. I'm fine! ...Don't let go yet.", "Hey! What is WRONG with you?", "Oh. It's you.",
	"So. Now you know.", "So. That's us introduced.", "Anything else?", "Mm?", "Go on, I've got a minute.",
	"The café? You're buying. Lead the way.", "The park? You're buying. Lead the way.", "Mm? You have that look again.",
	"Then look. I'm not charging. Yet.", "With you? Always.", "All right. Show me this city of yours.",
	"I'll be right here. Don't be a hero without me.", "Finally. My feet were getting cold.", "Come home in one piece.",
	"It was nice. See you around.", "Then tell her yourself. And then come back, and be here. ...All right. All right.",
	"...Hi.", "Stay a little longer.", "Mm. I needed that."]

var out := {}   ## "WHO|text" -> [who, text]

static func all() -> Array:
	var v := VoiceLines.new()
	v._story()
	v._love()
	v._street()
	return v.out.values()

func _add(who: String, text: String) -> void:
	var t := text.strip_edges()
	if t != "" and t.to_lower() != t.to_upper():   # "..." is silence
		out["%s|%s" % [who, t]] = [who, t]

func _his(t: String) -> void:
	_add("HIM", Stage.aloud(t))

func _story() -> void:
	var missions: Array = StoryBook.main().duplicate()
	for id: StringName in Careers.ALL:
		missions.append_array(StoryBook.jobs(id))
	for f: String in ["phone", "strolls", "side"]:
		missions.append_array(StoryBook.talk(f))
	for m: Dictionary in missions:
		for s: Dictionary in m.steps:
			_lines(s.get("lines", []))
			for n: String in s.get("notes", []):
				if s.kind in [&"find", &"show"]:
					_add("HIM", n)
				else:
					var i := n.find(":")
					_add(n.left(i), n.substr(i + 1))
	for r: String in Story.REMARKS.values() + Story.AGAIN + Story.TOLD + [Story.CALL, Story.TAKEN] + Pastimes.spoken():
		_add("NARRATOR", r)

func _lines(lines: Array, ped: Array = []) -> void:
	for l: Dictionary in lines:
		match l.kind:
			&"tell":
				_add("NARRATOR", l.text)
			&"say":
				if l.who == &"PED":
					for k: String in ped:
						_add(k, l.text)
				else:
					_add(l.who, l.text)
			&"choice":
				for o: Dictionary in l.options:
					_his(o.text)
					_lines(o.lines, ped)

func _love() -> void:
	for t: String in HIS:
		_add("HIM", t)
	for id in Lovers.IDS:
		var who := String(id).to_upper()
		var d := Lovers.of(id)
		for t: String in HERS + d.hello + Lovers.DEAR[id] + d.banter.fight + d.banter.won + d.banter.idle + [Lovers.JEALOUS[1], Lovers.JEALOUS[2]]:
			_add(who, t)
		_his("It's over with %s. I choose you." % String(d.name).get_slice(" ", 0))
		for o in Lovers.IDS:
			if o != id:
				_add(who, Lovers.JEALOUS[0] % String(Lovers.of(o).name).get_slice(" ", 0))
		for a: Array in Lovers.AMBLE[id]:
			for i in a.size():
				_add(who if i % 2 == 0 else "HIM", a[i])
		for f: Array in d.flirt + [Lovers.COME[id]]:
			_his(f[0])
			_add(who, f[1])
		var beats: Array = d.small + Nights.EVENING[id] + Nights.MORNING[id] + [Nights.DOOR[id]]
		for w: Array in Nights.WHISPER[id]:
			beats += w
		for s: Dictionary in d.scenes:
			beats += s.beats
		for b: Array in beats:
			_beat(who, b)
	for l: Array in Calls.spoken():
		_add(l[0], l[1])
	for b: Array in Lovers.STREET:
		_beat("STRANGER", b)

func _beat(who: String, b: Array) -> void:
	for t: String in ([b[0]] if b[0] is String else b[0].values()):
		_add(who, t)
	for o: Array in b[1]:
		_his(o[0])
		_add(who, o[1] if o[1] is String else o[2])

func _street() -> void:
	for r: Array in StreetTalk.rows():
		for sex: String in ["f_", "m_"]:
			for t: String in ([String(r[0])] if r[0] in StreetTalk.TEMPERS else TEMPER_KEYS):
				_add(sex + t, r[3])
	for m: Dictionary in StoryBook.talk("chats"):
		var t: String = String(m.id).get_slice("_", 0)
		_lines(m.steps[0].lines, ["f_warm", "f_sour", "f_scared", "f_bold"] if t == "f" else ["f_" + t, "m_" + t])
	for t: String in StreetTalk.ASKS.life + StreetTalk.ASKS.cracks + StreetTalk.ASKS.rumour + StreetTalk.GREET + StreetTalk.LEAVE + StreetTalk.HAIL + StreetTalk.RUDE:
		_his(t)
	for o: PackedStringArray in StreetTalk.overheard():
		for i in o.size():
			for sex: String in ["f", "m"]:
				_add("%s_%s" % [sex, "one" if i % 2 == 0 else "two"], o[i])
	for t: String in Trouble.CRIES + Trouble.THANKS:
		for sex: String in ["f_scared", "m_scared"]:
			_add(sex, t)
	for t: String in Hunt.CALLS:
		_add("f_scared", t)
		_add("m_scared", t)
	for t: String in Hunt.FINE + [Hunt.PAID]:
		_add("f_warm", t)
		_add("m_warm", t)
	for t: String in Hunt.PLEASE:
		_add("HIM", t)
	for t: String in Hunt.SPOT + Hunt.LOST + Hunt.GIVE_UP + [Hunt.OUT]:
		_add("GUARD", t)
		_add("FOE", t)
	for l: Array in BossBook.spoken():
		_add(l[0], l[1])
	for t: String in Garage.spoken():
		_add("SELLER", t)
	for t: String in Garage.ASKS:
		_add("HIM", t)
	_add("FOE", Hunt.COLLECTOR)
	_add("m_sour", Trouble.THIEF)
	_add("f_sour", Trouble.THIEF)
	_add("m_sour", Trouble.CAUGHT)
	_add("f_sour", Trouble.CAUGHT)
