class_name OwnLife
extends Node
## Cole's own life in the city: what he wears and what hangs in the wardrobe, what he has brought
## home and what he can do with it there. Kept in Profile.life.

const PLANT_DAY := 0.2            ## what a day's water does for it
const GROWS_BACK := 6             ## days until a haircut has grown out
const SAID := {
	&"pancake": "He made pancakes. The first one always goes wrong, he told me. He'd given the first one to the pigeons.",
	&"guitar": "Four chords. You'd be surprised how far you get in life with four chords.",
	&"record": "The people downstairs knocked on the ceiling. Then he heard them put on the same record.",
	&"paint": "He'd got it on his elbows, on his ear, and on the ceiling. But the room looked like somebody lived there.",
	&"spray": "Not a professional job. You could see where he'd sneezed. But it was his colour, and his car.",
	&"plant": "It had a new leaf. Only a small one. He rang nobody about it, but he thought about ringing somebody.",
}

var story: Story
var things: FlatThings
var garage: Garage
var phone: Ringing
var _day := -1
var _playing := ""               ## the record that is on

static func spoken() -> Array:
	return SAID.values()

func _ready() -> void:
	if story.flat != null:
		things = FlatThings.new()
		things.name = "Things"
		story.flat.add_child(things)
	garage = Garage.new()
	garage.name = "Garage"
	garage.story = story
	garage.life = self
	garage.brings_home = story.auto
	add_child(garage)
	phone = Ringing.new()
	phone.name = "Ringing"
	phone.story = story
	phone.life = self
	phone.auto = story.auto
	add_child(phone)
	story.profile.changed.connect(_look_again)
	_look_again()

func book() -> Dictionary:
	return story.profile.life

func _part(k: String) -> Dictionary:
	if not book().get(k) is Dictionary:
		book()[k] = {}
	return book()[k]

var _shown := ""

## After a load, a new game, a purchase: he and his flat as the book says.
func _look_again() -> void:
	var now := JSON.stringify([book().get("wear"), book().get("things"), book().get("walls"), book().get("plant"), story.profile.country.get("album", {}).size()])
	if now == _shown:
		return
	_shown = now
	Look.put_on(story.player, _part("wear"))
	if things != null:
		things.show_all(_part("things"), story.profile.country.get("album", {}).size() >= Outdoors.ALBUM.size())
		things.plant_size(plant())
		if story.pastimes == null or not story.pastimes.activity is Painting:
			things.paint_walls(wall())

func _process(_delta: float) -> void:
	var d: int = story.profile.day
	if d != _day:
		_day = d
		if book().has("cut_day") and d - int(book().cut_day) >= GROWS_BACK:
			_part("wear").erase("cut")
			book().erase("cut_day")
			_look_again()
	if _playing != "" and not Flat.inside(story.player.global_position):
		play("")

# --- clothes --------------------------------------------------------------------------------------

func worn(slot: StringName) -> StringName:
	return Look.worn(_part("wear"), slot)

## What there is to choose from for `slot`: his own, and what he has bought.
func closet(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in Look.ALL[slot]:
		if id == &"own" or _part("closet").has("%s:%s" % [slot, id]):
			out.append(id)
	return out

func wear(slot: StringName, id: StringName) -> void:
	if not Look.has(slot, id):
		return
	if slot != &"hair" and slot != &"cut":
		_part("closet")["%s:%s" % [slot, id]] = true
	if slot == &"cut":
		book()["cut_day"] = story.profile.day
	_part("wear")[String(slot)] = String(id)
	_look_again()

## Is there any point in buying `t` (a line of a menu)?
func wants(t: Dictionary) -> bool:
	var what: String = t.fx.get_slice(",", 0)
	match t.how:
		&"own":
			return not has(StringName(what)) and (what != "dance" or has(&"player"))
		&"wear":
			var slot := StringName(what.get_slice(":", 0))
			var id := StringName(what.get_slice(":", 1))
			return worn(slot) != id if slot in [&"hair", &"cut"] else not _part("closet").has(what)
	return true

# --- what is in the flat --------------------------------------------------------------------------

func has(id: StringName) -> bool:
	return _part("things").has(String(id))

func gets(id: StringName) -> void:
	_part("things")[String(id)] = true
	_look_again()
	story.save()

func loses(id: StringName) -> void:
	_part("things").erase(String(id))
	_look_again()

func wall() -> StringName:
	return StringName(book().get("walls", "own"))

func painted(id: StringName) -> void:
	book()["walls"] = String(id)
	loses(StringName("paint_" + id))
	story.save()

func plant() -> float:
	return clampf(float(_part("plant").get("size", 0.15)), 0.05, 1.0)

func thirsty() -> bool:
	return int(_part("plant").get("day", -9)) != story.profile.day

func watered() -> void:
	_part("plant")["day"] = story.profile.day
	_part("plant")["size"] = minf(1.0, plant() + PLANT_DAY)
	_look_again()

func record() -> String:
	return _playing

func records() -> Array[String]:
	var out: Array[String] = ["slow"]
	if has(&"dance"):
		out.append("club")
	return out

## Puts that record on ("" = lifts the needle).
func play(which: String) -> void:
	if story.music != null and (which != "" or story.music.special == _playing):
		story.music.special = which
	_playing = which
	if things != null:
		things.turning = which != ""

## For Pastimes: what he can do at home with what he has.
func at_home() -> Array:
	var o := Flat.ORIGIN
	var out: Array = [
		{pos = o + Vector3(0.9, 0, -2.4), yaw = 0.0, turn = PI, text = "change clothes", do = &"dress", near = 1.0},
		{pos = o + Vector3(3.36, 0, -0.35), yaw = -PI * 0.5, text = "make pancakes", do = &"cook", near = 1.1},
	]
	if thirsty():
		out.append({pos = o + Vector3(2.75, 0, 2.6), yaw = PI, text = "water the plant", do = &"water", near = 1.0})
	if has(&"armchair"):
		out.append({pos = o + Vector3(-2.75, 0, 2.3), seat = o + Vector3(-3.42, 0, 2.3), yaw = -PI * 0.5, text = "sit in the armchair", do = &"sit", clips = Venues.SIT, near = 1.2, calm = 1.0})
	if has(&"player"):
		out.append({pos = o + Vector3(-3.42, 0, 0.55), yaw = PI * 0.5, text = "put on a record" if _playing == "" else "change the record", do = &"record", near = 1.1})
	if has(&"guitar"):
		var soft := has(&"armchair")
		var e := {text = "play the guitar", do = &"guitar", clips = ["sit_chair_idle_neutral_01"], stat = &"spirit", near = 1.1, yaw = -PI * 0.5}
		e.seat = o + (Vector3(-3.42, 0, 2.3) if soft else Vector3(-0.75, 0, 0.75))
		e.pos = o + (Vector3(-2.3, 0, 2.75) if soft else Vector3(-1.6, 0, 1.9))
		out.append(e)
	for c: StringName in FlatThings.PAINTS:
		if has(StringName("paint_" + c)):
			out.append({pos = o + Vector3(3.55, 0, 2.45), yaw = -PI * 0.5, text = "paint the walls %s" % FlatThings.PAINTS[c][0], do = &"paint", color = c, near = 1.1})
			break
	return out

## Where he can spend his money, for the I menu: the nearest one goes on the map.
const SHOPS := [["shirts and shorts", "TAILOR"], ["shoes", "SHOES"], ["a haircut", "BARBER"], ["things for the flat", "SECOND HAND"], ["a guitar", "GUITARS"], ["records", "RECORDS & TAPES"], ["paint for the walls", "HARDWARE"]]

func shops() -> Array:
	var here := story.player.global_position
	var out: Array = []
	for s: Array in SHOPS:
		var best := Vector3.INF
		for e in PastimePlaces.all():
			if e.get("menu", "") == s[1] and e.pos.distance_to(here) < best.distance_to(here):
				best = e.pos
		if best != Vector3.INF:
			out.append(_mark(s[0], best))
	return [_mark("a car", Garage.nearest(here))] + out.slice(0, 3) + [{text = "(more)", when = "", fx = "", lines = [{kind = &"choice", options = out.slice(3) + [{text = "(no, nothing)", when = "", fx = "", lines = []}]}]}]

func _mark(what: String, at: Vector3) -> Dictionary:
	return {text = "(%s)" % what, when = "", fx = "", lines = [], act = func() -> void:
		story.hud.waypoint = at
		story.romance.ui.note("It's on the map")}

# --- company --------------------------------------------------------------------------------------

## Pancakes for two (`good` sides golden), a song, a record: whoever is there likes it.
func cooked_for(good: int) -> void:
	phone.likes(&"pancake", 2.0 + good * 2.0)

func pleased(by: StringName) -> void:
	phone.likes(by)
