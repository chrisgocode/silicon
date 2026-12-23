# More upgrades · Phase 1 review

**Status: approved on 23 December 2026, with all four recommendations.** This phase changes the [high-level design](high-level-design.md#eras-and-stages) only. No requirement, rule, server or app code has changed. The numbers below are those of phase 1. The exact rules led to slightly different ones, see the [phase 2 review](more-upgrades-phase-2-review.md) and the [full list](more-upgrades-proposal.md).

## The 10% rule stays, so the numbers changed

Leaving out any single choice has to delay Supercomputer by at least 10%. With the first numbers only 8 of the 43 upgrades, designs and projects did. Now all 43 do. The weakest are Memory pool at 11.1% and three others at 11.2%. The list still has 46 things to buy, including the three parts.

| Change | Reason |
|---|---|
| Every upgrade, design and project multiplies on its own | Before, a later upgrade of the same kind made an earlier one almost worthless |
| Designs for one part multiply it by 4 instead of 2 | One part is only a third of production |
| Prices of upgrades rise 2.2 times for each level instead of 1.4 | With cheap levels everything grew so fast that a missing upgrade was soon made up |
| Load balancing improves cores, and Dual socket improves Operations | Compute, Memory and Power now receive bonuses of similar strength. Otherwise one section outgrows the others |
| "Upgrades 50% cheaper" became "every level of an upgrade counts 10% more" | With prices that rise this fast, a discount is worth one level at most |
| Capacitors add 15 seconds instead of 60 | A very long Overclock made coolers pointless |
| Processor needs less | Light players reach it in about an hour again, not in 8 |

## Decisions

### 1. How new things open between the stages

| Option | Effect | Judgment |
|---|---|---|
| **Designs open at a number of parts** | Buying parts leads to something new, also in the long stages at the end | **Recommended** |
| More stages | Each brings its own upgrade | Goals and multipliers would all move, and a stage would be less of an event |
| Everything opens with its stage | Simplest | After about 44 hours nothing new is left, as today |

### 2. How much the player sees

**Recommended:** the next few designs and what they need. A list of 23 would be too much for a visit of one minute. Hiding them completely would remove a reason to save up.

### 3. A new goal for variety

**Recommended:** on every day a regular player buys at least ten different parts, upgrades and designs, and never waits longer than two days for a new one. The estimate gives 12 to 29 a day and a longest wait of 43 hours, near the end. The missing check let the 44-hour problem through last time.

### 4. Larger goals

Supercomputer moves from 300 sextillion to 30 undecillion Operations, a 3 with 37 zeros. The player owns hundreds of millions of each part by then, so one tap has to buy as many as the player can afford. Today the limit is 1,000.

## What happens to existing saves

- Everything owned stays, and a stage that was reached stays reached.
- Owned upgrade levels take the new, mostly stronger effect. Capacitors keep the time already bought.
- **Someone who already has 50 levels of an upgrade waits a while for level 51.** Its new price fits a machine that is about five days old. The new upgrades and designs are affordable meanwhile.

## What is not certain

- **All of this is an estimate.** The four weakest choices are only about one point above the limit, so the real engine may ask for small changes to their numbers.
- **The list is expected to change.** Strength, price and opening are data. Changing them later needs a new catalog and no new app, as long as the kind of effect already exists. The 10% check runs again for each new catalog.

## Next

After approval, phase 2 writes the exact rules, prices and state, how saves move over, the API changes and the screens.
