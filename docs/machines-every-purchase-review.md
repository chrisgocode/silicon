# SILICON · Machines era, change 1: every purchase counts

**Status: approved on 23 December 2026.** This changes the [high-level design](high-level-design.md#a-visible-machine) only. The detailed design, requirements, tests and code still describe the old rule. No Machines rules have been published, so no save has ever used them.

## Why

Production was the smallest of Compute, Memory and Power. A core bought while memory was the smallest added nothing. A purchase must never do that.

## The new rule

**Production is the sum of the three sections.** Every core, memory bank and power supply adds 5 Operations per second, before the upgrades and multipliers, whatever else the machine has.

| Purchase | What it always gives |
|---|---|
| Core, memory bank, power supply | More Operations and Cycles |
| Clock speed, bandwidth, voltage regulators | 5% more from every part of that section |
| Vector units, cache | 5% more Operations, 5% more Cycles |
| Low-power design, Parallelism, Pipelining | More from the power supplies, or from the whole machine |
| Cooler | 15 more minutes of paid time away |
| Capacitor | 1 more minute of Overclock. If one is running, it is extended at once |

Percentages are of the starting value, as before.

## Options

| Option | Effect | Judgment |
|---|---|---|
| **Add the sections** | Each purchase adds a fixed amount that the player can read and compare | **Recommended.** It cannot give nothing, and it is the simplest to understand |
| Multiply the sections | Each purchase raises everything by a percentage | Also never nothing, but all prices would have to be designed again, and a purchase in a weak section would still feel like very little |
| Keep the smallest, and block useless purchases | The button is disabled until it would help | The player has Cycles and is not allowed to spend them |

## What else changes

- "Memory is the limit", "Adds nothing yet" and the mark on the limiting section disappear. Each row shows what the purchase adds.
- The circuit shows how much each section contributes.
- When Power opens at Adder, the machine receives as many power supplies as it has cores, free. Production rises at once.
- Low-power design adds 5% for each level instead of 10%, and Supercomputer moves from 100 to 300 sextillion Operations. Without these two changes the era would last about four days instead of seven.

## Checked with a trial version of the engine

| | Approved before | With this change |
|---|---|---|
| Adder | 14 min | 12 min |
| Processor | 1.4 h | 49 min |
| Computer | 10.2 h | 8.8 h |
| Workstation | 20.1 h | 14.4 h |
| Server | 2.5 days | 1.6 days |
| Supercomputer | 7.1 days | 6.8 days |

- On 150 random machines, 46,736 affordable purchases of parts and upgrades that raise production were tried. None added nothing.
- For every combination of 1 to 1,000 cores and memory banks, a save makes at least as much under the new rule as before it moved.
- Leaving out any one upgrade or project delays Supercomputer by at least 10%. Clock speed is the smallest at 10.4%, which is close to the approved minimum of 10%.

The trial did not include the extension of a running Overclock.

## Phases 2 to 5: detailed design, requirements, edge check and tests

**Status: approved on 23 December 2026.** These four phases were reviewed together, before any engine, server or app code changed.

### Decisions in the detailed design

| Question | Decision |
|---|---|
| How much does each part add? | 5 a second for a core, a memory bank and a power supply alike, before upgrades and multipliers. Cores and power supplies cost 40 × level², memory 30 × level² |
| What does a section show instead of "limit"? | Its share of production, such as "37%", and whether you can afford something |
| Which section is open when the game starts? | The first one where you can afford something, otherwise Compute. It never changes by itself afterwards |
| What does the circuit show? | A line for each part, as wide as its share. The lines join into one |
| What if a gain is too small to see in a shortened total? | The row shows the gain itself: "Adds 50 per second", even if the total still reads 900K |
| Does the app recommend a purchase? | No. Every row shows its gain and price, and the choice stays with the player |

### Situations the edge check found

| Situation | Answer |
|---|---|
| Reaching Adder without power supplies would make the first voltage regulator worthless | You receive as many supplies as you have cores, so at least one |
| A later balance update could bring empty purchases back | Publishing refuses rules in which a bonus could vanish through rounding, or in which power upgrades open before power |
| You start Overclock on the phone while the iPad, offline, buys a capacitor | Both are kept without a question. The Overclock is longer |
| A capacitor is bought just after Overclock ended | It counts from the next start. A finished Overclock does not come back |
| A save that has never synced is still on the first rules | It keeps the old behavior, including "Adds nothing yet", until it can sync and move. Your save moves when the new rules go live |

### Tests

| | Passing | Failing until the code is written |
|---|---|---|
| Engine and server | 605 of 681 | 76 |
| App | 140 of 176 | 36 |

- The failures are expected: the code still takes the smallest section.
- The new engine tests agree with the separate calculator. One test cannot pass there: it reads the published rules file, which changes with the code.
- A trial version of the engine and server, kept outside the project, passes all 681. The tests can therefore be met, including the pace and the 10% rule for every upgrade.
- The app tests compile and fail because the app still expects a limiting part. No trial version of the app exists, so an expected result there may still turn out wrong. I will list any such change after the code phase.
- Tests of the first rules did not change and still pass.
- Eight requirements are new: `ECO-PART-018` to `020`, `CAT-PUB-014` and `015`, `CLI-UI-048` to `050`. The others changed in place.

## Next

After approval, the engine, server and app code follow, then the staging server and a TestFlight build.
