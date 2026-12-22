// The prologue: the last ordinary day. He has no powers yet (flag "ordinary", taken away in p07).
// The narrator is Otto Falk (m17): the old man on the bench whom nobody asks.
// Every mission begins with a way he walks himself (> go), never with a scene at the last one's door.
// Tone: short plain sentences. A joke has to work for somebody who hears it once.
=== p01 | Saturday morning | flat
? An ordinary Saturday. Get up, and buy the onions for Mum's soup.
$ 0
= Cole woke from a bad dream about his sister Lena and a tear in the air. It was their mother's birthday. Every year they cook her onion soup, so he had to buy six onions and be at the 18:40 tram.
~ crack
> put harbour_stop | ...
* LENA
( rain on )
( shot 3.5 1.7 -4.5 -0.5 1.3 0.5 )
-- Every night that week, Cole had the same dream.
-- A tram stop in the rain. His sister Lena. And behind her, something that shouldn't be there.
( crack )
( shake )
LENA: Cole! Don't let go of my hand!
( shot 0.6 1.5 -2.4 0 1.35 0 )
HIM: I've got you! I've got you!
( sfx crack_open )
( fade )
( rain off )
( light day )
> put flat | ...
* phone LENA
( mark HIM bed )
( shot -1.5 2.0 0.5 -3.4 0.9 -1.6 )
( HIM sit_chair_idle_waiting_01 )
HIM: Lena!
( wait 1.2 )
HIM: ...Okay. Just the dream again. It's Saturday. I'm at home.
-- This is Cole. He's twenty-nine, he's between jobs, and he has no idea that this is his last ordinary day.
( sfx phone_ring )
( mark HIM window )
( phone on )
( shot 0.6 1.6 -0.6 1.6 1.45 2.0 )
LENA: Morning, little brother! Do you know what day it is?
HIM: Saturday.
LENA: It's Mum's birthday. We make her onion soup, like every year. And you buy the onions.
- I know. I've even got a list. {reply_list}
  LENA: You've never had a list in your life. But thank you for lying so nicely.
- I completely forgot. {reply_forgot}
  LENA: That's why I'm calling you. Six onions. Write it on your hand.
- How many onions? {reply_many}
  LENA: Six. And real onions, please. Last year you brought garlic.
LENA: We'll take the 18:40 tram from Harbour Street. Don't be late!
HIM: I'm never late.
LENA: You were late to your own birthday. Love you. Bye!
( phone off )
> find 3 at flat | Get ready: look round your flat
+ The plant Lena gave me. She said nobody could kill it. I'm getting close.
+ That's us at the harbour. I was six, and I'd just fallen in. Lena pulled me out with one hand.
+ My umberella. One rib's broken, but it still works.
* phone JONAS
( sfx phone_ring )
( phone on )
HIM: Jonas! What's wrong?
JONAS: Nothing. I'm bored. Pull-ups in the park at eleven. The loser buys coffee.
HIM: You lost last week.
JONAS: Last week I had a cold!
- You've had that cold since January. {bet_on}
  JONAS: It's a very serious cold. Eleven o'clock. Be there.
- I have to buy onions first. {bet_on}
  JONAS: Then buy your onions and come. My shift starts at noon, I've got time.
HIM: Fine. First the market, then the park.
( phone off )
> go home | Go out: over the roof and down the stairs to the street
+ NARRATOR: He lived on the roof. Six floors, no lift, and a view that he never paid enough rent for.
+ HIM: One day I'll live on the first floor.
+ NARRATOR: Whose bicycle that is at the bottom, nobody knows. It was there before the house, I think.

=== p02 | Six onions | market
? Buy six onions for Mum's soup. The market's just up the road.
$ 0
= At the market Vassil gave him six onions. A polite man with a map asked who takes the 18:40 from Harbour Street, and wrote the answer down. A girl let a coin hang in the air.
> go market | Walk to the market
+ HIM: Six onions. Not garlic. Six onions.
+ NARRATOR: It was a five-minute walk. Cole had done it a thousand times. Nobody remembers their last normal walk to the shops, so I'll remember it for him.
* VASSIL
VASSIL: Cole! Let me guess. Onions, for your mother's soup.
HIM: You remember that?
VASSIL: You come every year on the same day, and every year you look lost. How many people are eating?
- Just two. My sister cooks, and I cry. {hum+1}
  VASSIL: That's the onions. Or it isn't. Both are allowed.
- Me and Lena. I'm only allowed to chop. {hum+0}
  VASSIL: Good. A man should know his limits.
VASSIL: Six, then. I throw, you catch. It's more fun than a bag.
> play 6 catch VASSIL at market | Catch the onions: press E when the rings meet
* VASSIL
VASSIL: Good hands! Do you want a job here? The pay's bad, but the onions are free.
HIM: What do I owe you?
VASSIL: For your mother's birthday? Nothing. Tell your sister to cook them slowly, in butter.
* MAPMAN NIA
( NIA idle_waiting_01 )
( NIA at 2.4 -3.6 )
( MAPMAN hold note )
MAPMAN: Excuse me, do you live around here? The tram stop on Harbour Street. Is it busy in the evening?
HIM: On a Saturday? Maybe ten people. I'm taking the 18:40 myself. Why?
MAPMAN: It's only a survey. For the trams.
- What's the survey for? {hum+0}
  MAPMAN: Safety. We like to know who's going to be there. Just in case.
- My sister's coming too. {hum+1}
  MAPMAN: Is she? Then I'll write that down as well.
( MAPMAN documents_note )
-- He drew a small cross on his map, and he said thank you twice. Cole thought he was a polite man with a boring job. He was only right about the first part.
( MAPMAN hold nothing )
( NIA coin 3.4 8 )
-- And by the wall behind them stood a girl with a coin. She let go of it, and it didn't fall. When Cole looked again, she'd put it away. We'll meet her again.

=== p03 | Pull-ups | gym
? Your best friend Jonas is waiting at the open gym in the park. The loser buys coffee.
$ 20
= Cole beat his best friend Jonas, a policeman, at pull-ups. Jonas told him what the news doesn't say: the air tears open in this city, and whoever stands there is gone. People call them cracks.
> go gym | Meet Jonas at the open gym in the park
+ NARRATOR: Jonas Reik. Policeman. Cole's best friend since school, and the worst loser in the whole city.
* JONAS OTTO
( OTTO sit_chair_idle_relaxed_01 )
JONAS: There he is! Did you bring onions to a pull-up contest?
HIM: They're for Mum's soup.
JONAS: I've trained all week, you know. I put up a bar at home, in the bathroom door.
HIM: And how was it?
JONAS: The bar's fine. I need a new bathroom door.
- Ready to lose again? {hum+1}
  JONAS: Last week I was ill! This week I've got no excuse. Don't tell anyone I said that.
- We could just go and get coffee. {hum+1}
  JONAS: After I win. Come on. Up!
( look OTTO )
-- There's an old man on the bench over there, in a good coat. Remember him. Nobody else does.
> play 8 pull JONAS at gym | Beat Jonas: press E when the rings meet
* JONAS
( JONAS idle_nervous_01 )
JONAS: Don't say it.
HIM: I didn't say anything.
JONAS: You were smiling! All right. You win. But you'll have to get the money out of my pocket. I can't lift my arms.
- Doesn't your shift start in ten minutes? {hum+1}
  JONAS: Ten min... Oh no. Captain Brandt's going to kill me. Can you drive me? I can't hold a steering wheel!
- Come on, old man. I'll drive you to work. {hum+2}
  JONAS: I'm thirty-one! ...But yes, please. I can't hold a steering wheel.
> escort JONAS calm at station | Take Jonas to the police station (F: get into a car)
+ JONAS: Did you see the news? There was another crack last night, on the north side. Eight people are missing.
+ HIM: A crack? I thought that was a gas leak.
+ JONAS: That's what we're told to say. It isn't gas. The air tears open, and whoever's standing there is gone.
+ HIM: Are you serious?
+ JONAS: If the air ever looks strange, you run. You don't film it. You run. Promise me.
+ HIM: I promise.
* JONAS
JONAS: One minute early! Captain Brandt will be so disappointed.
HIM: Dinner on Thursday?
JONAS: Yes! I'll cook.
HIM: Please don't.
JONAS: Then I'll order. And say hello to Lena from me. But not in a weird way.
- You've liked her for eleven years. Ask her out. {jonas_crush, hum+1}
  JONAS: I will. Next week. There's no rush, is there?
- I'll say it in the weirdest way I can. {hum+1}
  JONAS: You're a terrible friend. See you Thursday!
( JONAS away )
-- He left the door open behind him. Jonas always leaves doors open, and Lena always shouts at him for it.

=== p04 | A walk with Lena | cafe
? Lena has half an hour before work. Meet her at Café Rosa.
$ 0
= Lena told him not to wait for life, but to do something small, today. When he was six he fell into the harbour, and she pulled him out by the hand.
> go cafe | Meet your sister at Café Rosa
+ NARRATOR: Lena's seven years older than Cole. When their mother was ill, she looked after him. She's never quite stopped.
* LENA
LENA: You've got the onions! All six of them! Who are you, and where's my brother?
HIM: Very funny.
LENA: I'm proud of you! Come on, walk with me. I've got half an hour before work.
( stroll )
LENA: You look tired. Is it that dream again?
HIM: Every night this week. I'm holding your hand, and then I'm not.
LENA: That's only the harbour, Cole. You were six. You ran after a swan, and you fell in the water.
HIM: And you caught my hand.
LENA: With one arm! I was thirteen! And do you know the first thing you said? 'Don't tell Mum.'
- You never told her, did you? {hum+2}
  LENA: Never. I'm saving that story for your wedding.
- I never said thank you for that. {hum+3}
  LENA: You don't have to. ...But you're welcome, idiot.
LENA: And the job? Did you call them?
HIM: Not yet. I'm waiting for the right thing.
LENA: You've been waiting since school. Life goes past, and you stand there and watch it.
- Maybe something will happen soon. {hum+0}
  LENA: Don't wait for it! Do something yourself. Something small. Today.
- You're right. I'll call them on Monday. {hum+2}
  LENA: Good. And do something small today, so you don't forget how.
( LENA idle_touch_hair_01 )
LENA: So. How's Jonas?
- He says hello. In a completely normal way. {hum+1}
  LENA: What does that mean? Did he say anything else? ...No. Don't tell me.
- He lost at pull-ups. He can't lift his arms. {hum+1}
  LENA: Poor man. Somebody should look after him. ...Why are you smiling? I didn't mean me!
( stroll off )
LENA: I have to go. I finish at six. Pick me up at the station yard, then we'll take the tram to Mum's house.
HIM: Bring a coat. It gets cold in that kitchen.
LENA: My coat's been at your place since Easter. Leave it there. Then I've always got a reason to visit.
( LENA away back )
-- She walked away backwards, waving, until she nearly hit a lamp post. That's how I'd like you to remember her.

=== p05 | Something small | club
? You've got time until six. Lena said: do something small, today. There's a dance club on the corner.
$ 15
= So he danced with a stranger, at the Velvet. Her name's Ines, she's learning to be a nurse, and she was taking the same tram.
> go club | Have a look at the Velvet, the dance club
+ HIM: Something small. Today. All right, Lena.
+ NARRATOR: The Velvet opens in the afternoon. Cole had walked past it a hundred times, and he'd never once gone in.
~ dusk
* INES
( music club )
INES: Are you going to dance with that bag?
HIM: It's six onions. It's a long story.
INES: My shoes hurt, so I've got time. Go on.
- It's my mum's birthday. We make her soup every year. {hum+1, ines_kind}
  INES: Oh. That's lovely. I was ready to laugh at you, and now I can't.
- They're for good luck. {hum+1}
  INES: And does it work?
  HIM: I've been here one minute, and you're already talking to me.
  INES: ...Okay. That was good.
- I was going to offer you one. {hum+1}
  INES: Most men offer me a drink first. But I like that you're different.
INES: I'm Ines.
HIM: Cole. I should warn you. I don't dance.
INES: Everybody says that, and then a good song comes on. Like this one. Come here.
- In front of all these people? {hum+0}
  INES: There are nine people here, and one of them's asleep. You'll never get a better chance.
- All right. Something small. Today. {hum+1}
  INES: I don't know what that means, but I like your face when you say it.
> play 8 dance INES at club | Dance with Ines: press E on the beat
* INES
( music off )
( INES gestic_laugh_loud )
INES: You're terrible! And you didn't stop once! Do you know how rare that is?
HIM: I was counting the steps.
INES: Out loud! 'One, two, sorry, four.' It was very sexy.
( stroll )
HIM: What do you do when you aren't dancing?
INES: I'm learning to be a nurse. And you?
HIM: I stand around and watch life go past. My sister said that today.
INES: Ouch! I like your sister. ...Well, I'm standing right here, Cole. Are you going to watch me go past, too?
- No. Have dinner with me. Tomorrow. {hum+3, ines_date}
  INES: Yes. Tomorrow. And leave the onions at home.
- I'm really bad at this part. {hum+2}
  INES: I know. Keep going. You're doing better than you think.
- You've got glitter on your nose. {hum+2, ines_date}
  INES: I've always got glitter on my nose. You can wipe it off tomorrow, at dinner. Yes, I'm asking you out.
INES: Oh no, what time is it? I have to catch the 18:40!
HIM: From Harbour Street?
INES: Yes. Why?
HIM: Because that's my tram.
INES: Then I'll see you there, onion man!
( stroll off )
( INES away run )
-- She ran ahead, barefoot, with her shoes in her hand and glitter on her nose. She looked back twice. Her name's Ines. Please remember it. It'll matter.

=== p06 | The 18:40 | station_yard
? Pick up Lena at the station yard, and be at Harbour Street in time for the tram.
$ 0
= Eleven people were waiting for the 18:40, Lena and Ines among them. At 18:41 a crack opened at the stop. Lena took Cole's hand, and it pulled them all in.
> go station_yard | Pick up Lena at the station yard
+ NARRATOR: For once in his life, Cole was early.
~ dusk
* LENA
LENA: You're early. You're never early! Are you ill?
HIM: Come on. I'll find us a car.
LENA: You haven't got a car.
HIM: I'm borrowing one.
LENA: Cole!
HIM: Jonas owes me one! It's nearly legal!
> escort LENA calm at harbour_stop | Take Lena to the tram stop on Harbour Street (F: get into a car)
+ LENA: You smell like a nightclub. It's six in the evening!
+ HIM: I danced. With a woman. In front of people.
+ LENA: You danced? You? What's her name?
+ HIM: Ines. You'll meet her. She's on our tram.
+ LENA: I told you to do something small, and you fell in love!
+ HIM: I didn't fall in love.
+ LENA: You're smiling at the traffic, Cole.
+ HIM: ...It's nice traffic.
+ LENA: Mum would've loved today.
* LENA INES OTTO
( rain on )
( OTTO at 2.7 -3.6 )
( wide )
LENA: Rain! You said it was going to stay dry.
HIM: It's fine. I've got my umberella.
( LENA gestic_laugh_low )
LENA: Your what?
HIM: My umberella.
LENA: Say it again. Slowly.
HIM: Um... ber... ella. What? That's the word!
( LENA gestic_laugh_loud )
LENA: It's umbrella, Cole! Umbrella! You've been saying it wrong for twenty-nine years!
HIM: And nobody told me?
LENA: Mum and I had a deal! We never wanted you to stop!
( shot 1.75 1.15 -0.5 -0.1 0.8 -1.4 )
( LENA kneel )
-- She laughed so hard that she had to sit down on the kerb, in the rain. If you ever get to keep one minute of your life, keep one like that.
- I hate this family. {hum+3}
  LENA: There are only two of us!
  HIM: And I hate us both.
- Umbrella. No. That sounds completely wrong. {hum+3}
  LENA: Stop, stop, I can't breathe!
( LENA up )
( look INES )
INES: Is that your sister? I like her already!
LENA: Is that Ines? Cole, she's far too good for you!
( crowd 8 people )
( shot -2.6 2.1 2.4 1.0 1.0 -3.2 )
-- Eleven people were waiting at that stop. A nurse with her shoes in her hand. A father with two boys. A woman with a cello. And an old man in a good coat.
( OTTO away )
-- At 18:39, the old man crossed the road to buy a newspaper. He's thought about that every day since.
( wait 1 )
LENA: Do you hear that?
HIM: I don't hear anything.
LENA: That's what I mean. The rain's stopped making a noise.
( sfx heart_slow )
( light crack )
( crack )
( shake )
INES: Cole? What is that?
HIM: Run. Everybody, run!
( LENA idle_nervous_01 )
LENA: Cole! Give me your hand!
- (take her hand) {hum+2}
  LENA: I've got you! I've always got you!
- (push her away from it) {hum+3}
  LENA: No! We stay together! Give me your hand!
( shot 0.6 1.5 -2.4 0 1.35 0 )
LENA: Don't let go! Whatever you do...
( shake )
( sfx crack_open )
( fade )

=== p07 | The other side | harbour_stop
? The crack pulled you all through. Lena's in here somewhere. Find her.
$ 0
= On the other side, people were forgetting their own names. A Shade touched Cole, and its cold turned into fire in his hands. He found Lena. Then he came out of a wall, alone.
~ other
*
( rain off )
( high )
( HIM idle_nervous_01 )
-- This is the other side of the crack. It looks like Harbour Street, but nothing moves. The clocks have stopped at 18:41, and the rain hangs in the air.
HIM: Lena? Lena!
-- Further up the road, people were calling out. They weren't calling for help. They were calling their own names, over and over, because they'd begun to forget them.
HIM: Keep talking! I'm coming!
> race 75 at harbour_far | Run towards the voices
* SHADE
( SHADE idle_look_around_01 )
SHADE: Cold. So cold. What was I called?
HIM: I don't know. I'm sorry. Please, stay back!
SHADE: Then give me... your name.
( shake )
( SHADE touch chest )
( wide )
-- It put its hand on his chest, and his heart slowed down. Forty beats a minute. Twenty. Eleven.
-- It should have killed him. But some of that cold stayed inside him, and there it turned into something else.
( sfx crack_open )
( HIM idle_shake_arms_01 )
HIM: What is this? My hands... my hands are burning!
- (let it burn) {-ordinary, rift, hum-2}
  -- He let it out. And it felt good. He never liked to admit that part.
- (hold it back) {-ordinary, rift, hum+2}
  -- He tried to hold it in. It came out anyway, and the whole street went white.
> fight bb at harbour_far | You've got fire in your hands. Q throws it.
> fight bbb,bb at harbour_far | More of them! Hold Tab to choose another power
> go harbour_stop | Find Lena: back to the tram stop!
* LENA
( tender )
LENA: There you are! What took you so long?
HIM: Give me your hand. I think I know the way out.
( LENA gestic_talk_sad_01 )
LENA: Cole, your hands are on fire.
HIM: I know! I'll explain later!
LENA: You're so cold. Come here. Hold on tight, like at the harbour.
HIM: Don't let go.
LENA: Me? Never.
( shot 0.6 1.5 -2.4 0 1.35 0 )
( wait 1 )
( fade )
-- For a long time, he told the next part wrong. He said, 'I had her hand, and then I didn't.' I never corrected him. Some things a man has to remember by himself.
-- He walked out of a wall behind the fish market, alone, in wet shoes. He thought it was still Saturday.
( light dusk )
> put hospital | ...
