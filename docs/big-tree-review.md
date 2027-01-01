# The big skill tree · Review

**Status: built, tested and live on staging, waiting for approval.** TestFlight build 30000051 has it. The [idea](big-tree-phase-1-review.md) and the [design](big-tree-phase-2-review.md) were approved on 1 January 2027. Requirements, their check, tests and code were done in one go, as agreed.

![From left: the tree in the middle of the game, late in it, the closer view, Buy for me, and jobs](images/big-tree.png)

## What you get

1. **90 skills instead of 36,** in eight directions. Companions and Outposts are new. Most new skills change how the game plays: a second part for free, a third lab, jobs that pay double when you choose them yourself.
2. **The whole tree on one page,** with room between the skills and a picture of its own for each. Drag it, pinch it, or use the key for the closer view.
3. **A crown at the end of each direction.** It has levels without an end: 1,000 Insights, then 1,250, 1,560 and so on. Here somebody who buys Insights can always spend them.
4. **Insights that never stop.** Later steps pay more, every finished universe pays 40 and every full star 600.
5. **New keys elsewhere:** Buy for me under the machine, stamps for jobs, a third lab and job, and whom to send on a job.

## The pace

| Regular player | The ending comes on day | Thirty stars are full on day |
|---|---:|---:|
| Before the big tree | 44 | |
| Nothing bought | 26.6 | 203 |
| 1,000 Insights bought on day 11 | 23.9 | 196 |
| 10,000 Insights bought on day 11 | 20.3 | 153 |

- **A star takes about 6 days,** 5.6 to 6.6 for the first thirty.
- **Each level of a crown brings the next star 10 to 18% sooner.** The 10% rule holds.
- **Bought Insights never slow anybody down.** No step and no star came later with them.
- **No order is a trap.** Whichever direction you fill first, the ending moves by at most 5%.

## What differs from the approved design

| What | Why |
|---|---|
| The far skills cost twice as much as in the drawing you approved, and Three worlds 1,200 | At the first prices a player had all of them before the ending, on day 24, and nothing to save for |
| Smart spending makes orders bring half as many parts more, for free | The first idea changed what orders buy, and that gave next to nothing |
| The worth of Intelligence and Singularity is measured at the tenth star, not at the ending | Most players learn their strongest skills only after it. Without Intelligence that star comes 8 days later, without Singularity 11 |
| The star of laws on the page Universes is larger on most phones | With three universes at once its points came too close together |

## Your save

Everything stays as it is. For steps, universes and stars that you have already passed you get the difference in Insights once, about 5,400 after the ending. **The move is one-way,** like the last ones, so staging is backed up first.

## Mistakes found on the way

- **The first tap after a pinch did nothing.** Fixed.
- **A double tap did nothing on iOS 27.** Xcode Cloud found it, because my Mac simulator still has iOS 26. The board now leaves counting taps to the system, and both versions pass.
- **The key Settings was missing** on the card of skills that have settings. Fixed.
- **VoiceOver read arrows without a name** on that card. It reads one sentence now.

## What was checked

| Check | Result |
|---|---|
| Rules | 1,637 tests, and random games in which the engine and a separate calculator agree |
| Pace | 47 tests with scripted players on the final list. Sixty stars in a row take 4.3 to 8.4 days each |
| Older rules | 458 of 462 tests in 67 files pass on the new engine. The other four are the known gap ECO-PACE-026 in infinite.3: four purchases before Data Center give 8 to 10% instead of 10%. The values are the same as before this change |
| Server | 1,568 tests |
| The app's logic | 655 tests, 70 of them the same again with older rules |
| The screens | 107 of 108 screen tests in Xcode Cloud on iOS 27.3, build 30000048. The last one found the double tap and passes there since the fix, build 30000050. All 108 pass on iOS 26. The tree, the Hub and the universes also on a small iPhone, 375 by 667 points |
| The app with the real server code | Two phones on a bad connection learned 64 to 72 skills, got gifts, ordered by hand and played up to 591 universes. Both phones and the server agree |
| Staging | Backed up twice, 35 of 35 objects. The new list is served byte for byte as in the repository. A trial player on the old rules moved to the new ones, a new one started and played on them, and both were deleted |
| Requirements | 1,930 active, none without a test or other evidence |

## Not checked yet

- **Dragging and pinching on a real iPhone.** The simulator cannot show whether it feels smooth.
- **Reduce Motion on the board.** It is on the list for the first build.

## Before Insights are sold

Decide first whether buyers take part in the ranking. More Insights mean more Operations, so they would climb in it. The [study](ideas/skill-map-study.md#what-players-and-rules-say-about-selling-such-a-currency) has what Apple, the EU and players say.
