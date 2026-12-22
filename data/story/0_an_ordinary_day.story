// The prologue: the last ordinary day. He has no powers yet (flag "ordinary", taken away in p07).
// The narrator is Otto Falk (m17): the old man on the bench whom nobody asks.
=== p01 | Saturday | flat
? One ordinary day. You've no idea yet how much you'll miss it.
$ 0
~ crack
> put harbour_stop | ...
* LENA
( rain on )
( shot 3.5 1.7 -4.5 -0.5 1.3 0.5 )
-- Doors. People think a story starts with a hero. It doesn't. It starts with a door that somebody left open.
-- This one was on Harbour Street, and it opened on a Saturday.
( crack )
( shake )
LENA: Don't let go. Cole? Whatever you do, don't let go!
( shot 0.6 1.5 -2.4 0 1.35 0 )
HIM: I've got you. I've got you!
-- He hadn't, though.
( sfx crack_open )
( fade )
( rain off )
( light day )
> put flat | ...
*
( mark HIM bed )
( shot -1.5 2.0 0.5 -3.4 0.9 -1.6 )
( HIM sit_chair_idle_waiting_01 )
HIM: LENA!
( wait 1.2 )
HIM: ...Okay. Okay. Just a dream. You're in bed. That's your bed. That's your terrible wallpaper.
-- That's him. Cole. Twenty-nine, two rooms, one plant. He's never thrown a fireball in his life. Give it till dinnertime.
( sfx phone_buzz )
( mark HIM window )
( HIM cell_phone_textmessage )
( shot 0.6 1.6 -0.6 1.6 1.45 2.0 )
HIM: 'Eighteen forty. Harbour Street. Onions. If you're late I'm telling everyone about the swan.' Good morning to you too, Lena.
- (write back) I'm never late. {reply_late}
  HIM: 'Liar,' she says. That took her two seconds. She had it typed already.
- (write back) Which onions? {reply_onions}
  HIM: 'ROUND ones.' Helpful. Really helpful.
- (write back) You promised never to mention the swan. {reply_swan}
  HIM: 'I promised Mum. Mum's dead.' ...Wow. Okay. Good morning.
-- Once a year they made their mother's onion soup, in their mother's kitchen, badly. This was the day for it.
> find 3 at flat | Look round your flat
+ The plant. Lena gave it to me. She said it can't be killed. I'm proving her wrong, slowly.
+ Us two at the harbour. I'm six, she's thirteen, and she's got me by the hand. She's always got me by the hand.
+ My umberella. One rib's broken. It'll do. It isn't going to rain.
*
( sfx phone_ring )
( HIM cell_phone_talk_01 )
HIM: Jonas. It's nine in the morning. Who died?
-- 'Nobody,' says Jonas. 'I'm bored. Park, eleven o'clock. Bring your arms.'
- You just want to lose at pull-ups again. {bet_on}
  -- 'I had a cold!' 'You had a cold for a year?' 'It was a long cold.'
- I've got errands. Onions. It's a whole thing. {bet_on}
  -- 'So get your onions, and THEN come and lose. I can wait. I'm a policeman, waiting's the whole job.'
HIM: Eleven. Fine. Loser buys.
> go flat_door | Go out. It's a nice day.
> put home | ...

=== p02 | Round ones | market
? Onions for Mum's soup. The market's just up the road.
$ 0
* VASSIL
VASSIL: No.
HIM: I haven't said anything.
VASSIL: You've got a face like a man with no list. You'll say 'some onions', you'll buy three, you'll be back in ten minutes. What's it for?
HIM: Soup. My mum's. Once a year.
VASSIL: Ah. That's not onions, that's church. How many people?
- Two. My sister cooks, I cry. {hum+1}
  VASSIL: Good system. My wife cooked, I cried, thirty years. Then she stopped cooking, and I didn't stop.
- Just give me round ones. {hum+0}
  VASSIL: ROUND ones. He wants round ones. Oh, I'll remember this. This is my whole week.
VASSIL: Come on, hands out. I don't pack, I throw. You drop it, you bought it.
> play 5 at market | Catch what Vassil throws: press E when the rings meet
* VASSIL
VASSIL: Not bad! You could work here. The pay's terrible and I shout.
HIM: What do I owe you?
VASSIL: For church? Go away. Tell your sister, slowly, in butter. SLOWLY.
* MAPMAN NIA
( NIA idle_waiting_01 )
MAPMAN: Excuse me. Sorry. You look like you're from here. Harbour Street, the tram stop, is that busy at all? Of an evening?
HIM: Saturdays? The 18:40, maybe ten people. I'll be on it. Why?
MAPMAN: Oh, it's a survey. Trams. Very dull. Ten people... And you'd be the eleventh.
- You can count me twice, I'll have onions. {hum+1}
  MAPMAN: Ha. No. Once will do.
- What sort of survey? {hum+0}
  MAPMAN: The sort where one hopes that nothing comes of it. Really. One does hope.
-- He made a little cross on his map. With a pencil. He was very polite, Cole told me later. That's what bothered him most.
( look NIA )
-- And on the wall behind them sat a girl, throwing a coin. It went up. It stayed up a bit too long. Then it came down. Cole decided he'd blinked.

=== p03 | A long cold | gym
? Jonas is at the open gym in the park, warming up. He thinks that helps.
$ 20
* JONAS OTTO
( OTTO sit_chair_idle_relaxed_01 )
JONAS: There he is! You brought onions. To a contest.
HIM: They're my trainer.
JONAS: I've been practising, you know. I've got a bar at home now, in the bathroom door.
HIM: How's that going?
JONAS: I haven't got a bathroom door any more.
- Then let's not make this last. {hum+1}
  JONAS: Big words. Big words from a man with a bag of vegetables.
- We could just sit down, like adults. {hum+1}
  JONAS: We could. And I'd always know I was right. Up you get.
( look OTTO )
-- There's an old man on the bench there. Good coat. You see him? No. Nobody does. It's all right, he's used to it.
> play 9 pull at gym | Beat Jonas: press E when the rings meet
* JONAS
( JONAS idle_nervous_01 )
JONAS: Don't... say... anything.
HIM: I didn't say anything.
JONAS: You were about to. You had the eyebrows.
HIM: How's the cold?
JONAS: I hate you. You're my best friend and I hate you. Coffee's on me. ...I can't lift my arms, you'll have to get my wallet out.
- You drive like that? You're on duty in ten minutes! {hum+1}
  JONAS: I'm on duty in ten... oh God. OH God. Drive me. Can you drive me? Brandt eats people.
- Come on, old man. I'll drive you to work. {hum+2}
  JONAS: I'm thirty-one. ...But yes. Please. I can't feel my hands.
> escort JONAS calm at station | Take Jonas to the police station: grab a car (F)
+ JONAS: You could just apply, you know. The police takes anybody. It took me.
+ HIM: I'd have to cut my hair and stop having opinions.
+ JONAS: You haven't got opinions. You've got moods.
+ JONAS: Did you see the news? Another one of those cracks. North side. Eight people, gone. Pop.
+ HIM: Thought that was a gas thing.
+ JONAS: That's what we're supposed to say, yes.
+ HIM: ...Jonas?
+ JONAS: I'm only saying. If the air ever goes funny in front of you, run. Don't look. Don't film it. Run.
* JONAS
JONAS: Eight minutes. In that traffic! I'd have to arrest you if I wasn't so late.
HIM: Dinner this week?
JONAS: Thursday. I'll cook.
HIM: No.
JONAS: I'll ORDER. Say hi to Lena for me. Not weirdly. Just... hi.
- Eleven years, Jonas. Ask her out. {jonas_crush, hum+1}
  JONAS: I'm waiting for the right moment! Next week. Next week I'll ask her. There's no rush, is there?
- I'll say it as weirdly as I can. {hum+1}
  JONAS: That's fair. You'd be a bad friend otherwise.
-- He left the car door open. He always leaves doors open. Lena shouts at him for it. Remember that, it'll matter.

=== p04 | A walk with Lena | cafe
? Lena's got half an hour before work. She wants cake, and to tell you what you're doing wrong.
$ 0
* LENA
LENA: You've got the onions! He's got the ONIONS. Who are you, and what have you done with my brother?
HIM: They're round.
LENA: They're so round. I'm so proud. Come on, walk with me. I've been sitting since six.
( stroll )
LENA: So. Tell me something. Not 'fine'. I'll know if it's 'fine'.
HIM: I had that dream again. Somebody's got my hand, and then they haven't.
LENA: That's not a dream. That's you, aged six, at the harbour. You ran after a swan and went straight off the edge.
HIM: And you caught me.
LENA: By one hand! I was thirteen! I weighed as much as the swan! And you know what you said, hanging there? You said, 'Don't tell Mum.'
- You never did, either. {hum+2}
  LENA: No. I've got that one saved up. It'll be at your wedding.
- I don't think I ever said thank you. {hum+3}
  LENA: God, don't start now, I've got a shift. ...You're welcome, idiot.
LENA: And the job thing? Did you ring them?
HIM: I'm between things.
LENA: You've been between things since school. You're not between things, Cole. You're standing next to things, watching them go by.
- Maybe I'm waiting for something to happen. {hum+0}
  LENA: Well, don't. Things that happen are horrible. Go and DO one. A small one. Start with laundry.
- You're right. I know you're right. {hum+2}
  LENA: Write that down. Put the date on it. I want it framed.
( LENA idle_touch_hair_01 )
LENA: How's Jonas? Does he still leave every door open behind him?
- He says hi. Weirdly. {hum+1}
  LENA: Does he. ...Good weirdly or police weirdly? No, don't tell me. What's he look like in the uniform? NO. Don't tell me.
- He lost at pull-ups and can't move his arms. {hum+1}
  LENA: Ha! Poor thing. Somebody should look after him. Somebody. I'm just saying it, into the air.
( stroll off )
LENA: Right. That's me. Harbour Street, eighteen forty. We get off at the yellow house, you chop, I give orders.
HIM: Bring a coat. It's going to be cold in that kitchen.
LENA: My coat's at YOUR place, since Easter. Leave it on the hook, it makes you look like you've got visitors.
-- She walked off backwards for a bit, waving. She did that. You can only do that if you're sure that the street behind you is still there.

=== p05 | Velvet | club
? Hours to kill before the tram. There's a club on the corner that opens in the afternoon. Bad idea. Go on.
$ 15
~ dusk
* INES
( music club )
INES: You're holding a bag of onions.
HIM: You're holding your shoes.
INES: They hurt. What's your excuse?
- They're for my sister. {hum+1, ines_kind}
  INES: That's either the sweetest thing I've heard all week or a really weird alibi.
- They're for luck. {hum+1}
  INES: Is it working?
  HIM: I've been here one minute and you're already talking to me.
  INES: ...Okay. Okay! He's quick. I didn't see that coming, not with the vegetables.
- I'd offer you one, but we've only just met. {hum+1}
  INES: Ha! No, you've got to buy a girl a drink first. THEN the onion.
INES: Ines. I dance here Fridays, and I dance here Saturdays because I'm bad at going home.
HIM: Cole. I don't dance at all.
INES: Everybody says that, and then there's a song. Shoes off, Cole.
- What, now? In front of everybody? {hum+0}
  INES: Look around. There's nine people and one of them's asleep. This is the best chance you'll ever get.
- If I break a toe, you're carrying the onions. {hum+1}
  INES: Deal. And I'm a woman of my word. Come here.
> play 8 dance INES at club | Dance: press E on the beat
* INES
( music off )
( INES gestic_laugh_loud )
INES: You're terrible! You're so terrible, and you didn't stop! D'you know how rare that is?
HIM: I counted. The whole time. Out loud, I think.
INES: You did. It was very sexy. 'Three, four, sorry, three.'
( stroll )
HIM: So what do you do when it isn't Friday or Saturday?
INES: I'm learning to be a nurse. Nobody here knows, so don't ruin me. What do you do?
HIM: At the moment I'm standing next to things, watching them go by. That's a quote.
INES: Who said that?
HIM: My sister. An hour ago.
INES: I like your sister. ...So go on, then. Here's a thing. It's going by.
- Have dinner with me. A real one. Tomorrow. {hum+3, ines_date}
  INES: Tomorrow. Yes. ...Yes! And you bring nothing round.
- I'm really bad at this bit. {hum+2}
  INES: I know. I'm watching you be bad at it. It's going great.
- You've got glitter on your nose. {hum+2, ines_date}
  INES: It's structural. If you take it off, I collapse. ...You can take it off tomorrow. Dinner?
INES: Oh, no. What time is it? I've got to get the 18:40. If I miss it I'm walking home in THESE.
HIM: The 18:40? From Harbour Street?
INES: Don't tell me.
HIM: I've got a tram to catch.
INES: Then I'll see you on the platform, onions.
( stroll off )
-- She went ahead, barefoot, with her shoes in her hand. She turned round twice. I'd like you to remember her name. It's Ines. It'll be important that somebody does.

=== p06 | The 18:40 | station_yard
? Pick up Lena and be at Harbour Street in time for the tram. For once in your life.
$ 0
~ dusk
* LENA
LENA: You're early. You're EARLY. Is it the end of the world?
HIM: Funny. Get in, I'll find us a car.
LENA: You haven't got a car.
HIM: I'm borrowing one.
LENA: Cole!
HIM: There's a policeman who owes me one!
> escort LENA calm at harbour_stop | Get to the tram stop on Harbour Street with Lena
+ LENA: You smell of a nightclub. It's six in the evening. Why do you smell of a nightclub?
+ HIM: I danced. With a person. In front of people.
+ LENA: YOU did? Where's my phone? What day is it? I need to tell somebody.
+ HIM: Her name's Ines. We're having dinner.
+ LENA: Look at you! One day of errands and he's got a life.
+ LENA: Mum would've loved this, you know. Us two, being late together.
+ HIM: We're not late.
+ LENA: Give it time.
* LENA INES OTTO
( rain on )
( wide )
LENA: And here comes the rain. You said it wasn't going to rain.
HIM: And that's why I've brought the umberella.
( LENA gestic_laugh_low )
LENA: Say that again.
HIM: Umberella. What?
LENA: UmbERella?
HIM: Yes? That's what it's... that's the word. Isn't that the word?
( LENA gestic_laugh_loud )
LENA: Twenty-nine years! Nobody told you! I've been saving it! Mum knew! Mum KNEW!
( shot 1.8 0.95 -1.9 0 0.8 0 )
-- She laughed so hard that she had to sit down on the kerb, in the rain, in her good trousers. If you ever have to pick one minute to keep, pick one like that.
- I hate this family. {hum+3}
  LENA: There's only two of us!
  HIM: And I hate both.
- Umbrella. Um-brel-la. No. That sounds WRONG. {hum+3}
  LENA: Oh, stop, stop, I can't breathe...
( look INES )
INES: Is this her? Is this the sister? I already love her.
LENA: Is this HER? Cole! She's far too good for you!
( look OTTO )
-- Eleven people at that stop. A nurse with her shoes in her hand. A father, two boys. A woman with a cello. And an old man, waiting for nobody, who only came to see if the roof still kept the rain off. He'd built it, you see.
-- At 18:39 he went across the road for a paper. He's had some time to think about that.
( wait 1 )
LENA: Do you hear that?
HIM: Hear what?
LENA: The rain. It's stopped making a noise.
( sfx heart_slow )
( light crack )
( crack )
( shake )
INES: Cole? What is that? What IS that?
HIM: Run. Everybody, RUN!
( LENA idle_nervous_01 )
LENA: Cole. My hand. Give me your hand!
- (take her hand) {hum+2}
  LENA: Got you. I've got you. I've ALWAYS got you.
- (push her away from it) {hum+3}
  LENA: No! No, you don't! Together, or not at all! Give me your HAND!
( shot 0.6 1.5 -2.4 0 1.35 0 )
LENA: Don't let go. Whatever you do...
( shake )
( sfx crack_open )
( fade )

=== p07 | The other side | harbour_stop
? It's 18:41. It's been 18:41 for a very long time.
$ 0
~ crack
*
( rain off )
( high )
( HIM idle_nervous_01 )
-- It isn't dark in there. That surprises everybody. It's Harbour Street. It's 18:41. It's been 18:41 for a very long time.
HIM: Lena? ...LENA!
-- No wind. No trams. The rain's hanging in the air, like beads on a string. And somewhere up the road people are calling out names. Their own names. Louder and louder, as if they were losing them.
HIM: I can hear you! Keep talking! I'm coming!
> race 75 at harbour_far | Run towards the voices
* SHADE
( SHADE idle_look_around_01 )
SHADE: Co... ld. So cold. What was I... called? What was I called?
HIM: I don't know. I'm sorry. I don't know! Stay back!
SHADE: Yours. Give me YOURS.
( shake )
-- It put its hand on his chest. It was looking for his name. And his heart, which had never done anything special in its life, slowed down. Forty. Twenty. Eleven.
-- And something in there, something very old, looked at this boy with his bag of onions. And it moved in.
( sfx crack_open )
( HIM idle_shake_arms_01 )
HIM: What... what is this? My hands. My HANDS!
- (let it burn) {-ordinary, rift, hum-2}
  -- Oh, he let it burn. Wouldn't you?
- (hold it back) {-ordinary, rift, hum+2}
  -- He tried. You can't hold back a sneeze, either. The street went white.
> fight bb at harbour_far | You've got fire in your hands. Q throws it.
> fight bbb,bb at harbour_far | More of them! Hold Tab to choose another power
> go harbour_stop | Lena! Back to the stop!
* LENA
( tender )
LENA: There you are. Took you long enough.
HIM: Give me your hand. I know the way out. I think I know the way out.
( LENA gestic_talk_sad_01 )
LENA: You're on fire a bit. Did you know?
HIM: I know! Come ON, Lena!
LENA: Your hand's freezing. Come here. Hold on tight. Like at the harbour.
HIM: Don't let go.
LENA: Me? Never.
( shot 0.6 1.5 -2.4 0 1.35 0 )
( wait 1 )
( fade )
-- What happened then he told wrong for a long time. He said, 'I had her hand, and then I didn't.' I let him say it. You don't correct a man about a thing like that. You wait till he gets there by himself.
-- He walked out of a wall behind the fish market, alone, with wet shoes. He thought that it was still Saturday.
( light dusk )
> put hospital | ...
