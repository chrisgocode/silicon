# Awakening · Review

**Status: built, tested and live on staging since 30 December 2026. TestFlight and the direct install are both build 30000032. Approved on 30 December 2026.** The [idea](awakening-phase-1-review.md) was approved before. Requirements, tests and code were done in one go, as agreed.

## What you get

1. **Nine companions.** They come with the stages, stay for good and always help. [Pictures of the pages](ideas/companions.html).
2. **Jobs train them.** Every offer shows a face. A higher level makes that companion 10% stronger.
3. **You can choose the next job while every slot is busy.** The key says "Do next".
4. **Four pairs, each with one of two results.** Every new stage allows one free swap.
5. **Six stages,** from Artificial Intelligence to Planetary Computer, each with its own picture and its own place around the machine.
6. **7 upgrades, 15 designs, 4 projects,** new kinds of jobs, a second Grand Challenge and its Breakthrough.

## The pace

Regular player, days after Neural Network V, played with the real engine:

| Day | Stage | Companions |
|---:|---|---|
| 0.3 | Artificial Intelligence | Dynamo, then Frost at 1.1 |
| 2.3 | General Intelligence | Pulse, then Hunch at 3.1 |
| 4.3 | Superintelligence | Chorus, then Quirk at 5.0 |
| 6.0 | Autonomous Factory | Atlas, then Echo at 6.6 |
| 7.3 | Planetary Network | Void at 7.8 |
| 8.6 | Planetary Computer | |
| 10.3 | The last step | |

- **A step, a stage or something new comes at least every 11.3 hours,** nights included. The longest time without a new thing of any kind is 21.4 hours, late in Superintelligence, with steps in between.
- **18 to 27 different things to buy on every day.**
- **The 10% rule holds** for every upgrade, design, project, companion and pair.

## What differs from the approved idea

| What | Why |
|---|---|
| About 10¼ days instead of twelve | It is within the approved 10 to 14 days, and you prefer the faster option |
| Without any companion the era takes 3½ times as long, not three times | With all nine above 10%, their effects multiply |
| Void counts steps instead of every ×10 in Operations | Every ×10 would run away at the end |
| Pulse gives lab time when Overclock starts | The labs then never have to change their speed for ten seconds |
| Hunch adds Cycles while research runs | Paying at the end of a project would have rewarded waiting |
| Chorus brings a job of its own instead of a slot | A slot would have broken the rule that only skills add slots |
| Quirk counts new designs, and Frost counts coolers | The number on the card then grows with every purchase |
| Whom you train first hardly changes the length of the era | So no choice can be wrong |

## Your save

Everything stays as it is, prices too. What you have already earned counts at once: whoever has passed a step meets its companion right after the move, and a short notice names all of them. **The move is one-way.** Every save on staging was backed up first.

## Mistakes found on the way

- **The lamps under the screen hung too low, also in the version you have now.** They came with the Hub. They are in place again.
- **From Workstation on, every picture was already full when you reached the stage.** The machine now fills up while you play it.
- **The names of the portraits did not match their colors.** They are Relay, Amber, Violet and Blue.
- **Every screen of a late machine asks the engine about 140 questions,** and each of them read all rules again. That is fixed. The engine's part is now less than half in every era, which also helps fast buying.

## What was checked

| Check | Result |
|---|---|
| Rules, pace and server | 3,071 tests. One full run passed 3,069. The other two were an outdated version list in a test and a time limit that was too short. Both are corrected and passed when repeated, but the full run was not repeated |
| Random games | 600 games of random moves give the same result in the engine and in a separate calculator |
| The app's logic | 496 tests, and 63 of them again with the rules before Awakening |
| The screens | All 87 screen tests in Xcode Cloud, build 30000031 |
| The app with the real server code | Two phones, a bad connection, three random games with 8 or 9 companions, and an older save that moves while a second phone follows |
| Staging | The new rules are active. A trial save on the rules your guest save has (`machines.4`) moved to them, and was deleted afterwards |
| Backup | Taken 30 minutes before the switch. Nobody had played in the last 4.8 hours before it, and nobody played in between |
| Requirements | 1,578 active, none without a test or other evidence |
| Pictures | All six stages, Companions, Jobs, Hub and Build looked at on two iPhone sizes |

## Not shown yet

- Your own two saves moving. They are encrypted, so I did not open them.
- Speed and feel on a real iPhone.
- The 19 requirements that need other evidence, all from earlier work ([Evidence](evidence.md)).
