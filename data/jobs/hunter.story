=== x1 | Pin forty-two | east_station
? The police at the East Station pay cash for every crack that Cole sews shut.
$ 90
* SERGEANT
SERGEANT: Sign here. And here. And this one says that we never met. There's a small crack behind the Harbour School. It's harmless so far, but it's growing. The children have given it a name. It's called Gerald.
> seal 1 at harbour_school | Sew Gerald shut
* SERGEANT
SERGEANT: That was quick. The children are angry with us. They've written a petition. They want Gerald back.
=== x2 | The one that moves | east_station
? One crack keeps moving. It's never where the report says.
$ 130
* SERGEANT
SERGEANT: Four reports from four streets, all in one hour. Cracks don't move. This one does. Find out why.
> find 3 at corner_north | Find out where it's walking to
+ Frozen footprints. The crack isn't moving by itself. It's following somebody.
+ A bus ticket. Whoever it is, they took the bus to the cemetery.
+ Frozen flowers, with a card: 'One year today.' Somebody's grieving. That's what the crack's following.
> fight bb,bba at cemetery | The crack has stopped at a grave. Fight what comes out
> seal 1 at cemetery | Sew it shut, very gently
* MOURNER
( MOURNER kneel )
( MOURNER hold hat )
( see MOURNER )
-- A man was sitting on the bench with his hat in his hands. 'It's followed me since my wife's funeral,' he said. 'I thought, if I just keep walking, it can't open.'
- Sit with him a while. {hum+4}
  -- They didn't say anything. After an hour the man put on his hat. 'She'd have liked you,' he said. 'She liked quiet people. I was a great disappointment to her.' It was the first time he'd smiled in a year.
- You can go home now. {hum+2}
  -- 'Yes,' the man said. 'Home. That's the other thing I'm afraid of.' But he went.
=== x3 | The nest | east_station
? Three cracks have opened round the same trees, on the same night.
$ 200
> seal 3 at old_trees | Three cracks round the old trees
* SHADE
( SHADE at 0 -4 )
( giant SHADE 1.7 )
( look SHADE )
SHADE: Shut. Shut. Shut. Three doors, and you shut them all.
HIM: That's the job. You're the last one out here. Go back, and I'll shut the small one behind you.
SHADE: Back? There is nothing to eat there. Here is warm. Here is you.
> boss SHADE 620 nest at old_trees | Something big came through. Stop it
* SERGEANT
SERGEANT: We watched it all from the roof. Afterwards we passed a hat round for you. It's in the envelope. There's a button in it, too. That was Kowalski. He means well.
=== x4 | The old one | east_station
? The oldest crack in the city, behind the church, has come open again. Hedda closed it once, long ago.
$ 320
* HEDDA
HEDDA: I sewed that one shut when I was twenty-six, long before anybody had heard of cracks. Now it's come open again. Threads get old. So do I. You'll have to do it for me.
HIM: What's in it?
HEDDA: The first man who ever fell into a crack. He's been in there for forty years. He's forgotten his name, his wife, everything. There's only the cold left.
* SHADE at church
( SHADE at 0 -4 )
( giant SHADE 1.25 )
( look SHADE )
SHADE: What time is it? It's still dark. Is it four yet?
HIM: It's late. Can you hear me? How long have you been in there?
SHADE: I only went out for the milk. The dough needs an hour. I only had an hour. Who are you? You're not the boy with the milk.
- No. But I'll help you go to sleep. {hum+3}
  SHADE: Sleep! I can't sleep, it's a weekday!
- Nobody's waiting for you any more. {hum-2}
  SHADE: You're lying. They're standing outside. I can hear them. They're hungry!
> boss SHADE 950 baker at church | The first one
* HEDDA
HEDDA: His name was Anton Holm. He was a baker. I looked it up. They say he made very good bread. ...Now there are two of us who know that. He can rest.
=== x5 | Another pin | east_station
? Two more cracks at the east end, for the usual money.
$ 140
> seal 2 at corner_east | Two cracks at the east end
