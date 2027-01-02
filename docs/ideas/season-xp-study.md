# SILICON · Season XP study

Research and measurements behind a proposal, 2 January 2027: everything a player does fills the [season](../high-level-design.md#season-pass), not only the goals of Daily. **Approved on 2 January 2027 and built as rule 13.** The [review](../season-pass-review.md) has the result. The [drawing](season-xp.html) shows the page.

## What the owner asked for

- The pass must be easy to complete, and also without the goals of Daily.
- Everything gives XP. A new step gives much more than the 5 XP first proposed.
- The early game gives as much as the late game.
- What gives XP stands in a list that is closed by default.

## What Orbivore does

Read from its version 1.1.3. Only numbers and behavior were studied.

| | Orbivore |
|---|---|
| XP | Wave 1, rival or large entity 2, challenge 5, daily gift 5, search of 1, 4 or 8 hours 2, 5 or 8 |
| A level | 40 XP, and 100 of them in a calendar month |
| Opens | In the first minutes of play, earlier than it once did. XP from before is lost |
| Limit per day | 267 XP for two days, then none |
| XP per minute of play | Estimated 1.2 to 1.8 early and 2.8 to 4.6 late |
| Where XP is explained | In a list behind the progress bar. It starts closed and pushes the page down |
| When XP is earned | Nothing is shown |

With 20 minutes a day even a late player would need more than a month. These rates are estimates from its timing constants and not from play.

## What other games changed

- [Halo Infinite](https://www.halowaypoint.com/news/match-xp-beta-progression-winter-update) began with challenges only and made matches the main source.
- [Brawl Stars](https://clutchpoints.com/all-changes-coming-to-brawl-stars-brawl-pass-in-2024) moved most progress from daily quests to quests that stay open, because weekday play was hard for many.
- [Hearthstone](https://hearthstone.blizzard.com/en-us/blog/23585675), also with 50 levels, cut almost 20% of the XP needed, because the later levels were too slow. It later [took back](https://hearthstone.blizzard.com/en-us/news/24148498/hearthstone-progression-update) harder quests after some players gave up.
- [Royal Match](https://dreamgames.helpshift.com/hc/az/3-royal-match/faq/112-royal-pass) fills its pass from normal play.
- Advice on feedback and on [lists that open](https://www.nngroup.com/articles/mobile-accordions/): show a result at once where it happens, and put only extra detail behind a tap.

We found no developer who explains how XP is made equal for new and old players, and no reliable number for how many people finish a pass.

## What happens in SILICON each day

Recorded from simulated games of 45 days under season.1, the regular player.

| | Days 2 to 8 | Era of Artificial Intelligence and Space | After the ending |
|---|---:|---:|---:|
| New steps | 2 to 5 | 9 to 17 | none |
| New stages | 0 or 1 | 1 to 3 | none |
| New designs | 3 or 4 | 3 to 11 | none |
| Lab projects | 21 to 43 | 62 to 172 | 115 to 694 |
| Jobs | 0 to 37 | 61 to 223 | 119 to 366 |
| Universes | none | 0 to 9 | 0 to 9 |

So a fixed value for each project and job would favor the late game many times over. **Projects and jobs therefore count in batches, which grow at Orbital Computer as the goals of Daily already do.** Buying is left out, since somebody could buy the cheapest part all day. Doubling a part counts instead.

## The proposal

Each level takes 200 XP.

| What | XP | | What | XP |
|---|---:|---|---|---:|
| New stage, besides its step | 100 | | Finished Challenge | 100 |
| New step | 40 | | Full star | 100 |
| Goal of Daily | 30 | | New outpost | 50 |
| New design | 20 | | Finished universe | 40 |
| New skill | 10 | | New companion | 30 |
| 10 projects, later 50 | 10 | | 10 stages of an outpost | 10 |
| 5 jobs, later 50 | 10 | | Doubled part | 5 |
| | | | Overclock started by hand | 3 |

**Season opens at Processor,** in the first session, instead of with Daily. What was done before counts.

### How long 50 levels take

Days from the start of the season until level 50.

| Player | Season | All 5 goals a day | 3 goals | No goals |
|---|---|---:|---:|---:|
| Light, 4 visits of a minute | First | 14 | 14 | 15 |
| | After the ending | 19 | 21 | 26 |
| Regular, 7 visits of 3 minutes | First | 12 | 13 | 13 |
| | After the ending | 18 | 20 | 25 |
| Keen, 11 visits of 7 minutes | First | 11 | 11 | 11 |
| | After the ending | 15 | 17 | 20 |

Today a regular player needs 28 days with every goal, and does not finish without them.

The first season of a new player is the fastest, because stages and steps come quickly in the eras of Artificial Intelligence and Space. Early and late days are alike: without goals the light and the regular player earn about 445 XP a day in the first week, and 390 to 410 after the ending. In between it is 1,060 to 1,430. A first season then has 70 levels and more after the fiftieth.

**Missing a whole week** in a later season still leaves enough time. The regular player without goals has level 41 on day 28 instead of 50, and a week remains.

### Seen while playing

- **The tag.** “+40 XP” lies over the portrait for a moment, on every page. Gains close together add up. Nothing moves.
- **The bar.** A thin bar at the lower edge of the header shows the present level.
- **The list.** “Playing earns XP” is a row below the head of the page, closed on every visit. Open, it lies over the levels, so closing it brings back the same view. It names only what the player can already do.
- **Away time** gets one line in the return summary.

## Ideas that were not taken

- **A store of double XP for missed days.** After a missed week it gained only 3 or 4 levels, and the pass is easy enough without it.
- **A week with double XP for one activity.** It would push people to play in one way, which is what players of Halo disliked.
- **A level of the player that never resets.** Possible later, as a use for XP after level 50. Two levels side by side would confuse now.
- **A limit per day.** Overclock needs two minutes to cool, and everything else takes progress or time.

## Measured afterwards

Simulated games with the finished rules, every reward collected.

| Player | Way to Computer | Ending | Level 50 |
|---|---:|---:|---:|
| Light | 14.3 h, before 18.0 h | day 18.0, before 19.0 | day 13.0 |
| Regular | 8.1 h, before 10.0 h | day 16.3, before 16.6 | day 11.8 |
| Regular, never a goal of Daily | not compared | day 17.3 | day 13.5 |
| Keen | not compared | day 13.8, before 14.7 | day 9.7 |

No stage comes later than before. The values stayed as proposed.
