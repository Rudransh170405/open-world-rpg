extends TestCase
## The scripts themselves: no unknown names, places, clips or steps, and long enough.

const BRANCH_GOOD := "suspects emil_free emil_saved nia_friend act2 truth_known jonas_alive jonas_witness saved_school kess_alive mirror_whole shades_in lorne_saved end_together heart_maya love_maya known_hero"
const BRANCH_DARK := "emil_dead act2 truth_known jonas_lost took_truck kess_dead mirror_dead lorne_lost end_king heart_none"

func test_scripts_are_sound() -> bool:
	assert_eq(StoryBook.main().size(), 30, "missions of the main story, the first day too")
	for file: String in ["phone", "strolls", "side", "chats"]:
		for b in StoryBook.check(StoryBook.talk(file)):
			assert_true(false, "%s: %s" % [file, b])
	for b in StoryBook.check(StoryBook.main(), true):
		assert_true(false, b)
	for id: StringName in Careers.ALL:
		assert_eq(StoryBook.jobs(id).size(), 5, "jobs of %s" % id)
		for b in StoryBook.check(StoryBook.jobs(id)):
			assert_true(false, b)
	var ids := {}
	for m: Dictionary in StoryBook.main():
		assert_true(not ids.has(m.id) and m.about != "", "%s is itself" % m.id)
		ids[m.id] = true
	return true

## At least three hours (an estimate from the words, the ways and the enemies), good or bad.
func test_three_hours() -> bool:
	for branch: String in [BRANCH_GOOD, BRANCH_DARK]:
		var who := Profile.new()
		for f in branch.split(" "):
			who.flags[f] = true
		var at := &"flat"
		var sum := 0.0
		for m: Dictionary in StoryBook.main():
			var t := StoryBook.minutes(m, at, who)
			at = t.at
			sum += t.talk + t.travel + t.fight + t.task
		print("    main story, about %d min" % (sum / 60.0))
		assert_true(sum >= 10800.0, "three hours at least, got %d min" % (sum / 60.0))
	return true

func test_everybody_has_words() -> bool:
	for r: Array in StreetTalk.rows():
		assert_true(r[0] == &"any" or r[0] in StreetTalk.TEMPERS or PedCast.ROLES.has(r[0]), "%s is somebody" % r[0])
	for id in Lovers.IDS:
		assert_true(Nights.EVENING[id].size() >= 2 and Nights.MORNING[id].size() >= 2, "%s has her nights" % id)
	return true

## Nobody is sent into a wall: every place is free ground a man can stand on.
func test_places_are_free() -> bool:
	for id: StringName in Places.AT:
		var p := Places.pos(id)
		assert_true(absf(p.x) < 760.0 and absf(p.z) < 760.0 or Places.AT[id][0] == &"land", "%s lies in the city" % id)
		for v in Venues.all() + LandPlaces.all():
			for s: Dictionary in v.buildings + v.shapes:
				if not s.get("solid", true) or (s.centre.y - s.size.y * 0.5) > p.y + 2.0 or (s.centre.y + s.size.y * 0.5) < p.y + 0.35:
					continue
				var d := (p - (s.centre as Vector3)).abs() - (s.size as Vector3) * 0.5
				assert_true(d.x > 0.35 or d.z > 0.35, "%s is inside something at %s" % [id, s.centre])
	return true

func test_everybody_has_a_body() -> bool:
	for id: StringName in Cast.ALL:
		var b := Cast.body(id)
		assert_true(b == "" or ResourceLoader.exists(PedCast.path(b)), "%s: no body %s" % [id, b])
	return true
