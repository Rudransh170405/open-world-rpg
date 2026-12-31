// Act three: The door.
=== m15 | The yellow house | lena_house
? The thread on Cole's hand has gone tight. Hedda is waiting at the house where he and Lena grew up.
$ 0
= Cole found out what Lena is doing. On the day of the tram stop, the biggest crack of all was opening, and she has been holding it shut from the inside ever since. It was she who pushed him out. If Lorne opens his door, she can't hold it any longer. And Lorne has taken Nia, because he needs somebody who can go in and keep her name.
~ dusk
* HEDDA
## III.  THE DOOR
HEDDA: This was your mother's house?
HIM: Lena's had it since Mum died. I haven't been here since that Saturday.
HEDDA: The thread on your hand is so tight that it's nearly breaking. Your sister's getting tired. I think I know now what she's holding on to.
HIM: Tell me.
HEDDA: A crack always wants to get bigger. The one that took you was the biggest I've ever felt. It should have swallowed the whole harbour. But after one tram stop, it stopped. Why?
- Somebody closed it. {hum+1}
  HEDDA: Nearly. Somebody's holding it closed. From the inside.
- ...Because of Lena. {hum+3}
  HEDDA: Because of Lena. She's in there, and she's holding it closed. All by herself.
HIM: All this time?
HEDDA: All this time. Go inside the house. Remember her, as much as you can. She'll feel it through the thread, and it'll help her. It'll help you, too.
> find 5 at lena_house | Look round the house and remember Lena
+ Her height, on the door frame. She always stood on a book, so that she'd be taller than me.
+ The burnt pan. Mum was ill, so Lena cooked. She was eleven. She's still got the scar on her thumb.
+ All her old tram tickets, in a box. She kept every single one. She said it proved that she'd been somewhere.
+ The photo of the harbour. I fell in, and she had me by one hand. She was thirteen! And she didn't let go.
+ She didn't let go at the tram stop either. I remember it now! She opened my fingers, one by one. She pushed me out.
* LENA
( light crack )
( tender )
( lamp on )
-- The light in the kitchen went on. There hadn't been a bulb in that lamp for years.
LENA: You've got thin.
HIM: Lena? Lena!
LENA: I can't stay long. I'm holding a door shut with my back, and I'm trying to talk to you at the same time. Say something normal. Please.
- I brought my umberella. {hum+6}
  LENA: Oh, you idiot. You lovely idiot! That's good. That'll keep me going for a week.
- You pushed me out! You didn't even ask me! {hum+3}
  LENA: I'm your big sister. I don't have to ask. And I'd do it again.
- I'm coming to get you out. {hum+3, vow}
  LENA: I know. That's what I'm afraid of.
LENA: Listen. There's a man on your side, with machines. He's looking for his wife. Tell him that she isn't here any more. She forgot his name in the spring. She's a Shade now, Cole.
HIM: Lorne. He wants to build a door.
LENA: If he opens a door, I can't hold this one. Then it won't be one street. It'll be the whole city.
HIM: How long have we got?
LENA: He needs somebody who can come in here and still know who they are. He wanted you. You said no. So he's found somebody else. The girl with the coin!
HIM: Nia!
( lamp off )
-- The light went out. For a second the whole kitchen smelled of onions.
( light night )
> race 120 at corner_east | Get to Nia before Meridian does!
> fight bbb,bbb human at corner_east | Meridian's men are outside her house
* 
( put jacket 0.1 -1.6 )
( put coin 0.1 -1.55 )
( shot 0.5 1.25 -0.2 0.1 0.05 -1.6 )
-- He was too late. Her jacket was lying on the pavement, and on the jacket lay her coin. It wasn't floating. It was just a coin.
HIM: Lorne.
( shot 0.3 1.7 1.8 -0.5 3.2 -9 )
-- And all over the east side, the lights grew brighter.

=== m15b | Three grey boxes | corner_mid
? Lorne has Nia. His door needs an enormous amount of power. Take the power away from him.
$ 120
= To stop the door, Cole destroyed the three relays that bring it power. It wasn't enough: Lorne has a fourth one in the Tower. Nia is alive, and she's being held in the pit under it.
~ night
* BRANDT
HIM: Lorne's got Nia. Arrest him!
BRANDT: I've been trying to for an hour. Half the city gets its power from Meridian. The mayor won't let me near him.
BRANDT[took_truck]: And the judge says he needs two days to read those files you brought me. We haven't got two days.
BRANDT[!took_truck]: And the judge wants proof. I told him that a girl's been taken. He wants it in writing.
HIM: Then we'll stop the door ourselves. What does he need for it?
BRANDT: Power. There are three relays, big grey boxes, and all his electricity goes through them. One's at the chapel, one's at the cemetery. We don't know where the third one is.
BRANDT[kess_witness]: Kess told me that. He's talking, now that we've got his daughter out. She's at the café with Rosa. She's teaching her the violin.
- I'll break all three. {hum+1}
  BRANDT: Good. Every minute the door has no power is a minute for Nia.
- Will there be guards? {hum+2}
  BRANDT: Yes. Some of them are only there for the wages. Talk to them, if they'll let you.
> fight bbb,bba at church | The first relay, at the chapel
> play 7 cables at church | Pull out the cables: E when the rings meet
> race 130 at cemetery | Get to the second relay before they're warned
> fight bbb,bbb human at cemetery | The second relay: Meridian's men
* GUARD
GUARD: Stop! Stop, please. I've put it down. Look, I've put it down!
HIM: Where's Nia?
GUARD: In the pit, under the Tower. She's not hurt. I gave her a blanket. She was cold.
HIM: And the third relay?
GUARD: My daughter goes to Harbour School. She drew a picture of you. You've got six arms in it. It's on our fridge, and every morning I walk past it in this uniform.
- Then take the uniform off. {hum+4, guard_free}
  GUARD: ...You're right. You're right. The third one's behind the old fountain, in the Old Park. Go, quickly. I never saw you.
- The third relay! Where is it? {hum-2}
  GUARD: The old fountain! In the Old Park, behind the old fountain! Please don't hurt me!
> play 6 cables at old_fountain | The third relay: E when the rings meet
> hold 60 at old_fountain | The Shades have heard it. Hold out until it's dead
* 
-- The relay stopped, and all the lights on the east side went out. Cole had forgotten how many stars there are.
-- For about a minute he thought that he'd done it. Then the lights in Meridian Tower came on again. All of them.
HIM: He's got a fourth one. In the Tower.
( HIM idle_shake_arms_01 )
-- And then the hand that Lena had held began to hurt. It was pulling him towards the hospital.

=== m16 | The long night | hospital
? Cracks are opening all over the city. The hospital is full, and there are Shades at the door.
$ 200
= In one night seventeen cracks opened. Shades came to the hospital and stood in a queue. Lorne will open his door at midnight, with Nia on a rope. Cole needs help, from everybody he knows.
~ crack
* BRANDT MAYA
BRANDT: Seventeen cracks in two hours! It's Lorne's door. He's warming it up, and everything's tearing.
BRANDT[jonas_witness]: Jonas is outside, directing the traffic. In handcuffs. He asked if he could help, and I couldn't say no.
MAYA: Cole, look out of the window. There are Shades at the main door, and they're not attacking. They're standing in a queue.
HIM: A queue?
MAYA: Like patients. One of them's wearing hospital slippers. I think they want help!
- Let them in. {hum+5, shades_in}
  BRANDT: Let them in? Are you mad?
  MAYA: No, he's right! You give them their names back! Get me the list of missing people, with the photographs! And somebody with a loud voice!
- Keep the doors shut. It's too dangerous. {hum-5}
  MAYA: They used to be people, Cole. You know that. ...All right. All right. I'll shut the doors.
BRANDT: The other ones aren't standing in a queue. They're coming from the chapel and from the crossing. We need an hour. Can you give us an hour?
> seal 3 at church | Sew the cracks at the chapel shut
> fight bbba,bbb at corner_mid | Clear the road for the ambulances
> hold 80 at hospital | Protect the hospital
* MAYA BRANDT
MAYA: Your heart's down to five. Five! You can't close another one. There isn't enough of you left.
MAYA[shades_in]: But come and look at this. We've been reading out the names. At number a hundred and four, one of the Shades put up its hand, like at school. And then it wasn't a Shade any more. Her name's Ines.
-- Ines. The dance club, the glitter on her nose, the 18:40. He'd asked about her on the first day, and nobody had known anything.
MAYA[shades_in]: She's asking for her shoes. And she says that you owe her a dinner.
MAYA[!shades_in]: They're still out there. They haven't even knocked again. They're just waiting.
BRANDT: Cole. There's a call for you. It's Lorne.
-- 'We open the door at midnight,' said Lorne. 'Nia will go in, with a rope round her waist. I'll hold the rope myself. I'm not a monster, Mr Cole. Please don't try to stop me.'
HIM: We have to get into the Tower before midnight.
BRANDT: He's got a hundred men. I've got nine.
- Then we need more people. {hum+2}
  BRANDT: Where do you want to find them, at this time of night?
  HIM: I know a few.

=== m17 | Everyone he knows | site
? It's a few hours until midnight. Ask everyone you've helped to help you now.
$ 0
= Everybody came: the builders, the Adlers, Sergeant Pohl, Kira, Zara and her dancers. Ruth found out that a Shade can't take your name while you're humming a tune you love. And the old man from the bench asked if he could come along. His name is Otto Falk.
~ night
* BRAM
BRAM: You don't have to say anything. Brandt rang me. The boys are ready, we've got forty shovels.
BRAM[greedy]: And this time nobody's asking what he gets for it. Not even you.
BRAM: Milo's coming, too. He's remembered three more songs. They're all terrible.
- We meet at the Tower, before midnight. Can you bring something heavy? {hum+1}
  BRAM: I'll bring Gertrude. That's my biggest digger. She can go through a wall.
- It'll be dangerous. You've got families. {hum+3}
  BRAM: That's why we're coming. Now go and get the others!
> go adler | Ask the Adlers
* [emil_saved] RUTH HENRIK
RUTH: Emil's putting on his coat. He's been telling us how it was in there. He says he'd have forgotten everything, if it hadn't been for the lullaby.
HIM: The tune he was humming.
RUTH: He kept humming it. And as long as he hummed, they couldn't take the rest. So we'll hum, all of us! Henrik can't sing, so he'll carry the tea.
* [!emil_saved] RUTH
RUTH: I know what that Shade was, in our cellar. I've known for weeks. I wanted to be angry with you.
HIM: You've got every right.
RUTH: I haven't got the time. Listen. He hummed his lullaby, down there. As long as he hummed it, he still knew the window, and me. I think it kept him safe. So when you go to that Tower, hum something. All of you. I'll come and help.
> go east_station | Ask Sergeant Pohl at the East Station
* SERGEANT
SERGEANT: Officially, the police aren't allowed anywhere near Meridian Tower.
SERGEANT[known_hero]: Unofficially, you saved my cousin from a Shade, in the middle of the street. We'll be there. We'll bring the van.
SERGEANT[!known_hero]: Unofficially, I've read Captain Brandt's papers about the cracks. We'll be there. We'll bring the van.
SERGEANT[jonas_lost]: Jonas Reik was my friend, too. He always talked about you. I wish he could be there.
> go park | Ask Kira and Zara in the park
* KIRA ZARA
KIRA: Yes. Whatever it is, yes. I've been hitting a bag for a month, and the bag's never hit back.
KIRA[love_kira]: And don't you dare tell me to stay at home, champ. We've talked about that.
ZARA: I've asked my dancers. And they've asked their friends. We're about two hundred now, and one of them's a priest.
ZARA[love_zara]: And one of them's in love with you. I'm not saying who.
HIM: You can't fight Shades, Zara.
ZARA: No. But we can be really loud.
- Can you hum? {hum+4, choir}
  ZARA: Can we hum? Babe, half of them sing in choirs!
- Stay at the edge, where it's safe. {hum+1}
  ZARA: We'll stay where people can hear us.
> fight bbb,bbba,bbb at park | Shades in the park!
* OTTO
OTTO: Young man? Excuse me. I've been listening. I couldn't help it, I'm always on this bench.
HIM: You should go home, sir. It isn't safe tonight.
OTTO: My name's Otto Falk. I built the tram stop on Harbour Street, a long time ago. I was there on that Saturday. At 18:39 I crossed the road to buy a newspaper. One minute later, everybody was gone.
HIM: You were the man in the good coat.
OTTO: I've thought about that newspaper every day. I'm eighty-seven, I can't fight. But I'd like to stand there with you, if I may. I don't want to be on the other side of the road again.
- Take my arm, Mr Falk. {hum+4}
  OTTO: Thank you. That's very kind.
- All right. But stay close to the others. {hum+1}
  OTTO: I will. And I can hum. I know a great many old songs.
( see OTTO )
-- Yes, that was me. I thought you'd recognised my voice by now. I told you to remember the old man on the bench, didn't I?

=== m18 | Midnight at the Tower | corner_east
? Nia is in the pit under Meridian Tower, and so is the door. It's almost midnight.
$ 250
= Cole's friends hummed at the edge of the pit, and he fought his way down to Lorne. Lorne wouldn't believe that his wife had forgotten him. He touched the door, and it turned him into a Shade. Nia is free, but the door won't close. On the other side Lena is still holding on, and she's losing.
~ crack
* BRAM BRANDT
BRANDT: I want everybody to know that this is against the law.
BRAM: Noted! Start the digger!
( crowd 9 people )
( wide )
-- There were nearly three hundred of us. Builders, waiters, dancers, nurses. We began to hum. We weren't all humming the same song, but it helped. The Shades kept away from us.
BRANDT: That'll keep the Shades off. It won't stop Lorne's men. That's your job, and mine.
BRANDT[kess_witness]: Kess has written down all the door codes for us. He's even drawn a map.
> fight bbb,bbbb,bb human at tower | Get past Lorne's men
> play 8 locks at tower | Open the gate to the pit: E when the rings meet
> fight bbb,bbba,bbb at tower_pit | Get down into the pit
* LORNE NIA
( NIA at -2.0 -2.7 )
( rope LORNE NIA )
( crack )
LORNE: Stop there, please. If you come closer, I might drop the rope.
NIA: Cole! I'm fine! I'm tied to a mad millionaire, but I'm fine!
LORNE: It's open. Do you see it? It's a real door. Margarethe's right behind it. I can hear her calling me.
HIM: That isn't her, Lorne. My sister's in there, and she's seen her. Margarethe forgot your name in the spring.
( shot 1.5 1.5 -0.4 -1.0 1.1 -2.0 )
-- He didn't move. But the rope in his hand was shaking.
LORNE: That's a cruel thing to say.
- It's true. I'm so sorry. {hum+4, lorne_told}
  LORNE: In the spring... In the spring I bought her new flowers for the balcony.
- You know it's true. {hum-1}
  LORNE: No! I hear her voice! I hear it every night!
LORNE: If she's gone, then I did it all for nothing. The machines. The cracks. Two hundred and six people! It can't have been for nothing. It HAS to be her!
( LORNE into )
-- He let go of the rope, and he put his hand through the door. It took him in one second. The thing that turned round was still wearing his suit.
NIA: Mr Lorne? Can you still hear us?
LORNE: Lorne. Yes. That's written on the building. Forty-one floors, and she never liked the lift. Who... who never liked the lift?
HIM: Margarethe. Your wife. Come away from the door, and I'll tell you about her.
LORNE: You've got her. That's why I can't find her. You took her name, you've got it in your mouth! Give it here!
- Nia, run. Now! {hum+1}
  NIA: My feet are tied, Cole! You run!
- There's nobody left to talk to, is there? {hum-1}
  LORNE: I am a very patient man. I've waited for permits longer than you've lived.
( shake )
-- The ground under the pit began to move. Something was coming up through it, floor by floor, with all its lights on.
> boss LORNE 1200 lorne at tower_pit | Lorne has become a Shade
* LORNE NIA
LORNE: Mar... garethe. Where... Who am I? I had a name. I had it here somewhere.
NIA: Don't go near him, Cole!
- Your name is Viktor Lorne. You built towers. {hum+8, lorne_saved}
  LORNE: Viktor. Yes. Viktor. ...Oh God. What have I done? All those people!
  HIM: Two hundred and six. You're going to learn all their names.
- (say nothing, and let him forget) {hum-6, lorne_lost}
  -- Cole knew the name. He could have said it, it was only two words. He didn't. After a while Lorne stopped asking.
NIA: Cole? The door. It isn't closing. Why isn't it closing?
HIM: Because somebody's in the way. Look. There's a hand.
( crack )
( put hand 1.5 -6 )
( shot 2.3 1.55 -4.3 1.95 1.4 -6 )
-- It was a woman's hand, holding on to the edge from the inside. There was a scar on the thumb.

=== m19 | The other side | tower_pit
? Lena can't hold the door any longer. Somebody has to go in and help her.
$ 0
= Cole went through the door, to the other side. He fought his way to Lena, and now they're holding it shut together. But it can only be closed from the inside. She says that one of them has to stay.
~ crack
* NIA HEDDA
HEDDA: You're going in there. Don't argue, I can see it on your face.
NIA: What'll happen to him?
HEDDA: He'll meet everything he's lost. If he still knows who he is, he can walk past it. If he doesn't, he won't come back.
HEDDA[mirror_whole]: But you're whole again, boy. I can feel it. You've got a good chance.
HEDDA[mirror_dead]: And you killed the part of you that could have helped. You'll have to do it without him.
- If I'm not back by morning, sew it shut. {hum+2}
  NIA: No!
  HEDDA: Yes. I'm sorry, child. If he's not back, I'll have to.
- Hold the rope, Nia. {hum+3}
  NIA: I won't let go. You know me. When I hold something, it doesn't fall.
( fade )
-- On the other side it was Harbour Street again, in the rain. The clocks still said 18:41.
~ other
> find 3 at tower_pit | Look round. Everything he ever lost is here
+ The 18:40. It's still coming. It's been coming ever since.
+ My front door. I can hear Mum behind it, she's telling somebody that I'm late. I'm not opening it. If I open it, I'll stay.
+ A list. It's in Lena's writing. Milk, bread, umbrella, Cole. She's crossed out everything except me.
> fight bbb,bbba,bbbb at tower_pit | The Shades of the other side
* [!mirror_whole] MIRROR
( MIRROR at 0 -4 )
( see MIRROR )
MIRROR: There you are. Sit down, you look terrible. Do you know where we are?
HIM: Harbour Street.
MIRROR: Which number did we live at?
( wait 1 )
HIM: I... It's got a red door.
MIRROR: Fourteen. We lived at number fourteen, on the sixth floor. You see? You paid with that, and you never even looked at the bill.
MIRROR[mirror_dead]: You killed the last one of us who minded. So now it's my turn, and I'm made of all the rest.
MIRROR[mirror_free]: You sent me away to live somewhere else. This is somewhere else. This is all there is.
- I'm here for Lena. Let me through. {hum+2}
  MIRROR: Lena! Yes. I've got her, too. Her birthday, and her laugh, and the time she cut her thumb. You can go to her. You just won't know who she is.
- Then I'll take it back from you. {hum-1}
  MIRROR: Good. Finally something that you want.
* [mirror_whole] SHADE
( SHADE at 0 -5 )
( giant SHADE 2.3 )
( shake )
( look SHADE )
-- It had been standing there the whole time. He'd taken it for a house.
SHADE: Little one. You smell of onions. You smell of somebody's kitchen.
HIM: I'm looking for my sister. She's at the door.
SHADE: Everybody was somebody's. I was, too. It wears off.
HIM: What was your name?
SHADE: I had it when I came. It was a short one. There was nobody to say it, so it went out, like a lamp.
- I'm sorry. I can't stay and look for it with you. {hum+3}
  SHADE: No. They never can. Then leave me yours.
- Get out of my way. {hum-1}
  SHADE: Out of the way of what? There is only me here.
( shake )
-- Then it took a step towards him. He felt it through his shoes.
> [!mirror_whole] boss MIRROR 1150 echo at tower_pit | Everything he's lost, and it has his face
> [mirror_whole] boss SHADE 1250 oldest at tower_pit | The oldest Shade of all
* LENA
( tender )
( door )
( LENA at 0 -3.4 )
( see LENA )
-- She was at the tram stop. She was standing with her back against a door that was as wide as the sky, and her heels had dug two holes in the pavement.
( LENA at 0 -1.6 )
LENA: You came. I told you not to come! ...I'm so glad you came.
HIM: Let me help you. Move over.
LENA: Put your shoulder there. Now push. Oh! Oh, that's better. I can feel my arms again!
- (stand there with her for a while) {hum+5}
  -- They stood there side by side. It was heavy. It was a lot less heavy with two.
HIM: How do we close it?
LENA: From the inside. That's the problem. One of us has to stay here and hold it, for good. I've had a lot of time to think about it. It's always one.
HIM: What if it isn't? What if nobody's ever tried it with more?
LENA: With more what? ...Wait. What's that noise?
-- It was coming from our side, through the door. It was three hundred people, humming.

=== m20 | What it costs | tower_pit
? The door has to be closed, and it can only be closed from the inside. Decide who stays.
$ 0
= The door closed at 5:52 in the morning.
=[end_stay] Cole stayed on the other side and held it, so that Lena could go home.
=[end_together&hum>45] Nobody had to stay. All of them held it together, and Cole and Lena both came home.
=[end_together&hum<46] They held it together, but Cole had lost too much of himself. Lena sent him home and stayed. He doesn't remember her.
=[end_leave] Cole left Lena behind to hold it.
=[end_king] But Cole had let everything out first. The city belongs to the Shades now, and to him.
~ other
* LENA
LENA: Who are all those people?
HIM: A builder and his men. A doctor. A boxer. An old couple with a thermos. They're my friends.
LENA: You haven't got any friends! You've got Jonas!
HIM: You told me to do something. So I did something.
-- The door was moving. There wasn't much time. He had to decide now.
- Go home, Lena. I'll stay and hold it. {hum+15, end_stay}
  LENA: No! No, no. That was MY idea! You can't steal my idea!
  HIM: You held my hand at the harbour. It's my turn. Go on.
- Nobody stays. We all hold it together. {end_together}
  LENA: How's that supposed to work?
  HIM: They remember us. They've got hold of us from the other side. Say your name, Lena. As loud as you can!
- You stay. You're better at it than me. {hum-25, end_leave}
  LENA: ...Oh. All right. Yes. I suppose I am.
  -- She smiled, to make it easier for him. He saw that. And he went.
- Let it open. I'm tired of being afraid of it. {hum-60, end_king}
  LENA: What? No! Cole, look at me! This isn't you! What have I been holding this for?
* [end_king] SHADE
( SHADE at 0 -4 )
( giant SHADE 1.5 )
( look SHADE )
-- They came out of the door by the hundred, and they knelt, one after the other, all the way down Harbour Street. All but one.
SHADE: They tell me that you're the king now.
HIM: They're right. Kneel.
SHADE: I delivered letters in this city for thirty years, in the rain. I didn't kneel for the dogs, and I won't for you.
- You don't even know your own name. {hum-3}
  SHADE: No. But I know everybody else's address.
- I could make them forget that you ever stood up. {hum-4}
  SHADE: Then do it. Do it with your own hands, if you've still got any feeling in them.
> [end_king] boss SHADE 1250 free at tower_pit | One Shade won't obey him
> [!end_king] fight bbb,bbbb,bbbb at tower_pit | One last time: hold the door!
* [end_stay] NIA LENA
( HIM hidden )
( NIA at -1.9 -2.2 )
( LENA at 0.2 -1.5 )
( LENA kneel )
( LENA hold umbrella )
( light day )
( see LENA )
-- The door closed at 5:52 in the morning, and the sun came up. In the pit lay a woman with a scar on her thumb. She was holding a black umbrella with one broken rib.
NIA: Lena? You're Lena! Where's Cole? Where is he?
( LENA hold nothing )
( LENA coin 1.5 )
-- Lena couldn't speak. She opened her hand. There was Nia's coin, and it was floating.
NIA: He's holding it. From the other side. He's still there! He's holding it!
-- We repaired the tram stop. I drew the new roof myself. Sometimes, when it rains, it feels as if somebody's sitting next to you there. Lena talks to him. She says he still can't say 'umbrella'.
-- And that's why I tell you all this as if he were still walking through the city. As long as somebody tells it, he is.
* [end_together&hum>45] LENA NIA
( light day )
-- Lena shouted her name, and Cole shouted his. And outside, three hundred people shouted back. They shouted Cole, and Lena, and then all the others. Emil. Margarethe. Two hundred and six names, one after the other.
( crowd 8 hands )
( wide )
-- And on the other side, in the dark, the Shades began to put up their hands. Like at school. They came to the door, and they pushed with them.
-- The door closed at 5:52 in the morning. Nobody had to stay behind.
NIA: One. Two. There are two of you! There are TWO of you! I held on! I didn't let go!
LENA: Is that the girl with the coin? I like her. She's loud.
LENA: Take me home, Cole. I want a bath, and I want onion soup. We've still got a birthday to celebrate.
- Your coat's still on the hook. {hum+20}
  LENA: I told you. That's so I've always got a reason to visit.
* [end_together&hum<46] NIA
( light day )
-- Lena shouted her name. Then it was Cole's turn. He opened his mouth, and nothing came. He'd used too much of himself. He didn't know his own name any more.
-- Lena saw it. She said, 'Oh, Cole.' And then she opened his fingers, one by one, and she pushed him out. Just like the first time.
( HIM lie )
( high )
-- The door closed at 5:52 in the morning. He was lying in the pit, alone.
NIA: Cole? Cole! You're back! Where's Lena?
( HIM up )
HIM: Who's Lena?
-- We told him, of course. We tell him every week. He goes to the yellow house, and he doesn't know why he's sad there. But he stays a little longer every time.
* [end_leave] NIA
( light day )
-- The door closed at 5:52 in the morning. Cole was on the right side of it.
NIA: You did it! You're out! Where's Lena?
HIM: Somebody had to stay.
( NIA coin 5 falls )
-- Nia looked at him for a long time. She took out her coin and let go of it. It fell on the ground, and she didn't pick it up. She walked away.
( NIA away )
-- They put a picture of him on the new tram stop. A hero. He never takes that tram.
* [end_king] MIRROR
( crowd 9 kneel )
( high )
-- The sky over the harbour opened. Thousands of Shades came out, and they didn't attack him. They knelt down in front of him.
MIRROR: Well. Now nobody can hurt you. Is it what you wanted?
HIM: I don't feel anything.
MIRROR: No. That's what it costs.
-- There was one lit window left in the whole city. It was Rosa's café. He stood in front of it all night. He knew that he'd been happy in there once. He couldn't remember why.
( light night )
* 
## WHAT IT COSTS
--[emil_saved] Emil Adler sells light bulbs now. His mother rings him every evening at six.
--[ruth_knows] Ruth Adler still sings the lullaby, on the cellar stairs. She sings it to the end.
--[jonas_witness] Jonas Reik went to prison for four years. He writes every Sunday. He always asks about the plant.
--[jonas_lost] There's a tall Shade that waters the flower boxes at night. I think it's Jonas.
--[kess_witness] Kess told the court about every single crack. In prison he teaches the violin. His daughter visits him on Sundays.
--[kess_dead] Kess's daughter plays the violin at the south crossing. People say she's very good. She doesn't know who Cole is.
--[lorne_saved] Viktor Lorne is learning two hundred and six names by heart. He says them every morning.
--[saved_school] At Harbour School there's a drawing of Cole on the wall. He's got six arms, and he's smiling.
--[took_truck] At Harbour School there are two empty chairs. Elena Voss won't let anybody move them.
--[shades_in] The hospital's full of people who used to be Shades. They complain about the food. Maya says that she's never heard anything so lovely.
-- That's the story. The city's still there, and so are most of the people in it. Go and see how they are.
HIM: Let's walk a bit.
