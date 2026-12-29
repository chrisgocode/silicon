---
parent: high-level-design
prefix: ECO
---

# Economy and the portable simulation

## Context and design philosophy

The engine answers one question. Given a legal starting state, pinned rules, elapsed intervals and ordered decisions, what state and effects follow? The same answer must fit an offline phone, a player object and a headless simulator. The host provides evidence and chooses what can commit. A shared binary reduces drift but never authenticates the input.

## Engine contract

Contract family **Simulation 1**. Three pure operations are exposed by an adapter on each target.

| Operation | Input | Result |
|---|---|---|
| describe | No player data | ABI major, engine build, supported state formats and rule versions, feature bits and buffer limits |
| evaluate | Canonical state, immutable catalog, ordered events, target elapsed second, event allowance and optional continuation | Completed state, ordered effects and choices with costs, or a resumable prefix with the next due event, or a typed failure |
| quote | Same state and catalog, one proposed action at the current state time | Price, changed effective rate and rejection reason. Under rule 1 also the limiting resource. Under rule 2 also the present rate, the share of production that each part makes before and after, and for a purchase the largest number of levels the balance can pay for. Under rule 3 the present and the new values also cover the rates during paid time away without Overclock and its length, the length and factors of Overclock, the share of part prices and research time, and the bonus of each growing design, owned or not. Under rule 4 they also cover growing skills and the number of research slots, a quote for a skill gives its cost in Insights, and a quote for a rebuild gives the total cost and the values after it. For a project the quote also returns the seconds that the level would take. A host can then explain every kind of bonus without calculating one. The proposal carries no price. No elapsed time or side effects |

Each input is a UTF-8 JSON value with the public contract's SimulationState, Catalog and LocalEvent shapes. The host removes transport metadata, supplies only validated timing, and attaches a versioned execution context. Execution context includes mode (solo, season or benchmark), rule ID, initial tick, target tick, event allowance, prior continuation and trusted grant references. A continuation binds input digest, state, next event index, elapsed position, residual cap, scheduler phase and effect ordinal. Accept only host-stored continuations. One engine build serves every supported rule version and picks the rules from the catalog. Adding a version leaves the output bytes of the earlier ones unchanged. No portable pointer, wall clock, database, filesystem, network, locale, random source or asynchronous callback enters the engine.

Return a discriminated result. **complete** includes state and ordered effects. Each effect has source ID, kind, stable target ID, tick, ordinal and exact delta or granted level. **yield** includes a continuation and effects already staged. **reject** carries input index and one of insufficientCycles, insufficientInsights, maxLevel, cooling, slotBusy, locked or priceChanged. When several apply, return the first of locked, maxLevel, slotBusy, cooling, priceChanged, insufficientCycles and insufficientInsights. **fault** covers versionMismatch, malformed, numericLimit, invalidState or exhaustedMemory. Discard partial publication on rejection or fault. A host may resume staged work on yield. An evaluation without a state creates a new machine from the catalog. An automatic research start uses the ID repeat, the research item and the level, joined by periods, under every rule version. A trap is a host failure. Never publish its partial output.

Use canonical JSON per [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) for cross-target comparison and request fingerprints. No floats, duplicate keys, exponent notation or ambiguous integer conversions. Amounts are canonical unsigned base-10 strings of up to 256 digits. All numeric JSON fields are integers within the interoperable range. IDs in the simulation use ASCII. A SHA-256 digest from a standard library covers the canonical payload excluding its digest. A digest identifies bytes and does not authorize a grant.

## Settlement and arithmetic

Ticks count whole seconds from the machine's creation. The host carries subsecond elapsed fractions across callbacks. Time never moves backward. Accumulate exact **milli-units** internally. State exposes whole Operations and Cycles plus separate residues from 0 through 999. Prices always consume whole Cycles. For a constant interval, add rate in milli-units times credited seconds to the prior residue. Divide by 1,000 with floor and persist the remainder. Use arbitrary precision intermediates, check the persisted bound before commit and fail closed on overflow. Under rules 1 and 2 sum bonus points within a category and multiply the resulting rational factors across categories. Under rule 3 each entry is a factor of its own. Floor once to a milli-unit rate. Display abbreviations never enter prices, replays or comparisons.

At tick t first integrate the preceding half-open interval. Expire boosts, finish due jobs ordered by slot then start ID, evaluate milestones, run eligible automation in stable priority order, then process manual decisions in journal order. A due milestone is granted once by feature and threshold. Re-evaluate unlocks after each decision.

**Milestone boundaries.** A threshold crossing is a scheduled boundary like a job completion. Let M be the threshold, A the settled total including its residue and R the positive rate per second, all in milli-units. The crossing is ceil((M − A) / R) seconds ahead unless an earlier boundary changes the rate. Compute it again after every rate change. Record the unlock at that tick. A threshold already met on entry to the interval is due at the current tick. At a zero rate there is no crossing. Thresholds reached on the same tick apply in catalog order. A research unlock comes before a stage unlock. An unlock from a threshold uses the unlocked feature's stable ID as its source. It never uses the event, upload or evaluation that revealed it. Splitting an interval, resuming a chunk or returning later cannot change the tick or source.

Automatic research that lacks funds sleeps until the earliest whole funded tick or another rate change. A manual change to automation schedules its first check next tick. Search for the next boundary analytically. Skip constant spans in one step. Never run an automation loop without advancing time or decreasing a finite budget.

The away cap limits income, not passage of time. From rule 2 on the allowance is the catalog's base plus the time that the owned coolers add. Automation under rule 4 works only within it. A project or cooldown can finish after a cap. Already authorized automation can spend existing funds while capped. An absence opens at its first positive away interval. At that tick, copy the allowance in force into the state beside the seconds used. Those two values govern income until the absence ends. A split, chunk, wait or catalog migration preserves both. A new catalog's allowance, higher or lower, starts with the next absence. Remove the record when a positive active interval or a manual decision ends the absence. A manual decision is any journal event other than a wait marker. A migration is not one. Each timed effect has a unique source. Arriving at an already-settled tick cannot fire it again.

## Initial rules

Catalog foundation.1 starts at tick zero with one core, one memory bank, 100 Cycles, zero Operations, zero residues and empty research. Base throughput in ops/s is the lesser of cores × 8 and banks × 12. The first binding limit is shown, or both if equal. Base Cycle rate equals base throughput. A core costs 40 × current level squared. Memory costs 30 × current level squared. Buy one level per action, up to 1,000 of each. Overclock is initially ready and free. It triples Operations and doubles Cycles for ten seconds with the next activation allowed 120 seconds after the start.

The foundation catalog introduces one research slot. Parallelism unlocks at 1,000 Operations. Level n, counting from 1, costs 200 × n Cycles and takes 180 × n seconds, up to level 10. Completion adds 500 basis points per level to both production rates. An occupied slot rejects another start. Auto-repeat is explicitly enabled by the player, authorizes the published next-level costs up to a price ceiling, and stops at the cap or a catalog migration. Disable prevents new starts and leaves the current job intact. Entry to Logic Gate at 1,000 Operations and Register at 10,000 gives an unlock record with source, time and catalog. These prices and thresholds are proposed balance data.

**Worked history.** After five active seconds the starting machine has 40 Operations and 140 Cycles. Buy a core and engage Overclock at tick 5. At tick 20 the machine holds 460 Operations and 400 Cycles. The ten boosted seconds contribute 360 and 240 respectively. The other five contribute 60 of each. At tick 15 the effect has expired. It is ready at 125. With two cores and one memory bank, production is now 12 Operations per second. The remaining 540 Operations take 45 seconds, so Logic Gate unlocks at tick 65. It does so whether the app checks at tick 65, every second or an hour later.

## Machines rules

Catalog machines.1 uses rule 2 and state 2. It keeps the start, the core and memory prices, the two-hour base allowance, Overclock and the Parallelism project of foundation.1. Production is the sum of what the parts make, so every purchase of a part adds to it. The catalog adds stage multipliers, power as a third source of production, coolers, six upgrades, more research, a research plan and purchases of several levels. Every number below is catalog data.

### Stages

| Stage | Operations | Speed × | Prices × | Opens |
|---|---|---|---|---|
| Logic Gate | 10^3 | 1 | 1 | Parallelism |
| Register | 10^4 | 10 | 8 | Clock speed and bandwidth |
| Adder | 10^6 | 100 | 80 | Power supplies and voltage regulators |
| Processor | 10^9 | 100 | 80 | Coolers and capacitors |
| Computer | 10^12 | 100 | 80 | Low-power design, plans with several projects, and cache |
| Workstation | 10^15 | 100 | 80 | Pipelining and vector units |
| Server | 10^19 | 250 | 200 | |
| Supercomputer | 3 × 10^23 | 100 | 80 | |

The state holds two whole numbers that start at 1. **Speed** multiplies production. **Price level** multiplies every price, for hardware and research. Reaching a stage takes effect in this order, at the tick on which the threshold is met:

1. Record the unlock.
2. Multiply speed and price level by the stage's factors. Multiply the Cycle balance, its residue and the ceiling of a research plan by the price factor. Balances are milli-units, so this is exact.
3. If the stage opens power, raise the number of power supplies to the number of cores, even above the limit for purchases. Never lower it. A machine therefore never enters Adder without a supply for regulators and low-power design to improve.

Income up to that tick uses the old speed. Several stages on one tick follow catalog order, each seeing the result of the one before. A running project keeps its paid price and its due tick, and Overclock keeps its end. The unlock effect is the record of the stage. Its factors follow from the catalog named in the unlock, so the effect carries no amounts. A grant of power supplies is an effect of its own, with kind grant, the stage as its source and the new number of supplies as its level.

### Parts

| Part | Price of the next level, before the price level | Effect of a level |
|---|---|---|
| Core | 40 × current level squared | 5 Operations per second |
| Memory | 30 × current level squared | 5 Operations per second |
| Power supply | 40 × current level squared | 5 Operations per second |
| Cooler | 20,000 × the new level squared | 900 seconds of paid time away |

The contribution of a part is the number owned × the effect of one × (10,000 + the points of the upgrade for that part) / 10,000. The contribution of power is also multiplied by (10,000 + efficiency points) / 10,000. **Base throughput is the sum of the contributions**, and power counts only once Adder is reached. The Operations rate is base throughput × (10,000 + production points) / 10,000 × (10,000 + Operations points) / 10,000 × speed × the Overclock factor for Operations. The Cycle rate uses Cycle points and the Overclock factor for Cycles in their place. Evaluate each whole product before one floor to a milli-unit. Finished projects bank production points and efficiency points. A quote gives the share of base throughput that each part contributes, in basis points rounded down.

**No purchase is ever empty.** With this catalog every core, memory bank, supply and level of clock speed, bandwidth, regulators or vector units raises the Operations rate, every level of cache raises the Cycle rate, and every finished project raises both rates. A cooler always adds paid time away and a capacitor always adds Overclock. None of this depends on what else the machine owns.

Cores, memory and power supplies stop at 10,000 levels and coolers at 24, which makes eight hours. One purchase buys from 1 to 1,000 levels of one part or upgrade. Its price is the sum of the prices of those levels, and its effect names the total price and the final level. It succeeds as a whole or not at all. A part or upgrade that no reached stage has opened is locked.

### Upgrades

An upgrade improves the whole machine and is bought with Cycles like a part. The app shows parts and upgrades together in three sections.

| Section | Upgrade | From | Level n costs, before the price level | Each level adds | Levels |
|---|---|---|---|---|---|
| Compute | Clock speed | Register | 800 × n³ | 500 points to the contribution of cores | 50 |
| Compute | Vector units | Workstation | 4,000 × n³ | 500 Operations points | 50 |
| Memory | Bandwidth | Register | 600 × n³ | 500 points to the contribution of memory | 50 |
| Memory | Cache | Computer | 4,000 × n³ | 500 Cycle points | 50 |
| Power | Voltage regulators | Adder | 800 × n³ | 500 points to the contribution of power supplies | 50 |
| Power | Capacitors | Processor | 2,000 × n² | 60 seconds of Overclock | 60 |

Cores belong to Compute, memory banks to Memory, and power supplies and coolers to Power. The state keeps the level and the banked points of each upgrade. A later catalog that changes the points of a level therefore changes only levels bought afterwards.

**Overclock** lasts 10 seconds plus the seconds of the capacitors owned when it starts, so up to 61 minutes. It continues while the player is away, and earns within the paid time away. Capacitors bought while it runs move its end by the same seconds at once, and count for every later start. The cooldown stays 120 seconds from the start. When Overclock is started again while it still runs, it ends at the later of the old and the new end. It is one boost that goes on, so only the final end is recorded as an end.

**Example.** A machine has 30 cores, 20 memory banks, 30 power supplies, speed 1,000 and price level 640. Cores contribute 150, memory 100 and power 150, so it makes 400,000 a second. One level of clock speed costs 512,000 Cycles and adds 7,500 a second. Bandwidth for 384,000 adds 5,000 and regulators for 512,000 add 7,500. With all three the machine makes 420,000 a second.

### Research and the plan

| Project | From | Level n costs, before the price level | Level n takes | Each level adds | Levels |
|---|---|---|---|---|---|
| Parallelism | Logic Gate | 200 × n | 180 × n seconds | 500 production points | 10 |
| Low-power design | Computer | 20,000 × n² | 600 × n seconds | 500 efficiency points | 20 |
| Pipelining | Workstation | 500,000 × n² | 1,200 × n seconds | 500 production points | 20 |

There is one research slot. The player can start any open project by hand. A **research plan** is an ordered list of different projects and a ceiling for the price of one level. Whenever the slot is free, the engine takes the first project in the list that is open, below its last level and not priced above the ceiling. It starts that project on the first tick with enough Cycles and does not start a later one meanwhile, so the order on screen is the order that happens. If a stage opens an earlier project during the wait, that project comes first. Projects that are not open yet are passed over until they are. The first check comes one tick after the player sets the plan.

The catalog names the stage that opens plans with several projects, here Computer. Before it a plan holds one open project, and any other plan is locked. This is the automatic repeat of rule 1. From that stage on it can hold every project in the catalog. Setting a plan replaces the previous one. Turning it off leaves the running project alone. A plan stays set when nothing in it can start. Projects that a later catalog adds do not join a plan by themselves.

### Entering from foundation.1

A state of version 1 enters rule 2 at zero elapsed time. Copy every balance, level, timer and unlock record. Parallelism keeps its level and banked points, and a running job becomes a Parallelism job. The machine starts without coolers and upgrades. Speed and price level start at 1. Then apply the factors of each stage that the machine had already unlocked, in catalog order, with an effect of kind advance and no second unlock record. After that, unlock every stage whose threshold is met. The rate afterwards is never lower than before, because 5 for every core and memory bank is at least the lesser of 8 for every core and 12 for every bank. A rule 2 state cannot return to rule 1. Only an evaluation moves a save. A quote for a version 1 state under a rule 2 catalog faults with versionMismatch.

**Worked example.** A foundation machine has 30 cores, 20 memory banks, 999,000 Operations, 5,000 Cycles, no research and the Register stage. It makes 240 a second, and the next core costs 36,000 Cycles. On entering rule 2, Register applies: 2,500 a second, 40,000 Cycles and 288,000 for the next core. One second later it has 1,001,500 Operations and 42,500 Cycles, and Adder unlocks. The machine receives 30 power supplies. It now has 3,400,000 Cycles and makes 400,000 a second. The next core costs 23,040,000. The price of that core has gone from 150 seconds of income to 57.6. Ten cores at once cost 306,816,000.

## Designs rules

Catalog machines.2 uses rule 3 and state 3. It keeps everything in the Machines rules that this section does not change: the start, the parts, the stage factors and the order in which a stage takes effect, the grant of power supplies, the research slot, the plan and the away allowance. It adds designs and milestones, gives every bonus a factor of its own and lets upgrade prices grow by a percentage. Every number below is catalog data.

### One vocabulary for every bonus

Upgrades, designs and projects each name one thing that they raise and a bonus. A later catalog can add or change any of them without new engine code, as long as it uses this list. Only a design may raise levels.

| Raises | Bonus | Effect |
|---|---|---|
| core, memory, supply | points | Multiplies the contribution of that part |
| production | points | Multiplies Operations and Cycles |
| operations, cycles | points | Multiplies one of the two |
| away | points | Multiplies both during paid time away |
| awaySeconds | seconds | Lengthens the paid time away |
| overclock | points | Multiplies both Overclock factors |
| overclockSeconds | seconds | Lengthens Overclock |
| overclockLength | points | Multiplies the length of Overclock, including those seconds |
| levels | points | Multiplies the points of every owned upgrade that has points, except points off |
| partPrices | points off | Lowers the prices of cores, memory and power supplies |
| researchTime | points off | Shortens projects, including the running one |

A design can also **grow**. It then names a part, or finished research levels, a number of them and, if there is one, a highest value. Its bonus counts once for every full number owned, up to that value. For research levels count one more than were finished, so that such a design is never without effect.

**Each entry is a factor of its own:** (10,000 + its points) / 10,000, or (10,000 − its points) / 10,000 for the last two. Factors multiply. Nothing is added across entries, so no entry makes another weaker. The release service keeps points off far below 10,000. As a last guard the engine leaves one point, so a price or a project never becomes nothing. Points that levels raises count as points × (10,000 + the points of levels) / 10,000, without rounding.

### Production

The contribution of a part is the number owned × the effect of one × 2 for each milestone × every factor for that part. Base throughput is the sum of the contributions. The Operations rate is base throughput × the production factors × the Operations factors × speed, the Cycle rate has the Cycle factors in their place. While Overclock runs, multiply by its factor for the rate. During paid time away, multiply by every away factor. Evaluate each whole product as one fraction before one floor to a milli-unit.

**Milestones.** The catalog lists the numbers at which a part doubles: 25, 100, 500, 2,500, 10,000, 50,000, 250,000, 1 million and 5 million. They hold for each of the three parts and follow from the number owned, so the state does not store them and no effect records them. The purchase that reaches one is the record. Supplies granted by a stage count.

**Income while away** can be higher than while the app is open. Overclock balances this during a visit. The away factors never apply to active time or in a season, and the away allowance limits how long they last.

### Prices

| Item | Price of level n, before the price level |
|---|---|
| Core, memory and power supply | 40, 30 and 30 × (n − 1)², then the discounts of partPrices |
| Upgrade | Base × (growth / 10)^(n − 1), rounded down |
| Design | Base |
| Project | Base × n or n², as under rule 2 |

Growth is a whole number of tenths. An upgrade has at most 1,000 levels, because each is priced on its own. For upgrades, designs and projects multiply by the price level after rounding, so that reaching a stage multiplies their prices exactly. For parts, add the levels of one purchase and multiply by the price level first, then apply all discounts in force before the purchase as one fraction and round up once. Reaching a stage then never raises a part's price by more than the stage's factor. One purchase buys any number of levels up to the limit. The price of many parts is a closed formula over their numbers, and the largest affordable number is found by halving the range, so a purchase of a million parts costs no more work than one of ten. Parts stop at 10^12.

### Upgrades

| Section | Upgrade | From | Base | Growth | Raises | Each level | Levels |
|---|---|---|---|---|---|---|---|
| Compute | Clock speed | Register | 1,500 | 20 | core | 1,000 | 150 |
| Compute | Branch prediction | Processor | 60,000 | 20 | operations | 500 | 150 |
| Compute | Vector units | Workstation | 3,000,000 | 20 | operations | 500 | 150 |
| Compute | Load balancing | Server | 60,000,000 | 20 | core | 1,000 | 150 |
| Memory | Bandwidth | Register | 1,200 | 20 | memory | 1,000 | 150 |
| Memory | Prefetching | Processor | 50,000 | 20 | cycles | 500 | 150 |
| Memory | Cache | Computer | 300,000 | 20 | cycles | 500 | 150 |
| Memory | Error correction | Server | 60,000,000 | 20 | memory | 1,000 | 150 |
| Power | Voltage regulators | Adder | 8,000 | 20 | supply | 1,000 | 150 |
| Power | Coolers | Processor | 20,000 | 16 | awaySeconds | 900 | 24 |
| Power | Capacitors | Processor | 30,000 | 20 | overclockSeconds | 15 | 60 |
| Power | Voltage | Computer | 400,000 | 15 | overclock | 200 | 40 |
| Power | Standby power | Workstation | 3,000,000 | 20 | away | 200 | 50 |
| Power | Hot-swap power | Server | 60,000,000 | 20 | supply | 1,000 | 150 |

A cooler is an ordinary upgrade here.

### Designs

A design is bought once with the same decision as a part or an upgrade, with one level. It is **locked** until its stage is reached and the player owns every number it needs. Those numbers never fall, so an open design stays open unless a later catalog asks for more. A design that is already owned is never locked again. After the purchase it is at its last level.

| Design | From | Needs | Base | Raises | Bonus |
|---|---|---|---|---|---|
| Copper wiring | – | 4 cores | 1,200 | core | 20,000 |
| Refresh circuit | – | 5 memory | 3,000 | memory | 20,000 |
| Shared bus | Register | 20 memory | 20,000 | core | 100 for each memory bank, at most 20,000 |
| Trench capacitor | Register | 15 cores | 50,000 | overclockLength | 10,000 |
| Carry lookahead | Adder | 30 cores | 150,000 | core | 20,000 |
| Common ground | Adder | 25 supplies | 800,000 | memory | 50 for each power supply, at most 20,000 |
| Batch production | Processor | 150 memory | 2 × 10^9 | partPrices | 6,000 |
| Heat sink | Processor | 500 supplies | 8 × 10^10 | overclock | 6,000 |
| Dual rail | Processor | 500 supplies | 8 × 10^10 | supply | 20,000 |
| Scheduler | Computer | 1,500 cores | 10^11 | researchTime | 3,000 |
| Sleep mode | Computer | 600 supplies | 1.5 × 10^12 | away | 4,000 |
| Paging | Computer | 5,000 memory | 8 × 10^12 | memory | 20,000 |
| Dual socket | Workstation | 20,000 cores | 6 × 10^13 | operations | 10,000 |
| Refined process | Workstation | 50,000 memory | 2.5 × 10^14 | levels | 1,000 |
| Shared knowledge | Workstation | 80,000 memory | 8 × 10^14 | production | 100 for each research level |
| Power grid | Workstation | 100,000 cores | 2 × 10^15 | supply | 150 for every 10,000 cores, at most 20,000 |
| Cluster | Server | 500,000 cores | 2 × 10^17 | core | 20,000 |
| Rack power | Server | 400,000 supplies | 2 × 10^17 | supply | 20,000 |
| Memory pool | Server | 500,000 memory | 8 × 10^17 | memory | 20,000 |
| Bulk contract | Server | 1.2 million memory | 4 × 10^18 | partPrices | 6,000 |
| Night shift | Server | 15 million supplies | 3 × 10^20 | away | 5,000 |
| Mesh | Server | 40 million cores and supplies, 50 million memory | 1.5 × 10^21 | production | 10,000 |
| Fabric | Server | 80 million cores, 100 million memory and supplies | 10^22 | production | 20,000 |

The three sections receive bonuses of the same strength at about the same time, and the two strongest designs need all three parts. If one of them needed only one part, everything that improves this part would matter more than the rest.

### Research and stages

| Project | From | Level n costs, before the price level | Level n takes | Raises | Each level | Levels |
|---|---|---|---|---|---|---|
| Parallelism | Logic Gate | 200 × n | 180 × n seconds | production | 500 | 10 |
| Lithography | Processor | 8,000 × n² | 300 × n seconds | partPrices | 500 | 10 |
| Low-power design | Computer | 20,000 × n² | 300 × n seconds | supply | 2,000 | 10 |
| Pipelining | Workstation | 500,000 × n² | 1,200 × n seconds | production | 600 | 20 |
| Cooling theory | Workstation | 300,000 × n² | 600 × n seconds | away | 500 | 20 |
| Distributed computing | Server | 20,000,000 × n² | 1,800 × n seconds | production | 500 | 1,000,000 |

Apply every researchTime factor to the seconds of a level when it starts and round up. Distributed computing has no last level that anyone reaches, so research never ends and a shorter research time never becomes worthless.

The stages keep the order and the factors of the Machines rules. Their thresholds are 10^3, 10^4, 6 × 10^6, 6 × 10^9, 8 × 10^15, 1.5 × 10^20, 8 × 10^26 and 1.4 × 10^37 Operations.

### Overclock and changes that act at once

The full length of Overclock is (10 seconds + every overclockSeconds) × every overclockLength factor, rounded down. Its factors are 3 for Operations and 2 for Cycles, each × every overclock factor. The state stores the end and both factors of a running Overclock, in basis points and rounded down.

A purchase never waits for the next start of something. A longer Overclock moves the end of the running one by the difference between the new and the old full length. A stronger one raises the stored factors of the running one to the new values. A new start while it runs keeps the larger value of each factor. When researchTime changes, the remaining seconds of the running project are multiplied by the new share of research time, divided by the old one, and rounded up.

### What the state keeps

State 3 holds the fields of state 2 with three changes. Coolers are an entry among the upgrades. A list of owned designs, each with its bonus, stands beside them. A running Overclock has its factors in basis points.

**Bonuses are banked.** The state keeps the points or seconds of each upgrade, design and project as they were when bought. Growing designs keep the bonus for one step. The number of steps follows from what is owned.

**A save that moves to machines.2, or later from one rule 3 catalog to another, only gains.** Raise every banked bonus to its level × the new bonus if that is more, counting no more levels than the new catalog allows. Leave it if it is less. Do the same with the bonus promised by the running project, if the new catalog still has that level. Every evaluation and quote starts with this step. It leaves a running Overclock and the time left of a project alone, because only a purchase or a finished project changes those at once. The lists in the state follow the order of the catalog in force. It changes nothing while the catalog stays the same, so no record of the previous catalog is needed. A stronger upgrade therefore helps those who already own it, and a weaker one takes nothing away.

### Entering from earlier rules

A version 2 state enters at zero elapsed time. Copy balances, parts, speed, price level, timers, the open absence, research and unlock records. The research plan is off, as after every move. The coolers become the cooler upgrade with 900 seconds for each, which is what a cooler gave under rule 2. Multiply the factors of a running Overclock by 10,000. Then raise the banked bonuses as above and unlock every stage whose threshold is met. No stage factor applies a second time. The rate afterwards is never lower: under rule 2 only the production projects shared one sum, and their product is at least as large. Milestones only multiply.

A version 1 state first enters rule 2 as described above, with the stages of machines.2, and then rule 3, in the same evaluation. No state returns to an earlier rule version.

The thresholds from Adder on are higher than in machines.1. A machine keeps every stage it has reached. Its next stage can be further away than before, although it produces more.

### Worked example

A machine has 200 cores, 150 memory banks and 120 power supplies, speed 100,000 and price level 51,200. It owns ten levels of clock speed, Copper wiring, Refresh circuit and Shared bus.

- Each part has passed 25 and 100, so it counts four times.
- Cores contribute 200 × 5 × 4 × 2 for clock speed × 3 for Copper wiring × 2.5 for Shared bus, which is 60,000. Memory contributes 150 × 5 × 4 × 3 = 9,000 and power 120 × 5 × 4 = 2,400.
- It makes 71,400 × 100,000 = 7,140,000,000 a second.
- One more memory bank costs 30 × 150² × 51,200 = 34,560,000,000 Cycles. Memory then contributes 9,060, and the bus lifts cores to 60,240. The machine gains 30,000,000 a second, 6,000,000 from the bank itself and 24,000,000 through the bus.
- With Batch production the same bank costs 13,824,000,000.

## Skills rules

Catalog machines.3 uses rule 4 and state 4. It keeps everything in the Designs rules that this section does not change. It adds steps that pay Insights, skills that cost them, a second research slot and automation, and it moves four goals together with every save. Every number below is catalog data.

### Steps and Insights

A stage can pay Insights when it is reached and can have further **steps**, each with a threshold and the Insights it pays. The stage itself is step I. Reaching a step changes no rate and no price.

| Stage | Threshold, step I | Step II | Step III | Step IV | Step V | Insights for each step |
|---|---|---|---|---|---|---|
| Adder | 6 × 10^6 | 5 × 10^7 | 5 × 10^8 | | | 0, 2, 1 |
| Processor | 6 × 10^9 | 10^11 | 10^13 | | | 1 |
| Computer | 6.4 × 10^17 | 1.2 × 10^21 | 7 × 10^21 | | | 2 |
| Workstation | 4.2 × 10^22 | 6 × 10^26 | 10^28 | | | 2 |
| Server | 1.6 × 10^29 | 9 × 10^37 | 3 × 10^39 | 1.6 × 10^40 | 6 × 10^40 | 4 |
| Supercomputer | 1.4 × 10^41 | 1.6 × 10^43 | 4.5 × 10^43 | 10^44 | 3 × 10^44 | 4 |

Logic Gate and Register keep their thresholds and pay nothing. Adder pays nothing itself, so the tree opens with its second step and not together with power. All steps form one list, in which every stage counts at least once. A step is reached when its threshold is met, or when a later stage is reached. It is a scheduled boundary like a stage and is recorded once, with an ID of stage and number such as `server.2`. On one tick a stage comes before a step.

The state keeps the number of steps reached and the Insights earned so far. What can be spent is what was earned less the cost of every learned skill, so no second balance can disagree with it.

### Skills

The tree has **branches**. A branch is a list of places, and a place holds one skill, or two of which only one can be learned. A skill needs a learned skill in the place before it. Each skill costs Insights and has one or two effects. It is learned once.

| Branch | Place, cost | Skill | Raises | Bonus |
|---|---|---|---|---|
| Architecture | 1, 2 | Dense layout | core | 20,000 |
| | 2, 3 | Wide memory | memory | 20,000 |
| | 3, 3 | Power planes | supply | 22,500 |
| | 4, 4 | Better masks | partPrices | 5,000 |
| | 5, 4 | Twin machine | production | 10,000 |
| | 5, 4 | Perfect scaling | doublings | 1,000 |
| Efficiency | 1, 2 | Long burst | overclockLength | 7,500 |
| | 2, 3 | Hot burst | overclock | 5,000 |
| | 3, 3 | Night mode | away | 5,000 |
| | 4, 4 | Energy recovery | cycles | 10,000 |
| | 5, 4 | Deep sleep | away | 10,000 |
| | 5, 4 | Red line | overclock | 10,000 |
| Intelligence | 1, 2 | Faster labs | researchTime | 5,000 |
| | 2, 3 | Shared notes | operations | 150 for each research level |
| | 3, 3 | Refinement | levels | 1,000 |
| | 4, 4 | Second lab | labs | 1 |
| | 5, 4 | Quick studies | researchTime | 5,000 |
| | 5, 4 | Thorough studies | projects | 2,500 |
| Automation | 1, 2 | Automatic orders | orders, away | 3,600 and 2,500 |
| | 2, 3 | Automatic Overclock | autoOverclock | 7,200 |
| | 3, 3 | Self-tuning | production | 200 for each design |
| | 4, 4 | Faster rhythm | autoOverclock | 3,600 |
| | 5, 4 | Autopilot | production | 5,000 |
| | 5, 4 | Working together | production | 500 for each skill |

A whole branch costs 16 Insights and the tree 64. The steps up to Supercomputer I pay 42 and all steps 58, so nobody owns the whole tree before the next era.

A skill uses the [vocabulary of the designs](#one-vocabulary-for-every-bonus), and both a design and a skill may raise levels. Rule 4 adds five words. The release service allows them for skills only.

| Raises | Bonus | Effect |
|---|---|---|
| doublings | points | Multiplies the effect of every milestone that a part has reached, so 1,000 points turn × 2 into × 2.2 |
| projects | points | Multiplies the points of every finished project, except points off |
| labs | number | Adds research slots |
| orders | seconds | The machine places orders at this interval while the player is away |
| autoOverclock | seconds | The machine starts Overclock at this interval while the player is away |

If several skills have an interval of the same kind, the shortest counts. A skill can also **grow** as a design does. Under rule 4 it can grow with designs or skills too. As with research levels, count one more design than is owned, so that Self-tuning helps from the start. Working together counts itself.

**Learning** is a decision that names the skill and its cost in Insights. It is locked before the first Insights are paid, without the skill before it, or when the other skill of the same place is learned. It is also locked while the machine has nothing for it to act on: no milestone reached for doublings, no finished project with points for projects, no upgrade with points for levels, no power for supply. So a skill never gives nothing. None of these can be lost again. It acts at once on a running Overclock and on running projects, like a purchase. The state keeps each learned skill with its cost and the bonus of each effect.

**Rebuilding the tree** is one decision that names every skill to have afterwards, in any order that respects the places. It replaces all learned skills, and Insights may stay unspent. One rebuild becomes available each time a stage from Adder on is reached, and once when a save enters rule 4. It does not add up: a second stage without a rebuild in between leaves one. A rebuild that drops no skill does not use it up. A skill that stays keeps its cost and bonuses. A rebuild never touches parts, upgrades, designs, finished projects, projects that already run or a running Overclock, except that it can make Overclock longer or stronger and running projects shorter, as a purchase would. It never does the opposite to something that already runs. Dropping such a skill and learning it again later can shorten a running project once more. One rebuild for each stage keeps that small. The app offers only the [exchange within a choice](../client/client-design.md#the-skill-tree). The action itself stays general, because older histories contain it. If Second lab is dropped while two projects run, both finish.

### Two labs

The state holds a list of running projects in place of one. The number of slots is 1 plus every labs bonus. A free slot takes the next level that is neither finished nor running, so two labs can work on one project at consecutive levels. The later level always takes longer and starts no earlier, so levels finish in order. A plan fills every free slot by its rule, one start for each tick. With one project left both labs work on it, so the second one never stands idle while research remains.

### Automation while away

**Both kinds work only in solo mode, during paid time away.** They follow from the seconds used by the present absence, which the state already holds. So no clock is added, and splitting an absence changes nothing.

- **Overclock** starts when half an interval is used, and then after each further interval. With 7,200 seconds that is after 1, 3, 5 and 7 hours. With 3,600 it is every hour, first after 30 minutes. The first start therefore always leaves paid time for its effect, and none happens on the tick with which paid time ends. It follows every rule of a start by hand. If Overclock is still cooling, nothing happens.
- **Orders** are placed after each full interval of paid time, also one that ends exactly with the paid time. An interval that was only begun places none.

An order spends the whole balance less a reserve. The player sets the reserve as a share of the balance and says whether the machine may buy parts, upgrades and designs. At first all three are allowed and the reserve is half. With no reserve a player who comes back often finds an empty balance and nothing to do. In the trial that happened on 11 of 48 visits, with half in reserve on one, and the last stage came no later. The order goes through three steps:

1. **Designs.** Buy every open design that the rest pays for, in catalog order.
2. **Upgrades.** Buy one level of the cheapest upgrade on sale, again and again, while it costs at most a third of what is left, and at most 100 levels. On equal prices catalog order decides.
3. **Parts.** Divide what is left equally among the parts on sale, which are those that are open and below their last level, and buy as many of each as its share pays for, in catalog order.

What the player does not allow is left out, and the later steps get that money. What rounding leaves stays in the balance. Orders buy at the prices of that tick, under the same rules as purchases by hand, and do not end the absence. They do not wait for a project that a plan is saving for. A reserve protects it.

On one tick the order is: boosts end, projects finish, stages, steps, plan, automatic Overclock, orders. Each automatic start and each item of an order is an effect. Its source is `auto.overclock` or `auto.orders` with the tick, joined by a period, and the effect of an order carries the levels bought. An absence has at most eight orders and eight starts under machines.3, because the longest allowance is eight hours.

### Levels that compound

An upgrade of a rule 4 catalog can say that it **compounds**. Then each level multiplies everything that the levels before it gave: with p points banked and b points for one level, the points after it are (10,000 + p) × (10,000 + b) / 10,000 − 10,000, rounded down. Ten levels bought at once and one after the other give the same. Without the field the levels add up as before. Seconds and points off never compound, because their sums have a meaning of their own.

A level that adds up is worth less with every level before it. Level 81 of Clock speed made cores 1.1% better at twice the price of level 80. A level that compounds is worth the same at every height, so its price can rise gently and there is always another one within reach.

The banked points stay the only thing that a save keeps, and everything that reads them stays as it is: refinements still multiply the points of the whole upgrade. A save may have more points than its levels would give under the new catalog. It keeps every one of them, and its level rises to the first one that gives as much. So it is at least as strong as before, and its next level costs less than before. If it only kept the points, it could buy all the cheap low levels on top of them: in the simulation a save from the first morning then finished in 3.7 days instead of 6.6. With the raised levels it takes 6.5. A save from a later day still runs ahead, because it starts with the strength of the old levels and finds cheap new ones.

### Gentler prices

Catalog machines.4 uses rule 4 and state 4 and keeps everything of machines.3 that this section does not change. A regular player bought about one level on a visit from the third day on, because every level cost twice as much as the one before and added less. Now ten upgrades compound, and each level costs 1.3 times as much as the one before. A visit on the third day buys about six levels, and later ones two to four.

| Upgrades | Each level | Price growth, tenths | Highest level |
|---|---|---|---|
| Clock speed, Load balancing, Bandwidth, Error correction, Voltage regulators, Hot-swap power | 200, compounds | 13 | 1,000 |
| Branch prediction, Vector units, Prefetching, Cache | 100, compounds | 13 | 1,000 |

Coolers, Capacitors, Voltage and Standby power stay as they are. Their levels already add seconds or strength at a price that fits. Each part has room for 10^15.

The machines get stronger by this, so the goals from Computer on are set again. A regular player reaches every stage and step at the same time as under machines.3, and Supercomputer after 6.6 days.

| Stage | Threshold, step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|
| Computer | 1.6 × 10^17 | 3.5 × 10^20 | 2.7 × 10^21 | | |
| Workstation | 2.7 × 10^22 | 3.2 × 10^26 | 1.4 × 10^28 | | |
| Server | 4.3 × 10^29 | 6.8 × 10^40 | 5.6 × 10^42 | 5.8 × 10^43 | 3.5 × 10^44 |
| Supercomputer | 1.2 × 10^45 | 2.5 × 10^47 | 9.3 × 10^47 | 2.7 × 10^48 | 1.2 × 10^49 |

**Automatic research is a skill now.** The catalog names a skill that opens research plans, here Faster labs, the first of Intelligence. Until a player learns it, every level is started by hand and a plan is locked. The stage for plans with several projects stays Computer. Three rules keep a plan from vanishing without the player's doing:

- A plan that is already set goes on without the skill and can be changed. Once it is turned off, setting one needs the skill.
- A move between two rule 4 catalogs with the same projects at the same prices keeps the plan.
- A rebuild that drops the skill turns the plan off, and running projects finish. The app says so before the player confirms.

A catalog without this field opens plans to everyone, as machines.3 does.

Next to stronger upgrades four skills would matter by less than 10% or leave their branch behind, so they give more:

| Skill | Bonus |
|---|---|
| Wide memory | 22,500 |
| Power planes | 27,500 |
| Better masks | 5,500 |
| Shared notes | 200 for each research level |

### Goals that move

machines.3 raises four goals, because skills make every machine faster. A save must not lose progress by that.

**When the goal that a machine is heading for rises, multiply its Operations, Cycles, speed and price level by one factor:** the smallest whole number that is at least the new goal divided by the old one. The share of the goal already reached, the time to reach it and the buying power of the balance stay the same. If the last stage is reached, its own goal counts.

| Heading for | Old goal | New goal | Factor |
|---|---|---|---|
| Adder, Processor or earlier | | unchanged | 1 |
| Computer | 8 × 10^15 | 6.4 × 10^17 | 80 |
| Workstation | 1.5 × 10^20 | 4.2 × 10^22 | 280 |
| Server | 8 × 10^26 | 1.6 × 10^29 | 200 |
| Supercomputer, or reached | 1.4 × 10^37 | 1.4 × 10^41 | 10,000 |

The state keeps the stage that a machine is heading for and its goal. Every evaluation and quote starts by comparing it with the catalog in force, as it does for banked bonuses. So a later catalog can move goals in the same way without naming the catalog a save comes from. It changes nothing while the catalog stays the same. The move is one effect that names the stage and the factor, so the app can explain it.

### What state 4 keeps

State 4 holds the fields of state 3 with a list of running projects in place of one, and adds:

- the number of steps reached and the Insights earned
- the learned skills, each with its cost and banked bonuses, in catalog order
- whether a rebuild is available
- what orders may buy, and the reserve in basis points
- the stage the machine is heading for and its goal, or the last stage once every stage is reached

**A later rule 4 catalog only gives.** Bonuses of skills are raised as those of designs are. The kept cost of a skill falls to a lower new cost. Insights earned rise to what the steps reached would pay now, if that is more. An interval is replaced by a shorter one and kept if the new one is longer.

### Entering rule 4

A version 3 state enters at zero elapsed time:

1. Copy everything. A running project becomes the only entry of the list. The plan is off, as after every move. Orders are set to their first values.
2. Move the goal as above. The catalog lists the goals of rule 3 for this, because a version 3 state does not hold one.
3. Raise banked bonuses to those of machines.3.
4. Unlock every further stage whose threshold is met. None is, unless the catalog lowered one.
5. Count the steps reached and pay their Insights, as one effect with the total. One rebuild is available.

A version 1 or 2 state first enters rule 3 as described above, with the goals of rule 3 in place of the new ones, and then rule 4, in the same evaluation.

The catalog lists the goals of rule 3 for the stages that rule 3 had. A stage that a later catalog adds is not in that list, so it cannot have been a goal and has no part in the move: a save heads for the first listed stage that it has not reached, or for the last listed one. Afterwards it heads for the next stage of the catalog like any other machine.

machines.3 also makes Cluster, Rack power and Memory pool stronger, from 20,000 to 30,000 points. Next to the skills they would otherwise matter by less than 10%.

### Worked example of a skill

The machine of the [example above](#worked-example) makes 7,140,000,000 a second. Dense layout multiplies its cores by 3, so they contribute 180,000 and the machine makes 191,400 × 100,000 = 19,140,000,000. With Perfect scaling as well, each part has passed two milestones and counts 2.2 × 2.2 in place of 2 × 2. The machine then makes 231,594 × 100,000 = 23,159,400,000.

A machine at Computer with 3 × 10^19 Operations has reached 20% of its goal, Workstation. On entering rule 4 it has 8.4 × 10^21 of 4.2 × 10^22, again 20%, and produces 280 times as much at prices 280 times as high. It has passed the three steps of Adder, Processor and Computer and receives 12 Insights.

## Checking the pace

A balance simulator plays the published catalog through the engine with a scripted player who buys what adds the most production for its price. Under rule 3 this player also saves for the next milestone and for the parts that a closed design needs, when that is worth more. It counts the different parts, upgrades and designs bought on each day, and the longest time between two that were never bought before. A day is 24 hours from the start, the last one ends with the last stage, and the time from the last new purchase to the last stage counts as a wait. It confirms the high-level design's pace targets before a catalog is published. The regular player starts with 20 minutes and then opens the game seven times a day for three minutes, at 8:00, 10:00, 12:30, 15:00, 18:00, 20:00 and 22:00. The light player starts with 10 minutes and visits four times for one minute, the keen one with an hour and 11 visits of seven minutes. The targets apply to the regular player, and the others show the spread. Under rule 4 a player learns the next skill as soon as the Insights suffice: the lowest place first, then in catalog order, and the first of two. The pace targets hold for this player. **No branch is a trap:** a player who completes one branch first and then goes on as above needs at most a quarter longer for the last stage of the era. Where research plans need a skill, this player learns that skill first. Few people would play for days without automatic research once they see that two Insights bring it, and without it the measurement would show the missing plan instead of the branch. Whether a skill matters is measured with the same player, and its Insights stay unspent. The places below it stay open for this measurement. A later skill that only shortens an interval, such as Faster rhythm, is left out together with the skill that started it, because the game never offers it alone. Leaving out the research plan, or the skill that opens it, means that the player starts every project by hand during a visit. A plan with several projects is no faster than repeating one project and switching in time: it spares the player that attention. The [simulator](../../../engine/balance/simulator.ts) replaced an earlier estimate and agreed with it.

## Extension boundaries

Recursive simulations and stochastic drops require a new rule version and catalog validation. For nested worlds, reserve integral shares up to 10,000 basis points of parent capacity, evaluate child summaries from prior-interval state and apply returns on the next boundary. Bound depth, fan-out and event count before activating a catalog. No recursively allocated full player machines. A stochastic rule must declare a portable versioned sequence and draw order before it can enter replay. The seed for a ranked run is server-owned. The foundation has no random rewards.

[Engine selection and feasibility protocol](decisions/portable-engine.md) owns the candidate comparison, ABI and adoption gate.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Calculation ownership | One portable operation contract | Host-specific game services | The storage and HTTP layer survive an engine change. |
| Precision | Integer arithmetic with carried residues | Binary floating point or rounding on every update | Interval partitioning stays exact across devices. |
| Time | Event boundaries | Frame stepping | Offline cost follows real decisions. |
| Milestone time | Computed crossing tick | Record when the interval is next evaluated | Provenance must not depend on when somebody opened the app. |
| Away allowance | Fixed when the absence opens | Apply the newest catalog at once, or the larger of the two | The player left under one rule. A balance change cannot remove or extend income partway through. |
| Large numbers | Speed and price level multiply at each stage | Prices that rise by a percentage for each level, or larger base rates | Levels stay readable, saves with hundreds of levels remain playable, and arriving at a stage is an event. |
| Saved Cycles at a stage | Multiplied with prices | Leave the balance alone, or grant a fixed amount | Saving up just before a stage costs the player nothing. |
| Factors in the state | Banked when a stage is reached | Recalculate from the unlocks and the present catalog | A later catalog cannot take back a multiplier that a player already has. |
| Production | The sum of all parts | The scarcest part, or the product of the sections | The scarcest part makes most purchases worthless until others follow. A product would need every price to be designed again. In a sum each purchase adds a fixed, readable amount. |
| Power on arrival | Grant as many supplies as the machine has cores | Start everyone at one supply | Reaching Adder raises production at once, and the first regulator is worth buying. |
| Three sections | One for each kind of part, with its upgrades | One long list, or sections by kind of effect | An upgrade stands beside the parts it improves. |
| Upgrade prices | Level cubed, with a last level | A percentage more for each level, or no last level | Whole numbers stay exact, the first levels are cheap, and an upgrade stays worth comparing with one more part. |
| Longer Overclock | A level adds a minute, also to a running Overclock and while away | A stronger Overclock, or a shorter wait for the next | Starting it before leaving becomes a habit worth having. The other two hardly change a day with short visits. |
| Heat | Limits paid time away | A brake on production, or a limit on Overclock | It creates a choice between nights and speed instead of one more bar to fill. |
| Research plan | The player's order, waiting for the first project | Start whichever project is affordable, or let the engine choose | The player can predict what will happen while away. |
| Rule versions | One engine for all | Freeze the old engine as a second library | Old histories need one build that is tested against the published cases of each version. |
| Bonuses of the same kind | Each entry multiplies | Add the points within a kind | With a sum, a late upgrade makes an early one nearly worthless, and leaving one out hardly matters. |
| Effects | A fixed vocabulary that catalogs combine | Code for each upgrade | The list of upgrades is expected to change often. Most changes then need a new catalog only. |
| Upgrade prices under rule 3 | A fixed percentage for each level | Level cubed | With many upgrades a cubic price is soon small beside income, and everything reaches its last level within two days. |
| Part prices | Level squared | A fixed percentage for each level | Saves own thousands of parts. Their next part would become unaffordable. |
| Changed bonuses | Raise what is owned, never lower it | Recalculate from the present catalog, or leave old purchases as they were | Recalculating can take production away. Leaving them would put early buyers behind later ones. |
| Milestones | Follow from the number owned | Record each one | Nothing can be lost or granted twice. A later catalog may not move a milestone further away. |
| Repeated discounts | Multiply, and round the total up once | Add the percentages | Prices can never reach zero. |
| Goals that rise | The machine grows by the same factor | Leave saves alone, or keep the old goals for them | Leaving them alone costs a save up to two days. Two sets of goals would have to be kept for ever, and steps between them would come in the wrong order. |
| Insights | Earned total less the costs kept | A balance that goes up and down | A rebuild cannot create or lose any. |
| Rebuild | One decision with the whole new tree | Take back first, then learn one by one | No moment exists in which the machine is weaker than before and after. |
| Choosing what to order | Designs, cheap upgrades, then parts in equal shares | Whatever adds most for its price | A player can predict it. The best choice needs an estimate for every kind of bonus, and in the trial it gained a regular player only a few percent. |
| When automation acts | At fixed amounts of paid time away | As soon as something is affordable | The work for one absence is bounded, and a return can be explained in a few lines. |
| Levels of upgrades | May compound, for each upgrade that says so | Always add up, or a rule version of its own | Added levels fade while their price rises. A new rule version would need a new state and a move of every save for one optional field. Older apps never see such a catalog, because it names the first build that knows the field. |
| Second lab | May work on the same project | Only on another one | Once all other projects end, a second lab without work would be a purchase for nothing. |

## Open Questions & Future Decisions

Rust is the selected engine. Its use in production still depends on the measurements that need an iPhone and a staging Worker, see [the engine decision](decisions/portable-engine.md). Seasons use neither time away nor automation, so a season under rule 4 needs a catalog without skills that only help there. A machine can wait at Supercomputer for months before the next era arrives, and its Operations then lie far beyond the first new goals. The design of that era has to decide how such a machine enters, so that it does not jump through several stages at once. Eras after Machines require new data and approval before their mechanics become active.

## Relies on

- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-PUB-004) — Consumes approved prices, caps and effect definitions. Pinned by `engine/test/contract.test.ts › the engine is tested with the published foundation rules`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently, Time as input, and Every purchase improves the machine.
