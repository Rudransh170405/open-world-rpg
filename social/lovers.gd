class_name Lovers
extends RefCounted
## The women he can fall in love with, all grown-ups with a job, a past and a mind of their own.
##
## A story scene is {title, where, beats, end}. `where`: "" (right where they are), "cafe" or
## "park" (a date: they walk there together), "fight" (Shades attack while they are out walking;
## the scene comes after). A beat is [her line, options]; an option is [his line, affection,
## her answer, what she remembers]. Her line may be a Dictionary: {remembered: line, "": otherwise}.
## `end`: "", "hug" or "kiss".

const IDS: Array[StringName] = [&"rosa", &"maya", &"kira", &"elena", &"zara"]

const ALL := {
&"rosa": {
	name = "Rosa Marin", age = 31, person = "female_adult_05", about = "owns Café Rosa",
	venue = &"cafe", spot = Vector3(4.6, 0, 3.4), face = 0.0, clips = ["idle_neutral_01", "idle_touch_hair_01", "idle_look_around_01", "gestic_talk_relaxed_01"],
	hello = ["You again. Careful, I might start charging you for the view.", "If you're going to walk past that slowly, you may as well come in.", "I saved you the good table. Don't tell the others."],
	flirt = [["You make it hard to order anything but you.", "Ha! That line is older than my espresso machine. ...Say it again."], ["Is it the coffee that keeps me awake, or you?", "Drink the coffee, then we'll run the experiment properly."], ["You have flour on your cheek.", "Then do something about it, hero. I have both hands full."]],
	banter = {fight = ["Behind you, amor!", "Not on my street!"], won = ["Remind me never to send your order back.", "My grandmother hit harder. But you looked good."], idle = ["Smell that? Someone two streets over is burning onions.", "When we're old, we sit on a bench and judge people. Deal?"]},
	small = [
		["The oven died this morning. I baked forty croissants in a pizza oven. Taste.", [["They're a little burnt. I'd still eat all forty.", 3, "Honest and hungry. My two favourite things in a man."], ["Perfect.", 1, "Liar. But a kind one."]]],
		["A man asked for a coffee 'without the attitude' today.", [["What did you give him?", 3, "Water. And extra attitude."], ["He came to the wrong café.", 3, "That is exactly what I told him!"]]],
		["Do you ever just sit still? You always look like you're about to jump off something.", [["I'm sitting still now.", 4, "So you are. I'll take that as a compliment."], ["Somebody has to do the jumping.", 1, "Somebody. It doesn't always have to be you."]]],
	],
	scenes = [
		{title = "The regular", where = "", end = "", beats = [
			["So you're the one who flies over my terrace and blows the napkins away. I'm Rosa. You owe me about two hundred napkins.", [["I'll pay it off. One coffee at a time.", 4, "At my prices that takes you to spring. Good."], ["Sorry. I'll fly higher.", 3, "Don't you dare. The customers love it. I complain because it's my job."], ["You should thank me for the show.", 0, "Mm. Handsome and modest. One out of two."]]],
			["Everyone in here wants something from the man who fights monsters. A picture, a favour. What do you want?", [["A quiet corner and nobody asking me that.", 5, "Then the table by the wall is yours. Nobody bothers that table. They're afraid of me.", "quiet"], ["Honestly? To know who's behind the counter.", 5, "...Well. Most people don't look past the cake.", "curious"], ["Whatever you're offering.", 1, "Coffee, tesoro. I'm offering coffee."]]],
		]},
		{title = "Her mother's name", where = "", end = "", beats = [
			[{"quiet": "Your corner's free. I put a little sign on it: 'broken chair'. The chair is fine.", "": "Sit with me a minute. I never sit. Write down the date."}, [["What's wrong?", 4, "See, that's annoying. Nobody ever notices."], ["You sit, I'll carry the plates.", 5, "You'd drop everything. ...Stay anyway."]]],
			["Rosa was my mother. The café is hers, the name is hers. I came for one summer to help her when she got ill. That was nine years ago.", [["What did you leave behind?", 5, "A place at a cooking school in Lyon. I kept the letter. Isn't that silly?", "lyon"], ["She'd be proud of it.", 4, "She'd say the floor is sticky. And then, yes. She'd be proud."], ["You could sell it.", 0, "People keep telling me that as if it were a coat."]]],
			["I don't tell customers these things. So I suppose you're not one any more.", [["What am I, then?", 4, "Trouble. Finish your coffee."], ["Good. I was a terrible customer.", 4, "The worst. You never order cake."]]],
		]},
		{title = "A table for two", where = "cafe", end = "kiss", beats = [
			["This is ridiculous. I'm being taken to my own café. If the service is bad, I'm writing a review.", [["I hear the owner is terrifying.", 4, "And beautiful. You forgot beautiful."], ["You sit. Tonight somebody brings you the coffee.", 5, "Nobody has done that since... Don't be nice to me, I'll cry on the good tablecloth.", "served"]]],
			[{"lyon": "You remembered Lyon. I saw it in your face when you looked at the menu. Go on, ask.", "": "There was a school in Lyon once. I was going to be somebody. Ask me if I regret it."}, [["Do you regret it?", 5, "On Mondays. Then somebody proposes at table four, and I made the cake, and I don't."], ["It's not too late to go.", 4, "No. But now I'd have a reason to come back. That changes the maths."]]],
			["I'm thirty-one, I smell of coffee and I go to bed at nine. You could have anybody in this city.", [["I don't want anybody. I want to be here at closing time.", 6, "Then you'd better help me put the chairs up. ...Later. Come here first.", "closing"], ["I like the smell of coffee.", 5, "That's it. That's the whole reason? God help me, it's enough."]]],
		]},
		{title = "Broken glass", where = "fight", end = "hug", beats = [
			["Look at my hands. They're shaking. I threw a sugar bowl at that thing. A sugar bowl!", [["It was a very good throw.", 5, "It was, wasn't it? Straight between the eyes. If it had eyes."], ["You should have run.", 2, "From my own street? Never. ...But don't let go of me yet."]]],
			["I watch the news every night until I see you walk away from it. I pretend I'm cleaning the counter. It's the cleanest counter in the city.", [["I'll call you after. Every time.", 6, "Every time. Even if it's four in the morning. Especially then.", "call"], ["I can't promise I'll always walk away.", 5, "I know. Thank you for not lying. Promise me you'll try, then.", "try"]]],
		]},
		{title = "The key", where = "", end = "kiss", beats = [
			[{"call": "You called. Every time, like you said. My neighbour thinks I have a very boring lover who only says 'I'm fine'.", "try": "You tried. Every time. I can tell, you come home bruised and stubborn.", "": "You keep coming back. I've stopped being surprised, and that frightens me a little."}, [["I like where I come back to.", 5, "Say that slower. I want to keep it."], ["You left the light on.", 5, "I always leave the light on. I started before I admitted why."]]],
			["Here. It's a key. Back door, sticks in winter, push with your hip. It isn't a metaphor. ...It's a bit of a metaphor.", [["I love you, Rosa.", 8, "Nine years I've been waiting for something to be mine and not hers. I love you too. Now take the key before I get sensible.", "love"], ["I'll learn how to open it. Metaphor included.", 7, "You idiot. You lovely idiot. Come here."]]],
		]},
	],
},
&"maya": {
	name = "Maya Lindqvist", age = 34, person = "medical_female_02", about = "emergency doctor at the City Hospital",
	venue = &"hospital", spot = Vector3(-4, 0, 17), face = 0.0, clips = ["idle_neutral_02", "idle_touch_face_01", "cell_phone_textmessage", "idle_look_around_01"],
	hello = ["Is any of that blood yours? No? Then hello.", "Eleven minutes of break left. You may have four of them.", "Walking and conscious. For you that's a good day."],
	flirt = [["I think I need a doctor.", "You need a hobby. But sit down, I'll have a look anyway."], ["Check my pulse. It does this when you're near.", "Hm. Elevated. Could be love, could be caffeine. I'll have to observe you overnight. ...On second thought, forget I phrased it like that."], ["When does your shift end?", "Never. But I steal twenty minutes for people who make me laugh."]],
	banter = {fight = ["Mind your left side, it's still healing!", "I am a doctor, you absolute... duck!"], won = ["Let me see that cut. Hold still. Stop smiling.", "Do no harm. They didn't count."], idle = ["I counted ceiling tiles for ten years. The sky is better.", "If you hear a pager, no you didn't."]},
	small = [
		["I slept three hours. Ask me something that isn't medical.", [["Favourite sound?", 4, "Rain on the ambulance roof when nobody's inside. ...That got dark. I meant it nicely."], ["Coffee or bed?", 3, "Both, in that order, and I resent the question."]]],
		["A patient told me I have cold hands. Eighty-six, broken hip, still flirting.", [["Do you?", 3, "Apparently. Nobody has volunteered to warm them. That was a hint, I'm out of practice."], ["I have competition, then.", 4, "Fierce competition. He has a pension."]]],
		["Do your powers hurt? You always clench your jaw.", [["Sometimes. Nobody ever asked.", 5, "I'm asking. Next time, tell me before I have to notice."], ["Not at all.", 0, "That's what everybody says just before they faint."]]],
	],
	scenes = [
		{title = "Four minutes", where = "", end = "", beats = [
			["You're the one who keeps sending me patients. Dr Lindqvist. Maya, when I'm off the clock, so in theory.", [["I try to send them in one piece.", 4, "You've got better at it. I noticed. I keep statistics."], ["Then I'm glad they end up with you.", 5, "...People usually open with a joke. All right. Thank you."], ["You're welcome for the business.", -1, "That wasn't thanks. Two of them were nineteen."]]],
			["You have a cracked rib. You're breathing around it. How long?", [["Since Tuesday.", 5, "Since Tuesday, he says. Honest, at least. Come by tomorrow, that's not a suggestion.", "honest"], ["What rib?", 1, "Ah. One of those. I know the type, I see him in the mirror.", "hides"]]],
		]},
		{title = "The list", where = "", end = "", beats = [
			[{"honest": "You came to have the rib checked. Do you know how rare that is? I told a nurse. She didn't believe me.", "": "Still hiding things from your doctor? Sit. I have something of my own today."}, [["You look tired.", 3, "I look like I lost an argument with a night. I did."], ["Tell me.", 5, "I'm better at asking than telling. Bear with me."]]],
			["I keep a list. Everyone I couldn't save, first name only. Today I wrote number forty-one. She was called Ines and she was angry about her shoes.", [["I have a list too.", 6, "I thought you might. Is it long? ...No. Don't answer. Just stand here a moment.", "list"], ["What about the ones you did save?", 4, "I don't write those down. My sister says I should. Two against one now, I suppose.", "saved"], ["You can't think like that.", 0, "I can, though. It's how I stay careful."]]],
			["This was more than four minutes.", [["I wasn't counting.", 5, "I was. That's what surprises me. I didn't want it to stop."], ["Put it on my bill.", 4, "Ha. It'll cost you a dinner. Forget I said that. Or don't."]]],
		]},
		{title = "Off the clock", where = "park", end = "kiss", beats = [
			["No white coat. Well, I'm wearing the coat. I came straight here because I'd have talked myself out of it at home.", [["I'm glad you didn't stop to think.", 5, "I always stop to think. You're bad for my habits."], ["What would you have told yourself?", 5, "That you'll be on my table one day, and I shouldn't know what your laugh sounds like.", "table"]]],
			[{"saved": "I started a second list. The ones who lived. It's embarrassing how much longer it is. That's your fault.", "": "I bought a second notebook. For the ones who lived. I thought you'd like to know."}, [["Can I read it?", 5, "You're in it. Page one. You come in more often than anyone."], ["I'm proud of you.", 5, "Nobody says that to doctors. We get chocolates."]]],
			["I'm not good at this. I give people bad news for a living, and I'm shaking because I want to hold your hand.", [["Then I'll go first.", 6, "Oh. Your hands are warm. Of course they are. ...Don't move, I'm being brave.", "hand"], ["Is it bad news?", 5, "I don't think so. I think it's the other kind. I hardly recognise it."]]],
		]},
		{title = "Triage", where = "fight", end = "hug", beats = [
			["Sit. Shirt. I said shirt, I'm checking the rib, stop grinning. My hands are steady. It's the rest of me that isn't.", [["You were incredible out there.", 5, "I hit something with an oxygen bottle. It's not in any textbook."], ["I should never have brought you.", 2, "Don't you take my choices away and call it care. I came because I wanted to."]]],
			[{"table": "I told you I was afraid of finding you on my table. Tonight I understood that not knowing you wouldn't have made it better. Only emptier.", "": "I've seen exactly how this ends for people like you. I know the numbers. I'm here anyway. Do you understand what I'm telling you?"}, [["That you're braver than me.", 6, "That I love you, you impossible man. The rest is paperwork.", "said"], ["Then I'll beat the numbers.", 5, "Do. I'd like to publish."]]],
		]},
		{title = "Page one", where = "", end = "kiss", beats = [
			["I asked for fewer nights. In eleven years I've never asked for anything. They thought I was ill.", [["What did you tell them?", 5, "That there is somebody I want to have breakfast with. The chief of surgery applauded. It was horrible."], ["Are you sure? You love that place.", 5, "I do. It turns out one can love two things. Nobody mentions that at medical school."]]],
			[{"said": "I said it first, in a street full of broken glass. I'd like to hear it somewhere quiet.", "": "There's something neither of us has said. We're both cowards about exactly one thing."}, [["I love you, Maya.", 8, "Time of... no. No jokes. I love you too. There. Nobody died.", "love"], ["Breakfast. Tomorrow, and all the ones after.", 7, "That's the most indecent thing anyone has ever offered me. Yes."]]],
		]},
	],
},
&"kira": {
	name = "Kira Novak", age = 28, person = "sports_female_02", about = "trains fighters at the open gym",
	venue = &"park", spot = Vector3(21, 0, 34), face = 0.0, clips = ["idle_stretch_arms_01", "squat", "jumping_jack", "idle_shake_arms_01", "idle_neutral_02"],
	hello = ["Look who remembered where the gym is.", "Your guard was low yesterday. Yes, I was watching. Don't get ideas. ...Get one or two.", "Come here. I'm warm already, you'd lose."],
	flirt = [["Go easy on me today.", "I never go easy on people I like."], ["What do I get if I win?", "You won't. But I like that you want to know."], ["You're staring.", "I'm analysing. Your shoulders. For science."]],
	banter = {fight = ["Mine! The left one's mine!", "Hips, use your hips!"], won = ["That's two for me. Keep up.", "Buy me noodles and I'll say you won."], idle = ["Race you to that lamp post. What? Scared?", "I like this. Walking. Nobody's bleeding."]},
	small = [
		["Ten push-ups before you say a word.", [["Only ten?", 4, "Twenty now. Mouth like that, thirty tomorrow."], ["Can I say the word 'no'?", 3, "Ha! You can. It costs five."]]],
		["Someone called me 'sweetheart' at the bar bags today.", [["Does he still have teeth?", 4, "Most of them. I'm a professional."], ["What did you do?", 3, "Held the pads for him. Very, very hard."]]],
		["What do you eat, anyway? You burn more than a truck.", [["Whatever's quick.", 1, "Criminal. I'm cooking for you. That's a threat."], ["Come and see.", 4, "Smooth. I'll bring vegetables. You bring that face."]]],
	],
	scenes = [
		{title = "Low guard", where = "", end = "", beats = [
			["I've seen you fight. All power, no patience. Kira. I fix people like you.", [["What would you fix first?", 5, "Your left. You drop it when you're angry. You're angry a lot."], ["I win, don't I?", 1, "So far. That's what everyone says until the last one."], ["Then fix me.", 4, "Careful. I take that literally."]]],
			["Rule one: here nobody's a hero. You fall, you get up, you say thanks. Can you do that?", [["Thank you, coach.", 5, "Oh, I like that. Say it with a bit less smile.", "coach"], ["Falling is the easy part.", 4, "It's the only part that matters. The getting up is just habit."]]],
		]},
		{title = "The fight she lost", where = "", end = "", beats = [
			[{"coach": "Coach has a day off. Today it's just Kira. She's less fun.", "": "Not training today. Knee. It talks to me when it rains."}, [["What happened to it?", 5, "Straight to it. Good. I hate it when people look at it and then at the sky."], ["Sit down, I'll fetch ice.", 5, "...People don't usually fetch me things. The box by the bench.", "ice"]]],
			["National final, six years ago. I was winning. She caught the knee, I heard it go, and I got up. Three times. They had to throw in the towel for me. I never forgave the man who threw it.", [["Who was it?", 6, "My brother. We haven't talked since. He saved my leg and I called him a coward.", "brother"], ["Three times. Of course you did.", 4, "Of course I did. Don't say it like it's a good thing."], ["He was right to throw it.", 3, "I know! I've known for six years. Shut up. ...I know."]]],
		]},
		{title = "Not a rematch", where = "cafe", end = "kiss", beats = [
			["A café. With tablecloths. I own one dress and it's at my mother's. This is the clean shirt.", [["You look dangerous.", 5, "That's the best thing anyone's said to me in a year. Including the medals."], ["You look beautiful.", 5, "I... what do I do with that? Do I block it?", "beautiful"]]],
			[{"brother": "I called him. My brother. I said hello and then neither of us said anything for two minutes. It was the best call of my life.", "": "There's somebody I should have called six years ago. I practised on the punch bag. The bag forgave me."}, [["What made you do it?", 5, "You did. You get hit and then you go home and talk to people. I didn't know that was allowed."], ["That took more than a title fight.", 5, "Way more. In a title fight you're allowed to wear gloves."]]],
			["Okay. I'm going to say something and you don't get to dodge. I don't train people at ten at night for free. Only you.", [["I know. I don't actually need that many push-ups.", 6, "You IDIOT. You knew? Weeks? Come here, I'm going to..."], ["Not dodging.", 6, "No. You're not. Guard down, then. Both of us.", "guard"]]],
		]},
		{title = "Back to back", where = "fight", end = "hug", beats = [
			["Did you see that? Did you SEE that? The knee held! It held!", [["You were better than me.", 5, "I was! Say it again, louder, there's an old lady at the window."], ["I had your back.", 5, "I know. I didn't look once. Do you know what that means, for me not to look?", "back"]]],
			["In the ring you're alone. That's the whole point of it. I built my life so that I'd never need anyone in my corner. And now I look for you between rounds.", [["I'm in your corner. Even when there's a towel to throw.", 7, "Damn it. Damn it, I never cry. If you ever have to throw it... I'll forgive you. Eventually.", "towel"], ["You still don't need anyone.", 5, "No. That's why it's worth something that I want you."]]],
		]},
		{title = "Corner", where = "", end = "kiss", beats = [
			["My brother is coming on Sunday. He wants to meet the man who got me to apologise. Wear something you can be hugged in. He's huge.", [["I'm more nervous than before any fight.", 5, "Good. I want to see that. Just once, I want to see you nervous."], ["Should I let him win at arm wrestling?", 5, "You won't have to let him."]]],
			[{"towel": "You said you'd be in my corner. I've been thinking what the word is for somebody who's always there. It's not 'coach'.", "": "I don't have speeches. I have a spare toothbrush and a second towel on the hook. It has your name on it. In marker."}, [["I love you, Kira.", 8, "HA. You said it first. I win. ...I love you too. We both win. Is that allowed?", "love"], ["Is that a proposal or a training plan?", 7, "Both. Every day, no rest days. Come here."]]],
		]},
	],
},
&"elena": {
	name = "Elena Voss", age = 36, person = "business_female_01", about = "reporter, teaches evening classes at the City School",
	venue = &"school", spot = Vector3(8.4, 0, 11), face = 20.0, clips = ["documents_note", "idle_neutral_03", "gestic_thoughtful_01", "idle_look_around_01"], hold = &"note",
	hello = ["You're in my notes. Page nine. Page ten. ...Page eleven to thirty.", "Off the record: nice to see you. On the record: no comment.", "I have three questions, and one of them isn't for the paper."],
	flirt = [["Ask me anything.", "Dangerous. All right: is there somebody waiting at home? ...That one's for the paper. Obviously."], ["You write about me a lot.", "I write about facts a lot. You happen to be a rather attractive one. Strike that."], ["What's your headline today?", "'Local hero distracts journalist, deadline in danger.'"]],
	banter = {fight = ["Three on the right! I'm a witness, not a target!", "I'm quoting you on that!"], won = ["How do you spell 'pulverised'?", "I had a sentence ready in case you lost. I'm deleting it."], idle = ["Every window up there is somebody's whole story. It drives me mad.", "You walk faster when you're thinking. Slow down, think aloud."]},
	small = [
		["My editor wants 'hero' in the headline. I want 'man'. Which one?", [["Man.", 5, "I hoped you'd say that. I'd already sent it."], ["Hero sells better.", 0, "It does. It also ages badly."]]],
		["One of my evening students is seventy and writes love letters to his late wife for homework.", [["What mark do you give that?", 4, "I correct the commas and then I go and stand in the corridor for a while."], ["He's lucky to have you.", 3, "I think it's the other way round."]]],
		["What do the Shades sound like up close? I need one word.", [["Hungry.", 4, "...That's it. That's the word. Now I wish I hadn't asked."], ["Like wind in an empty house.", 4, "That's seven words. They're better than mine. Annoying."]]],
	],
	scenes = [
		{title = "Off the record", where = "", end = "", beats = [
			["Elena Voss, City Herald. By day I ask, by night I teach commas to grown-ups. You've saved this city eleven times and never given one interview. Why?", [["Nobody asked nicely.", 4, "Please. There. Was that so hard for the entire press?"], ["Because it isn't about me.", 5, "Everyone says that. You're the first who left before the cameras came."], ["I don't trust reporters.", 2, "Sensible. I don't trust heroes. We'll get on."]]],
			["One question, then, and I put the notebook away. Look, I'm closing it. When you were eight, what did you want to be?", [["Ordinary.", 6, "...I'm rather sorry I closed the notebook. No. I'm glad.", "ordinary"], ["Taller.", 4, "Ha! Congratulations. Few people achieve their dreams.", "taller"]]],
		]},
		{title = "The story she buried", where = "", end = "", beats = [
			[{"ordinary": "I haven't printed it. 'Ordinary.' I've carried it about for days like something that might break.", "": "I had a perfectly good article about you. I threw it away. It was true, and it was none of their business."}, [["Thank you.", 4, "Don't. I'm a terrible journalist this week."], ["Why?", 5, "Because once I did print it. Somebody else's. Sit down, it's not a nice story."]]],
			["A firefighter told me something in a hospital corridor. Off the record, he said. I was twenty-six and I wanted the front page. I got it. He lost his job and, after a while, everything else.", [["What was his name?", 6, "Tomas Reuter. Nobody ever asks that. They ask about the prize I won for it.", "tomas"], ["You were young.", 2, "I was ambitious. Young is what you call it afterwards."], ["And now you teach.", 5, "On the evenings he used to. He taught reading here. I took over his class. I never told them why.", "class"]]],
		]},
		{title = "No notebook", where = "park", end = "kiss", beats = [
			["I left it at home. The notebook. My hand keeps going to my pocket. I feel undressed. Don't comment on that.", [["I'd never.", 5, "Your face commented."], ["You could use my arm to hold on to.", 5, "Smooth. Would survive any editor. Give me the arm.", "arm"]]],
			[{"tomas": "I went to see him. Tomas. I'd had the address for ten years. He made me tea. TEA. I'd have preferred shouting.", "": "I finally wrote to the firefighter. Four lines. It took me ten years, and I write for a living."}, [["What did he say?", 5, "That he'd read everything I've written since. That it got kinder. I walked twice round the block before I could drive."], ["You're braver than your articles.", 5, "The articles are where I hide. You've noticed. Nobody was supposed to notice."]]],
			["Here's what I would write if I had the notebook: 'She is thirty-six, she has a deadline, and she has stopped listening to a word he says because of how he's looking at her.'", [["What's the next sentence?", 6, "It hasn't happened yet. I'm waiting for my source.", "source"], ["Needs more action.", 5, "Everyone's an editor. Fine. Show me."]]],
		]},
		{title = "Witness", where = "fight", end = "hug", beats = [
			["I didn't take a single picture. Eleven years, and the best shot of my life was in front of me, and I was holding a brick.", [["Did you throw it?", 5, "I did! It's quite satisfying. No wonder you never give interviews."], ["Are you hurt?", 5, "My shoes are. No. No, I'm not. Keep asking, though. I like being asked."]]],
			["I've spent my life standing next to things. Close enough to describe, far enough to leave. I can't do that with you. I tried last week. I got as far as the corner.", [["Then don't describe it. Stay.", 7, "That's a terrible last line. It's exactly right. I'm staying.", "stay"], ["I noticed the corner.", 5, "You noticed... Of course you noticed. And you let me decide. Damn you."]]],
		]},
		{title = "Front page", where = "", end = "kiss", beats = [
			["They offered me the capital. Foreign desk, my own column. It's what I wanted when I was twenty-six.", [["You should take it, if you want it.", 6, "You mean that. You'd actually stand there and wave. ...I turned it down this morning, I only wanted to see your face.", "free"], ["What do you want now?", 6, "That's the question I'd have asked. I want Tuesday evenings and commas. And you, walking too fast."]]],
			[{"stay": "I told you I'd stay. I'm someone who checks her facts, so I checked. It's true every morning.", "": "I have a sentence. I've rewritten it nineteen times and it always comes out the same length."}, [["I love you, Elena.", 8, "Three words. That's it, that's the one. No corrections. I love you.", "love"], ["Read it to me.", 7, "'I love you.' No adjectives. I took them all out. ...Say something, I'm on deadline."]]],
		]},
	],
},
&"zara": {
	name = "Zara Bell", age = 27, person = "female_party_02", about = "dancer, dances in the park and sings at night",
	venue = &"park", spot = Vector3(-19, 0, -20), face = 20.0, clips = ["dancing_neutral", "dancing_cool", "idle_neutral_01"],
	hello = ["There he is! Dance or keep walking, but do it with rhythm.", "Mmm, that walk. Who taught you that walk?", "I had a dream about you. You couldn't dance in that one either."],
	flirt = [["I came for the music.", "Sure you did, baby. And I dance here for the fresh air."], ["Teach me one move.", "Hand here. Other hand... there. See? You learn fast when it's worth it."], ["The whole park is looking at you.", "I know. I'm only checking whether you are."]],
	banter = {fight = ["Five, six, seven, eight!", "Hey! Ugly! Over here!"], won = ["And... bow. Always bow.", "You fight like you're finally dancing."], idle = ["Listen. The crossing beeps in B flat.", "Don't look now, but we look really good together."]},
	small = [
		["Quick. Pick a song for this street.", [["Something slow, with a trumpet.", 4, "Ohh, he has a soul. Trumpet it is."], ["Silence.", 2, "That's either very deep or very boring. I'll allow it."]]],
		["I sang to nine people last night. One was asleep.", [["Then eight people were lucky.", 4, "And the ninth had the best sleep of his life. Both are art."], ["When's the next one?", 5, "Friday. If you come, I'll sing the one I don't sing."]]],
		["Do you ever turn it off? The hero thing? The jaw?", [["How do I turn it off?", 5, "Shake your shoulders. No. Like a person. ...There he is. Hello, you."], ["What about the jaw?", 3, "Nothing, the jaw stays."]]],
	],
	scenes = [
		{title = "Two left feet", where = "", end = "", beats = [
			["You've walked past four times. Four! At some point it's rude not to dance. I'm Zara. And you're counting your steps, stop that.", [["I don't dance.", 3, "Everybody dances. Some people just do it badly and stand still."], ["Show me.", 5, "Yes! Shoulders down. You carry them as if someone's going to steal them."], ["Four? I thought you hadn't noticed.", 5, "Baby, noticing is my whole job."]]],
			["What does it feel like? Flying?", [["Quiet. It's the only place that's quiet.", 6, "Huh. That's what singing's like. Right before. I've never heard anyone else say it.", "quiet"], ["Cold. Mostly cold.", 4, "HA! I love you. I've waited my whole life for an honest superhero."]]],
		]},
		{title = "The one she doesn't sing", where = "", end = "", beats = [
			["Don't be charming today, I'm not in the mood. ...Okay, a little. Be a little charming.", [["What happened?", 5, "You look right through the glitter, you know that? It's rude. Don't stop."], ["I'll just stand here and be tall.", 5, "That works. That really works, actually.", "tall"]]],
			["The label called. They love me. They love me with another name, other songs, and ten kilos less. They called it 'a small adjustment'.", [["And what did you say?", 5, "That I'd think about it. I hate that I said that. I hate that I AM thinking about it."], ["They didn't understand a thing about you.", 5, "No. But they've got a very big building.", "label"], ["It might be worth it.", 0, "Yeah. Everyone says 'might'."]]],
			["I've a song about my dad. He drove the night bus, he used to sing to keep awake. I've never sung it to anyone. It's not glittery.", [["I'd like to hear it some day.", 6, "Some day. That's a long word. Ask me again.", "song"], ["Sing it to them. Exactly that one.", 6, "...You're either very wise or really bad for my career.", "song"]]],
		]},
		{title = "Night bus", where = "park", end = "kiss", beats = [
			["No audience. No glitter. That's terrifying, you should be flattered.", [["I am.", 4, "Good. Sit where I can see you. No, closer."], ["Who are you without the glitter?", 6, "Bus driver's daughter. Talks too much. Afraid of the dark. Hi.", "dark"]]],
			[{"song": "You asked about the song. So. Don't look at me while I... no, do look at me. '...last stop, sleepy town, my heart's the only one awake...'", "": "There's this song. I never sing it. '...last stop, sleepy town, my heart's the only one awake...'"}, [["(say nothing, and hold her hand)", 7, "...Thank you. If you'd clapped, I'd have run away.", "hand"], ["He'd have loved it.", 5, "He'd have said I was flat on 'awake'. He'd have been right. God, I miss him."]]],
			["I flirt with everyone. You know that. It's easy, it's like breathing. This isn't easy. That's how I know.", [["How do you know?", 5, "Because I've been trying to think of a funny line for a whole minute and I have nothing."], ["Then stop being funny for a second.", 6, "...Okay. One second."]]],
		]},
		{title = "Encore", where = "fight", end = "hug", beats = [
			["I screamed on pitch. Did you hear that? Pure high C. I'm so scared I'm going to be sick.", [["Breathe with me. Four in, four out.", 6, "Four in... You're counting. You DO count. ...It helps.", "breathe"], ["Best high C I've ever fought to.", 5, "I'm putting that on the posters."]]],
			[{"dark": "I told you I'm afraid of the dark. That's what they are, those things, right? The dark with legs. And you just walk into it. Every night.", "": "How do you walk into that every night? I can't even go down to my own cellar."}, [["I know there's someone singing at the other end.", 7, "You can't just SAY things like that to a person. ...Say it again tomorrow.", "singing"], ["I'm scared too.", 6, "You are? Really? Then we'll be scared together. That's basically a duet."]]],
		]},
		{title = "Last stop", where = "", end = "kiss", beats = [
			[{"label": "I turned them down. The big building. I sang them Dad's song, and the man looked at his phone. So I bowed. Always bow. And I left.", "": "I'm playing my own songs on Friday. Under my own name. There may be nine people again."}, [["I'll be the tenth.", 6, "Front row. Tall. So I can find you."], ["How does it feel?", 5, "Like quiet. Like right before. You know the one."]]],
			["Everybody loves Zara Bell for one evening. I've never let anybody stay for the washing-up. It's really not glittery, me at eight in the morning.", [["I love you. At eight in the morning too.", 8, "You haven't seen it. ...You're going to see it. I love you. Oh wow. No glitter at all, just like that.", "love"], ["I'll wash, you sing.", 7, "That's the most romantic thing I've ever heard, and I write love songs. Come here."]]],
		]},
	],
},
}

## On the phone: he asks, she comes.
const COME := {
	&"rosa": ["Shut the café and come for a walk.", "Give me two minutes. And I'm bringing something you'll eat."],
	&"maya": ["Are you off yet? Come and find me.", "I've been off for an hour, I just hadn't told anyone. Stay there."],
	&"kira": ["Fancy a walk? There might be trouble.", "You had me at trouble. Don't move."],
	&"elena": ["Put the red pen down. Come out.", "It's down. I threw it. Tomas will find it. Two minutes!"],
	&"zara": ["The street needs a song. Come down.", "Baby, I'm already round the corner. I was going to surprise you."],
}

## Women in the street who like the look of him: her line, his answers and what she says to them.
const STREET := [
	["Excuse me. Do you have the time? No, wait. Do you have some time?", [["For you? A minute.", "I'll take the minute. ...You've got a nice minute."], ["I'm in a hurry, sorry.", "They always are, the good ones."]]],
	["My friend bet me I wouldn't say hello. So: hello. I've won ten euros.", [["Hello. Split it with me?", "Five each? You drive a hard bargain, handsome."], ["Glad to help.", "Any time. I mean it. Any time."]]],
	["Is that shirt always that tight or is it my birthday?", [["Happy birthday.", "Ha! Best one so far."], ["Laundry accident.", "Never fix that washing machine."]]],
	["You're the one from the news. You're taller. It's unfair.", [["You're prettier than the news.", "The news is a low bar. But keep going."], ["The camera hates me.", "The camera's an idiot."]]],
	["If you're lost, I know this city. If you're not lost, I could get you lost.", [["Tempting.", "It is, isn't it? Think about it on the way home."], ["I live here.", "Shame. I give a wonderful tour."]]],
	["Smile! ...There. See? Didn't hurt.", [["It did a little.", "Then I'll have to kiss it better one day. One day!"], ["You first.", "I've been smiling since the corner, silly."]]],
]

static func of(id: StringName) -> Dictionary:
	return ALL[id]

static func people() -> Array[String]:
	var out: Array[String] = []
	for id in IDS:
		out.append(ALL[id].person)
	return out

## On the way through the city, the two of them: she, he, she ...
const AMBLE := {
	&"rosa": [["You walk on the outside. Always. Next to the cars.", "Habit.", "It's a good habit. Don't tell me why. Just keep it."],
		["What are you smiling at?", "You. You greeted that dog by name.", "He's a regular!"],
		["If you could eat one thing for ever?", "Whatever you're making.", "Coward. ...Good answer, though."],
		["You smell of cinnamon.", "You were hugging me.", "Was I? I should check again."]],
	&"maya": [["That man's limping. Left hip.", "You're off duty.", "I'm never off. I'm just quieter."],
		["Your hand's warm today.", "Is that good, Doctor?", "It's very good. I'm keeping it for observation."],
		["Tell me something that isn't an emergency.", "Your hair's come loose.", "...Leave it. I like how you're looking at it."],
		["I had a plan for tonight.", "Sleep?", "Sleep. And then you turned up, looking like that."]],
	&"kira": [["Race you to the lamp post.", "You always win.", "I know. That's why I like the game."],
		["You're staring.", "You've got nice shoulders.", "They're not nice. They're EXCELLENT. Go on."],
		["Slow down. I want this street to be longer.", "Did you just say 'slow'?", "Tell anyone and I'll drop you."],
		["Who taught you to stand like that?", "You did.", "Damn, I'm good."]],
	&"elena": [["You read shop signs under your breath, did you know that?", "I do not.", "'Fresh fish.' You said 'fresh fish'. It was adorable."],
		["Describe me in one word.", "Trouble.", "That's a noun. I'll allow it."],
		["I'm going to write about this street one day.", "Am I in it?", "You're most of it."],
		["Say something clever.", "You look beautiful.", "That isn't clever. ...Say it again."]],
	&"zara": [["Hear that? The tram's in B flat.", "I can't hear it.", "Then come closer. Closer. ...There. That's my heart, actually."],
		["Everybody's looking at us.", "They're looking at you.", "Baby, I know. I'm being generous."],
		["Dance with me.", "Here? Now?", "It's a pavement. It's basically a stage that people spit on."],
		["You're humming my song.", "It's stuck.", "Good. That's how I get you. One bar at a time."]],
}

## How she greets him once they are a couple.
const DEAR := {
	&"rosa": ["There's my trouble. Did you eat?", "I put your cup on the top shelf. Only I can reach it. With a chair."],
	&"maya": ["You're in one piece. I checked from the window. Hello, love.", "Breakfast was the best part of my day, and I saved a life at noon."],
	&"kira": ["Hey, corner man.", "You left your towel on the floor. Fifty push-ups. Kiss first."],
	&"elena": ["Page one, every day. Hello, darling.", "I was in the middle of a sentence and it was about you. They all are."],
	&"zara": ["Baby! I wrote you a chorus. It's stuck in my head, now you suffer too.", "There you are! I've told everybody about you. Some of them even believe me."],
}
## When she learns that he is with somebody else as well: her line, then honest / excuse answers.
const JEALOUS := ["I saw you with %s. Don't. I'd like one honest sentence.", "Thank you for not lying. It still hurts. Give me time.", "That wasn't a sentence. That was an excuse."]
