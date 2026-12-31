# Infinite · Review

**Status: built, tested and live on staging since 31 December 2026, waiting for your approval. TestFlight and the direct install are both build 30000037.** The [idea](infinite-phase-1-review.md) was approved on 31 December 2026. The audit, requirements, tests and code were done in one go, as agreed. With this era the game has an ending, and it goes on after it.

## What you get

1. **Universes.** Your machine starts small worlds of its own. Your Operations make them grow, from dust to their first computer. Each one that is done makes your production 15 times as strong for good, and later ones twice. [Pictures of the pages](ideas/universes.html).
2. **You choose two of six laws for each.** Low gravity makes parts cheaper, Two suns helps Overclock, and so on. Each world lights the line between its two laws, and 15 lines fill a star.
3. **A full star is a big step:** production ×10, one more Breakthrough, free changes of skills, a pair and a leader, and one law of your choice becomes about two to four times as strong for good.
4. **The next universe begins by itself.** You start only the first one. It costs nothing and cannot fail.
5. **An ending** at the last step of Digital Singularity. Afterwards the machine is back in its first room, and the stars go on without a last one. Nothing is ever reset.
6. **Five stages,** from Galactic Intelligence to Digital Singularity, each with its own picture.
7. **8 upgrades, 14 designs, 4 projects, 6 skills,** three new kinds of jobs, the fourth Grand Challenge and its Breakthrough.

## The pace

Regular player, days after the last step of Interstellar Network, played with the real engine:

| Day | Stage | What is new |
|---:|---|---|
| 0.2 | Galactic Intelligence | The first universe, done on day 0.4 |
| 1.8 | Black Hole Computer | Giant animals |
| 3.9 | Reality Simulator | Long nights |
| 5.4 | Universe Engine | Rich ground, and two universes at once |
| 7.4 | Digital Singularity | The fourth Breakthrough |
| 8.8 | The ending | 12 of 15 lines are lit |

- **A stage, a step, a universe or something new comes at least every 12.6 hours,** nights included. The longest wait for something you never had before is 21.6 hours.
- **After the ending a star takes 5 to 8 days.** Measured for 30 stars, about half a year, for players who visit often, normally and rarely.
- **The numbers last for more than five years.** Then the machine stops growing instead of breaking, and an update can widen them.
- **The 10% rule holds** for every upgrade, design, project and skill, for the universes, the laws and every full star.
- **No wrong choice.** Whichever law you strengthen each time, ten stars take between 49 and 53 days. Never choosing takes 83.

## What differs from the approved idea

| What | Why |
|---|---|
| Many moons gives Operations and Giant animals gives production, not outposts and companions | Those two hardly matter so late, so the 10% rule would have failed |
| The amounts of later stars start smaller than first planned | The first universe of a new star hardly moved within minutes of play |
| A universe can take up to 28 hours | Only the last ones of a star. Something else always happens meanwhile |
| Numbers for more than five years instead of nine | The stars grow faster than estimated |
| Whoever waits two weeks at the end of Interstellar Network has about one day of this era left, not two | They have earned those Operations already. The game is not public, so this meets almost nobody |
| The last three steps of Interstellar Network come a few hours earlier | The first Infinite upgrades would otherwise have come too late |
| No line such as “27 minutes less” after a purchase | The time on the page moves by itself |

## Your save

Everything stays as it is, prices too. What you have already earned counts at once. **The move is one-way.** Every save on staging is backed up right before the switch.

## Mistakes found on the way

- **Automatic research could not be saved at Processor,** found by the owner in build 30000036. Until Computer a plan holds one project, but the page put both open ones into it. Now one is chosen there. Fixed in build 30000037.
- **The late game was slow to calculate.** One answer of the engine took three times as long as it has to. Every screen asks about 250, so buying late in the game gets quicker with this version.
- **The app wrote a list of very long numbers again and again** for every screen. It is written once now.
- **An arrow was missing in the pixel font** and would have appeared in another one. It says “to” now.
- **Two parts of the Galactic Intelligence picture lay on top of each other.**
- **The app's logic tests took too long for their own time limit.** They need a third of the time now.

## What was checked

| Check | Result |
|---|---|
| Rules | 1,515 tests. The engine and a separate calculator give the same result in random games |
| Pace | 446 tests with scripted players, all on the final list or on parts of it that did not change afterwards |
| Server | 1,512 tests |
| The app's logic | 606 tests, 65 of them the same again with older rules |
| The screens | All 97 screen tests in Xcode Cloud, build 30000035. After the fix for automatic research all 98 again on the Mac. The universe tests also on a small iPhone |
| The app with the real server code | Two phones, a bad connection and three random games of 166 to 208 universes, past the ending. Both phones and the server agree |
| Staging | The new rules are active. A trial save on `machines.4` moved to them and was deleted afterwards. Older apps ask for the update and can go on playing |
| Backup | Taken twice. Nothing was played between the second one and the switch |
| Requirements | 1,749 active, none without a test or other evidence |
| Pictures | All new pages, five stages and the ending looked at, also with the largest text and on a small iPhone |

## Not shown yet

- Your own saves moving. They are encrypted, so I did not open them.
- Speed and feel on a real iPhone.
- The requirements that need other evidence, all from earlier work ([Evidence](evidence.md)).
