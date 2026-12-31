class_name StoryBook
extends RefCounted
## Reads the story scripts (data/story/*.story, plain text) into missions. The language:
##
##   === id | Title | place it starts at        a mission; it opens when the one before is done
##   ? what the journal says about it
##   $ 120                                       pay
##   = what happened                             for "The story so far"; =[condition] for one branch of it
##   ~ night                                     the light: day, dusk, night, crack, other (the other side: nobody is there)
##   > go PLACE | what to do                     steps (see STEPS), optionally >[condition]
##   + a clue, or a line for each thing found    belongs to the step above
##   * NAME NAME at PLACE                        a scene with these people (at PLACE or right here)
##   * NAME phone NAME                           who comes after `phone` is only heard, on the phone
##   NAME: words                                 a line; NAME[condition]: words; HIM is Cole
##   -- words                                    the narrator (with a condition: --[flag] words)
##   ## words                                    a title card
##   + NAME: words                             on the way (escort, go, race): said while he walks or drives
##   ( crack / shake / fade / wait 2 / wide / look NAME / NAME clip / sfx name / light night )
##   ( rain on / off / still, stroll / stroll off, mark NAME spot, shot x y z x y z = eye and aim
##     from the place (x right, y up, z back), music club / off, phone on / off )
##   > play N KIND [NAME] at PLACE              the timing ring; KIND = what is seen (Handwork.KINDS)
##   - what Cole says {flag, hum+5}              a choice; the indented lines after it are the answer
##
## check() finds unknown names, places, clips and steps, so a typo can't stop the story.

const STEPS := ["go", "fight", "boss", "find", "hold", "seal", "escort", "tail", "race", "show", "play", "box", "carry", "wait", "put"]
const DIR := "res://data/story/"
const JOBS := "res://data/jobs/"

static var _main: Array = []
static var _jobs := {}

## The main story, in order.
static func main() -> Array:
	if _main.is_empty():
		var files := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".story"))
		files.sort()
		for f: String in files:
			_main.append_array(parse(FileAccess.get_file_as_string(DIR + f)))
	return _main

static var _talk := {}

## Scenes that aren't missions of the story: phone, strolls, side, chats (data/talk).
## The light mission m ends in, if it began in `mood`.
static func last_light(m: Dictionary, mood: String) -> String:
	for s: Dictionary in m.steps:
		if s.kind == &"light":
			mood = s.light
		for l: Dictionary in s.get("lines", []):
			if l.kind == &"do" and l.words[0] == "light":
				mood = l.words[1]
	return mood

static func talk(file: String) -> Array:
	if not _talk.has(file):
		_talk[file] = parse(FileAccess.get_file_as_string("res://data/talk/%s.story" % file))
	return _talk[file]

static func talk_of(file: String, id: String) -> Dictionary:
	for m: Dictionary in talk(file):
		if m.id == id:
			return m
	return {}

## The jobs of one career, in order.
static func jobs(id: StringName) -> Array:
	if not _jobs.has(id):
		_jobs[id] = parse(FileAccess.get_file_as_string(JOBS + "%s.story" % id))
	return _jobs[id]

static func parse(text: String) -> Array:
	var out: Array = []
	var m := {}
	var scene := {}
	var option := {}
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("//"):
			continue
		if line.begins_with("==="):
			var p := _parts(line.substr(3))
			m = {id = p[0], title = p[1], place = StringName(p[2]), about = "", pay = 0, recap = [], steps = []}
			out.append(m)
			scene = {}
			option = {}
		elif line.begins_with("="):
			var c := _condition(line.substr(1))
			m.recap.append({when = c[0], text = c[1]})
		elif line.begins_with("? "):
			m.about = line.substr(2)
		elif line.begins_with("$ "):
			m.pay = int(line.substr(2))
		elif line.begins_with("~ "):
			m.steps.append({kind = &"light", light = line.substr(2), text = "", when = ""})
			scene = {}
		elif line.begins_with(">"):
			var c := _condition(line.substr(1))
			var p := _parts(c[1])
			var words := p[0].split(" ", false)
			var s := {kind = StringName(words[0]), args = Array(words.slice(1)), text = p[1] if p.size() > 1 else "", extra = p[2] if p.size() > 2 else "", when = c[0], notes = []}
			s.at = StringName(words[words.find("at") + 1]) if "at" in words else (StringName(words[1]) if words[0] == "go" else &"")
			m.steps.append(s)
			scene = {}
		elif line.begins_with("+ "):
			m.steps.back().notes.append(line.substr(2))
		elif line.begins_with("*"):
			var c := _condition(line.substr(1))
			var words := String(c[1]).split(" ", false)
			var at := words.find("at")
			var who: Array[StringName] = []
			var phone: Array[StringName] = []
			var far := false
			for w in words.slice(0, at if at >= 0 else words.size()):
				if w == "phone":
					far = true
				else:
					(phone if far else who).append(StringName(w))
			scene = {kind = &"scene", who = who, phone = phone, at = StringName(words[at + 1]) if at >= 0 else &"", lines = [], when = c[0], text = "", notes = []}
			m.steps.append(scene)
			option = {}
		else:
			var item := {}
			if line.begins_with("- "):
				var fx := ""
				var t := line.substr(2)
				if t.ends_with("}"):
					fx = t.get_slice("{", 1).trim_suffix("}")
					t = t.get_slice("{", 0).strip_edges()
				var c := _condition(t)
				option = {text = c[1], when = c[0], fx = fx, lines = []}
				if scene.lines.is_empty() or scene.lines.back().kind != &"choice":
					scene.lines.append({kind = &"choice", options = []})
				scene.lines.back().options.append(option)
				continue
			elif line.begins_with("--"):
				var c := _condition(line.substr(2))
				item = {kind = &"tell", text = c[1], when = c[0]}
			elif line.begins_with("## "):
				item = {kind = &"title", text = line.substr(3), when = ""}
			elif line.begins_with("("):
				item = {kind = &"do", words = Array(line.trim_prefix("(").trim_suffix(")").split(" ", false)), when = ""}
			else:
				var i := line.find(":")
				var head := line.substr(0, i)
				var cond := head.get_slice("[", 1).trim_suffix("]") if head.contains("[") else ""
				item = {kind = &"say", who = StringName(head.get_slice("[", 0)), text = line.substr(i + 1).strip_edges(), when = cond}
			if (raw.begins_with("  ") or raw.begins_with("\t")) and not option.is_empty():
				option.lines.append(item)
			else:
				option = {}
				scene.lines.append(item)
	return out

static func _parts(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	for p in s.split("|"):
		out.append(p.strip_edges())
	return out

## "[condition] rest" -> [condition, rest]
static func _condition(s: String) -> Array:
	var t := s.strip_edges()
	if t.begins_with("["):
		var i := t.find("]")
		return [t.substr(1, i - 1), t.substr(i + 1).strip_edges()]
	return ["", t]

## Everything wrong with these missions. `main` = the story: whoever comes back must be able to catch up.
static func check(missions: Array, main := false) -> PackedStringArray:
	var bad := PackedStringArray()
	for m: Dictionary in missions:
		if main and (m.recap.is_empty() or m.about.length() < 20):
			bad.append("%s: no recap (=) or nothing in the journal (?)" % m.id)
		if not Places.has(m.place):
			bad.append("%s: no place %s" % [m.id, m.place])
		for s: Dictionary in m.steps:
			var where := "%s / %s" % [m.id, s.kind]
			if s.get("at", &"") != &"" and not Places.has(s.at):
				bad.append("%s: no place %s" % [where, s.at])
			if s.kind == &"scene":
				if s.lines.is_empty():
					bad.append(where + ": an empty scene")
				for w: StringName in s.who + s.phone:
					if not Cast.has(w) and w != &"PED":
						bad.append("%s: nobody called %s" % [where, w])
				_check_lines(s.lines, s.who + s.phone, where, bad)
			elif s.kind != &"light":
				if not String(s.kind) in STEPS:
					bad.append(where + ": unknown step")
				if s.kind == &"play" and not s.args.any(func(a: String) -> bool: return a in Handwork.KINDS):
					bad.append(where + ": the player must see what he does (Handwork.KINDS)")
				if s.text == "" and s.kind != &"wait":
					bad.append(where + ": says nothing to the player")
	return bad

static func _check_lines(lines: Array, who: Array, where: String, bad: PackedStringArray) -> void:
	for l: Dictionary in lines:
		if l.kind == &"say":
			if l.who != &"HIM" and not l.who in who:
				bad.append("%s: %s speaks but isn't there: %s" % [where, l.who, l.text.left(30)])
			if l.text == "":
				bad.append("%s: %s says nothing" % [where, l.who])
		elif l.kind == &"choice":
			var free := false
			for o: Dictionary in l.options:
				free = free or o.when == ""
				_check_lines(o.lines, who, where, bad)
			if not free or l.options.size() > 5:
				bad.append(where + ": a choice needs an option that is always open, five at most")
		elif l.kind == &"do" and l.words[0] == "mark":
			if not Flat.MARKS.has(StringName(l.words[2])):
				bad.append("%s: no mark %s" % [where, l.words[2]])
		elif l.kind == &"do" and l.words[0] in ["see", "rope"]:
			for n: String in l.words.slice(1):
				if n != "HIM" and not StringName(n) in who:
					bad.append("%s: %s is to be seen but isn't there" % [where, n])
		elif l.kind == &"do" and l.words[0] == "put":
			if not l.words[1] in StageBits.THINGS or l.words.size() != 4:
				bad.append("%s: put what, where? %s" % [where, " ".join(l.words)])
		elif l.kind == &"do" and Cast.has(StringName(l.words[0])):
			if l.words[0] != "HIM" and not StringName(l.words[0]) in who:
				bad.append("%s: %s acts but isn't there" % [where, l.words[0]])
			if l.words.size() > 1 and l.words[1] in StageBits.VERBS:
				if l.words[1] == "becomes":
					who.append(StringName(l.words[2]))
				continue
			var clip := " ".join(l.words.slice(1))
			if not clip.contains("/") and not PedAnimator.LIB.has_animation("m_" + clip) and not PedAnimator.LIB.has_animation("f_" + clip):
				bad.append("%s: no clip %s" % [where, clip])

const READ := 3.4       ## words per second, reading along
const RUN := 7.0        ## m/s on foot, corners included
const DRIVE := 14.0     ## m/s by car or in the air, getting in and out included

## How long this mission takes a player who follows it straight through, in seconds, by part:
## {talk, travel, fight, task}. An estimate from the words, the ways and the enemies.
## `as_who` decides which branches count (one side of every choice, never both).
static func minutes(m: Dictionary, from: StringName, as_who: Profile) -> Dictionary:
	var t := {talk = 0.0, travel = 0.0, fight = 0.0, task = 0.0, at = from}
	_travel(t, m.place)
	for s: Dictionary in m.steps:
		if s.when != "" and not as_who.allows(s.when):
			continue
		if s.kind == &"scene":
			t.talk += 3.0 + _read(s.lines, as_who)
		elif s.kind != &"light":
			t.talk += s.text.split(" ").size() / READ
			for n: String in s.notes:
				t.talk += n.split(" ").size() / READ + 1.0
		if s.get("at", &"") != &"" and not s.kind in [&"escort", &"tail", &"race", &"carry"]:
			_travel(t, s.at)
		match s.kind:
			&"fight": t.fight += 8.0 + 15.0 * String(s.args[0]).replace(",", "").length()
			&"boss": t.fight += 20.0 + float(s.args[1]) / 5.0
			&"find": t.task += 20.0 * float(s.args[0])
			&"hold", &"wait": t.fight += float(s.args[0])
			&"seal": t.fight += 45.0 + 30.0 * float(s.args[0])
			&"escort", &"tail":
				t.travel += Places.distance(t.at, s.at) / (3.2 if s.kind == &"escort" else 1.7)
				t.at = s.at
			&"race", &"carry":
				_travel(t, s.at)
				t.task += 10.0
			&"play": t.task += 2.0 * float(s.args[0])
			&"show": t.task += 40.0
			&"box": t.fight += 10.0 + float(s.args[1]) / 5.0
	return t

static func _travel(t: Dictionary, to: StringName) -> void:
	var d := Places.distance(t.at, to)
	t.travel += d / (RUN if d < 250.0 else DRIVE) + (12.0 if d >= 250.0 else 0.0)
	t.at = to

static func _read(lines: Array, as_who: Profile) -> float:
	var s := 0.0
	for l: Dictionary in lines:
		if l.get("when", "") != "" and not as_who.allows(l.when):
			continue
		match l.kind:
			&"say", &"tell": s += l.text.split(" ").size() / READ + 0.7
			&"title": s += 3.0
			&"do": s += 0.5
			&"choice":
				var longest := 0.0
				for o: Dictionary in l.options:
					s += o.text.split(" ").size() / READ
					longest = maxf(longest, _read(o.lines, as_who))
				s += longest + 2.0
	return s
