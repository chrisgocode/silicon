# SILICON · Perks study

Research and measurements behind [perks](../high-level-design.md#perks), 1 January 2027. The [drawing](perks.html) can be tapped.

## What Orbivore does

Read from my notes on version 1.1.3 and from the screenshot of 1 January. Only numbers and behavior were studied. Nothing of its pictures, texts or code is used.

| | Orbivore |
|---|---|
| Number | 10 perks on a page of their own beside the tree, paid with the same currency |
| Levels | Eight end after 10, 15 or 20 levels. Two go on, for Mass and Flux |
| First price | 2 or 3 Echoes |
| Next price | About 35% more for each level. From level 27 on it stays near 4,500 and rises by only 13 or 14 each time |
| All levels of one that ends | 169 to 2,313 Echoes |
| Strength | +5% for each level of Mass and Flux, added up and not multiplied |

**What works there:** the first levels cost almost nothing, so there is always something to buy. **What does not:** levels that add up count less and less. Level 1 is 5% more, level 27 only 2% more.

## Insights that a player has to spare

Under tree.1, seven visits a day, nothing bought with money:

| Reached | Day | Insights so far | Spent on the tree |
|---|---:|---:|---:|
| Server | 1.4 | 23 | 17 |
| Data Center | 4.6 | 74 | 64 |
| Neural Network | 11.4 | 173 | 155 |
| Superintelligence | 16.1 | 545 | 515 |
| Galactic Intelligence | 23.3 | 3,378 | 3,055 |

These amounts are from steps and skills only. Jobs, pairs and outposts come on top and are small. **Hardly anything is left over,** so each perk competes with a skill.

## The trial

The real engine played tree.1 with ten perks as skills with levels. Each game runs from the first second to the ending. The control game without perks ended on day 26.2, like the real rules.

| Perks from | Neural Network on day | Ending on day |
|---|---:|---:|
| No perks | 11.4 | 26.2 |
| Computer | 12.9 | 25.4 |
| Data Center | 12.9 | 25.4 |
| Data Center, and 2 more Insights for each step there | 12.4 | 23.7 |
| **Neural Network** | **11.4** | **22.4** |

These games used the first draft of strengths and prices, with an ending on day 22.4. They settled where perks begin.

| Bought on day 11 | No perks | First draft, no limit | First draft, two more levels for each stage | **Final trial** |
|---|---:|---:|---:|---:|
| Nothing | 26.2 | 22.4 | 22.4 | **19.9** |
| 1,000 Insights | 23.5 | 19.0 | 19.5 | **17.0** |
| 10,000 Insights | 20.2 | 21.6 | 17.4 | **14.9** |

**Without a limit, 10,000 Insights were worse than 1,000.** The player emptied everything into the last, dear levels and then lacked it for strong skills.

| The regular player, nothing bought | No perks | Final trial |
|---|---:|---:|
| Skills learned before the ending | 62 | 56 |
| Levels of perks | | 86 |
| Longest wait for a skill or perk after day 10 | 26 hours | 12 hours |

A player who always buys perks first ends on day 20.4 and has 43 skills. That is half a day later than with skills first, and still six days sooner than without perks.

## Each perk alone

An ending falls on one visit, so a single date can be off by hours. The table therefore compares all 84 steps from Neural Network to the ending: how much later they come, on average, when a player never buys this perk.

| Perk | First draft | Later by | Now | Later by |
|---|---|---:|---|---:|
| Operations | +10% | 0.6 h | +20% | 0.4 h, and 7 h at the third star |
| Cycles | +10% | 20.4 h | +10%, dearer | 4.4 h |
| Parts | 5% free parts | **0** | +10% output | 4.5 h |
| Overclock | 1 second longer | **2.3 h sooner** | +10% | 6.4 h |
| Away | +10% | 19.2 h | +10%, dearer | 4.6 h |
| Research | 5% faster | **0.8 h sooner** | every project counts 2% more | 6.3 h |
| Jobs | +10% | 9.3 h | +10%, dearer | 1.9 h |
| Companions | +3% | 0 | +10% | 3.3 h |
| Outposts | 5% faster | 2.7 h | 10% faster | 1.3 h |
| Universes | +5% | 0.3 h | +10% | 1.0 h, and 15 h at the third star |

**Three ideas of the first draft gave nothing or did harm.** Overclock runs nearly all day by then, so more seconds add nothing. Faster projects, tried again with 10%, delayed the steps by 4.7 hours on average, because projects take the Cycles that parts need. Projects that each count 10% more were far too strong, with 39 hours from one perk and an ending on day 17.

Each level costs 35% more than the last in the final trial, 30% in the draft.

## What the trial cannot tell

- **The right amounts for stars.** With perks the second and third star took 2.8 and 3.4 days instead of 6.0 and 5.6. Their amounts must be set again, as for the big tree.
- **Players with few or many visits.** Only the regular one was played.
- **How often somebody taps.** The scripted player compares prices, people do not.
