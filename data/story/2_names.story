// Act two: Names.
=== m08 | Ward six | ambulance
? Maya's patients are moved to the Meridian Clinic at night. None of them comes back.
$ 110
~ night
* MAYA
## II.  NAMES
MAYA: Nineteen transfers since June. I signed the first three myself. 'Specialist care.' I asked for the files. They sent me a fruit basket.
HIM: Who were they?
MAYA: People who'd stood too close. No wounds, no fever. They just couldn't tell me their names. Your builder's Milo was number nineteen. He went last night.
( MAYA idle_nervous_01 )
MAYA: I want to go in there with you. I know what a doctor sounds like when he lies, and you don't.
- Come with me. {hum+1, maya_in}
  MAYA: Good. I'd already put on my flat shoes.
- If something happens to you, I couldn't forgive myself. {hum+2, maya_in}
  MAYA: ...That's either very sweet or very annoying. I'll decide on the way.
MAYA[love_maya]: And afterwards you'll take me home and you won't be brave at me the whole way. That's an order, love.
> escort MAYA at clinic | Take Maya across the city to the Meridian Clinic
* MAYA GUARD
GUARD: Clinic's closed. Family visits on Sunday.
MAYA: I'm Dr Lindqvist, City Hospital, and you've got my patient in there.
GUARD: I've got a list, ma'am, and you're on it. Not the good side. Neither is he.
- Go home. You don't want to do this. {hum+2}
  GUARD: No. I don't. I've got a kid at Harbour School. You think that makes it easier to say no to them?
- (step forward) {hum-2}
  GUARD: Right. All units to the front. Sorry about this, doctor.
> fight bbb,bb human at clinic | Get past Meridian's guards
> find 4 at clinic_back | Search the delivery bay
+ Beds with straps, and a number at each one. No names. They've stopped even trying.
+ A card index. 'Subject 9: forgot spouse. Subject 11: forgot reading. Subject 14: forgot himself, 02:10.'
+ 'Subject 14, 02:11.' There's a photograph. It's a Shade. It's sitting on the bed, and it's wearing his slippers.
+ 'Yield per name: 4 hours of light for one city district.' They're not healing them. They're burning them.
* MAYA WEIR
WEIR: Please. Please don't touch the cards, they're in order.
MAYA: Anselm? Anselm WEIR? You taught me anatomy.
WEIR: You were very good. You asked too many questions. Dr Lindqvist, I'd have liked to meet you again somewhere else.
HIM: The Shades. They're people.
WEIR: They were. They... are. It isn't settled, that's what's so interesting. No. Forgive me. I've been here too long. It isn't interesting. It's horrible.
MAYA: Say it properly. Say it to me as you'd say it to a student.
WEIR: When a person loses their name in there, what's left goes on. Hungry and cold, and looking for anything that has a name in it. That's a Shade. And the moment of losing... gives off a light. Meridian runs half the east side on it.
-- You think of the first one. And the second. You think of how many, and you find that you stopped counting somewhere in the thirties.
- How many have I killed? {hum+4}
  WEIR: I have the figure. I won't tell you. It's the only decent thing I've done this year.
- They tried to kill me. {hum-3}
  WEIR: Yes. A drowning man will also climb on top of you.
- Can they be brought back? {hum+3}
  WEIR: If somebody gave them their name. The right one, to their face. In theory. No one has ever stood still long enough to try.
( shake )
WEIR: That's the drum. They've started it, they know you're here. It'll tear this whole courtyard. Go, please, both of you!
> hold 60 at clinic | Hold the courtyard until the patients are out
* MAYA
MAYA: Seven. We got seven out. Milo too. He asked me whether I was his wife, and I said no, but that she's lovely.
HIM: They were people, Maya. All of them.
-- She doesn't say that you couldn't have known. She takes your hand, the cold one, and counts with two fingers on the wrist.
MAYA: Seven beats. You're at seven. ...You couldn't have known. But you know now.
- Now I'll do it differently. {hum+3, truth_known, act2, vow_names}
  MAYA: Then I'll need a bigger ward.
- It doesn't change anything. They still kill. {hum-4, truth_known, act2}
  MAYA: It changes what I'll write on the certificates. And it'll change you, if you let it. Please let it.

=== m09 | Light bulbs | adler
? You know what hummed in the Adlers' cellar. They have a right to it. Or do they?
$ 0
~ dusk
* HENRIK
HENRIK: She's asleep. Speak quietly. She sleeps in his room now.
HIM: Mr Adler, I have to tell you something about the cellar.
HENRIK: No. You don't.
( HENRIK idle_touch_face_01 )
HENRIK: I went down there on the third day. She doesn't know. It was standing at the workbench, sorting the screws by size. Emil always did that. I used to pay him a penny.
HIM: You knew.
HENRIK: I shut the door very softly, and I went upstairs, and I told her that it was only a Shade. And then I prayed for somebody like you to come and make it true.
- You should have told her. {hum+1}
  HENRIK: Forty-four years. I've lied to her once about a car and once about this.
- I'd have done the same. {hum+2}
  HENRIK: No, you wouldn't. But it's good of you.
HENRIK[emil_free]: They say another one has been seen, a tall one, at the far end of the park. Under the trees he fell out of when he was nine. It hums. If it's him... if you let him go, and he's come back... then he'll need his things. Here. His light bulbs. He never brought them home, so I went and bought some.
HENRIK[!emil_free]: They say there are more of them at the far end of the park, under the trees he fell out of when he was nine. I keep thinking he'd want his things there. Here. His light bulbs. He never brought them home, so I went and bought some. It's foolish. Take them anyway.
> carry bulbs at park_edge | Carry the light bulbs through the city
> fight bb,bba at park_edge | Shades under the trees
* [emil_free] SHADE
( light crack )
-- It comes out from behind the last tree when the others are gone. It has its head a little to the side.
SHADE: ...em. il?
HIM: Yes. Emil. Emil Adler. You were six on that wall, and nine, and thirteen. You sort the screws by size. You went out to buy light bulbs.
-- It takes the box. It opens it, and looks at the bulbs, one after another, and at the last one something happens to its face. It gets one.
SHADE: ...I forgot the change. She gave me a ten.
HIM: She doesn't mind about the change.
SHADE: Is she... is it still March?
- Come home. She found the rest of the tune. {hum+8, emil_saved}
  -- The dark runs off him like water. What's left in the wet leaves is a man of thirty in a thin jacket, crying, holding a box of bulbs.
- It's a long way back. I'll walk with you. {hum+8, emil_saved}
  -- He's heavy, and cold, and he's shaking. But he weighs something. Shades don't.
* [!emil_free] 
( light crack )
-- Nobody comes. There's a key in your pocket, or a memory of one falling on stone. You put the box of bulbs down between the roots.
HIM: Emil Adler. Emil Adler. Emil Adler.
-- You say it until it's quite dark. Someone should have. It goes a little way into the ground, like rain.
( light night )
> go adler | Go back to the Adlers
* [emil_saved] RUTH HENRIK
RUTH: Who's there? Henrik, who's at the door at this hour... 
-- You step out of the way. She doesn't scream. She walks up to him and puts her hand flat on his chest, as if to stop a clock.
RUTH: You're late. You're so late. Your dinner's cold.
HENRIK: Ruth. Ruth, let the boy breathe.
RUTH: I'll let him breathe tomorrow.
HENRIK: Young man. I haven't the words. I had some, this afternoon, but they were for a funeral.
* [!emil_saved] RUTH
RUTH: You've been to the trees. You've got leaves on you. Henrik thinks I don't know things.
HIM: Mrs Adler...
RUTH: Was he in pain?
- No. He was humming. {hum+2, ruth_knows}
  RUTH: Then he wasn't alone. You're not alone as long as you're humming. ...Four bars. He never could remember the fifth.
- It was only a Shade. {hum-5}
  RUTH: Twice. You've said that to me twice now. Go home, dear. You look so tired of it.

=== m10 | What Jonas signed | home
? Brandt found the second copy of the Meridian paper. It has a signature on it.
$ 80
~ night
* BRANDT
BRANDT: I don't make house calls. Close the door.
-- She puts a sheet of paper on your table, next to Lena's cup. 'Site 9, Harbour Street. Tram stop. Opening expected.' It's dated the day before.
-- The day before it took you.
BRANDT: Somebody in my house got this warning. He stamped it, signed it, and put it in a drawer. Read the name.
HIM: ...Jonas.
BRANDT: I've been a policewoman for thirty-four years. I've never wanted to be wrong so much. I haven't arrested him yet. I'm giving you an hour. I don't know why. Because of the dog, probably.
> go corner_mid | Find Jonas. He walks when he can't sleep.
* JONAS
JONAS: You've got the paper. You're holding it like something that bites.
HIM: Harbour Street. You knew.
JONAS: I knew there was a sheet. There were nine sheets that week, Cole! Eight of them were nothing, just air, and each time I'd cleared the street and got shouted at. Kess came. He was so nice. He said, 'Leave the ninth, and we'll see to your mother's hospital bill.' I thought it was air. I thought it was AIR.
( JONAS gestic_talk_sad_01 )
JONAS: And then I looked at the camera pictures, and there you were with your bloody umbrella.
- You slept in your car for three weeks. {hum+2}
  JONAS: I couldn't lie down. Whenever I lay down I saw her coat.
- You let me thank you. You let me thank you for the plant. {hum-1}
  JONAS: Yes. That was the worst one.
( shake )
JONAS: Cole. Behind me. There's something behind me, isn't there? I can feel it on my neck.
HIM: It's coming out of you, Jonas. It's yours.
( crack )
-- Hedda said it. Somebody loses more than they can carry, and they lean on the wall.
> fight bbb,bba,bbb at corner_mid | Jonas's grief has torn the street open
* JONAS
-- He's on his knees in front of it. He isn't running. The crack has its edges round his shoulders like a coat somebody is holding for him.
JONAS: It's all right. It's quiet in there. They'll have forgotten what I did. I'll have forgotten what I did!
- (pull him out) I forgive you. {hum+6, jonas_forgiven, jonas_alive}
  JONAS: Don't. Don't say that if you...
  HIM: I don't feel it yet. I'm saying it first. The feeling can catch up.
  -- He weighs as much as a man weighs. You pull until your shoulder cracks.
- (pull him out) You'll live with it. {hum+0, jonas_alive}
  JONAS: That's worse.
  HIM: I know. Get up.
- (let him go) {hum-10, jonas_lost}
  -- You do nothing. It's the easiest thing you've ever done. He looks back once, and he nods, and he goes in like a man going to bed. The crack shuts behind him by itself. It's had enough.
* [jonas_alive] JONAS
JONAS: What do I do now?
- Tell Brandt everything. In court too. {hum+3, jonas_witness}
  JONAS: I'll lose the badge.
  HIM: You lost it in a drawer. Go and find it.
- Disappear. If I see you again, I don't know what I'll do. {hum-3}
  JONAS: ...The plant. I bought a new one. It's on your windowsill. You didn't notice.
* [jonas_lost] 
-- His radio is lying in the road. 'Reik? Reik, come in,' says a tired voice. You put your shoe on it, and then you take your shoe off again.
> seal 2 at corner_mid | Sew up what's left

=== m11 | The bell at Harbour School | harbour_school
? Meridian's drums are close to a school. At eleven in the morning.
$ 150
~ day
* ELENA NIA
NIA: There you are! They've put one of the big needles in the building site behind the wall. I heard it from the roof. Thump, thump. The windows are sweating.
ELENA: I'm Elena Voss. I'm covering a class here today, and I have thirty-one children under tables, because I told them it's a game. I'm running out of games.
ELENA[love_elena]: Hello, you. I'd kiss you, but I'm holding a guinea pig. Please tell me that you have a plan.
- How long until it opens? {hum+0}
  NIA: Hedda says when the clock in the hall stops. It's going slower already.
- Get them out by the harbour side. {hum+1}
  ELENA: Two by two, holding hands, singing. We'll be the bravest parade you ever saw.
ELENA: There's one more thing. The guard at the gate, the big one with the soft voice. He told me what's in the green truck. Files, all of Meridian's files. They're burning them today, down at the pit. He said somebody should know.
NIA: That's everything, Cole! Names, dates, who paid! If that truck gets to the pit, there's nothing left to prove!
( shake )
ELENA: And that was the clock.
- The children. Nia, let the truck go. {hum+6, saved_school}
  NIA: ...Yeah. Yeah, of course. I hate this. Of course.
- Nia, get the children out. I'm taking the truck. {hum-8, took_truck}
  NIA: On my own? Cole, I can hold up a COIN!
  ELENA: Go, then. Go. We'll manage. I'll remember that I said that.
> [saved_school] hold 75 at school_yard | Hold the yard while the children get out
> [saved_school] fight bba,bbb at harbour_school | The last ones, at the harbour side
* [saved_school] ELENA NIA
ELENA: Thirty-one. I've counted them four times. Thirty-one, and a guinea pig.
NIA: A boy asked me if you're a good monster. I said yes. I hope that's all right.
- That's the nicest thing anybody's called me. {hum+3}
  ELENA: Children are precise. It's why they get into trouble.
- And the truck? {hum+0}
  NIA: Smoke. Just smoke. We've got a girl's drawing of you instead. You've got six arms.
> [took_truck] race 90 at tower_pit | Reach the pit before the truck does
> [took_truck] fight bbb,bbb human at tower_pit | Take the files from Meridian's men
* [took_truck] NIA
NIA: You got them. All of them. Names, dates. Congratulations.
HIM: The children?
NIA: Twenty-nine.
-- She doesn't shout. You keep waiting for it.
NIA: Elena went back in for the last two. She came out with one. She isn't speaking to anyone. I held up a door, Cole. A whole door. I didn't know I could. It wasn't enough of a door.
- I made a choice. {hum-4, act2_cold}
  NIA: Yeah. That's what it looked like, from there.
- I was wrong. {hum+3}
  NIA: Say it to her. Not to me. I'm only the club.

=== m12 | The good tablecloth | cafe
? Rosa closes the café tonight and cooks for everyone who's still standing. You're expected. You're to bring nothing but yourself.
$ 0
~ dusk
* ROSA BRAM MAYA
ROSA: He's here! Take that face off and hang it with the coats. Tonight nobody saves anything. Tonight there is stew.
BRAM: I've brought a chair. I owe somebody a chair, and I've forgotten who, so I'm giving it to you.
MAYA: I've got forty minutes. I've told the ward I'm at a conference.
ROSA[love_rosa]: Come here, amor. No, closer. You smell of smoke. I've decided that I like it. I've decided on a lot of things tonight.
MAYA[love_maya]: You're warm today. Warmer. I've checked it twice, and only once as a doctor.
ROSA: Everybody says one thing they still remember perfectly. It's a rule of the house since five minutes ago. I'll begin. My mother's hands, with flour on them. Bram!
BRAM: The first wall I ever built. It fell over. It was beautiful.
MAYA: Rain on a tent. I was seven. Nobody needed me for anything.
ROSA: And you?
- Lena, laughing so hard that she had to sit down on the kerb. {hum+6, remember_laugh}
  ROSA: What about?
  HIM: I'd said 'umbrella' wrong. All my life I'd said it wrong, and nobody had told me.
- The fire. The first time. How good it felt. {hum-4}
  -- Nobody laughs. Rosa puts more stew on your plate, slowly, as if you might bite.
- I... had one. A song. I had it a while ago. {hum+2}
  MAYA: Then tell us another. We'll keep it for you. That's what the stew is for.
( tender )
-- For an hour nobody looks at the window. Bram sings. It's as bad as Milo's friends had said.
-- You think: this. If somebody asks what it was for, then this.
( shake )
ROSA: No. No! Not on my tablecloth!
> fight bbb,bba,bbb at cafe | Not on Rosa's street
* ROSA
ROSA: The good window's gone, and three plates. And look at you, you're bleeding on a floor I washed myself.
HIM: They came here because of me.
ROSA: They came because it's warm here. So would I, if I were cold. ...Do you know, one of them stopped at the table. It put a chair straight. Before you got to it. It put it straight!
- They had tables once. {hum+3}
  ROSA: Then God forgive us. And give me that broom.
- I should stay away from all of you. {hum-2}
  ROSA: That's the stupidest thing said in this café in nine years, and we've had politicians. Sit. Eat. It's still hot.
ROSA: There was a card under the door, for you. Cream paper. I hope he chokes on his good taste.
-- 'She called you by your name today. I wrote down the hour. Ask Kess to show you the trucks. V. L.'

=== m13 | Trucks that come out light | last_cafe
? Lorne says Kess will show you the trucks. Kess says a lot of things.
$ 160
~ night
* KESS
KESS: You're on time. I'd hoped you wouldn't be. Coffee? It's dreadful, that's why nobody comes here. A man in my line learns to love dreadful coffee.
HIM: Show me the trucks.
KESS: In a minute. First you'll let me say something, because I've been practising. I used to teach music. Violin, small children. Imagine it. Two hours a day of cats. I was happy, and I had no money, and then somebody offered me some, just to carry a letter.
- Everybody has a drawer. {hum+0}
  KESS: You've got a good memory. Hold on to it. I mean that.
- I'm not your priest, Kess. {hum-1}
  KESS: No. He's in one of the trucks.
KESS: They come down the harbour road at two. Full. People from the clinic, people from the shelters, people nobody rings up on Sundays. They drive into the pit. And they come out, and the springs are high, because they're light. Do you understand? I don't solve problems. I count them.
KESS: Follow me, then. Not too close. I'd like us both to be able to say that you weren't invited.
> tail KESS at corner_east | Follow Kess, but not too close
> fight bbb,bbb,bb human at tower | Stop the convoy at the gate
> play 9 locks at tower | Break the locks: E when the rings meet
* KESS
KESS: Twenty-three people. Out, and running. You've no idea what you've just cost him.
HIM: Then you're out as well. You've done it.
KESS: Oh, no. That isn't how it goes. He's listening, you see. He's always listening. He's got my daughter's violin on his desk. Only the violin. He only ever shows you the violin.
KESS: So now I have to do this. And I have to mean it. I'm sorry. I'm really quite good at it.
> boss KESS 260 at tower | Kess has to mean it
* KESS
KESS: Well. That's the suit gone. Go on, then. You're allowed. I've got it all in my head, forty-one openings, two hundred and six people. I rang ahead for every one. I even picked the tram stop.
-- Harbour Street. The umbrella. Her hand.
HIM: You picked it.
KESS: I had a map. And a pencil. I asked a young man at the market how busy it gets of an evening. He was buying onions. He was very helpful.
-- Once will do, he'd said. One does hope.
- (end him) {hum-10, kess_dead}
  -- It takes no strength at all. He says a name at the end, a girl's name. You make yourself remember it, because now there's nobody else who will.
- Say it to a judge. All forty-one. {hum+4, kess_alive, kess_witness}
  KESS: He'll kill the child.
  HIM: Bram has a shovel, and Nia has a roof. We'll have her out by morning.
  KESS: ...You really are the worst-dressed good news I ever had.
- Go. Take your daughter and go far. {hum+2, kess_alive}
  KESS: Without paying? Nobody goes without paying.
  HIM: You'll pay. You'll remember every one of them, every night. That's what having a name is for.

=== m14 | The other one | old_park
? Somebody has been seen in the Old Park at night. He has your face.
$ 100
~ night
* NIA
NIA: I'm not mad. I saw you on the roof of the school at three o'clock. And I saw you at the café at three o'clock.
HIM: What was I doing? On the roof?
NIA: Crying. That's how I knew that it wasn't... sorry. That came out wrong.
- No. Say it. {hum+2}
  NIA: You don't, any more. Cry. Or laugh, properly. You do the face for it. I thought it was just me who'd noticed, and then Rosa said it too.
- What did he want? {hum+0}
  NIA: He asked me whether the plant was all right.
NIA: He's in the old trees. I'll wait here with the phone, and if there's only one of you coming out, I'll ask him something only the right one knows. I just haven't decided yet which one's the right one.
> find 4 at old_trees | Look for him among the old trees
+ An umbrella. Black, one rib broken. I had it with me. I had it in my hand when the street went white.
+ Someone's been sleeping here, under Lena's scarf. I didn't know I'd lost that, too.
+ Writing, cut into the bark: 'COLE. COLE. COLE.' And below it, smaller: 'umberella'.
+ The song. He's written down the song. All the verses.
* MIRROR
( light crack )
-- He's sitting on a root. He's got your jacket, your hands, your bad knee. He looks up, and it's like missing a step in the dark.
MIRROR: You took your time.
HIM: What are you?
MIRROR: I'm what you left in there. You came out through a hole that was too small. So something had to stay. It wasn't your arms, and it wasn't the fire. It was the bit that minds.
- You're lying. {hum-2}
  MIRROR: When did you last dream? What did the stew taste of?
- ...I thought it was just the cold. {hum+3, mirror_heard}
  MIRROR: It's always cold in a house when somebody's moved out.
MIRROR: Every time you throw that fire you pay with a bit of us. You've been paying with ME. I can feel it. Yesterday I couldn't remember what our mother's kitchen smelled of. I had it, and then you lit up a street, and it was gone.
HIM: I saved the people in that street.
MIRROR: I know. I'm the one who's glad about it.
MIRROR: There's only room for one name, Cole. I want to live. I'd be better at it. You know that I would. So get up, please, and don't make this any longer than it has to be.
> boss MIRROR 420 at old_fountain | Fight the one who has your face
* MIRROR
MIRROR: You always lead with the left. Mum used to say that.
-- He's bleeding light. It's warm. It's the first warm thing you've felt in weeks, and it's running away between the stones.
- (finish it) {hum-12, mirror_dead}
  MIRROR: Oh. All right. Then... look after the plant.
  -- It gets very quiet. Nothing hurts. It's a wonderful feeling, and you know, quite clearly, that you ought to be horrified.
- (give him your hand) There has to be room. {hum+10, mirror_whole}
  MIRROR: It'll hurt. Everything. All at once. Everyone you've...
  HIM: I know.
  -- It hurts. It's thirty-eight people with names. It's stew, and rain, and a kitchen with onions in it. You lie on the grass and cry like a child, and you wouldn't give it back for anything.
- Go. Stay away from me, and live. {hum+2, mirror_free}
  MIRROR: You'll get colder.
  HIM: Then you'll have to be warm for both of us.
> go old_park | Go back to Nia
* NIA
NIA: Stop there. What do I wear in bed?
HIM: A jacket.
NIA: ...Okay. Okay. Come here. You're you.
NIA[mirror_whole]: You're crying. You're actually crying! I'm so happy! That sounds horrible!
NIA[mirror_dead]: You're you. ...I think. I only asked the one question.

=== m14b | Somebody to come home to | fountain
? Before the end there's always one quiet evening. Don't spend it alone.
$ 0
~ dusk
* NIA
NIA: Emergency meeting of the stupid club. Item one: tomorrow's going to be horrible. Item two: what are you doing here?
HIM: Meeting you.
NIA: Wrong. You're meeting ME on the last quiet evening there is. Me! I've got a jacket and a bag of nuts. Is there nobody you'd rather be with?
- There is. {hum+3}
  NIA: Then why are you still standing here? I swear, you can fly and you're still slow.
- I don't want anybody near me when it starts. {hum+0}
  NIA: Yeah, that's what the ones in the crack thought, too. It's how it gets you. It doesn't pull. It waits till you've stopped holding on to anyone.
NIA: Go on. I'll keep watch. If the sky falls down I'll ring twice.
> fight bbb,bba at fountain | They won't let you leave the park just yet
> [heart_rosa] go cafe | Go to Rosa
> [heart_maya] go hospital | Go to Maya
> [heart_kira] go gym | Go to Kira
> [heart_elena] go school | Go to Elena
> [heart_zara] go stage | Go to Zara
> [heart_none] go home | Go home
* [heart_rosa] ROSA
( tender )
ROSA: We're closed. We're closed to everyone except for one.
HIM: Tomorrow I'm going to...
ROSA: No. Tomorrow doesn't come in here, I've locked it out. Put up the chairs with me.
-- You put up the chairs. It takes a long time, because she keeps stopping on the way past you, and leaving her hand where it is.
ROSA: I'm so angry with you. I had a life that I knew by heart. And now I hear a door, and my whole body turns round before I do.
- Then be angry with me upstairs. {hum+6}
  ROSA: ...Turn off the light. No. Leave it on. I want to see your face when you're not saving anybody.
- I'll come back. I've got a key. {hum+6}
  ROSA: You've got a key, and a cup, and half of my bed, and you've never once hung up the towel. Come here.
* [heart_maya] MAYA
( tender )
MAYA: I'm off. I've told them I'm off. I've never said that sentence before, it felt like stealing.
HIM: Is anybody dying?
MAYA: Statistically. But not of my absence. I had that checked.
-- She takes your wrist, out of habit. She doesn't count this time. She just holds it.
MAYA: I know exactly what can happen to a body. I know the Latin for all of it. And tonight I'd like to forget every single word, and just know this one. Yours. Is that a terrible thing for a doctor to say?
- Take me home, Maya. {hum+6}
  MAYA: It's four floors up, and there's nothing in the fridge. ...Walk faster.
- I'm frightened. {hum+7}
  MAYA: So am I. Come on, then. Two frightened people take up less room than one. It's a medical fact. I've just invented it.
* [heart_kira] KIRA
( tender )
KIRA: Gloves on. If we're going to die tomorrow, I'm going to beat you once first.
-- It isn't a fight. It begins as one. She gets you with the left, then you get her, and then you're both on the mat, out of breath, and nobody's getting up.
KIRA: I've never lost to somebody and wanted to stay lying there. That's disgusting. Say something, or I'll have to.
- Best of three. {hum+6}
  KIRA: Upstairs. And no rules about holding.
- I love you. You've got a terrible left. {hum+7}
  KIRA: My left is PERFECT, and I love you as well, and if you die I'll dig you up and we'll have words. Help me up. No. Don't help me up.
* [heart_elena] ELENA
( tender )
ELENA: I've been marking the same essay for an hour. It's about courage. It's got four spelling mistakes, and I can't see a single one of them, because I keep looking at the door.
HIM: What does it say?
ELENA: 'Courage is when you're scared and somebody is watching.' She's nine. I gave her a star.
-- She takes off her glasses, and folds them, and puts them away very carefully. It's the most undressed you've ever seen a person look with her coat on.
ELENA: I like to know how things end. I read the last page first, I always have. Tonight I'd rather not. Tonight I'd like you to be in the middle of a very long book.
- Then don't turn the page. {hum+6}
  ELENA: That was almost literature. Walk me home. Slowly, as far as the corner, and then not slowly at all.
- Read to me. {hum+6}
  ELENA: For how long? ...Oh. That long. Yes.
* [heart_zara] ZARA
( tender )
ZARA: No music, did you notice? I've turned it off. I wanted to know if you'd still stay when it's quiet.
HIM: I'm still here.
ZARA: Yeah. I heard. You breathe really loudly for somebody with no pulse.
-- She puts her arms round your neck, and she sways a little, to nothing. After a while you hear it as well.
ZARA: Everybody gets the party. I'm good at the party. Nobody has ever seen what's in there afterwards, when the glasses are standing around and I take off my shoes. I'd like to show you. I'm more scared of that than of the sky.
- Take off your shoes, Zara. {hum+6}
  ZARA: ...God. Okay. Okay. Come home with me. It's a mess. I'm a mess. Bring the hero.
- I'd like to see the mess. {hum+6}
  ZARA: That's the most indecent thing that anyone has ever said to me. Taxi!
* [heart_none]
-- There's a light on in your window. For one second you think: Lena.
-- It's only the lamp. You left it on. But somebody has put a chair out by the door, and on the chair there's a pot of stew with Rosa's writing on the lid. 'YOU EAT THIS. SITTING DOWN.'
HIM: ...Yes, ma'am.
- (eat it, sitting down) {hum+6}
  -- It's still warm. Under the pot there are notes. From Bram, from Maya, from Ruth Adler. Nobody's written anything important. 'It's going to rain, take a coat.' You read them until you know them by heart.
- (leave the lamp on for whoever comes by) {hum+5}
  -- Around midnight somebody knocks who only wanted to know if you were there. Then somebody else. In the end there are six people on the floor of your flat, asleep, with their shoes on.
( fade )
-- The door closes. The city goes on without you for one night, and it manages.
( light day )
-- Morning. A strip of sun on the floor, and it's moving, as though it had all the time in the world.
--[!heart_none] She's asleep with her hand on your chest, just where it's slowest. When you move, she holds on tighter without waking up. You lie still. You count your own heartbeats, and for the first time there are more than you'd thought.
--[!heart_none] Then she opens one eye and says your name. Only that, as if she were checking that it was still there. It is.
--[heart_none] They're all gone when you wake up. They've washed the dishes. There's a note: 'We're not good at this either. Same time tomorrow.'
-- Outside a telephone rings. Twice.
> fight bbb,bbba,bb at corner_south | Nia rang twice: the south crossing
* NIA
NIA: I gave you until nine o'clock. I held a whole street together with my FACE until nine o'clock.
HIM: Thank you.
NIA: You're warm. Oh, wow. You're actually giving off heat. Good. Keep it. We'll need it, Hedda's looking for you, and she's being polite. It's terrifying.

