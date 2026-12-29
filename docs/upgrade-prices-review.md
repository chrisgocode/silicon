# SILICON · Upgrade prices · Research and proposal

**Status: a proposal of 29 December 2026. Nothing in the game has changed.**

## Finding

The prices are too steep from the second day on, and the levels are too weak for them.

| | SILICON today | Other idle games |
|---|---|---|
| Price of the next upgrade level | +100% for most upgrades | +7% in AdVenture Capitalist, about +10% in Idle Idol, +15% in Eric Guan's example |
| What a level gives | +5% or +10% of the first value, added up. Level 81 of Clock speed makes cores about 1.1% better | Often added up too, but with a far flatter price, or +10% that compounds |
| Relief | Parts double at nine counts. The last is 5 million, which a regular player passes on the second day | AdVenture Capitalist also doubles, at 25 and 50 of a kind |

A steep price alone is not wrong. It becomes a wall when each level also gives less, and when nothing else speeds the machine up.

## Measured with the real engine

The regular player of the [economy design](intent/economy/economy-design.md#checking-the-pace), seven visits a day. Both games reach Supercomputer after 6.6 days.

| Day | Today: upgrade levels bought per visit | Visits without one | Proposal: levels per visit | Visits without one |
|---|---|---|---|---|
| 1 | 26 | 1 of 7 | 50 | 1 of 7 |
| 2 | 3.9 | 3 of 7 | 40 | 3 of 7 |
| 3 | 1.1 | 4 of 7 | 6.7 | 1 of 7 |
| 4 | 1.0 | 2 of 7 | 3.6 | 1 of 7 |
| 5 | 1.1 | 0 of 7 | 4.3 | 1 of 7 |
| 6 | 0.6 | 4 of 7 | 3.4 | 1 of 7 |
| 7 | 0.8 | 2 of 5 | 2.2 | 1 of 5 |

The simulated player buys what pays best. A person who spreads purchases evenly probably meets the wall earlier.

## What was tried

| Change | Result |
|---|---|
| Only a flatter price, at the same strength | The era shrinks from 6.6 to between 0.8 and 3.9 days. Upgrades are soon too weak to be worth buying, and the last days have almost none |
| Only a flatter price and weaker levels | Same length, but from the fourth day mostly 0 to 1 levels per visit |
| More doublings for parts | A little faster, still about one level or fewer per visit |
| Compounding levels at today's price and strength | Income runs away beyond the limits of the engine |
| **Compounding levels, price +30%, strength 2% or 1%** | **Same length, 3 to 7 levels per visit on most later days** |

## Proposal

1. Each level of an upgrade that raises production multiplies the one before it, so level 200 helps as much as level 2.
2. The next level of these ten upgrades costs 30% more instead of 100% more. The other four stay as they are for now.
3. Each level gives 2% where it gives 10% today, and 1% where it gives 5%.
4. The goals from Computer on rise, so that the era keeps its length. Operations end near 10^48 instead of 10^42.

Leaving out one choice must still delay Supercomputer by at least 10%. With these first numbers 41 of 43 upgrades, designs and projects pass. Power grid (8.5%) and Dual rail (9.2%) need slightly more strength. The skills have not been measured yet.

## What it needs

- **A new rule version.** Levels add up in the engine today, so this is more than new numbers: engine, catalog, a new app build and a publication on the server.
- **A rule for existing saves.** They must only gain. Bought levels stay, and Operations, Cycles and prices rise together with the goals, as in the last update.
- **The compounding was simulated** by handing the engine the compounded bonus after each step. The final numbers have to come from the changed engine.

## Sources

- [The Math of Idle Games, Part I](https://www.gamedeveloper.com/design/the-math-of-idle-games-part-i): +7% and doublings at 25 and 50 in AdVenture Capitalist
- [Balancing Tips: How We Managed Math on Idle Idol](https://www.gamedeveloper.com/design/balancing-tips-how-we-managed-math-on-idle-idol): growth of about 10%, with passive multipliers
- [Idle Game Design Principles](https://ericguan.substack.com/p/idle-game-design-principles): +15% price for +10% compounding production

No usable source about the prices of Orbivore was found.
