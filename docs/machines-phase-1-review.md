# SILICON · Machines era, phase 1 review

**Status: draft, waiting for approval.** This phase changes the [high-level design](high-level-design.md#eras-and-stages) only. No rule, requirement, server or app code has changed.

## The era

Someone who buys sensibly reaches the last goal of the game today, Register, in about 3 minutes. The Machines era adds five stages, which take a regular player about five days.

| Stage | Operations | What it adds | Regular player |
|---|---|---|---|
| Adder | 100 thousand | Power is a third limit beside cores and memory | 14 min |
| Processor | 1 million | Heat, and coolers that keep the machine running longer while away | 1.5 h |
| Computer | 10 million | A research plan, with low-power design as the second project | 12.9 h |
| Workstation | 100 million | Pipelining research, which raises all production | 1.6 days |
| Server | 1 billion | The end of the era | 5.1 days |

## Decisions

### 1. What heat does

| Option | Effect | Judgment |
|---|---|---|
| **Heat limits time away** | An unattended machine stops earning when it is too hot. That is today's two-hour limit. Each cooler adds 15 minutes, up to eight hours | **Recommended.** It explains a limit that already exists, and it is a real choice between longer nights and faster production |
| Heat is a fourth production limit | Cooling joins cores, memory and power | Another bar of the same kind. The answer is always to buy the lowest one |
| Heat limits Overclock | Coolers make Overclock last longer | A regular player has the app open about 21 minutes a day, so it would hardly change progress |

### 2. What happens when a new limit arrives

**Recommended:** the machine receives enough power supply, free, to keep its current rate. The alternative is that everyone starts with one power supply. That would cut the production of an existing save to a fraction the moment the update arrives.

### 3. A new tie-breaker for later decisions

**Recommended:** “An update never sets a machine back.” It ranks after the three existing tenets. The opposite, making everyone earn new parts from zero, would be fairer between old and new players, but it takes something away from those who already play.

### 4. How automatic research works

**Recommended:** the player puts projects in order and sets the highest price for one level. The first project that can still be researched at that price starts whenever research is free. Until Computer, automatic research repeats one project, as today. The alternative, letting the game pick the best project, takes the decision away from the player.

## Also planned for phase 2

**Buying several levels at once.** A regular player buys about 800 levels in six days. One tap for several levels brings that to about 190 taps, and to fewer uploads.

## What the estimates show

They come from `node scripts/pacing-model.mjs`, which is a model of an imagined player. The finished engine has to confirm them.

| Without this choice | Server is reached later by |
|---|---|
| Coolers | 29% |
| Pipelining | 8% |
| Low-power design | 6% |
| The research plan | 6% |

- **Existing saves.** Production does not drop when the update arrives. Growth can then be slightly slower for a day, because power supplies cost Cycles: a save with 6 hours of play has 1.5% fewer Operations one day later than under today's rules. After three days every tested save is 10% to 35% ahead.
- **Tried and removed.** A project that raised only Cycles and a second research slot did not bring Server any closer.

## What stays the same

Offline play, syncing, the review of two saves and the time rules do not change. Old histories are still judged by the rules they were played under. Seasons and the store stay deferred.

## Next

After approval, phase 2 writes the exact rules, prices and state, how existing saves move over, the API changes and the screens. It is reviewed separately.
