# The big skill tree · Phase 1 review

**Status: waiting for your approval.** This phase changes the [high-level design](high-level-design.md#the-big-tree) only. No requirement, rule, server or app code has changed. The [drawing](ideas/skill-map.html) can be dragged, zoomed and tapped. The [study](ideas/skill-map-study.md) has Orbivore's numbers, the measurements and every trial skill.

## The idea

**The tree grows from 36 to 118 skills, in eight directions instead of six. The further out, the stronger and the more expensive. At the end of each direction stands a crown, which can be raised again and again.**

| Part | Skills | Opens with | Insights each |
|---|---:|---|---:|
| The tree of today | 36 | As today | 2 to 30 |
| First ring | 20 | Neural Network, about day 11 | 30 to 50 |
| New direction: Companions | 13 | Artificial Intelligence | 30 to 300 |
| Second ring | 20 | Orbital Computer | 120 to 400 |
| New direction: Outposts | 13 | Lunar Grid | 90 to 600 |
| Singularity goes on | 8 | Galactic Intelligence | 200 to 900 |
| Crowns | 8 | The ending | 1,000, then 25% more for each level |

Nothing in the new parts closes anything else. What you own stays yours.

## Why it is needed

**From day 10 to day 35 there is no skill to learn today, and after day 40 there never is one again.** All Insights of the game are 397, and there is room to spend 359.

## The screen

- **Drag** with one finger, **pinch** to zoom, or use the keys −, + and All.
- It opens where you left it. The first time it shows what you own and what comes next.
- Small: only colors, lines and what you can afford. Middle: symbols. Large: names too. The symbols keep whole pixels, so nothing gets blurry.
- A tap in the small view flies there. A tap on a skill shows its card below, as today.
- With very large text the list takes over, as today.

## Insights

- Steps from Neural Network on pay 20 to 100 instead of 1 to 20. A machine that has passed them gets the difference.
- Each universe pays 40 and each full star 600 more, so Insights never end. They come from Operations, not from a clock.
- A player who buys nothing learns 45 of the 74 new skills before the ending, and the rest in about a month after it.

## The pace

| Regular player | The ending comes on day |
|---|---:|
| Today | 44 |
| With the big tree, nothing bought | 32 |
| 1,000 Insights bought on day 11 | 27 |
| 4,000 Insights bought on day 11 | 23 |
| Every skill at once | 20 |

Measured with the real engine and trial strengths. So buying is worth a lot, and nobody can buy the whole game away in a day.

## Selling Insights later

Not part of this work. The design only makes sure that it will fit:

1. **Everything can be earned by playing.** Money only saves time.
2. **No chance, no countdown, no Insights that expire.**
3. **Stages open rings, money does not.** That keeps the game from being over on the first evening.
4. **The card shows what a skill gives before you pay,** and how many Insights are missing.

Two things must be settled before the sale starts. The approved store design forbids selling any production bonus, and the ranking would reward buyers. My suggestion for the ranking is to keep the one list and add a view without buyers.

## Decisions

1. **This tree: 118 skills, eight directions, crowns at the end?** Recommended: yes.
2. **A different measure for the 74 skills between today's tree and the crowns?** Recommended: yes. Each must bring the ending at least 3 hours closer, measured alone. The 10% rule stays for everything else, and a level of a crown must bring the next star at least 10% sooner. With 10% for each of the 74, the last three eras would take days instead of weeks.
3. **Rings open with a stage, also for those who buy?** Recommended: yes.

## Not known yet

- **Some trial skills are too weak.** Strong current brought only 0.4 hours. Tuning is part of phase 5.
- **How fast stars come** once crowns have many levels, and how long the room for numbers then lasts. Both need the new rules first.
- **More skills that change how you play.** Most trial skills raise a number, because only those can be tried with today's engine. Phase 2 proposes some with a behavior of their own.
- **What an Insight should cost.** That needs real players.

## After the approval

Phase 2 settles the rules (rings, crowns with levels, Insights from universes and stars), the final list of skills and the screen in detail. The move is a new rule version and needs an app update.
