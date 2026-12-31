class_name Profile
extends RefCounted
## Who Cole has become: money, humanity, what he chose (flags), his body (three stats), his jobs
## and where the story stands. Written to one versioned JSON file, safely (temp file, then rename,
## the old one kept as .bak).

signal changed

const VERSION := 1
const STATS := {&"body": "Body", &"fury": "Strength", &"spirit": "Spirit"}
const STAT_MAX := 5

var money := 40
var humanity := 60.0            ## 0 hollow .. 100 whole
var flags := {}
var stats := {&"body": 0, &"fury": 0, &"spirit": 0}
var jobs := {}                  ## career id -> rank reached (jobs done)
var done := {}                  ## mission id -> true
var mission := ""               ## the main mission under way
var step := 0
var day := 1
var hour := 9.0                 ## the clock (Daylight)
var voices := true
var sweat := {}                 ## stat -> what he has worked for it on his own (Pastimes)
var country := {}                ## what he has out in the country (Outdoors): horse, best times, medals, album, tins, hops
var life := {}                   ## his own life in the city (OwnLife): clothes, what is in the flat, the plant, his car, calls
var love_gain := 0.0            ## what a walk with somebody did ("love+4" in a script), taken by whoever started it

func set_flag(f: String, on := true) -> void:
	if on:
		flags[f] = true
	else:
		flags.erase(f)
	changed.emit()

func has(f: String) -> bool:
	return flags.has(f)

func feel(by: float) -> void:
	humanity = clampf(humanity + by, 0.0, 100.0)
	changed.emit()

func pay(by: int) -> void:
	money = maxi(0, money + by)
	changed.emit()

func rank(job: StringName) -> int:
	return int(jobs.get(String(job), 0))

func max_health() -> float:
	return 100.0 + 15.0 * int(stats[&"body"])

func max_energy_scale() -> float:
	return 1.0 + 0.12 * int(stats[&"spirit"])

func damage_scale() -> float:
	return 1.0 + 0.08 * int(stats[&"fury"]) + (0.15 if humanity < 25.0 else 0.0)   # the hollow hit harder

func price(stat: StringName) -> int:
	return 100 * (int(stats[stat]) + 1)

func train(stat: StringName) -> bool:
	if int(stats[stat]) >= STAT_MAX or money < price(stat):
		return false
	money -= price(stat)
	stats[stat] = int(stats[stat]) + 1
	changed.emit()
	return true

## Free exercise: after enough of it the stat grows by itself (more for each step).
func exercise(stat: StringName, by: float, first: int) -> bool:
	if int(stats[stat]) >= STAT_MAX or by <= 0.0:
		return false
	var k := String(stat)
	sweat[k] = float(sweat.get(k, 0.0)) + by
	if sweat[k] < first * (int(stats[stat]) + 1):
		return false
	sweat[k] = 0.0
	stats[stat] = int(stats[stat]) + 1
	changed.emit()
	return true

func mood() -> String:
	return "whole" if humanity >= 75.0 else ("holding on" if humanity >= 50.0 else ("slipping" if humanity >= 25.0 else "hollow"))

## A condition from a script: "flag", "!flag", "hum<40", "hum>60", joined by "&".
func allows(cond: String) -> bool:
	for part in cond.split("&", false):
		var c := part.strip_edges()
		if c.begins_with("hum<"):
			if humanity >= c.substr(4).to_float():
				return false
		elif c.begins_with("hum>"):
			if humanity <= c.substr(4).to_float():
				return false
		elif c.begins_with("!"):
			if has(c.substr(1)):
				return false
		elif not has(c):
			return false
	return true

## Effects from a script: "flag", "-flag", "hum+5", "money-20", separated by commas.
func apply(effects: String) -> void:
	for part in effects.split(",", false):
		var e := part.strip_edges()
		if e.begins_with("hum"):
			feel(e.substr(3).to_float())
		elif e.begins_with("love"):
			love_gain += e.substr(4).to_float()
		elif e.begins_with("money"):
			pay(int(e.substr(5).to_float()))
		elif e.begins_with("-"):
			set_flag(e.substr(1), false)
		elif e != "":
			set_flag(e)

func to_dict() -> Dictionary:
	var st := {}
	for k: StringName in stats:
		st[String(k)] = stats[k]
	return {"version": VERSION, "money": money, "humanity": humanity, "flags": flags.keys(), "stats": st, "jobs": jobs.duplicate(),
		"done": done.keys(), "mission": mission, "step": step, "day": day, "hour": hour, "voices": voices, "sweat": sweat.duplicate(), "country": country.duplicate(true), "life": life.duplicate(true)}

func from_dict(d: Dictionary) -> bool:
	var v := int(d.get("version", 0))
	if v < 1 or v > VERSION:
		return false
	money = maxi(0, int(d.get("money", 0)))
	humanity = clampf(float(d.get("humanity", 60.0)), 0.0, 100.0)
	flags = {}
	for f: Variant in d.get("flags", []):
		flags[String(f)] = true
	var st: Dictionary = d.get("stats", {})
	for k: StringName in stats:
		stats[k] = clampi(int(st.get(String(k), 0)), 0, STAT_MAX)
	jobs = {}
	var j: Dictionary = d.get("jobs", {})
	for k: Variant in j:
		jobs[String(k)] = maxi(0, int(j[k]))
	done = {}
	for m: Variant in d.get("done", []):
		done[String(m)] = true
	sweat = {}
	var sw: Dictionary = d.get("sweat", {})
	for k: Variant in sw:
		sweat[String(k)] = maxf(0.0, float(sw[k]))
	var land: Variant = d.get("country", {})
	country = (land as Dictionary).duplicate(true) if land is Dictionary else {}
	var own: Variant = d.get("life", {})
	life = (own as Dictionary).duplicate(true) if own is Dictionary else {}
	mission = String(d.get("mission", ""))
	step = maxi(0, int(d.get("step", 0)))
	day = maxi(1, int(d.get("day", 1)))
	hour = clampf(float(d.get("hour", 9.0)), 0.0, 23.99)
	voices = bool(d.get("voices", true))
	changed.emit()
	return true

func write(path: String) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func read(path: String) -> bool:
	for p: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary and from_dict(json.data):
			return true
	return false
