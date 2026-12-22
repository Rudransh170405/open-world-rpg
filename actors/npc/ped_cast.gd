class_name PedCast
extends RefCounted
## Everyone who can live in the city: 45 people (Microsoft Rocketbox avatars) of different ages,
## builds and jobs, each with a role that decides where they turn up. All are adults.

const ROOT := "res://assets/characters/peds/"
## role -> ids. "street" is anyone strolling about; the rest work somewhere (venues) and also walk
## the streets now and then.
const ROLES := {
	&"street": ["female_adult_01", "female_adult_02", "female_adult_03", "female_adult_05", "female_adult_07",
		"female_adult_08", "female_adult_09", "female_adult_12", "female_adult_14", "female_adult_17", "female_party_02",
		"male_adult_01", "male_adult_02", "male_adult_03", "male_adult_04", "male_adult_05", "male_adult_06", "male_adult_10",
		"male_adult_12", "male_adult_13", "male_adult_14", "male_adult_17", "male_adult_18"],
	&"business": ["business_female_01", "business_female_02", "business_male_02", "business_male_04", "business_male_07"],
	&"medical": ["medical_female_01", "medical_female_02", "medical_male_01", "medical_male_02", "medical_male_03"],
	&"builder": ["construction_female_01", "construction_male_04", "construction_male_08"],
	&"police": ["police_male_03", "police_male_07", "security_female_01"],
	&"sport": ["sports_female_02", "sports_male_03", "sports_male_04"],
	&"gardener": ["gardener_male_01"],
	&"chef": ["chef_female_01"],
	&"delivery": ["delivery_male_01"],
}
## Who you meet on the pavement, by weight.
const STREET_MIX := {&"street": 14.0, &"business": 4.0, &"sport": 1.2, &"medical": 0.6, &"builder": 0.6, &"police": 0.8, &"delivery": 0.5, &"chef": 0.2}

static var _models := {}   # kept once loaded, so a familiar face never hitches the game

static func path(id: String) -> String:
	return ROOT + "%s/%s.res" % [id, id]

static var _loading: Array[String] = []

## Starts loading everyone in the background; collect() takes in what has finished.
static func preload_all() -> void:
	for id in everyone():
		if not _models.has(id) and not id in _loading and ResourceLoader.load_threaded_request(path(id)) == OK:
			_loading.append(id)

## Takes in the people whose loading is done (all = waits for the rest too: nothing may be left
## open when the game ends).
static func collect(all := false) -> void:
	for id: String in _loading.duplicate():
		if all or ResourceLoader.load_threaded_get_status(path(id)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_models[id] = ResourceLoader.load_threaded_get(path(id)) as PedModel
			_loading.erase(id)

static func model(id: String) -> PedModel:
	if id in _loading:
		_models[id] = ResourceLoader.load_threaded_get(path(id)) as PedModel
		_loading.erase(id)
	elif not _models.has(id):
		_models[id] = load(path(id)) as PedModel
	return _models[id]

## True when `id` can appear without waiting for the disk.
static func ready_now(id: String) -> bool:
	return _models.has(id)

static func everyone() -> PackedStringArray:
	var out := PackedStringArray()
	for r: StringName in ROLES:
		out.append_array(ROLES[r])
	return out

## People with a story of their own (Lovers): never just someone in the crowd.
static func _crowd(ids: Array) -> Array:
	var special := Lovers.people() + Cast.bodies()
	var out := ids.filter(func(id: String) -> bool: return not id in special)
	if out.is_empty() and not ids.is_empty():   # only story people: somebody else of that sex
		var her := is_female(ids[0])
		out = Array(everyone()).filter(func(id: String) -> bool: return not id in special and is_female(id) == her)
	return out

static func is_female(id: String) -> bool:
	return id.contains("female")

## One of `ids`, the least seen.
static func pick_from(list: Array, taken: Dictionary, rng: RandomNumberGenerator) -> String:
	var ids := _crowd(list)
	var least := 1 << 30
	for id: String in ids:
		least = mini(least, taken.get(id, 0))
	var free := ids.filter(func(id: String) -> bool: return taken.get(id, 0) == least)
	return free[rng.randi() % free.size()]

## Someone for `role` ("" = the street mix), the least used in `taken` (id -> how many are
## about), so the same person is hardly ever seen twice.
static func pick(role: StringName, taken: Dictionary, rng: RandomNumberGenerator) -> String:
	var r := role
	if r == &"" or not ROLES.has(r):
		var keys := STREET_MIX.keys()
		r = keys[rng.rand_weighted(PackedFloat32Array(STREET_MIX.values()))]
	var ids := _crowd(ROLES[r])
	var least := 1 << 30
	for id: String in ids:
		least = mini(least, taken.get(id, 0))
	if role == &"" and least > 0:   # everyone of that role is out already: anyone who isn't
		for id: String in _crowd(Array(everyone())):
			if not taken.has(id) or taken[id] == 0:
				return id
	var free := ids.filter(func(id: String) -> bool: return taken.get(id, 0) == least)
	return free[rng.randi() % free.size()]
