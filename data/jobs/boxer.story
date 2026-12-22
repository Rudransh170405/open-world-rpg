=== b1 | The first round | gym
? Tibor runs boxing matches at the open gym. He needs a fighter nobody has heard of.
$ 60
* TIBOR
TIBOR: You've got the shoulders. But I need somebody who looks like he'll lose, so that people bet against him. Turn round. Perfect! You look hopeless.
HIM: What are the rules?
TIBOR: Fists only. No fire, no magic. When he lies down, you've won. When you lie down, I've lost my money, so please don't.
> box FOE 120 at gym | Win with your fists alone
* TIBOR
TIBOR: Who ARE you? No, don't tell me. If people know you're good, nobody bets against you, and I don't earn anything. Come back tomorrow. Eat meat.
=== b2 | The man who laughs | gym
? The next one laughs every time he's hit. It makes people nervous.
$ 110
* TIBOR FOE
FOE: Ha! Look at him! I like him. I'm going to feel terrible when I knock him out.
TIBOR: He does that. He laughs. He laughed at his own divorce. Don't listen to it.
- I'll give him something to laugh about.
  FOE: HA! Good! That's good!
- Shake hands? {hum+1}
  FOE: ...Nobody ever does that. Now I do feel terrible.
> box FOE 170 at gym | Beat the man who laughs
* FOE
FOE: Ha. Ow. Ha ha. Ow! Don't make me... You've got a left like a tram, mate. Come to supper some time. My mum'll want to meet you.
=== b3 | Take the fall | gym
? Somebody has bet a lot of money that Cole loses his next fight.
$ 90
* TIBOR
TIBOR: It's a bit delicate. There's a gentleman who has bet against you. He'll give you four hundred dollars if you lose on purpose.
- No. I don't lose on purpose. {hum+2, box_clean}
  TIBOR: I was afraid of that. All right. All right! I'll put my own money on you, then, God help my wife.
- Give me the money. {money+400, hum-4, box_bent}
  TIBOR: Sensible. ...I'd hoped you'd say no. Never mind. Go on, then, and make it look real.
> box FOE 210 at gym | Fight, whatever you've promised
* TIBOR
TIBOR[box_clean]: You won! I bet everything on you! I'm rich, and there's a very angry gentleman looking for both of us! I've never been so happy!
TIBOR[box_bent]: You took his money to lose, and then you WON! He's furious! Everybody's furious! ...I've never enjoyed an evening so much.
=== b4 | The belt | gym
? The champion of the east side has never lost a fight. Nobody likes him.
$ 260
* TIBOR FOE
FOE: They say you're the one who throws fire. Go on, then. Throw it. I would.
HIM: Not in here. Just fists.
FOE: Then you're a fool, and you'll lose.
> box FOE 290 at gym | The title fight
* TIBOR FOE
FOE: You could have burned me, the whole time. And you didn't. That's a real win. ...Here's the belt. It's heavy, and it pinches. Look after it.
TIBOR: LADIES AND GENTLEMEN! From nowhere! For nothing! The CHAMPION!
=== b5 | Defend the belt | gym
? There's always somebody who wants the champion's belt.
$ 200
> box FOE 310 at gym | Defend the belt
