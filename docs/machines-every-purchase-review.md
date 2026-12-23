# SILICON · Machines era, change 1: every purchase counts

**Status: proposed, waiting for approval.** This changes the [high-level design](high-level-design.md#a-visible-machine) only. The detailed design, requirements, tests and code still describe the old rule. No Machines rules have been published, so no save has ever used them.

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

## Next

The detailed design, requirements, tests and code follow. Engine, server and app are all affected, but not syncing, accounts or time.
