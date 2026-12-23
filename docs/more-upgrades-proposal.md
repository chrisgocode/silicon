# More upgrades · proposal

**Status: proposal, nothing decided or built.** Numbers come from a fast estimate. For the approved rules it puts Supercomputer 7% later than the real engine for a regular player, equally early for a keen one and 34% later for a light one. The real engine has to confirm everything here.

## Why

A regular player finds this many kinds of things to buy on each day until Supercomputer, not counting research:

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Today | 10 | 8 | 3 | 3 | 3 | 3 | 3 |
| Proposal | 29 | 17 | 14 | 15 | 14 | 15 | 11 |

## What other games do

| Game | Upgrades | Useful for SILICON | Source |
|---|---|---|---|
| Orbivore 1.1.3 | 32 with levels in three sections, 10 permanent ones, a skill tree of one-time ones, 42 lab projects | Some open at a level of another upgrade, others at a stage. Prices rise by a fixed percentage per level | Its own data |
| Cookie Clicker | 717, of which 300 are 15 one-time doublings for each of 20 buildings | Doublings open at 1, 5, 25, 50, 100 owned. Synergies let one building strengthen another. Prices rise 15% per purchase | [Upgrades](https://cookieclicker.wiki.gg/wiki/Upgrades), [Buildings](https://cookieclicker.wiki.gg/wiki/Buildings) |
| Antimatter Dimensions | 18 in its first layer | Strength that depends on something else, such as time played or unspent currency | [Infinity Upgrades](https://antimatterdimensions.wiki.gg/wiki/Infinity_Upgrades) |
| AdVenture Capitalist | Not counted | Free doublings at 25, 50 and 100 owned | [The Math of Idle Games](https://gamedeveloper.com/design/the-math-of-idle-games-part-i), [a player guide](https://steamcommunity.com/sharedfiles/filedetails/?id=445227074), seen only as a search result |

The wikis of Egg, Inc., Universal Paperclips and Realm Grinder refuse automatic reading, so they are not used here.

## Upgrades with levels

All of today's stay. Seven are new. Prices rise 40% per level, except where noted.

| Section | Upgrade | Each level | Opens at |
|---|---|---|---|
| Compute | Clock speed | +5% cores | Register |
| Compute | **Branch prediction** | +5% Operations | Processor |
| Compute | Vector units | +10% Operations, today 5% | Workstation |
| Compute | **Load balancing** | +5% production | Server |
| Memory | Bandwidth | +5% memory | Register |
| Memory | **Prefetching** | +5% Cycles | Processor |
| Memory | Cache | +10% Cycles, today 5% | Computer |
| Memory | **Error correction** | +10% memory | Server |
| Power | Voltage regulators | +5% power | Adder |
| Power | Coolers (60% per level) | 15 minutes more away | Processor |
| Power | Capacitors | 30 seconds more Overclock, today 60 | Processor |
| Power | **Voltage** (50% per level) | Overclock 0.1× stronger | Computer |
| Power | **Standby power** | +2% while away | Workstation |
| Power | **Hot-swap power** | +10% power | Server |

## Designs: a fourth section, each bought once

| Opens at | Needs | Design | Effect | Regular player |
|---|---|---|---|---|
| Logic Gate | 5 cores | Copper wiring | Cores ×2 | 1 min |
| Logic Gate | 6 memory | Refresh circuit | Memory ×2 | 2 min |
| Register | 12 memory | Shared bus | Every memory bank makes cores 0.5% stronger, up to 100% | 9 min |
| Register | 14 cores | Trench capacitor | Overclock lasts 20 seconds longer | 12 min |
| Adder | 20 cores | Carry lookahead | Cores ×2 | 13 min |
| Adder | 22 supplies | Common ground | Every power supply makes memory 0.5% stronger, up to 200% | 14 min |
| Processor | 50 memory | Batch production | Parts 10% cheaper | 8 h |
| Processor | 70 supplies | Heat sink | Overclock 1× stronger | 8 h |
| Processor | 120 supplies | Dual rail | Power ×2 | 10 h |
| Computer | 250 cores | Scheduler | Research 25% faster | 10 h |
| Computer | 500 supplies | Sleep mode | +25% while away | 13 h |
| Computer | 1,200 memory | Paging | Memory ×2 | 13 h |
| Workstation | 4,000 cores | Dual socket | Cores ×2 | 18 h |
| Workstation | 9,000 memory | Volume contract | Upgrades 50% cheaper | 22 h |
| Workstation | 16,000 memory | Shared knowledge | +1% production for each finished research level | 22 h |
| Workstation | 35,000 cores | Power grid | Every core makes power 0.1% stronger, up to 200% | 34 h |
| Server | 90,000 supplies | Rack power | Power ×2 | 46 h |
| Server | 200,000 memory | Bulk contract | Parts 20% cheaper | 2.5 d |
| Server | 450,000 cores | Cluster | Cores ×2 | 3.3 d |
| Server | 900,000 supplies | Night shift | +50% while away | 3.8 d |
| Server | 1.6 million memory | Memory pool | Memory ×2 | 4.8 d |
| Server | 2.6 million cores | Fabric | Production ×2 | 5.6 d |
| Server | 3.3 million supplies | Mesh | Production +50% | 5.8 d |

## Milestones: free doublings

A part doubles when you own 25, 100, 500, 2,500, 10,000, 50,000, 250,000, 1 million and 5 million of it.

## Research

Three new projects: **Lithography** (parts 1% cheaper, Processor), **Cooling theory** (+5% while away, Workstation) and **Distributed computing** (+5% production, Server).

## Pace

| Player | Processor | Computer | Workstation | Server | Supercomputer | Supercomputer today, real engine |
|---|---|---|---|---|---|---|
| Light | 8.1 h | 13 h | 24 h | 2.8 d | 8.5 d | 8.2 d |
| Regular | 49 min | 8.7 h | 14 h | 42 h | 6.4 d | 6.8 d |
| Keen | 32 min | 56 min | 9.6 h | 23 h | 5.4 d | 5.6 d |

**One weakness:** a light player reaches Processor only on the second visit, after about 8 hours. Today it takes 1.2 hours. The balance phase has to bring this back into the first day's early visits or the first sitting.

The stage goals have to rise for this, from Adder at 5.6 million Operations to Supercomputer at 3.2 × 10^32. A stage that a save has reached stays reached.

## Consequences

- **Every purchase still counts.** No effect can be zero when it is on sale. A synergy opens only when its parts are there.
- **The rule that every choice matters by 10% cannot hold for 46 single items.** It would hold for each kind instead: without any one of them Supercomputer takes at least 17% longer.
- **The longest time without something new is 26 hours.** Today it is more than five days.
- It needs new engine rules, a new app build and new screens for Designs, so it goes through every phase again. Saves move over with everything they own.

## Left out on purpose

- Random bonuses to tap, as in Cookie Clicker. Offline play and sync have to calculate the same result everywhere.
- Upgrades that buy by themselves, and resets with a permanent bonus. They are content for the next era.
