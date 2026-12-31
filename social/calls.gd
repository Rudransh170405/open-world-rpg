class_name Calls
extends RefCounted
## What the women say when it is they who ring, wait for him somewhere, come up to his flat, or see
## him in the street with somebody else. An answer is [his line, affection, hers].

const YES := "I'm on my way."
const NO := "Not today. I'm sorry."
const KEY := "The key's under the mat."
const OVER := "Come over to mine."
const OVER_YES := "Give me half an hour. Is there anything to eat?"

const ALL := {
	&"rosa": {
		chat = [["It's me. Nothing's wrong. The oven's cooling down and nobody's talking, so I thought of you.", [["What did you bake?", 2, "Lemon cake. There was one slice left. I say 'was'."], ["I like it when you ring.", 3, "Then I'll do it again. Not tomorrow. Tomorrow I'll pretend I'm busy."]]],
			["A man sent his coffee back today. He said it was too hot. Coffee! What do I say to that?", [["Give him an ice cream.", 3, "Ha! I will. And I'll charge him for the coffee."], ["Breathe out, Rosa.", 2, "I'm breathing. I'm breathing, and he's still an idiot."]]]],
		out = [&"park", "I've shut an hour early. I never do that. Come to the park before I change my mind.", "Good. Hurry up, I've got cake.", "All right. Then I'll open again. Somebody will be pleased."], here = "You came! Here, hold this cake while I complain.",
		visit = ["I've made too much soup, and you live too far away from it. Can I come up to yours?", "Under the mat! Everybody looks under the mat. I'll be there.", "Then I'll freeze it. The soup. Not you. Not yet."], there = "I've looked in your fridge. We're going to have to talk about that.",
		miss = ["Three days. I've counted them. I counted them while I was scrubbing a pan.", [["I'm sorry. I should've rung.", 3, "Yes. You should. ...Are you eating?"], ["I was busy.", -2, "So was I. And I've got a phone as well."]]],
		stood = ["I sat on a bench for an hour with two slices of cake. I ate both. I was that angry.", [["I'll make it up to you.", 2, "With flowers. Real ones, not from the petrol station."], ["Something came up.", -2, "Something always comes up. Good night."]]],
		seen = "Oh, that's nice. That's very nice. Who's SHE?",
		pancake = "Who taught you that? ...Nobody? It shows. Give me another one.", song = "Play that bit again. The bit you got wrong. I liked it.", music = "My mother danced to this in the kitchen. Give me your hand."},
	&"maya": {
		chat = [["I'm on my break. I've got six minutes and a sandwich. Say something that isn't about blood.", [["I saw a pigeon on a tram.", 3, "Did it have a ticket? ...Thank you. That's exactly what I needed."], ["Are you all right?", 3, "Ask me again when I've eaten. But yes. Better now."]]],
			["You didn't turn up in my waiting room today. I was pleased, and a bit disappointed.", [["I'll try to fall over tomorrow.", 2, "Don't you dare. Come and see me in one piece."], ["I'm being careful.", 3, "Say that again, slowly. I'd like to remember how it sounds."]]]],
		out = [&"cafe", "I'm off, I'm awake, and I can smell coffee from here. Come to the café and stop me ordering three.", "Good. I'll try to hold out.", "That's all right. Really. I'll have three, then."], here = "There you are. I've only ordered two. I'm very proud of myself.",
		visit = ["I can't go home yet, I'm still too awake. Can I come and be awake at yours?", "That's a terrible place for a key. I'm on my way.", "No, you're right. I should sleep. Good night, Cole."], there = "Your chair's bad for your back. I've tried it. Come here anyway.",
		miss = ["I've asked two people if they'd seen you. One of them was a porter. He was very kind about it.", [["I should've rung you.", 3, "You should. I worry for a living. Don't make me do it at home as well."], ["I needed some time.", 1, "Then say that. I can do something with that. I can't do anything with silence."]]],
		stood = ["I waited for forty minutes. I told myself that you were hurt. And then I hoped you were, a little.", [["I'm sorry. I was a coward.", 2, "Thank you. That's an ugly sentence, and it helped."], ["I forgot.", -3, "You forgot. Right. I'm going back to work."]]],
		seen = "So that's where you are. No, don't stop. I've seen all I need to.",
		pancake = "Sugar, fat, and no vitamins at all. I love it. Don't tell my patients.", song = "My pulse has gone down. That hardly ever happens. Don't stop.", music = "I've got to be at work at six. One song. ...Two."},
	&"kira": {
		chat = [["I've just done two hundred sit-ups, and there's nobody here to show off to. So I'm ringing you.", [["I'm impressed.", 2, "You should be. I counted twice."], ["I did two hundred and one.", 3, "Liar! I'm going to make you prove that."]]],
			["A kid asked me today if girls can hit hard. I let him hold the pad.", [["Is he still alive?", 2, "He's sitting down. He's very quiet now."], ["What did he say?", 3, "He asked if he can come back tomorrow. I nearly cried. Tell nobody."]]]],
		out = [&"park", "The park. Now. Bring your shoes and leave your excuses.", "Ha! Run, then.", "Weak. I'll run your lap as well."], here = "You're late. No, I'm joking. You're early, and I'm nervous. Don't laugh.",
		visit = ["My neighbour's learning the trumpet. I'm coming over to yours before I do something to it.", "Under the mat? Really? Fine. I'm running.", "Fine. Then the trumpet dies."], there = "I didn't even need the key. You should lock your door. I could've been anybody.",
		miss = ["Did somebody hit you on the head? Because that's the only good reason I can think of.", [["No. I've been stupid.", 3, "All right. That I can work with."], ["I've been busy.", -2, "Everybody's busy. I'm busy. I still ring."]]],
		stood = ["I stood in that park like a lamp post. A dog believed it.", [["I'm sorry, Kira.", 2, "...The thing with the dog is funny. I know it's funny. I'm still angry."], ["I couldn't make it.", -1, "Then ring me. It's one button."]]],
		seen = "Hey! Is that your sister? It had better be your sister!",
		pancake = "I'm not supposed to eat this. Give it here.", song = "You're terrible. Keep going.", music = "Come on, feet. Show me you can move when nobody's hitting you."},
	&"elena": {
		chat = [["One of my pupils wrote that the moon is a lamp somebody forgot to turn off. I had to tell somebody. I chose you.", [["Give that child a good mark.", 3, "I already did. Two, actually. It isn't allowed."], ["That's better than my whole day.", 2, "Mine too. And I was paid for mine."]]],
			["I'm marking thirty essays about the summer. Thirty. They all went to the beach.", [["Did anybody write something good?", 2, "One of them. He went to the beach and didn't like it."], ["Where would you go?", 3, "Somewhere without any essays. With you. In that order, until about noon."]]]],
		out = [&"cafe", "I've run out of tea, paper and patience. Would you meet me at the café?", "Wonderful. I'll be the one with ink on her sleeve.", "Of course. Another time. I'll take the essays with me, then."], here = "You're here. I'd already started talking to the sugar bowl.",
		visit = ["I've got a book that I want to read to somebody. Would you mind very much if I came over?", "Under the mat. Like in a novel. A bad one. I'm coming.", "No, no. I'll read it to the cat next door."], there = "I've looked at all your books. You've got four, and two of them are the same one.",
		miss = ["I started a letter to you. Then I corrected it. Then I thought, this is ridiculous, I'll ring.", [["Read me the letter.", 3, "Absolutely not. It says that I miss you. There, that's the letter."], ["I'm sorry, Elena.", 2, "It's all right. It's all right now, I mean. It wasn't yesterday."]]],
		stood = ["I read the menu eleven times. I could recite the soups.", [["I've got no excuse.", 2, "Good. I hear excuses all day, and most of them are about dogs."], ["Did you order without me?", -1, "That isn't the question I was hoping for."]]],
		seen = "Oh. ...I see. No, please, don't explain. I can read.",
		pancake = "It's the shape of Portugal. No, don't cut it! ...All right, cut it.", song = "I don't know the words. I don't think there are any. I like that.", music = "I don't dance. I sway. There's a difference. Watch."},
	&"zara": {
		chat = [["Baby, listen to this. No, wait, the tram's coming. ...There. Did you hear that? That's the chorus.", [["I only heard the tram.", 3, "Then you heard the best bit. I'm keeping it in."], ["Sing it again.", 3, "For you? Always. But not for free. You owe me a coffee."]]],
			["Somebody put a button in my hat today. A button! It's a nice one, though. I'm sewing it on.", [["Where are you sewing it?", 2, "Over my heart. Where else? No, on the sleeve. Where one was missing."], ["I'll bring you real money.", 2, "Bring yourself. And real money."]]]],
		out = [&"park", "I'm singing in the park, and there's a gap in the crowd that's exactly as big as you. Come and stand in it.", "I'll start with the slow ones, so you don't miss anything.", "Then I'll sing round the gap. It'll sound sad. They'll pay more."], here = "That's it. That's the gap. Now you have to clap, that's how it works.",
		visit = ["My heating's off, and my guitar's cold. Can we both come to yours?", "Baby, that's the first place I looked. We're on our way.", "Then we'll sit on the stove. Good night, handsome."], there = "Babe, the sound in this room is lovely. I've been singing to your plant.",
		miss = ["I've written a sad song. It's about a phone. Guess why.", [["Can I hear it?", 2, "No. It's too good. You'd feel awful."], ["I'm sorry. I'm here now.", 3, "Mm. Good. Now I've got to write a second verse, and it's all happy."]]],
		stood = ["I kept your place free. Then a man with a cool box stood in it. He clapped very well, actually.", [["I wish I'd been there.", 2, "So do I, baby. Next time I'll write your name on the ground."], ["I had things to do.", -2, "So did the man with the cool box."]]],
		seen = "Oh, hello! And who's this? No, don't tell me. I'll put it in a song. You won't like it.",
		pancake = "I could marry this pancake. You can come to the wedding.", song = "Slower. It isn't going anywhere. There. That's a song now.", music = "Turn it up. The neighbours can dance too, it's free."},
}

## [who, text] of everything in here, for the recordings.
static func spoken() -> Array:
	var out: Array = []
	for t: String in [YES, NO, KEY, OVER]:
		out.append(["HIM", t])
	for id: StringName in ALL:
		var who := String(id).to_upper()
		var d: Dictionary = ALL[id]
		out.append([who, OVER_YES])
		for t: String in (d.out as Array).slice(1) + d.visit + [d.here, d.there, d.seen, d.pancake, d.song, d.music]:
			out.append([who, t])
		for b: Array in d.chat + [d.miss, d.stood]:
			out.append([who, b[0]])
			for a: Array in b[1]:
				out.append(["HIM", a[0]])
				out.append([who, a[2]])
	return out
