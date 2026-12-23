# More upgrades · the list

**Status: approved as the list for the next update on 23 December 2026. The numbers have changed since, so that every single choice delays Supercomputer by at least 10%.** The exact rules are in the [Economy design](intent/economy/economy-design.md#designs-rules). Nothing is built.

All numbers are estimates. For the approved Machines rules an earlier version of the estimate put Supercomputer 7% later than the real engine for a regular player, equally early for a keen one and 34% later for a light one. The real engine has to confirm everything here.

"Without it" shows how much later a regular player reaches Supercomputer when this one choice is missing.

## Why

A regular player finds this many kinds of things to buy on each day until Supercomputer, not counting research:

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Today | 10 | 8 | 3 | 3 | 3 | 3 | 3 |
| This list | 29 | 20 | 16 | 16 | 15 | 13 | 11 |

## What other games do

| Game | Upgrades | Useful for SILICON | Source |
|---|---|---|---|
| Orbivore 1.1.3 | 32 with levels in three sections, 10 permanent ones, a skill tree of one-time ones, 42 lab projects | Some open at a level of another upgrade, others at a stage. Prices rise by a fixed percentage per level | Its own data |
| Cookie Clicker | 717, of which 300 are 15 one-time doublings for each of 20 buildings | Doublings open at 1, 5, 25, 50, 100 owned. Synergies let one building strengthen another. Prices rise 15% per purchase | [Upgrades](https://cookieclicker.wiki.gg/wiki/Upgrades), [Buildings](https://cookieclicker.wiki.gg/wiki/Buildings) |
| Antimatter Dimensions | 18 in its first layer | Strength that depends on something else, such as time played or unspent currency | [Infinity Upgrades](https://antimatterdimensions.wiki.gg/wiki/Infinity_Upgrades) |
| AdVenture Capitalist | Not counted | Free doublings at 25, 50 and 100 owned | [The Math of Idle Games](https://gamedeveloper.com/design/the-math-of-idle-games-part-i), [a player guide](https://steamcommunity.com/sharedfiles/filedetails/?id=445227074), seen only as a search result |

The wikis of Egg, Inc., Universal Paperclips and Realm Grinder refuse automatic reading, so they are not used here.

## Upgrades with levels

All of today's stay. Seven are new, in bold. The price doubles with each level, except where noted.

| Section | Upgrade | Each level | Opens at | Without it |
|---|---|---|---|---|
| Compute | Clock speed | +10% cores, today 5% | Register | 17% |
| Compute | **Branch prediction** | +5% Operations | Processor | 37% |
| Compute | Vector units | +5% Operations | Workstation | 34% |
| Compute | **Load balancing** | +10% cores | Server | 12% |
| Memory | Bandwidth | +10% memory, today 5% | Register | 16% |
| Memory | **Prefetching** | +5% Cycles | Processor | 56% |
| Memory | Cache | +5% Cycles | Computer | 52% |
| Memory | **Error correction** | +10% memory | Server | 13% |
| Power | Voltage regulators | +10% power, today 5% | Adder | 13% |
| Power | Coolers (60% per level) | 15 minutes more away | Processor | 12% |
| Power | Capacitors | 15 seconds more Overclock, today 60 | Processor | 37% |
| Power | **Voltage** (50% per level) | Overclock 2% stronger | Computer | 17% |
| Power | **Standby power** | +2% while away | Workstation | 39% |
| Power | **Hot-swap power** | +10% power | Server | 13% |

## Designs, each bought once

| After | Needs | Design | Effect | Regular player | Without it |
|---|---|---|---|---|---|
| – | 4 cores | Copper wiring | Cores ×3 | 1 min | 15% |
| – | 5 memory | Refresh circuit | Memory ×3 | 2 min | 13% |
| Register | 20 memory | Shared bus | Cores +1% for every memory bank, up to ×3 | 7 min | 15% |
| Register | 15 cores | Trench capacitor | Overclock lasts twice as long | 13 min | 15% |
| Adder | 30 cores | Carry lookahead | Cores ×3 | 10 min | 15% |
| Adder | 25 supplies | Common ground | Memory +0.5% for every power supply, up to ×3 | 17 min | 12% |
| Processor | 150 memory | Batch production | Parts 60% cheaper | 8 h | 29% |
| Processor | 500 supplies | Heat sink | Overclock 60% stronger | 10 h | 13% |
| Processor | 500 supplies | Dual rail | Power ×3 | 13 h | 12% |
| Computer | 1,500 cores | Scheduler | Research takes 30% less time | 13 h | 17% |
| Computer | 600 supplies | Sleep mode | +40% while away | 13 h | 16% |
| Computer | 5,000 memory | Paging | Memory ×3 | 15 h | 12% |
| Workstation | 20,000 cores | Dual socket | Operations ×2 | 18 h | 15% |
| Workstation | 50,000 memory | Refined process | Every level of a percentage upgrade counts 10% more | 20 h | 18% |
| Workstation | 80,000 memory | Shared knowledge | +1% production for each finished research level | 22 h | 32% |
| Workstation | 100,000 cores | Power grid | Power +1.5% for every 10,000 cores, up to ×3 | 34 h | 12% |
| Server | 500,000 cores | Cluster | Cores ×3 | 42 h | 12% |
| Server | 500,000 memory | Memory pool | Memory ×3 | 46 h | 12% |
| Server | 1.2 million memory | Bulk contract | Parts another 60% cheaper | 46 h | 21% |
| Server | 400,000 supplies | Rack power | Power ×3 | 44 h | 12% |
| Server | 15 million supplies | Night shift | +50% while away | 2.8 d | 18% |
| Server | 40 million cores and supplies, 50 million memory | Mesh | Production ×2 | 3.8 d | 29% |
| Server | 80 million cores, 100 million memory and supplies | Fabric | Production ×3 | 4.8 d | 42% |

## Milestones: free doublings

A part doubles when you own 25, 100, 500, 2,500, 10,000, 50,000, 250,000, 1 million and 5 million of it. They are free, so they are not a choice, and the 10% rule does not apply to them.

## Research

| Project | Each level | Levels | Opens at | Without it |
|---|---|---|---|---|
| Parallelism | +5% production | 10 | Logic Gate | 26% |
| **Lithography** | Parts 5% cheaper | 10 | Processor | 21% |
| Low-power design | +20% power, today 5% | 10 | Computer | 13% |
| Pipelining | +6% production | 20 | Workstation | 30% |
| **Cooling theory** | +5% while away | 20 | Workstation | 32% |
| **Distributed computing** | +5% production | no last level | Server | 31% |

The research plan itself has to pass too. An earlier, rougher estimate gave about 94%.

## Pace

| Player | Processor | Computer | Workstation | Server | Supercomputer | Supercomputer today, real engine |
|---|---|---|---|---|---|---|
| Light | 34 min | 13 h | 23 h | 2.6 d | 8.4 d | 8.2 d |
| Regular | 15 min | 8.9 h | 15 h | 42 h | 6.6 d | 6.8 d |
| Keen | 14 min | 1.1 h | 9.7 h | 32 h | 5.6 d | 5.6 d |

## Left out on purpose

- Random bonuses to tap, as in Cookie Clicker. Offline play and sync have to calculate the same result everywhere.
- Upgrades that buy by themselves, and resets with a permanent bonus. They are content for the next era.
