# Places that run on their own · Study

**Research for the [Expansion era](../high-level-design.md#the-expansion-era), 30 December 2026.** Three sources and two small measurements. General web searches found little that is reliable, so this is a short list and no survey.

## What other games do

"Lesson" is my judgment.

| Game | What it does | Lesson for us | Source |
|---|---|---|---|
| AdVenture Capitalist | The Moon and Mars are separate sets of investments beside Earth. Its lead designer wrote that the slow Moon alone "felt agonizingly slow", and that fast progress "was super satisfying" | A new place has to move fast from the first minute | [Developer notes](https://steamcommunity.com/app/346900/discussions/0/523898291494376045) |
| Kittens Game | A mission opens each planet, and each has buildings of its own | Opening places one by one is good. Five more shops would be too much for a phone | [Code](https://github.com/nuclear-unicorn/kittensgame/blob/master/js/space.js) |
| Universal Paperclips | Counts probes that were lost to hazards, to value drift and in combat | Fits its dark story. Ours never takes away | [The game](https://www.decisionproblem.com/paperclips/index2.html) |

## How often something happens

A small model without the engine: five sites that open on days 0, 2, 5, 7 and 9, seven visits a day, three jobs at once that each push a site by their full length, and stages that take 1.35 to 1.5 times as long as the one before.

| Question | Result |
|---|---|
| New site stages per day | 7 to 8 |
| Visits that find at least one | About half |
| Longest time without one | 15 to 29 hours |
| Time until a site is finished | 1 to 5 days after it opens, and in the slowest version the last one does not finish within the 13 days |
| Helping the oldest, the newest or each in turn | In three of the four versions exactly the same. In the slowest one single sites finish up to two days apart, and the number of stages stays practically the same |

So the rhythm is right and the last stages of a site are too long. Phase 5 has to flatten them. The model knows neither prices nor production, so it says nothing about the length of the era.

## What larger numbers cost

One operation in Rust on the Linux server, mean of 20,000:

| Digits | Read | Write | Percentage | Multiply and divide |
|---:|---:|---:|---:|---:|
| 170, the end of Awakening | 0.4 µs | 1.3 µs | 0.3 µs | 0.7 µs |
| 256, today's limit | 0.6 µs | 2.8 µs | 0.3 µs | 1.2 µs |
| 512 | 1.3 µs | 9.6 µs | 0.7 µs | 2.7 µs |
| 1,024 | 3.2 µs | 18.7 µs | 1.3 µs | 8.4 µs |

Expansion should end near 260 digits, close to the second row. The effect on a whole screen is not measured yet.

## What the audit of the pages changed

Seven agents looked at the first pages on 30 December 2026, each from one angle. None of them built or measured with the real engine unless the table says so.

| Found | Now |
|---|---|
| The best moment, a copy that races through the player's own weeks, was not on the screen | The page shows the outpost's own living picture. It climbs six stages in three minutes, and a return replays what was missed |
| "Who goes?" and a price on "Send Echo" read as if Echo left home | "Who leads the Moon?", the effect now and with a finished outpost, and "Still helps at home" |
| Only the chosen place could be read, and a strip of 20 marks repeated its bar | A ring of 20 marks around every place on the map |
| The time of a job as its push would finish every outpost in one to three days. Automatic jobs do up to 559 hours of work in a day alone, measured with the engine | The push is the time that the job can take at most when it starts |
| A factor on the leader's effect made Void worth twice as much and Chorus nearly nothing | An equal share for each stage, apart from everything else that the effect grows with |
| Eight Insights were more than a careful player may have | Six, and the step that opens a place pays them |
| A finished outpost before layers exist had no use for a push | The push goes to another one or is kept |
| Two devices that open the same place would split a save | Handled like a result of a pair |
| The word site | Outpost |
| Closed names too pale, faces over planets, no form for large text, no order for VoiceOver | Settled in the app's design |

Not taken: opening places free of charge, because Insights would then buy nothing in this era. No change of leader at all, because it is the insurance against regret. Holding back a place until the newest outpost has grown, because no reward is held back.
