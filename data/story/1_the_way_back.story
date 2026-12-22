// Act one: The way back. How to write these: story/story_book.gd
// The narrator (Otto Falk) speaks of Cole as "he", never "you". He says what happened, not what it means.
// What the player must know, in this order: Cole's fire costs him memories (m01, m06); Shades keep things
// (m02) and used to be people (m03, m08); Meridian knows where cracks open (m04, m05); Lorne wants a
// door (m07). Lines after "=" are the recap for the page "The story so far".
=== m01 | What came back | hospital
? Three weeks after the tram stop, Cole is back, alone. A doctor wants to know how.
$ 40
= Cole walked out of a wall behind the fish market, three weeks after the crack took him. Lena didn't come out. In there a Shade touched him, and since then he can throw fire. Dr Maya Lindqvist found the price: every time he uses it, his heart beats slower.
~ dusk
* MAYA
## I.  THE WAY BACK
-- City Hospital, that same evening. Cole thought he'd been gone for an hour. He'd been gone for three weeks.
MAYA: I'm Dr Lindqvist. Maya. Sit still, please, I want to look at your eyes again.
HIM: Is something wrong with them?
MAYA: They don't react to light. And your heart beats eleven times a minute. It should be about seventy.
HIM: I feel fine.
MAYA: I know. That's what worries me. How do you feel, really?
- Cold. All the time. {hum+2}
  MAYA: I believe you. I've given you four blankets, and your hands are still like ice.
- Where's my sister? Where's Lena? {hum+2}
  MAYA: I'm sorry. Nobody else came back. You're the only one, not just today. The only one ever.
- Strong. I feel really strong. {hum-2}
  MAYA: I noticed. You bent the rail of my bed while you were asleep.
MAYA: Can you tell me what happened at the tram stop?
HIM: There were eleven people. My sister. And Ines, I'd only met her that afternoon. The air tore open, and it pulled us all in.
MAYA: We call that a crack. What's on the other side?
HIM: It looks like our street, but it's dead. The people in there were shouting their own names. They were forgetting who they were.
( shake )
MAYA: What was that? Thunder?
( crack )
HIM: That's a crack. Get everybody away from the windows!
> fight bb at hospital | Shades are coming out of the crack. Protect the hospital
* MAYA
MAYA: You threw fire. Out of your bare hands!
HIM: One of those things touched me, on the other side. Since then I can do this.
( MAYA idle_nervous_01 )
MAYA: Give me your wrist. ...Nine. It was eleven before you did that. Cole, every time you use that fire, your heart gets slower.
HIM: And if it stops?
MAYA: Then you'll be like them, I think. Cold, and nobody at home.
- Then I'll be careful with it. {hum+1}
  MAYA: Please do. And come and see me. I want to keep counting.
- It saved your patients. {hum-1}
  MAYA: It did, and I'm grateful. I'm still writing down the nine.
MAYA: There's a policeman outside. Jonas something. He's come here every day for three weeks, in case somebody found you. I think he sleeps in his car.
> go ambulance | Your friend Jonas is waiting outside
* JONAS
JONAS: Cole! Oh, thank God. Don't hug me. If you hug me, I'll cry, and I'm in uniform.
HIM: You look terrible, Jonas.
JONAS: I look terrible? You've been dead for three weeks! We had a memorial. I gave a speech and everything!
HIM: Lena was with me. She was holding my hand.
( JONAS idle_touch_face_01 )
JONAS: I know. There's a camera at the tram stop. You can see her holding on to you. Then the picture goes white.
- I think she let go. {know_letgo}
  JONAS: Lena? Never. Do you remember it?
  HIM: No. I remember her hand, and then I remember the fish market. There's nothing in between.
- I'm going back in to get her. {vow}
  JONAS: Nobody goes into a crack on purpose! ...You mean it. All right. But not tonight.
- Do you think she's dead? {hum+1}
  JONAS: Everybody says so. But everybody said that about you, too.
JONAS: Come on, I'll walk you home. I kept your flat for you. I paid the rent and I watered the plant. The plant died. I'm sorry.
> escort JONAS at home | Walk home with Jonas
+ JONAS: It's been bad since you went. There's a new crack every few days now.
+ HIM: And those things that come out of them?
+ JONAS: Shades. That's what people call them. Nobody knows what they are.
* JONAS
JONAS: Here we are. Everything's where you left it. Lena's coat's still on the hook. I didn't know if I should take it down.
HIM: Leave it there. She'll want it.
JONAS: My captain would like to talk to you. Brandt. She's in charge of the cracks now. She's strict, but you can trust her.
HIM: Tomorrow.
JONAS: Tomorrow. And Cole? When you burned those Shades today, you were smiling. I don't think you noticed.
( JONAS away )
-- Jonas went home. He left the door open behind him, as always. This time nobody was there to shout at him for it.

=== m02 | The crack desk | station
? Captain Brandt collects everything the police know about the cracks. Go and see her at the station.
$ 90
= Captain Brandt told Cole the numbers: forty-one cracks since October, two hundred and six people missing. At a fresh crack he saw that Shades collect shoes and photographs, as if they remembered something. A company called Meridian always gets to the cracks before the police do.
~ day
* BRANDT JONAS
BRANDT: So this is the man who came back. I expected somebody taller.
JONAS: Captain, please.
BRANDT: Sit down. I'll tell you what I know, it won't take long. The first crack opened last October. Since then there've been forty-one. Two hundred and six people are missing. One has come back, and that's you.
HIM: What are they? The cracks?
BRANDT: I don't know. I was hoping you'd tell me. What do you want from us?
- Help me find my sister. {hum+2}
  BRANDT: Good. People who come for money leave when it gets dangerous. You won't.
- I want to burn every Shade there is. {hum-3}
  BRANDT: Careful. I've had officers like that. They didn't last.
- I want to know what happened to me. {hum+1}
  BRANDT: Then we want the same thing.
BRANDT: Our bullets don't hurt the Shades. Your fire does. So here's my offer. You help me at the cracks, and I'll tell you everything I find out about the people in them.
HIM: All right. Where do I start?
BRANDT: At the north crossing. There was a crack there three hours ago. Have a look round, and tell me what my officers have missed.
> find 3 at corner_north | Look for clues at the north crossing
+ Shoes. Four pairs, side by side, with the laces tied. A monster didn't do that.
+ There's a handprint in the frost on this wall. It's a normal hand. Somebody leaned here for a long time.
+ A photograph of a man and his dog. It's freezing cold. A Shade was carrying this!
> fight bbb,ba at corner_north | The Shades have come back for the photograph
* SHADE
( HIM hold photo )
( SHADE touch photo )
( wide )
-- The last Shade didn't attack him. It reached past him, for the photograph. It got one finger on it, and then it was gone.
( gone SHADE )
( HIM hold nothing )
HIM: Jonas? Are you on the radio? It didn't want me. It wanted the picture.
-- Jonas didn't answer for a moment. Then he said, 'Come back to the station, Cole. Tell her that.'
> go station_yard | Tell Brandt what you've found
* BRANDT
BRANDT: Shoes and photographs. So they collect things. Why?
- I think they remember something. {hum+3, suspects}
  BRANDT: Don't say that in front of my officers. They have to shoot at them tomorrow. ...But write it down for me.
- They're animals. Animals collect things. {hum-2}
  BRANDT: Maybe. It would be easier. But I've never seen an animal tie a shoelace.
- I don't know yet. {hum+1}
  BRANDT: Good. In this building everybody always knows everything. Find out.
BRANDT: One more thing. There's a company called Meridian. The city pays them to put fences round the cracks. They're always there before us. Always.
HIM: How can they be there before you?
BRANDT: That's my question, too. Keep your eyes open. If you see the name Meridian, I want to hear about it.

=== m03 | The cold house | adler
? Ruth and Henrik Adler have a Shade in their cellar. It doesn't attack anybody. It hums.
$ 60
= A Shade was living in the cellar of Ruth and Henrik Adler. It hummed a lullaby, and it knew the way in through the window, like their son Emil, who disappeared in March. Cole began to suspect what Shades really are.
~ dusk
* RUTH HENRIK
RUTH: You're the young man from the news! Come in, come in. Mind the bucket, everything drips since it got so cold.
HENRIK: He isn't here for tea, Ruth.
RUTH: He can still have tea. I'm Ruth Adler, and this is my husband, Henrik.
HENRIK: There's one of those Shades in our cellar.
HIM: How long has it been there?
RUTH: Eleven days.
- Eleven days? Why didn't you call the police? {hum+1}
  HENRIK: She wouldn't let me!
- Has it hurt you? {hum+2}
  RUTH: No. It hasn't touched anything. Well, it folded the laundry.
RUTH: It hums, you see. Every night. I know that tune, and I can't think where from. It's driving me mad.
HENRIK: She sits on the cellar stairs and listens to it! In her nightgown! It could kill her!
RUTH: If it wanted to kill me, Henrik, it's had eleven days.
( HENRIK idle_nervous_01 )
HENRIK: Please, find out what it wants. It got in from the back lane, through the cellar window. Our son Emil always climbed in there when he'd forgotten his key.
> find 4 at adler | Look round the back of the house
+ The cellar window. It's open, but it isn't broken. Whoever did this knew that you have to lift it a little.
+ There's a key under the flowerpot. The Shade didn't know about the key. It only knew the window.
+ Pencil marks on the wall. Emil, six years old. Emil, nine. Emil, thirteen. They measured him every birthday.
+ And there's a new mark, much higher up. It's scratched in, and it's ice cold. The Shade measured itself!
* SHADE
( light crack )
-- It was standing between the washing lines. It was as tall as a grown man, and it was humming a lullaby. Always the same bit. It had forgotten how the song ended.
HIM: Emil?
SHADE: ...Em... il.
HIM: Is that your name? Are you Emil?
SHADE: ...Em... il?
- (hold out your hand) {hum+4, emil_kind}
  -- It looked at his hand for a long time. Then it touched it, very carefully, with one finger.
- (get ready to fight) {hum-3}
  -- It saw his fists come up. It didn't run away. It only looked sad, if a Shade can look sad.
( crack )
-- Then another crack opened behind it, and the Shades that came out of that one weren't humming.
> fight bba,bb at adler | More Shades! Keep them away from the house
* SHADE
-- The humming one was still there. All through the fight, it had stood in front of the cellar stairs. It had been protecting Ruth.
SHADE: ...Cold. Mama. Cold.
- (let it go) {hum+3, emil_free}
  -- Cole stepped aside. It walked into the dark at the end of the lane. It was still humming.
- (end it, quickly) {hum-6, emil_dead}
  -- He made it quick. It didn't defend itself. A door key fell on the stones where it had stood.
( light dusk )
* RUTH HENRIK
RUTH: It's stopped humming. Is it gone?
HENRIK: What was it?
HIM: Where's your son now? Where's Emil?
-- For a moment nobody said anything.
RUTH: He went out to buy light bulbs, in March. He never came home. Why do you ask?
- No reason. It was only a Shade, Mrs Adler. {lied_ruth}
  RUTH: Only a Shade. I see. ...You're a kind boy, but you're not a good liar.
- I'm not sure yet. When I am, I'll tell you. I promise. {hum+2, promised_ruth}
  HENRIK: Sure of what?
  RUTH: Leave him, Henrik. He's promised.
-- When he left, she was standing at the window, and now she was humming. She'd remembered where she knew the tune from. She used to sing it to Emil.

=== m04 | One-man crane | site
? A crack opened under Bram Dekker's building site. Four of his men are buried there.
$ 120
= Cole dug four builders out of a pit. One of them, Milo, no longer knew who he was: he'd been too close to the crack for too long. Cracks take people's memories. And Bram found a Meridian paper with the date of the crack on it, printed before the crack opened.
~ day
* BRAM
BRAM: You! You're the one with the fire! Can you lift things as well?
HIM: What do you need lifted?
BRAM: A crane! The ground opened at noon, and my crane fell into the hole. Four of my men are under it!
HIM: Where are the rescue people?
BRAM: Behind that fence! Meridian won't let them through. And listen to this. They put up the fence this morning. The hole came at noon! How did they know?
- Let's get your men out first. {hum+2}
  BRAM: Yes. Yes! Finally, somebody with sense!
- What will you pay me? {hum-3, greedy}
  BRAM: Pay? They can't breathe down there! ...You'll get your money. But I'll remember that you asked.
> play 8 lift at site_pit | Lift the girders one by one: E when the rings meet
* BRAM
BRAM: That's three! Three of them! Where's Milo? He's the youngest. He's the one who's always singing!
HIM: There's a hole under that slab. Something's moving in there.
BRAM: Milo?
HIM: No. Get back!
( crack )
> fight bba,bbb at site_pit | Shades in the pit
> play 6 lift slab at site_pit | Milo's under the last slab: E when the rings meet
* BRAM MILO
( MILO at 0.9 -1.7 )
( MILO lie )
( shot -0.9 1.7 0.9 0.6 0.5 -1.6 )
BRAM: He's breathing! Milo! Milo, you idiot, say something!
( shot -0.3 1.35 -0.2 0.9 0.2 -1.8 )
-- The young man opened his eyes. He looked at Bram politely, the way you look at a stranger. 'I'm sorry,' he said. 'Do I know you?'
( BRAM idle_touch_face_01 )
BRAM: It's me. It's Bram! I danced at your wedding, six weeks ago!
HIM: He was lying right next to the crack. It took his memories.
BRAM: All of them? Will they come back?
- I don't know. I think it starts with your name. {hum+2, suspects}
  BRAM: Then I'll tell him his name. Every day, until he's sick of it.
- He'll need people who know him. {hum+1}
  BRAM: He's got us. He's got a wife. He's got more people than he can stand.
BRAM: Here, take this. The wind blew it over from Meridian's fence. It's got today's date on it, and the time. Look when it was printed. Last Tuesday!
HIM: They knew a week ago.
BRAM: They knew, and they didn't tell me. Take it to the police. To somebody honest.
> carry papers at station | Bring the Meridian paper to Captain Brandt
* BRANDT
BRANDT: 'Site 42. Opening expected at twelve noon.' They write it down like a train timetable.
HIM: So they knew it was going to happen.
BRANDT: Either they knew, or they made it happen. And I can't prove either one with a single sheet of paper. There must be more of these. I'll look for them.
HIM: And I?
BRANDT: You be careful. You've just become a problem for some very rich people.

=== m05 | The girl with the coin | corner_west
? Somebody's been following Cole for three days. She's fast, and she can walk on walls.
$ 70
= Nia was inside a crack for four seconds, and since then she can make things float. Meridian has a list of people like her and Cole, who came out and still know their own names. A man called Kess looks after that list. He looked at his watch, and then a crack opened.
~ day
* NIA
( NIA at 1.5 -10 )
( shot 0.9 1.7 1.9 0.9 1.2 -9 )
-- She was across the street, in a dark jacket. It was the third time that day. She was looking at everything except him.
HIM: Hey! You can come over, you know!
( NIA away run )
-- She ran. She was faster than anybody he'd ever seen.
> tail NIA at corner_north | Follow her without being seen
* NIA
NIA: Okay, okay! You've got me. How did you do that? Nobody ever gets me!
HIM: Why are you following me?
NIA: Because of this.
( NIA coin 2.6 11 )
-- She took a coin out of her pocket and let go of it. It didn't fall. Cole had seen that before, at the market, on his last ordinary day.
NIA: I'm Nia. I used to be a bike courier. In January a crack opened right in front of me, and I was inside it for four seconds. Somebody pulled me out by my hood. Since then I can do that.
- So I'm not the only one. {hum+3, nia_friend}
  NIA: That's what I thought, when I saw you on the news! I nearly cried. I've been so alone with this.
- Are you cold, too? {hum+2, nia_friend}
  NIA: ...Yes. All the time! I wear a jacket in bed. You're the first one who's asked.
- What else can you do? {hum-1}
  NIA: Wow. No 'hello', no 'how are you'. You sound just like the Meridian people.
HIM: What does Meridian want from you?
NIA: They've got a list. Everybody who was in a crack and came out again and still knows their own name. It's a really short list. You're at the top.
HIM: Who has it?
NIA: A man called Kess. He works for the big boss. He'll be at the south crossing in two minutes. I can't get there that fast, but I've heard you can fly.
> race 115 at corner_south | Get to the south crossing before Kess leaves (H: fly)
* KESS
KESS: Mr Cole. You're early. I like that. My name's Kess. I work for Viktor Lorne, the owner of Meridian.
HIM: Have we met?
KESS: I have a very ordinary face. People often ask me that.
HIM: You've got a list. Where is it?
KESS: In my head. It's safer there.
- Leave Nia alone. {hum+2}
  KESS: She's ill, and it's getting worse. We've got doctors. But I'll pass it on.
- What does Lorne want from us? {hum+1}
  KESS: He wants to know how you did it. Two hundred people went in there and forgot who they were. You walked out and asked for breakfast.
- (grab him by the collar) {hum-2, kess_angry}
  KESS: Careful, that's silk. ...Do you know that your eyes go completely black when you're angry?
KESS: Mr Lorne would like to meet you. You'll get an invitation. And now I'd turn round, if I were you.
( see KESS )
( KESS watch )
-- He looked at his watch. He nodded. And then the crack opened.
( crack )
> fight bbb,bba at corner_south | Shades! Kess knew they were coming
* NIA
NIA: I saw it from the roof! He looked at his watch, and THEN it opened! He knew the exact second!
HIM: The builders' paper had a time on it, too. They don't guess when a crack will open. They know.
NIA: That's really scary. Do you want my number? I think we should stick together. We can be a club. We've got two members.
HIM: It's a terrible club.
NIA: It's the worst club in the world. I'll call you.

=== m06 | Needle and thread | hedda
? Nia knows an old woman who can close cracks. She does it with a needle.
$ 80
= Hedda Moss taught Cole to sew cracks shut. Each time costs him a memory; the first one was a song. She also saw a thread on his hand that leads to the other side. Lena is alive, and she's holding on to something.
~ dusk
* NIA HEDDA
NIA: Hedda, this is Cole. Cole, this is Hedda. She's a bit rude, but she's always right.
HEDDA: You're too thin. Sit down.
HIM: Nia says you can close the cracks.
HEDDA: The small ones. I've been doing it for forty years. There've always been a few. Now give me your hand. No, the other one. The one your sister held.
HIM: I never told you about that.
HEDDA: There's still a thread on it. You can't see it, but I can. It goes through to the other side. And somebody's pulling on it.
- Lena! {hum+3}
  HEDDA: Is that her name? She's strong, your Lena.
- Then she's alive! {hum+2}
  HEDDA: Yes. But she's not coming closer. She's holding on to something in there. I can't see what.
HEDDA: Now listen. Do you know what makes a crack? Grief. When somebody loses more than they can bear, the world gets thin around them, and sometimes it tears.
NIA: But people have always been sad. Why are there so many cracks now?
HEDDA: Because somebody's helping. With machines. I hear them at night, over by Meridian Tower. Thump, thump, thump.
HIM: Can you teach me to close them?
HEDDA: I use wool. You'll have to use what you've got. Every crack you sew shut will cost you a memory. A small one, to begin with.
- And later? {hum+2, warned}
  HEDDA: Later, the bigger ones. So don't sew more than you must.
- Show me how. {hum+0}
  HEDDA: You didn't even stop to think about it. That's what I'm afraid of. All right.
HEDDA: There are two small ones by the old chapel. Practise on those.
> seal 2 at church | Beat the guards, then hold E to sew the cracks shut
* NIA
NIA: You did it! It just closed, like a zip! ...Cole? What did it cost you?
HIM: There was a song. I used to love it when I was twelve. I know that I loved it. But I can't remember how it goes.
- It's only a song. {hum-2}
  NIA: You're saying that, but you should see your face.
- I wish I'd written it down. {hum+1}
  NIA: Then start now. Write things down. Or tell me, and I'll remember them for you.
> go hedda | Tell Hedda that it worked
* HEDDA
HEDDA: So they're shut. What did you lose?
HIM: A song.
HEDDA: I once lost my husband's name. He sat across the table from me, and I had to call him 'you'. For a year. Then he died, and I had to ask the neighbours what to put on the gravestone.
HIM: I'm sorry.
HEDDA: Don't be sorry. Learn from it. Have friends, and tell them your stories. Then they can give them back to you, when you've lost them.

=== m06b | Milo's song | site
? Milo doesn't recognise his own wife. Bram thinks that a song might help.
$ 90
= Milo, the young builder, got one memory back when his wife sang him the song he'd proposed with. So a lost memory can be given back, if somebody who knows it tells it to you.
~ day
* BRAM
BRAM: It's about Milo. He's been in hospital since the accident. He still doesn't know anybody. Not even his wife.
HIM: What can I do?
BRAM: When he asked her to marry him, he wrote her a song. A bad one. He wrote it on a sandwich wrapper. If she sang it to him, maybe something would come back.
HIM: That's a good idea. Why don't you ask her?
BRAM: She doesn't open the door any more. My wife says that she walks round the streets all day, looking for him. I said, but he's in the hospital! And my wife said, 'Not the Milo she's looking for.'
- I'll find her. {hum+3}
  BRAM: Thank you. She's got a grey cardigan. She starts at the Night Café, every day.
- I'm no good at this sort of thing, Bram. {hum-1}
  BRAM: Neither am I. That's why I'm asking you. She starts at the Night Café, every day.
> go night_cafe | Look for Milo's wife near the Night Café
> tail WITNESS at corner_mid | Follow her, but don't frighten her
> find 3 at corner_mid | She's gone! What did she come here for?
+ Old candles on the kerb, one for every evening. This must be where he asked her to marry him.
+ A sandwich wrapper. 'I can't cook, and I can't dance, but I'll be there.' It's the song!
+ There's frost on this wall, in July. She's been leaning here every evening. A crack's starting, right where she stands.
* WITNESS
WITNESS: That's mine! Please, give it back. That's mine.
HIM: Bram sent me. It's about Milo.
WITNESS: The man in the hospital calls me 'miss'. He's very polite. My Milo was never polite. He used to put his cold feet on my back in bed.
( WITNESS gestic_talk_sad_01 )
WITNESS: So I come here. This is where he asked me. I keep thinking that he'll come round the corner. It's got so cold here, have you noticed?
HIM: That isn't the weather. Come away from that wall. Slowly.
( crack )
> fight bbb,bba at corner_mid | Protect Milo's wife
> seal 1 at corner_mid | Sew the crack shut
> escort WITNESS at hospital | Take her to Milo
+ HIM: Hedda says that grief opens the cracks. When somebody can't bear it any more.
+ WITNESS: So that one was mine?
+ HIM: Yes. And you walked away from it. Not everybody does.
* WITNESS MAYA
MAYA: He's awake. He's had some soup. He still doesn't remember anything, I'm afraid.
WITNESS: What do I say to him?
- Sing him the song. {hum+4, milo_song}
  WITNESS: I can't sing.
  HIM: He couldn't either. I've read it.
  -- She went in. They heard her through the door. 'I can't cook, and I can't dance...' Then nothing. And then a man's voice, very quietly: 'But I'll be there.'
- Put your cold feet on his back. {hum+4, milo_song}
  -- She laughed. She took off her shoes and went in. A minute later somebody shouted, very loudly and not politely at all. And then he sang it. 'I can't cook, and I can't dance, but I'll be there.'
MAYA: He remembered a line. One line! Cole, that's never happened before. Nobody's ever got anything back.
HIM: She gave it to him. She remembered it for him.
MAYA: Then it's possible. I have to write this down. I have to write all of this down!

=== m07 | Mr Lorne's invitation | tower
? Viktor Lorne, the owner of Meridian, has invited Cole to his Tower.
$ 60
= Viktor Lorne lost his wife Margarethe in the first crack. He wants to build a door to the other side and bring her back, and he needs somebody who can go in without forgetting who he is. He promises Cole that they'd bring Lena back, too.
~ day
* LORNE KESS
LORNE: Mr Cole. Thank you for coming. I'm Viktor Lorne. You know Mr Kess already.
KESS: We've met.
LORNE: I used to build towers. Now I put fences round holes in the air. It pays better, and I hate it.
HIM: You knew about the crack at the building site. You put up a fence before it opened.
LORNE: Yes. My machines can feel a crack coming, some hours before. We warn the police every time. They lose our letters.
- Four men nearly died there. {hum+3}
  LORNE: I know. I've written to each of them. If the police had read our warning, nobody would have been there.
- I don't believe you. {hum+1}
  LORNE: You don't have to. Ask your captain whether she gets letters from us.
- Why am I here? {hum+0}
  LORNE: Because we've both lost somebody.
LORNE: My wife's name is Margarethe. On the fourth of October she went out on our balcony to water the flowers. That was the first crack. It took the balcony, and it took her. And at night I can hear her, on the other side.
HIM: ...I hear my sister sometimes.
LORNE: I know you do. So I'm building a door. A proper one, that we can open and close. Then somebody can go in, find our people, and bring them out.
HIM: Then why don't you do it?
LORNE: Because everybody I send in forgets who he is, and what he came for. You didn't. You're the only one who's ever come back and still known his own name.
KESS: Five hundred a week. And your sister.
- I don't want your money. But I'll think about the door. {hum+1, door_maybe}
  LORNE: That's all I ask.
- Give me the money first. Then we'll talk. {money+200, hum-4, took_money}
  KESS: There you are. It's always easier when they want something.
- No. Nobody should open that. {hum+2, refused_lorne}
  LORNE: You'll change your mind. I did, the first time I heard her voice.
LORNE: There's a small crack behind the Harbour Café. My people can't close it. Would you? There are families having lunch there.
> seal 1 at east_cafe | Close the crack behind the Harbour Café
> fight bba,bbba at east_cafe | Something bigger was behind it
* KESS
KESS: Eleven seconds. I timed you. The last man who tried that needed nine minutes. Afterwards he asked me what a chair was.
HIM: What last man? You've used other people for this?
KESS: ...I've said too much. Mr Lorne doesn't like it when I talk.
HIM: Who were they, Kess?
KESS: Ask your friend, the doctor. She's been writing letters to our clinic, about some patients. She should stop. That isn't a threat, Mr Cole. I mean it kindly.
