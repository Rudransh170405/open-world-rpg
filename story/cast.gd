class_name Cast
extends RefCounted
## Everybody with a part in the story: name on screen, body (PedCast id, "" = the player's own
## body as a Shade), voice (pitch, speed). All adults.

const ALL := {
	&"HIM": {name = "Cole", body = "", pitch = 0.75, rate = 0.95},
	&"BRANDT": {name = "Captain Ilse Brandt", body = "business_female_02", pitch = 0.9, rate = 1.05},
	&"JONAS": {name = "Jonas Reik", body = "police_male_07", pitch = 0.85, rate = 1.0},
	&"WEIR": {name = "Dr Anselm Weir", body = "medical_male_03", pitch = 1.05, rate = 1.1},
	&"RUTH": {name = "Ruth Adler", body = "female_adult_02", pitch = 1.0, rate = 0.85},
	&"HENRIK": {name = "Henrik Adler", body = "male_adult_13", pitch = 0.95, rate = 0.95},
	&"NIA": {name = "Nia Okafor", body = "female_adult_12", pitch = 1.25, rate = 1.15},
	&"LORNE": {name = "Viktor Lorne", body = "business_male_04", pitch = 0.7, rate = 0.9},
	&"KESS": {name = "Kess", body = "business_male_02", pitch = 1.0, rate = 1.05},
	&"BRAM": {name = "Bram Dekker", body = "construction_male_08", pitch = 0.8, rate = 1.0},
	&"OTTO": {name = "Otto Falk", body = "male_adult_03", pitch = 0.8, rate = 0.8},
	&"HEDDA": {name = "Hedda Moss", body = "female_adult_07", pitch = 0.85, rate = 0.85},
	&"LENA": {name = "Lena", body = "female_adult_17", pitch = 1.1, rate = 0.95},
	&"MAYA": {name = "Maya Lindqvist", body = "medical_female_02", pitch = 1.05, rate = 1.05},
	&"ELENA": {name = "Elena Voss", body = "business_female_01", pitch = 1.0, rate = 1.05},
	&"ROSA": {name = "Rosa Marin", body = "female_adult_05", pitch = 1.1, rate = 1.0},
	&"KIRA": {name = "Kira Novak", body = "sports_female_02", pitch = 1.15, rate = 1.1},
	&"ZARA": {name = "Zara Bell", body = "female_party_02", pitch = 1.2, rate = 1.05},
	&"NARRATOR": {name = "", body = "", pitch = 0.8, rate = 0.85},   # Otto Falk, who tells it (m17)
	&"INES": {name = "Ines", body = "female_adult_08", pitch = 1.15, rate = 1.05},
	&"VASSIL": {name = "Vassil", body = "male_adult_12", pitch = 0.8, rate = 1.05},
	&"VIC": {name = "Vic, behind the bar", body = "female_adult_14", pitch = 0.95, rate = 1.05},
	&"MAPMAN": {name = "Man with a map", body = "business_male_02", pitch = 1.0, rate = 1.05},   # Kess (m14b)
	&"SHADE": {name = "Shade", body = "", pitch = 0.4, rate = 0.7},
	&"MIRROR": {name = "?", body = "", pitch = 0.5, rate = 0.8},
	&"GUARD": {name = "Meridian guard", body = "police_male_03", pitch = 0.85, rate = 1.05},
	&"TIBOR": {name = "Tibor, the bookmaker", body = "male_adult_14", pitch = 0.9, rate = 1.15},
	&"NURSE": {name = "Nurse Alma", body = "medical_female_01", pitch = 1.1, rate = 1.1},
	&"PILOT": {name = "Medic Joss", body = "medical_male_02", pitch = 1.0, rate = 1.1},
	&"RACER": {name = "Dax", body = "male_adult_17", pitch = 1.0, rate = 1.2},
	&"SERGEANT": {name = "Sergeant Pohl", body = "security_female_01", pitch = 0.95, rate = 1.0},
	&"CLIENT": {name = "Client", body = "business_male_07", pitch = 0.95, rate = 1.0},
	&"WITNESS": {name = "Witness", body = "female_adult_09", pitch = 1.0, rate = 1.0},
	&"MILO": {name = "Milo", body = "construction_male_04", pitch = 1.1, rate = 1.0},
	&"EMIL": {name = "Emil Adler", body = "male_adult_10", pitch = 1.0, rate = 0.95},
	&"MOURNER": {name = "Man with a hat", body = "male_adult_05", pitch = 0.9, rate = 0.9},
	&"FOE": {name = "Opponent", body = "sports_male_04", pitch = 0.8, rate = 1.0},
}

static func has(id: StringName) -> bool:
	return ALL.has(id)

static func shown(id: StringName) -> String:
	return ALL[id].name if ALL.has(id) else String(id)

static func body(id: StringName) -> String:
	return ALL[id].body

## Bodies that belong to one person only: not to be met twice in the crowd.
static func bodies() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in [&"BRANDT", &"JONAS", &"WEIR", &"RUTH", &"HENRIK", &"NIA", &"LORNE", &"OTTO", &"HEDDA", &"LENA", &"INES", &"VASSIL"]:
		out.append(ALL[id].body)
	return out
