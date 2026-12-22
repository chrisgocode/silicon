# SILICON · Machines era, phase 1 review

**Status: approved on 22 December 2026.** This phase changes the [high-level design](high-level-design.md#eras-and-stages) only. No rule, requirement, server or app code has changed.

Upgrades in three sections, and larger goals for Server and Supercomputer, came later: see the [phase 4 review](machines-phase-4-review.md).

## The stages

Someone who buys sensibly reaches the last goal of the game today, Register, in about 3 minutes. With this era there are eight goals after Transistor, and a regular player needs about seven days for all of them.

| # | Stage | Operations | Production | What it adds | Regular player |
|---|---|---|---|---|---|
| – | Transistor | 0 | | The start | |
| 1 | Logic Gate | 1 thousand | | Parallelism research | under 1 min |
| 2 | Register | 10 thousand | × 10 | The first faster machine | 3 min |
| 3 | Adder | 1 million | × 100 | Power is a third limit beside cores and memory | 14 min |
| 4 | Processor | 1 billion | × 100 | Heat, and coolers that keep the machine running longer while away | 1.6 h |
| 5 | Computer | 1 trillion | × 100 | A research plan, with low-power design as the second project | 12.5 h |
| 6 | Workstation | 1 quadrillion | × 100 | Pipelining research, which raises all production | 1.4 days |
| 7 | Server | 1 quintillion | × 250 | The largest jump of the era | 3.6 days |
| 8 | Supercomputer | 1 sextillion | × 100 | The end of the era | 7.0 days |

## Decisions

### 1. Where the large numbers come from

| Option | Effect | Judgment |
|---|---|---|
| **Each stage multiplies production** | Every goal from Adder to Supercomputer is a new unit: million, billion, trillion and on. Prices and saved Cycles are multiplied together, by a little less than production | **Recommended.** Reaching a stage is a real event. Core levels stay in the hundreds |
| Only parts and research, as today | A regular player reaches a billion after 6.5 days and would need years for a trillion | Too slow for large numbers |
| Prices that grow by a percentage for each level | The usual way in idle games, together with multipliers | Existing saves already own hundreds of levels. Their next level would become unaffordable |

Multiplying saved Cycles together with prices means that nobody loses savings when they reach a stage. The highest price set for automatic research is multiplied in the same way.

**The comparison with Orbivore.** Its 18 stages grow from about 17 thousand to 81 quintillion mass. In its balance data, one piece of matter is worth four times more at each stage and more pieces are needed. SILICON would use the same principle with its own numbers.

### 2. What heat does

| Option | Effect | Judgment |
|---|---|---|
| **Heat limits time away** | An unattended machine stops earning when it is too hot. That is today's two-hour limit. Each cooler adds 15 minutes, up to eight hours | **Recommended.** It explains a limit that already exists, and it is a real choice between longer nights and faster production |
| Heat is a fourth production limit | Cooling joins cores, memory and power | Another bar of the same kind. The answer is always to buy the lowest one |
| Heat limits Overclock | Coolers make Overclock last longer | A regular player has the app open about 21 minutes a day, so it would hardly change progress |

### 3. What happens when a new limit arrives

**Recommended:** the machine receives enough power supply, free, to keep its current rate. The alternative is that everyone starts with one power supply, which would cut production sharply.

### 4. A new tie-breaker for later decisions

**Recommended:** “An update never sets a machine back.” It ranks after the three existing tenets. The opposite, making everyone earn new parts from zero, would be fairer between old and new players, but it takes something away from those who already play.

### 5. How automatic research works

**Recommended:** the player puts projects in order and sets the highest price for one level. The first project that can still be researched at that price starts whenever research is free. Until Computer, automatic research repeats one project, as today. The alternative, letting the game pick the best project, takes the decision away from the player.

### 6. Buying several levels at once

**Recommended.** A regular player buys about 2,100 levels in seven days. One tap for several levels brings that to about 240 taps, and to fewer uploads. The present limit of 1,000 levels for each part also has to rise, because regular players come close to it by day seven.

## What the estimates show

They come from a model of an imagined player, since replaced by the simulator in `engine/balance`. The finished engine has to confirm them.

| Without this choice | Supercomputer is reached later by |
|---|---|
| Coolers | 41% |
| Pipelining | 31% |
| The research plan | 19% |
| Low-power design | 13% |

**Existing saves jump ahead.** They keep everything and receive the multipliers of the stages they have reached. A save with one day of play and 47 million Operations lands on Adder, and its production goes from about 1,700 to 1.7 million a second.

## What stays the same

Offline play, syncing, the review of two saves and the time rules do not change. Old histories are still judged by the rules they were played under. Seasons and the store stay deferred.

## Next

After approval, phase 2 writes the exact rules, prices and state, how existing saves move over, the API changes and the screens. It is reviewed separately.
