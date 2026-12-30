# Expansion · Review

**Status: built, tested and live on staging since 30 December 2026. TestFlight and the direct install are both build 30000034. Waiting for your review.** The [idea](expansion-phase-1-review.md) was approved before. The audit, requirements, tests and code were done in one go, as agreed.

## What you get

1. **Outposts.** Your machine builds five small copies of itself in space. Each starts as one transistor and passes through all 20 stages you know, by itself. [Pictures of the pages](ideas/outposts.html).
2. **A companion leads each one.** It keeps helping at home, and the outpost makes it stronger with every stage.
3. **Jobs push an outpost ahead.** The small symbol on the offer shows which one.
4. **24 hours alone** instead of 12, from Lunar Grid on.
5. **Finished outposts grow a second layer** from Matrioshka Brain on, without an end.
6. **Five stages,** from Orbital Computer to Interstellar Network, each with its own picture. The outposts stand around your machine as small screens.
7. **7 upgrades, 14 designs, 4 projects,** three new kinds of jobs, a third Grand Challenge and its Breakthrough.

## What the audit changed

Seven agents looked at the first pages. The [whole list](ideas/sites-study.md#what-the-audit-of-the-pages-changed) has eleven points. These four matter most:

- **The race is on the screen now.** You watch the copy climb its first six stages within three minutes. After an absence it replays what you missed.
- **"Who leads the Moon?" instead of "Who goes?"** The first wording sounded as if the companion would leave you.
- **A ring of 20 marks around every place** shows all five at a glance.
- **"Sites" became "Outposts",** because sites sounded like websites.

## The pace

Regular player, days after Planetary Computer V, played with the real engine:

| Day | Stage | New place | Its first layer is finished |
|---:|---|---|---:|
| 0.2 | Orbital Computer | Orbit | 6.6 |
| 2.4 | Lunar Grid | Moon | 8.4 |
| 4.8 | Dyson Swarm | Sun | 9.8 |
| 7.2 | Matrioshka Brain | Jupiter | after the end |
| 9.4 | Interstellar Network | Proxima | after the end |
| 11.4 | The last step | | |

- **A step, a stage or something new comes at least every 12.8 hours,** nights included. The longest time without a new thing of any kind is about 24 hours.
- **13 to 23 different things to buy on every day.**
- **The 10% rule holds** for every upgrade, design, project, place and Breakthrough, and for leading as a whole.
- **No wrong leader.** Whoever you send first, the era takes about as long.

## What differs from the approved idea

| What | Why |
|---|---|
| The steps of the first and later layers have fixed times | The last stages took up to 29 hours in the first model. Now an outpost never waits longer than 16 hours in a regular game |
| A job pushes by a quarter of its time | With the full time, automatic jobs would finish every outpost within three days |
| A place costs 6 Insights instead of 8 | The step that opens it pays exactly that, so everyone can afford it |
| A leader adds an equal share for each stage | With a multiplier, Void would have been worth twice as much and Chorus nearly nothing |

## Your save

Everything stays as it is, prices too. What you have already earned counts at once. **The move is one-way.** Every save on staging was backed up right before the switch.

## Mistakes found on the way

- **The name of an outpost's stage was printed far too small** on the card. It is readable again.
- **The key "Send" was invisible but still there for VoiceOver** when a companion already led another place. It is gone.
- **On the small iPhone nine faces made the Hub wider than the screen.** They stand in two rows now.
- **On the small iPhone the second choice of a pair was cut off, also in the version you have now.** Companions fits again without scrolling.

## What was checked

| Check | Result |
|---|---|
| Rules, pace and server | 3,290 tests. One full run passed 3,289. The other one had an outdated version list. It is corrected, now follows the published rules by itself, and passed when repeated, but the full run was not repeated |
| Random games | The engine and a separate calculator give the same result |
| The app's logic | All tests, and the 63 most important ones again with older rules |
| The screens | All 91 screen tests in Xcode Cloud, build 30000033. The Hub, companion and outpost tests also on a small iPhone |
| The app with the real server code | Two phones, a bad connection and three random games with 3 or 4 outposts |
| Staging | The new rules are active. A trial save on `machines.4` moved to them and was deleted afterwards. An app that is too old is told to update and can go on playing |
| Backup | Taken twice. One of your saves was played between the first and the switch, so I made a second one. A new guest save made two more decisions after that |
| Requirements | 1,659 active, none without a test or other evidence |
| Pictures | Map, leaders, swap, jobs, Hub and all five stages looked at on two iPhone sizes |

## Not shown yet

- Your own two saves moving. They are encrypted, so I did not open them.
- Speed and feel on a real iPhone.
- The 20 requirements that need other evidence, all from earlier work ([Evidence](evidence.md)).
