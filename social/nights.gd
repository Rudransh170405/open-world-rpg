class_name Nights
extends RefCounted
## The nights together, once they are a couple: an evening that ends at her door, and the morning
## after. What happens behind the door is theirs. EVENING / MORNING: id -> list of
## [her line, [[his line, affection, her answer], ...]].

const EVENING := {
	&"rosa": [["You're looking at me as if I were on the menu.", [["You're the only thing on it.", 3, "Then close the shutters, tesoro. ...Slowly. I like how you do everything too carefully."], ["I'm looking at you as if I were home.", 4, "Don't. I had a clever answer ready, and now it's gone."]]],
		["All day I've had your hands on my mind. ALL day. I put salt in the tiramisu.", [["I'll apologise to the tiramisu.", 3, "Apologise to me. Upstairs. At length."], ["Was it any good?", 3, "It was terrible, and nobody dared to say so. Come here, before I say something sensible."]]]],
	&"maya": [["I've got nine hours. Do you know what that is? That's a holiday. That's practically Italy.", [["What does one do in Italy?", 3, "Nothing. For hours. And then nothing again, but closer together."], ["You should sleep.", 4, "I should. I will. Afterwards."]]],
		["You're warm here, just under the collarbone. I noticed it weeks ago, professionally. I've been thinking about it unprofessionally ever since.", [["Is that your diagnosis?", 3, "It's my excuse. Take me home, and mind the third step, it creaks."], ["Notice it again.", 4, "...Oh, that's not fair. Get your coat."]]]],
	&"kira": [["Race you to my door. The loser makes breakfast.", [["And the winner?", 3, "The winner gets to choose which side of the bed. And everything else."], ["I burn eggs.", 3, "Then you'd better run, champ."]]],
		["I'm not good at soft. You know that. I grab things. I break cups. But with you I'd like to be... slow. Show me slow.", [["We've got all night.", 4, "Say that again. No. Don't say anything."], ["I like how you break cups.", 3, "Idiot. Shut the door behind you."]]]],
	&"elena": [["I've put clean sheets on the bed. I'm only mentioning it. As a fact. It isn't a quotation.", [["Facts are underrated.", 3, "Aren't they? Here's another one. My zip sticks."], ["You're blushing.", 3, "Teachers don't blush. We're simply well lit."]]],
		["All day long I use words. I explain, I correct, I repeat it all slowly. I'd like one night in which nobody has to explain anything.", [["(say nothing, and take her hand)", 5, "...Yes. Exactly like that. Full marks."], ["Then stop talking.", 3, "Make me. ...I can't believe I just said that. Come on, quickly, before I footnote it."]]]],
	&"zara": [["You know when the last song's over, and nobody's gone home yet? That minute. I want a whole night of that minute.", [["Then let's not turn on the light.", 4, "Now you're getting it. Shoes off. Heart too."], ["I can't dance.", 3, "Babe, nobody's going to be watching your feet."]]],
		["You've got that look again. Careful. I've been known to answer looks like that.", [["I'm counting on it.", 4, "Then come home with me, and don't you dare be a gentleman about the stairs."], ["Answer it.", 4, "...Taxi's too slow. Can you fly with two?"]]]],
}

const MORNING := {
	&"rosa": [["Don't move. The oven's on, the street's still asleep, and you've got a pillow crease from here to here. I want to look at it for a minute.", [["Come back to bed.", 4, "The bread can wait. In nine years I've never once said that sentence."], ["Is that coffee?", 3, "That's love, amor. It only looks like coffee."]]],
		["You talk in your sleep. You said 'umbrella'. Six times. Very sternly.", [["And what did you say?", 3, "I said 'yes, dear' and I took the blanket."], ["Did I keep you awake?", 3, "Not with THAT. And stop grinning, I've got customers in ten minutes."]]]],
	&"maya": [["Forty-one beats a minute. I lay on your chest and I counted. Yesterday it was seven. I'd like to publish that, but I'd have to describe the method.", [["Describe it to me.", 4, "I've got twenty minutes until my shift. All right. Fifteen for the method."], ["Did you sleep?", 4, "Six hours. SIX. I feel like a stolen car."]]],
		["I've put my cold feet on you all night, and you haven't complained once. I'm noting that down in your file.", [["There's a file?", 3, "There's a drawer."], ["They're warm now.", 4, "...So they are. When did that happen?"]]]],
	&"kira": [["You won. I let you win. Don't tell anybody that I made eggs.", [["There's a shell in it.", 3, "That's calcium. Eat."], ["You're humming.", 4, "I'm NOT. ...What was I humming?"]]],
		["I woke up at five, like always, to go running. And I looked at you, and I thought: the park'll still be there. That's never happened to me before. I might be ill.", [["Stay ill.", 4, "Ten more minutes. Then we'll run. Then we'll see."], ["I'd have come with you.", 3, "You were snoring like a truck. It was sort of sweet."]]]],
	&"elena": [["There's tea. There's toast. There's a sock on the lamp, and I've decided to leave it there as evidence.", [["Evidence of what?", 4, "That it wasn't something I read."], ["Whose is it?", 3, "I've got no idea. Isn't that wonderful? I always know whose everything is."]]],
		["I've got thirty-one children in an hour, and I'm going to stand in front of them and explain commas, and I'll be thinking of you at every single one.", [["A comma means 'there's more'.", 5, "...That's going up on the blackboard. Without a source."], ["Be strict with them.", 3, "I'll be useless. I'm going to let them draw."]]]],
	&"zara": [["You're still here. Huh. No, it's good, it's just... they usually need to be somewhere. By now.", [["I'm somewhere.", 5, "Don't make me cry before I've got any mascara on, there's no point to it."], ["I couldn't find my shoes.", 3, "I hid them. I hid them at four in the morning. I'm not even sorry."]]],
		["Morning hair, no make-up, yesterday's shirt. YOUR yesterday's shirt. This is the real show. It's got an audience of one.", [["Encore.", 4, "Ha! ...Okay. But breakfast first. I'm starving, I'm not a machine."], ["Best show I've ever seen.", 4, "You're a terrible critic, and I love you."]]]],
}
