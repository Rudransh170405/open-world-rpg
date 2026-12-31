// Act two: Names. What the player must know, in this order: Shades are people who lost their name, and
// Meridian burns names for power (m08); a name can bring one back (m09); Jonas was warned (m10); Meridian
// picked the tram stop (m13); part of Cole stayed behind (m14).
=== m08 | Ward six | ambulance
? Patients are being taken from Maya's ward to Meridian's clinic at night. Nobody has come back.
$ 110
= At the Meridian Clinic, Cole and Maya learned the truth. Shades are people who have forgotten their names. And when somebody loses their name, it gives off energy, and Meridian sells that energy as electricity. A Shade might become a person again, if somebody told it its right name.
~ night
* MAYA
## II.  NAMES
MAYA: Nineteen of my patients have been moved to the Meridian Clinic. At night. 'For special treatment.' I've asked how they are. I've asked six times. They sent me a basket of fruit.
HIM: What kind of patients?
MAYA: People who were too near a crack. They've forgotten who they are. Bram's friend Milo was the last one. They took him yesterday.
HIM: Milo? He was getting better!
MAYA: I know. I think that's why they wanted him. I'm going in there tonight.
- Then I'm coming with you. {hum+1, maya_in}
  MAYA: I was hoping you'd say that. I've already put on my flat shoes.
- It's dangerous. Let me go alone. {hum+2, maya_in}
  MAYA: You wouldn't know a medical file from a menu. We're going together.
MAYA[love_maya]: And afterwards you're taking me home, love. That's an order.
> escort MAYA at clinic | Take Maya to the Meridian Clinic
* MAYA GUARD
GUARD: The clinic's closed. Visitors on Sundays.
MAYA: I'm Dr Lindqvist, from City Hospital. You've got my patients in there.
GUARD: I've got your name on a list, doctor. I'm not allowed to let you in. Him neither.
- Go home. You don't want this fight. {hum+2}
  GUARD: No, I don't. But I've got a daughter, and I need this job. I'm sorry.
- (step forward) {hum-2}
  GUARD: All units to the front door! Sorry about this, doctor.
> fight bbb,bb human at clinic | Get past Meridian's guards
> find 4 at clinic_back | Search the back rooms for the patients' files
+ Beds with straps. There's a number on every bed. No names.
+ A list. 'Patient 9 has forgotten his wife. Patient 11 has forgotten how to read. Patient 14 has forgotten his name, 2:10 a.m.'
+ 'Patient 14, 2:11 a.m.' There's a photo. It's a Shade! It's sitting on his bed, and it's wearing his slippers.
+ 'Energy from one name: four hours of light for one part of the city.' They aren't treating these people. They're using them!
* MAYA WEIR
WEIR: Please don't touch the files. They're in order.
MAYA: Dr Weir? You were my teacher!
WEIR: Maya Lindqvist. You always asked too many questions. I wish you hadn't found me here.
HIM: The Shades. They're people, aren't they?
WEIR: Yes. When somebody's near a crack for too long, they lose their memories. The last thing they lose is their name. After that, they're what you call a Shade.
MAYA: And you sit here and write it down?
WEIR: When a name's lost, it gives off energy. A lot of it. Meridian sells it as electricity. Half the east side runs on it. I found that out. I thought it was interesting. God forgive me.
-- Cole thought of all the Shades he'd burned since he came back. He'd stopped counting after thirty.
- How many people have I killed? {hum+4}
  WEIR: Most of them only go back to the other side. Your fire hurts them, but I don't think it kills them. I hope so. I truly don't know.
- They attacked me! {hum-3}
  WEIR: They're freezing, and you're warm. A drowning man will also pull you under.
- Can we turn them back into people? {hum+3}
  WEIR: Maybe. If somebody told them their name. The right name, face to face. But nobody's ever stood still in front of one for long enough.
( shake )
WEIR: They know that you're here. They've switched on the machine! It'll open a crack in the yard. Get the patients out, quickly!
> hold 60 at clinic | Hold the yard until the patients are out
* MAYA
MAYA: Seven. We got seven of them out. Milo's safe. He asked me where his wife was!
HIM: They were people, Maya. The whole time.
( MAYA touch wrist )
( wide )
-- She didn't say that it was all right. She took his wrist and counted.
MAYA: Seven beats. You're down to seven. ...You didn't know, Cole. But now you do.
- From now on, I'll try to help them. {hum+3, truth_known, act2, vow_names}
  MAYA: Then I'll need more beds.
- It changes nothing. They're still dangerous. {hum-4, truth_known, act2}
  MAYA: Both things are true. They're dangerous, and they're people. Please don't forget the second one.

=== m09 | Light bulbs | adler
? The Shade in the cellar was Emil, the Adlers' son. Now Cole has to tell them.
$ 0
=[emil_saved] Cole found Emil Adler in the park and told him his name, and Emil turned back into a man. Now it's proven: a Shade can come back.
=[!emil_saved] Cole told the Adlers what the Shade in their cellar had been: their son Emil. It was too late to bring him back.
~ dusk
* HENRIK
HENRIK: Ruth's asleep. Please speak quietly. She sleeps in Emil's room now.
HIM: Mr Adler, I have to tell you something about that Shade in your cellar.
HENRIK: You don't have to. I know.
( HENRIK idle_touch_face_01 )
HENRIK: On the third day I went down there. It was standing at my workbench, and it was sorting the screws. By size. Emil always did that when he was a boy. I used to give him a penny for it.
HIM: You knew that it was him?
HENRIK: I shut the door, and I went upstairs, and I told Ruth that it was only a Shade. I was too scared to say it. I'm still scared.
- You should tell her. {hum+1}
  HENRIK: I know. We've been married for forty-four years, and it's the worst lie I ever told her.
- I'd have done the same. {hum+2}
  HENRIK: No, you wouldn't. But it's kind of you to say so.
HENRIK[emil_free]: But you let him go! And people have seen a tall Shade in the park, under the big trees. It hums. That's where Emil always used to play. Here, take these. Light bulbs. He went out to buy some, in March. Maybe he'll remember.
HENRIK[!emil_free]: You killed him, didn't you? No, don't say it. You couldn't have known. Here. Light bulbs. He'd gone out to buy some. Would you take them to the park, to the big trees? He always used to play there. He's got no grave, you see.
> carry bulbs at park_edge | Carry the light bulbs to the big trees in the park
> fight bb,bba at park_edge | Shades under the trees
* [emil_free] SHADE
( light crack )
( SHADE at 0.6 -5 )
( see SHADE )
-- When the others had gone, it came out from behind the last tree. It was humming.
SHADE: ...Em... il?
HIM: Yes. Your name's Emil. Emil Adler. You're Ruth and Henrik's son. You always climbed in through the cellar window. In March you went out to buy light bulbs.
( SHADE at 0 -1.4 )
( SHADE hold box )
( see SHADE )
-- It took the box. It opened it, and it looked at the bulbs for a long time.
SHADE: ...The change. I forgot... the change. She gave me a ten.
HIM: She doesn't mind about the change, Emil.
SHADE: Is it... still March?
- Come home. Your mother's waiting for you. {hum+8, emil_saved}
  ( SHADE becomes EMIL )
  ( EMIL hold box )
  ( see EMIL )
  -- And then the dark ran off him, like water. Under it was a man of about thirty, in a thin jacket. He was shaking and crying, and he was holding a box of light bulbs.
- No. But I'll walk home with you. {hum+8, emil_saved}
  ( SHADE becomes EMIL )
  ( EMIL hold box )
  ( see EMIL )
  -- And then the dark ran off him, like water. Under it was a man of about thirty, in a thin jacket. He held on to Cole's arm so tightly that it hurt.
* [!emil_free] 
( light crack )
( put box 0.1 -1.3 )
( shot 0.7 1.3 0.9 0.1 0.2 -1.3 )
-- Nobody else came. Cole put the box down between the roots of the biggest tree.
HIM: Emil Adler. I'm sorry. I didn't know your name when I met you. I know it now.
-- He stayed there until it was dark.
( light night )
> go adler | Go back to the Adlers
* [emil_saved] RUTH HENRIK EMIL
( EMIL at 0.3 1.7 )
RUTH: Who is it? Henrik, who's at the door at this time of...
( HIM at -1.4 0.3 )
( see EMIL )
-- Cole stepped to one side, so that she could see who was behind him.
RUTH: Emil. Emil! You're so late! Your dinner's cold!
HENRIK: Ruth. Ruth, let the boy breathe.
RUTH: He can breathe tomorrow!
HENRIK: Thank you, young man. I had a speech ready, but it was for a funeral. I'm so glad that I can't use it.
* [!emil_saved] RUTH
RUTH: You've been to the big trees. You've got leaves on your coat. Henrik thinks that I don't know. I've known since the first night. A mother does.
HIM: I'm so sorry, Mrs Adler.
RUTH: Was he in pain?
- No. He was humming your lullaby. {hum+2, ruth_knows}
  RUTH: Then he wasn't quite alone. Thank you for telling me the truth.
- It was only a Shade. {hum-5}
  RUTH: That's the second time you've told me that. Go home, dear. Please.

=== m10 | What Jonas signed | home
? Captain Brandt has found something. She wants to show it to Cole at home, where nobody can listen.
$ 80
= Meridian had warned the police about the crack at the tram stop, and it was Jonas who put the warning in a drawer. Kess had offered to pay his mother's hospital bill. Jonas thought it was a false alarm. His guilt was so great that it tore a crack open.
~ night
* BRANDT
BRANDT: Close the door. Nobody knows that I'm here.
HIM: What's happened?
BRANDT: I've been looking for more of those Meridian papers. I found this one, in our own building. Read it.
HIM: 'Site 38. Harbour Street, tram stop. Opening expected Saturday, 18:41.' ...This is our crack!
BRANDT: Meridian warned us, the day before. Somebody at my station took this paper, signed for it, and put it in a drawer. He told nobody. Look at the signature.
HIM: ...Jonas.
BRANDT: I have to arrest him. But he's your friend. So I'm giving you one hour with him first.
> go corner_mid | Find Jonas. He walks the streets at night when he can't sleep
* JONAS
JONAS: You've got the paper. I can see it in your hand.
HIM: You knew. You knew about Harbour Street!
JONAS: There were nine warnings that week, Cole! Nine! Eight of them were false. I closed the street every time, and nothing happened, and everybody shouted at me. And then Kess came. He was so friendly. He said, 'Just ignore the ninth one, and we'll pay your mother's hospital bill.' I thought it was false, too! I swear it!
HIM: Lena was there. I was there!
( JONAS gestic_talk_sad_01 )
JONAS: I didn't know that you'd be there! I found out from the camera. I saw you two laughing, with that stupid umbrella. And then it went white.
- That's why you slept in your car for three weeks. {hum+2}
  JONAS: I couldn't go home. Every time I closed my eyes, I saw her.
- You let me say thank you to you! {hum-1}
  JONAS: I know. I wanted to tell you every single day. I was too scared.
( shake )
JONAS: What's that? Cole? I'm so cold.
HIM: Jonas, come here. There's something behind you. Come here, now!
( crack )
-- Hedda had said it: a crack opens when somebody loses more than they can bear. This one belonged to Jonas.
> fight bbb,bba,bbb at corner_mid | Shades! They're coming out of Jonas's crack
* JONAS
( crack )
( JONAS kneel )
( see JONAS )
-- Jonas was on his knees in front of it. He wasn't trying to get away. He was leaning towards it.
JONAS: It's quiet in there. They'd make me forget it, wouldn't they? I'd forget what I did.
- (pull him out) I forgive you, Jonas. {hum+6, jonas_forgiven, jonas_alive}
  JONAS: You can't. Nobody could.
  HIM: Not today, maybe. But I will. Give me your hand.
  ( JONAS up )
  -- Cole pulled him out with both hands.
- (pull him out) No. You're going to live with it. {hum+0, jonas_alive}
  JONAS: That's worse.
  HIM: I know. Get up.
  ( JONAS up )
  -- Cole pulled him out with both hands.
- (let him go) {hum-10, jonas_lost}
  ( JONAS up )
  ( JONAS into )
  -- Cole didn't move. Jonas looked back at him once, and he nodded, as if that was fair. Then he went in, and the crack closed behind him.
* [jonas_alive] JONAS
JONAS: What do I do now?
- Tell Brandt everything. And then tell a judge. {hum+3, jonas_witness}
  JONAS: I'll go to prison.
  HIM: Yes. And I'll visit you.
- Go away. I don't want to see you again. {hum-3}
  JONAS: ...All right. There's a new plant in your flat, by the window. I didn't know if you'd seen it.
* [jonas_lost] 
( put radio 0.1 -1.2 )
( shot 0.5 1.0 0.2 0.1 0.05 -1.2 )
-- His radio was lying in the road. 'Jonas?' said Brandt's voice. 'Jonas, where are you?' Cole didn't answer her.
> seal 2 at corner_mid | Sew the last cracks shut

=== m11 | The bell at Harbour School | harbour_school
? One of Meridian's machines is running right behind a school, and the children are still inside.
$ 150
=[saved_school] Meridian ran one of its crack machines behind Harbour School. Cole stayed and got all thirty-one children out. The truck with Meridian's secret files was burned.
=[took_truck] Meridian ran one of its crack machines behind Harbour School. Cole went after the truck with the secret files, and he got them. But two of the thirty-one children didn't come out.
~ day
* ELENA NIA
NIA: There you are! Meridian's put a machine on the building site behind the school. I heard it from the roof. Thump, thump, thump, like Hedda said. It's opening a crack!
ELENA: I'm Elena Voss. I teach here today. I've got thirty-one children sitting under their tables. I've told them that it's a game.
ELENA[love_elena]: Hello, you. I'd kiss you, but I'm holding the class guinea pig. Please tell me that you've got a plan.
HIM: How long until it opens?
NIA: A few minutes!
ELENA: There's something else. One of the guards talked to me. There's a green truck outside, with all of Meridian's files in it. Everything they've done. They're driving it to the pit under the Tower, to burn it. Now.
NIA: Cole, that's the proof! Names, dates, everything! If they burn that, we'll never be able to prove it!
( shake )
ELENA: The windows are cracking. You have to decide.
- The children come first. Forget the truck. {hum+6, saved_school}
  NIA: You're right. Of course you're right. Come on!
- Nia, you get the children out. I'll get the truck. {hum-8, took_truck}
  NIA: On my own? Cole, I can hold up a COIN!
  ELENA: Then go. We'll do it without you.
> [saved_school] hold 75 at school_yard | Hold the yard while the children get out
> [saved_school] fight bba,bbb at harbour_school | The last Shades, at the harbour side
* [saved_school] ELENA NIA
ELENA: Thirty-one. I've counted them four times. Thirty-one children and one guinea pig!
NIA: One of the boys asked me if you're a good monster. I said yes. Was that all right?
- That's the nicest thing anybody's called me all month. {hum+3}
  ELENA: They've already started drawing you. You've got six arms.
- And the truck? {hum+0}
  NIA: Burned. I saw the smoke. I don't care. Look at them. They're all here.
> [took_truck] race 90 at tower_pit | Reach the pit before the truck does
> [took_truck] fight bbb,bbb human at tower_pit | Take the files from Meridian's men
* [took_truck] NIA
NIA: So you've got the files. All of them?
HIM: All of them. Names, dates, everything. What about the children?
NIA: Twenty-nine.
HIM: There were thirty-one.
NIA: I know how many there were. Two of them were still in the cloakroom when it opened. Elena ran back in, and she couldn't reach them. I held up the door as long as I could. I didn't even know I could do that. It wasn't long enough.
- I had to choose. {hum-4, act2_cold}
  NIA: Yeah. You did.
- I chose wrong. {hum+3}
  NIA: Don't tell me. Tell Elena.

=== m12 | Dinner at Rosa's | cafe
? Rosa's closed the café tonight. She's cooking for everybody, and Cole's invited.
$ 0
= Rosa cooked for all of Cole's friends, and everybody told a story that they never want to forget. Then Lorne sent a message: Kess will show Cole something about the trucks.
~ dusk
* ROSA BRAM MAYA
ROSA: He's here! Come in, sit down. Tonight nobody saves the world. Tonight we eat.
BRAM: I've brought you a chair. I broke one at Milo's wedding, and I've been feeling bad about it ever since.
MAYA: I've got forty minutes. I told the hospital that I'm in a meeting.
ROSA[love_rosa]: Come here, amor. Closer. You smell of smoke. I've decided that I like it.
MAYA[love_maya]: Your hands are warmer today. I checked. Only once as a doctor.
ROSA: Now, a rule. Hedda says that we should tell each other our stories, so that nobody can take them away from us. So everybody tells one thing that they never want to forget. I'll start. My mother's hands, with flour on them. Bram!
BRAM: The first wall I ever built. It fell over. I was so proud of it.
MAYA: Camping, when I was seven. Rain on the tent. And nobody needed me for anything.
ROSA: And you, Cole?
- Lena, laughing so hard that she had to sit down in the road. {hum+6, remember_laugh}
  ROSA: What was so funny?
  HIM: I'd been saying 'umberella' all my life. Nobody had ever told me that it was wrong.
- The first time I used the fire. It felt wonderful. {hum-4}
  -- Nobody laughed. Rosa put more stew on his plate and said nothing.
- I had one. It was a song. I've lost it. {hum+2}
  MAYA: Then tell us about the day you first heard it. We'll keep that for you.
( tender )
-- For an hour nobody looked out of the window. Bram sang. It was terrible, and they made him sing it twice.
( shake )
ROSA: No! Not tonight! Not here!
> fight bbb,bba,bbb at cafe | Keep the Shades away from the café
* ROSA
ROSA: They've broken my big window, and three plates. And you're bleeding on my floor. Sit down!
HIM: They came because of me.
ROSA: They came because it's warm in here. Did you see that one by the table? It picked up a chair that had fallen over. It put it back where it belongs!
- It used to be somebody who sat at tables. {hum+3}
  ROSA: Yes. I'll leave the light on tonight. In case one of them finds the way.
- I should keep away from all of you. {hum-2}
  ROSA: That's the most stupid thing anybody's ever said in this café. Eat your stew.
ROSA: Oh, and there's a letter for you. It was under the door. Very expensive paper.
-- 'Mr Cole. You think that I'm a monster. Ask Mr Kess to show you what the trucks are for, and then decide. He'll be at the Last Café tonight. V. Lorne.'

=== m13 | The trucks | last_cafe
? Kess is waiting at the Last Café. He wants to show Cole what Meridian's trucks are carrying.
$ 160
= Meridian's trucks were carrying people to the pit under the Tower, so that the machines could take their names. Cole freed twenty-three of them. And he learned why it happened to him and Lena: Kess had chosen the tram stop. He was the man with the map, at the market.
~ night
* KESS
KESS: Mr Cole. Sit down. The coffee's awful.
HIM: Lorne says you've got something to show me.
KESS: Lorne thinks I'm going to show you empty trucks and tell you a nice story. I'm not going to do that. I can't sleep any more.
HIM: What's in the trucks?
KESS: People. From the clinic, and from the shelters. People that nobody will miss. They're driven into the pit, and the machines take their names. That's what the lights in this city run on. And that's what his door needs.
- Why are you telling me? {hum+0}
  KESS: I used to be a music teacher, you know. Violin, for small children. I'd like to be somebody that they'd still say hello to.
- And you've known this the whole time! {hum-1}
  KESS: Yes. I planned it. I'm very good at planning.
KESS: The next trucks come at two o'clock. I'll walk ahead. Follow me, but not too close. If his people see us together, it's over.
> tail KESS at corner_east | Follow Kess, but not too close
> fight bbb,bbb,bb human at tower | Stop the trucks at the gate
> play 9 locks at tower | Break the locks and let the people out: E when the rings meet
* KESS
KESS: Twenty-three people. They're all out. You did it.
HIM: We did it. Now come with me to Brandt, and tell her everything.
KESS: I can't. He's just rung me. He knows. He's got my daughter, Mr Cole. She's nine. He says that if you leave here alive, I'll never see her again.
HIM: Kess, we can get her out.
KESS: Maybe. But I can't take that risk. I'm sorry. I really am.
HIM: You're a violin teacher. I throw cars. You can't win this.
KESS: I know what you can do. I've watched you for weeks. You step in with your left foot. You burn first and think afterwards. And you never look at the ground.
HIM: Why would I look at the ground?
KESS: Because I've been here since noon, Mr Cole. I've got a map of this yard, too.
- I don't want to hurt you, Kess. {hum+1}
  KESS: I know. That's the part I'm counting on.
- Then show me how good your map is. {hum-1}
  KESS: Thank you. That makes it easier.
( KESS at 0 -5 )
-- He walked backwards into the dark, away from Cole. You could see his lips moving. He was counting his steps.
> boss KESS 700 kess at tower | Kess is fighting for his daughter
* KESS
KESS: ...That's enough. You've won. Finish it. You'll want to, when you hear the rest.
HIM: What rest?
KESS: Somebody had to choose where the cracks would open. I did that. I went round the city with a map, and I marked the places. I said that I was doing a survey, for the trams.
-- The market. The polite man with the map, who'd asked him about the tram stop on Harbour Street.
HIM: That was you. I told you how many people would be there! I told you that my sister was coming!
KESS: You did. You were buying onions. You were very friendly.
- (kill him) {hum-10, kess_dead}
  -- It was easy. That was the terrible thing about it. At the end he said a girl's name. Cole wrote it down, so that somebody would know it.
- You're going to tell all of this to a judge. {hum+4, kess_alive, kess_witness}
  KESS: And my daughter?
  HIM: Bram's got forty builders, and Nia can walk on walls. We'll have her out by the morning.
  KESS: ...Why would you do that for me?
  HIM: Not for you. For her.
- Get your daughter, and disappear. {hum+2, kess_alive}
  KESS: You're letting me go? After that?
  HIM: You'll remember every one of those people. Every night. That's enough.

=== m14 | The other Cole | old_park
? There's somebody in the Old Park at night who looks exactly like Cole.
$ 100
= Part of Cole never came out of the crack: the part that feels things. It had his face and his memories, and it wanted his life back.
=[mirror_whole] Cole took his other half back. It hurt, but he's whole again.
=[mirror_dead] Cole killed his other half. Since then nothing hurts, and that's not a good sign.
=[mirror_free] Cole let his other half go. It's still out there somewhere.
~ night
* NIA
NIA: This is going to sound mad. Last night, at three o'clock, I saw you at the café. And at three o'clock I also saw you on the roof of the school.
HIM: I was at the café.
NIA: I know! So who was on the roof? He looked exactly like you. He was crying.
HIM: Crying?
NIA: That's how I knew it wasn't... Sorry. That came out wrong.
- No. Say it. {hum+2}
  NIA: You don't cry any more. You don't really laugh either. You make the face, but it's not real. Rosa's noticed it, too.
- Did you talk to him? {hum+0}
  NIA: Yes. He asked me whether your plant's all right.
NIA: He's over there, in the old trees. I'll wait here. If only one of you comes back, I'll ask a question that only the real Cole can answer.
> find 4 at old_trees | Look for him among the old trees
+ My umberella! With the broken rib. I had it with me at the tram stop. I never got it back.
+ Somebody's been sleeping here. That's Lena's scarf. He's been using it as a pillow.
+ There's something cut into this tree. 'My name is Cole.' Twenty times. He's trying not to forget it.
+ A piece of paper. It's a song. It's MY song, the one I lost. He still knows all the words.
* MIRROR
( light crack )
( MIRROR kneel )
( see MIRROR )
-- He was sitting under the biggest tree. He had Cole's face, and Cole's hands, and Cole's old jacket.
MIRROR: You took your time.
HIM: What are you?
MIRROR: I'm you. When you came out of that crack, you didn't come out whole. Your body got out, and the fire got out. I'm what stayed behind. I'm the part that feels things.
- That's a lie. {hum-2}
  MIRROR: When did you last cry about Lena? You lost your sister, and you haven't cried once. Didn't you think that was strange?
- ...I thought it was just the cold. {hum+3, mirror_heard}
  MIRROR: That's me. That's what it feels like when I'm not there.
MIRROR: And every time you use your fire, it burns one of our memories. I can feel them go. Yesterday it was Mum's kitchen. I could smell it, and then you lit up a street, and it was gone.
HIM: I saved people in that street.
MIRROR: I know. I was so happy about it. You weren't.
( MIRROR up )
MIRROR: There's only one Cole, and there are two of us. I want to live. I'd be better at it than you, and you know it.
HIM: And what would you do with it?
MIRROR: I'd ring Mum. I'd say sorry to Jonas. I'd water the plant every Sunday, and I'd be frightened of dying again. Do you know how nice that is, to be frightened?
- We could share it. {hum+2}
  MIRROR: You say that because it's the clever thing to say. You don't want it. You don't want anything. That's what I've got, and you haven't.
- You're only what I lost. {hum-2}
  MIRROR: No. I'm what you left there.
MIRROR: You've got the fire. But I know every move you'll make, because I'd make it too. Come to the fountain. I don't want to do it in front of Lena's scarf.
> boss MIRROR 950 mirror at old_fountain | Fight your other half
* MIRROR
MIRROR: You always start with the left. Mum used to laugh about that.
( MIRROR kneel )
( see MIRROR )
-- He couldn't get up any more. He was bleeding light. It was warm, and it was the first warm thing that Cole had felt for weeks.
- (kill him) {hum-12, mirror_dead}
  MIRROR: Oh. All right. Then... look after the plant.
  -- And then it was very quiet, and nothing hurt. Cole knew that he ought to be sad. He waited for it. It didn't come.
- (give him your hand) There's room for both of us. {hum+10, mirror_whole}
  MIRROR: It'll hurt. You'll feel everything, all at once. Mum. Lena. Everybody.
  HIM: I know. Come on.
  -- It did hurt. It was three weeks of it, all at the same time. Cole lay down in the grass and cried like a child. Then he smelled onions, and rain, and he began to laugh.
- Go. Live somewhere else. Just stay away from me. {hum+2, mirror_free}
  MIRROR: You'll get colder and colder without me.
  HIM: Then you'll have to be warm for both of us.
> go old_park | Go back to Nia
* NIA
NIA: Stop! Don't come any closer. What do I wear in bed?
HIM: A jacket.
NIA: ...Okay. It's you. Come here.
NIA[mirror_whole]: You're crying. You're really crying! I'm so happy! That sounds awful!
NIA[mirror_dead]: It is you, isn't it? You look so... never mind. It's late.

=== m14b | Somebody to come home to | fountain
? Hedda says it'll be over soon, one way or the other. This is the last quiet evening.
$ 0
= On the last quiet evening, Nia sent Cole home to the people he loves. In the morning Hedda called for him: something is happening to the thread on his hand.
~ dusk
* NIA
NIA: Welcome to the worst club in the world. I've got nuts, and I've got bad news. Hedda says that something big is coming. Tomorrow, or the day after.
HIM: Then we should get ready.
NIA: No. You should have an evening off. This is the last quiet one, and you're spending it with me, on a cold fountain. Isn't there somebody you'd rather be with?
- There is. {hum+3}
  NIA: Then why are you still here? You can fly, and you're still slow!
- I don't want anybody near me when it starts. {hum+0}
  NIA: That's exactly how it gets people. They think they have to be alone. Go and see somebody. Please.
NIA: I'll keep watch. If something happens, I'll ring twice.
> fight bbb,bba at fountain | A few Shades first
> [heart_rosa] go cafe | Go to Rosa
> [heart_maya] go hospital | Go to Maya
> [heart_kira] go gym | Go to Kira
> [heart_elena] go school | Go to Elena
> [heart_zara] go stage | Go to Zara
> [heart_none] go home | Go home
* [heart_rosa] ROSA
( tender )
ROSA: We're closed. For everybody except you.
HIM: Rosa, tomorrow I may have to...
ROSA: No. No tomorrow. I've locked it out. Help me put up the chairs.
-- They put up the chairs together. It took a long time, because every time she walked past him, she stopped and left her hand on his back.
ROSA: I'm so angry with you. I had a quiet life. Now I hear a door, and I turn round, and I hope that it's you.
- Then be angry with me upstairs. {hum+6}
  ROSA: ...Turn off the light. No, leave it on. I want to see your face.
- I'll come back. I promise. {hum+6}
  ROSA: You've got my key, and half of my bed, and you never hang up the towel. You'd better come back. Come here.
* [heart_maya] MAYA
( tender )
MAYA: I'm off work. I just told them I was going home, and I went. I've never done that before!
HIM: How does it feel?
MAYA: Like stealing. It's wonderful.
( MAYA touch wrist )
( wide )
-- She took his wrist, as always. This time she didn't count. She just held it.
MAYA: I know everything that can happen to a body. I've got all the Latin words for it. Tonight I don't want to think of a single one. I only want to think of you.
- Take me home, Maya. {hum+6}
  MAYA: It's four floors up, and there's nothing in the fridge. ...Walk faster.
- I'm scared. {hum+7}
  MAYA: So am I. Come on. Let's be scared together, where it's warm.
* [heart_kira] KIRA
( tender )
KIRA: Gloves on. If the world's ending, I want to beat you once first.
-- It started as a fight. Then they were both lying on the mat, out of breath, and nobody wanted to get up.
KIRA: I hate losing. And I'd lose to you every day, if we could stay like this. Say something. Quick, before I say it.
- Best of three? {hum+6}
  KIRA: At my place. And no rules about holding.
- I love you, Kira. {hum+7}
  KIRA: ...I love you, too. And if you die tomorrow, I'll be furious. Now help me up. No. Don't help me up yet.
* [heart_elena] ELENA
( tender )
ELENA: I've been marking the same essay for an hour. It's about courage. I can't concentrate, because I keep looking at the door.
HIM: What does it say?
ELENA: 'Courage is when you're scared and you go anyway.' She's nine years old. I gave her a star.
( ELENA idle_touch_face_01 )
( see ELENA )
-- She took off her glasses, folded them, and put them away.
ELENA: You know that I always read the last page of a book first. I have to know how it ends. Tonight I don't want to know. Tonight I just want you.
- Then come here. {hum+6}
  ELENA: Walk me home. Slowly, as far as the corner. After that, not slowly at all.
- Read to me. {hum+6}
  ELENA: At my place? For how long? ...Oh. That long. Yes.
* [heart_zara] ZARA
( tender )
ZARA: There's no music, have you noticed? I turned it off. I wanted to know whether you'd stay when it's quiet.
HIM: I'm still here.
( ZARA embrace )
( wide )
-- She put her arms round his neck, and they danced a little, without any music.
ZARA: Everybody wants Zara from the stage. Nobody's ever wanted to see what comes after. When I take off my shoes, and I'm tired, and I'm not funny. I'd like to show you. I'm more scared of that than of the Shades.
- Take off your shoes, Zara. {hum+6}
  ZARA: ...Okay. Okay. Come home with me. It's a mess. I'm a mess.
- I like you best when you're not funny. {hum+6}
  ZARA: That's the nicest and the rudest thing that anybody's ever said to me. Taxi!
* [heart_none]
-- There was a light on in his window. For one second he thought: Lena.
-- It was only the lamp. But somebody had left a pot of stew in front of his door. There was a note on it, in Rosa's writing. 'EAT THIS. SITTING DOWN.'
HIM: ...Yes, Rosa.
- (eat it, sitting down) {hum+6}
  -- Under the pot there were more notes. From Bram, from Maya, from Ruth Adler. Nothing important. 'Take a coat, it's going to rain.' He read them all twice.
- (leave the lamp on for the others) {hum+5}
  -- Around midnight somebody knocked, only to see how he was. Then somebody else. In the end six people were asleep on his floor, with their shoes on.
( fade )
-- The city managed without him for one night.
( light day )
--[!heart_none] In the morning she was still asleep, with her hand on his chest. He lay still, so that he wouldn't wake her. He counted his own heartbeats. There were more than the day before.
--[heart_none] In the morning they were all gone. They'd done the dishes. There was a note: 'Same time tomorrow?'
-- Then the phone rang. Twice.
> fight bbb,bbba,bb at corner_south | Nia rang twice! Help her at the south crossing
* NIA
NIA: There you are! It's been going on since six o'clock, and I didn't call you until nine! I'm a really good friend!
HIM: You are. Thank you.
NIA: And you're warm! You're actually warm! Good. We'll need that. Hedda wants to see you, at the house where you grew up. She said 'please'. She never says 'please'.
