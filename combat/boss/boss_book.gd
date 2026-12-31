class_name BossBook
extends RefCounted
## Who the bosses are: what they are called, what they say, which moves they have in each of their
## stages and how the place changes. BossFighter fights by this book, BossArena builds by it.
##   below   the stage begins under this part of his strength
##   moves   move -> how often (BossFighter._do_*), gap = s between two of them
##   says    what he says as it begins;  arena = what the place does (BossArena._do_*)
##   string  blows in one go when he fights hand to hand ([0, 0] = he doesn't)

const ALL := {
	&"kess": {
		title = "KESS", about = "The man with the map", voice = &"KESS", size = 1.0, glow = Color(1.0, 0.55, 0.15),
		poise = 125.0, power = 1.0, arena = &"yard",
		opening = "I've thought about this fight since Tuesday. I hoped that I was wrong.",
		stages = [
			{below = 1.0, moves = {rush = 3, charges = 3, stance = 2}, gap = [2.6, 3.8], string = [2, 4]},
			{below = 0.62, moves = {rush = 3, charges = 4, stance = 3, smoke = 2}, gap = [1.9, 3.0], string = [2, 4],
				says = "You're faster than I planned. All right. Then the second plan.", arena = &"flares"},
			{below = 0.3, moves = {rush = 4, charges = 3, smoke = 3, star = 2}, gap = [1.4, 2.4], string = [3, 5],
				says = "She's nine! She still can't tie her own shoes!", arena = &"closer"}],
		taunts = ["You always start with the left foot.", "I wouldn't stand there. Really, I wouldn't.", "I've measured this yard twice."],
		broken = "Not yet. Please. Not yet.", won = "Stay down, Mr Cole. I'm so sorry."},
	&"mirror": {
		title = "COLE", about = "The half that stayed behind", voice = &"MIRROR", size = 1.0, glow = Color(0.45, 0.7, 1.0),
		poise = 140.0, power = 1.0, arena = &"fountain", copies = true,
		opening = "You took our body. You could at least learn how to use it.",
		stages = [
			{below = 1.0, moves = {rush = 3, step = 3, bolts = 2}, gap = [2.4, 3.6], string = [2, 4]},
			{below = 0.68, moves = {step = 2, bolts = 3, beam = 3, slam = 2, burst = 2}, gap = [1.9, 2.9], string = [2, 4],
				says = "You like your fire? I remember what it cost us. Here. Have it back.", arena = &"memories"},
			{below = 0.34, moves = {clones = 4, step = 2, bolts = 2, beam = 2, slam = 3, rifts = 2}, gap = [1.5, 2.4], string = [3, 5],
				says = "Look at me! Which one of us is crying?", arena = &"across"}],
		taunts = ["That was Mum's kitchen you just burnt.", "You didn't even feel that, did you?", "I know what you'll do next. I'd do it too."],
		broken = "It hurts. You see? One of us can still tell.", won = "Rest now. I'll water the plant."},
	&"echo": {
		title = "EVERYTHING HE LOST", about = "It has his face", voice = &"MIRROR", size = 1.0, glow = Color(0.75, 0.35, 1.0),
		poise = 160.0, power = 1.1, arena = &"other", copies = true,
		opening = "You left so much of yourself lying about. Somebody had to pick it up.",
		stages = [
			{below = 1.0, moves = {step = 3, bolts = 3, rush = 3, burst = 2}, gap = [2.2, 3.3], string = [2, 4]},
			{below = 0.68, moves = {steal = 3, beam = 3, rifts = 3, slam = 2, step = 2}, gap = [1.7, 2.7], string = [2, 5],
				says = "The way home. The smell of the kitchen. The words of that song. I've got them all here. Come and take them.", arena = &"fall_away"},
			{below = 0.34, moves = {clones = 3, waves = 3, steal = 2, beam = 2, rifts = 2, bolts = 2}, gap = [1.3, 2.2], string = [3, 5],
				says = "And when there's nothing left of you, who's going to hold that door?", arena = &"closer"}],
		taunts = ["What was our street called? You don't know, do you?", "I kept the good years. You kept the hands.", "She called you, that morning. You didn't pick up."],
		broken = "Give it back. That one was mine.", won = "Now there's only me. And I remember everything."},
	&"lorne": {
		title = "VIKTOR LORNE", about = "He built it all for her", voice = &"LORNE", size = 1.35, glow = Color(1.0, 0.18, 0.2),
		poise = 180.0, power = 1.1, arena = &"towers",
		opening = "Margarethe? There's somebody here. He wants to shut the door.",
		stages = [
			{below = 1.0, moves = {slam = 3, burst = 2, rush = 2, grasp = 2}, gap = [2.4, 3.5], string = [2, 3]},
			{below = 0.7, moves = {topple = 5, slam = 2, grasp = 2, waves = 2}, gap = [2.0, 3.0], string = [2, 3],
				says = "I built this city! Every tower! Get out of my way!", arena = &"rise"},
			{below = 0.34, moves = {topple = 4, steal = 3, star = 2, slam = 2, waves = 2, beam = 2}, gap = [1.5, 2.4], string = [2, 4],
				says = "What was her name? You've taken it! Give me back her name!", arena = &"rise"}],
		taunts = ["Forty-one floors. She loved the light up there.", "I've buried better men under a car park.", "You can't argue with a building."],
		broken = "No. No, I had it a moment ago.", won = "Another one. What was this one called?"},
	&"oldest": {
		title = "THE OLDEST SHADE", about = "Nobody is left who knows its name", voice = &"SHADE", size = 2.3, glow = Color(0.8, 0.3, 1.0),
		poise = 210.0, power = 1.2, arena = &"other",
		opening = "Small. Warm. You still have a name. Give.",
		stages = [
			{below = 1.0, moves = {stomp = 3, swipe = 4, fist = 3}, gap = [2.0, 3.0], string = [0, 0]},
			{below = 0.68, moves = {stomp = 2, swipe = 3, fist = 3, rain = 3, steal = 2, grasp = 2}, gap = [1.6, 2.5], string = [0, 0],
				says = "I had a mother. I had a street. Which street?", arena = &"fall_away"},
			{below = 0.34, moves = {stomp = 3, swipe = 3, fist = 3, rain = 3, waves = 3, beam = 2}, gap = [1.2, 2.0], string = [0, 0],
				says = "Names. So many names. And none of them is mine.", arena = &"closer"}],
		taunts = ["Cold.", "Give it to me.", "Stay. Everybody stays."],
		broken = "Somebody called me in for supper. Who was it?", won = "Now you are nobody, too."},
	&"free": {
		title = "THE ONE WHO WON'T KNEEL", about = "It remembers being free", voice = &"SHADE", size = 1.5, glow = Color(1.0, 0.75, 0.25),
		poise = 195.0, power = 1.12, arena = &"other",
		opening = "You? A king? You're a man who talks to a plant.",
		stages = [
			{below = 1.0, moves = {rush = 3, slam = 3, stance = 2, step = 2}, gap = [2.0, 3.0], string = [2, 4]},
			{below = 0.68, moves = {rush = 3, star = 3, stance = 2, grasp = 2, waves = 2}, gap = [1.6, 2.5], string = [2, 5],
				says = "We had names before you opened that door.", arena = &"fall_away"},
			{below = 0.34, moves = {rush = 3, rain = 3, slam = 3, star = 2, waves = 3, beam = 2}, gap = [1.2, 2.0], string = [3, 5],
				says = "Kneel or stand, it's cold either way. I'll stand.", arena = &"closer"}],
		taunts = ["Is that all a king can do?", "I was a postman. I knew every door in this city.", "Take the crown off. It doesn't suit you."],
		broken = "I'm still not kneeling. I fell.", won = "Long live nobody."},
	&"nest": {
		title = "THE NEST", about = "Three cracks and one hunger", voice = &"SHADE", size = 1.7, glow = Color(0.5, 1.0, 0.45),
		poise = 140.0, power = 0.95, arena = &"grove",
		opening = "Mine. Three doors. All mine.",
		stages = [
			{below = 1.0, moves = {rifts = 3, swipe = 3, slam = 2}, gap = [2.4, 3.6], string = [1, 3]},
			{below = 0.5, moves = {rifts = 3, swipe = 3, slam = 2, call = 2, rain = 2}, gap = [1.7, 2.7], string = [2, 3],
				says = "Children! Come out! There's somebody here to eat!", arena = &"closer"}],
		taunts = ["Warm. So warm.", "Closer."],
		broken = "My doors. Who shut my doors?", won = "Sleep in the roots."},
	&"baker": {
		title = "THE FIRST ONE", about = "Forty years in the dark", voice = &"SHADE", size = 1.25, glow = Color(1.0, 0.5, 0.12),
		poise = 170.0, power = 1.05, arena = &"oven",
		opening = "The oven. Did I leave the oven on? I have to go back!",
		stages = [
			{below = 1.0, moves = {star = 3, rush = 2, burst = 2}, gap = [2.4, 3.6], string = [2, 3]},
			{below = 0.66, moves = {star = 3, bolts = 3, slam = 2, burst = 2}, gap = [1.8, 2.8], string = [2, 4],
				says = "It was so warm there. Why is it so cold in here?", arena = &"embers"},
			{below = 0.33, moves = {star = 3, bolts = 3, waves = 3, slam = 2, stance = 2}, gap = [1.4, 2.3], string = [3, 4],
				says = "Four o'clock! I get up at four! They're waiting for their bread!", arena = &"closer"}],
		taunts = ["Don't touch the tray. It's hot.", "Six hundred rolls by seven."],
		broken = "There was always flour on my hands. Always.", won = "You'll burn if you lie there."},
}

## The style named in a story step (> boss NAME 420 kess at tower), or &"".
static func of(args: Array) -> StringName:
	for a: Variant in args:
		if ALL.has(StringName(a)):
			return StringName(a)
	return &""

## Every line they say: [voice, words].
static func spoken() -> Array:
	var out := []
	for id: StringName in ALL:
		var b: Dictionary = ALL[id]
		var words: Array = [b.opening, b.broken, b.won] + b.taunts
		for s: Dictionary in b.stages:
			if s.has("says"):
				words.append(s.says)
		for w: String in words:
			out.append([b.voice, w])
	return out
