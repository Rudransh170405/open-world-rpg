class_name Careers
extends RefCounted
## What Cole can make of himself besides the story: seven careers, each with a place to start at,
## jobs in data/jobs/ID.story played in order, and a rank for every one done. The last job can be
## done again and again.

const ALL := {
	&"boxer": {name = "Prizefighter", place = &"gym", about = "Fists only. Tibor takes the bets.", ranks = ["nobody", "contender", "headliner", "champion", "legend"]},
	&"healer": {name = "Hands of the hospital", place = &"ambulance", about = "What breaks bones can also set them.", ranks = ["volunteer", "helper", "healer", "miracle worker", "saint of ward six"]},
	&"courier": {name = "Sky courier", place = &"night_cafe", about = "Parcels by air. No questions, no traffic.", ranks = ["walker", "runner", "flyer", "express", "faster than rumour"]},
	&"showman": {name = "Street magician", place = &"stage", about = "Real magic, and a hat for the coins.", ranks = ["curiosity", "act", "attraction", "star", "the Great Cole"]},
	&"hunter": {name = "Crack hunter", place = &"east_station", about = "Paid by the crack, sewn shut.", ranks = ["amateur", "tracker", "hunter", "veteran", "the needle"]},
	&"builder": {name = "One-man crane", place = &"site", about = "Telekinesis with a hard hat.", ranks = ["day labour", "rigger", "crane", "foreman", "master builder"]},
	&"detective": {name = "Private detective", place = &"records", about = "People lose things. Mostly each other.", ranks = ["snoop", "finder", "detective", "private eye", "the one who finds out"]},
}

static func rank_name(id: StringName, rank: int) -> String:
	var r: Array = ALL[id].ranks
	return r[mini(rank, r.size() - 1)]

static func next_job(id: StringName, rank: int) -> Dictionary:
	var jobs := StoryBook.jobs(id)
	return jobs[mini(rank, jobs.size() - 1)]
