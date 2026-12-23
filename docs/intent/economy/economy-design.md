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
| quote | Same state and catalog, one proposed action at the current state time | Price, changed effective rate and rejection reason. Under rule 1 also the limiting resource. Under rule 2 also the present rate, the share of production that each part makes before and after, and for a purchase the largest number of levels the balance can pay for. Under rule 3 the present and the new values also cover the rates during paid time away without Overclock and its length, the length and factors of Overclock, the share of part prices and research time, and the bonus of each growing design, owned or not. For a project the quote also returns the seconds that the level would take. A host can then explain every kind of bonus without calculating one. The proposal carries no price. No elapsed time or side effects |

Each input is a UTF-8 JSON value with the public contract's SimulationState, Catalog and LocalEvent shapes. The host removes transport metadata, supplies only validated timing, and attaches a versioned execution context. Execution context includes mode (solo, season or benchmark), rule ID, initial tick, target tick, event allowance, prior continuation and trusted grant references. A continuation binds input digest, state, next event index, elapsed position, residual cap, scheduler phase and effect ordinal. Accept only host-stored continuations. One engine build serves every supported rule version and picks the rules from the catalog. Adding a version leaves the output bytes of the earlier ones unchanged. No portable pointer, wall clock, database, filesystem, network, locale, random source or asynchronous callback enters the engine.

Return a discriminated result. **complete** includes state and ordered effects. Each effect has source ID, kind, stable target ID, tick, ordinal and exact delta or granted level. **yield** includes a continuation and effects already staged. **reject** carries input index and one of insufficientCycles, maxLevel, cooling, slotBusy, locked or priceChanged. When several apply, return the first of locked, maxLevel, slotBusy, cooling, priceChanged and insufficientCycles. **fault** covers versionMismatch, malformed, numericLimit, invalidState or exhaustedMemory. Discard partial publication on rejection or fault. A host may resume staged work on yield. An evaluation without a state creates a new machine from the catalog. An automatic research start uses the ID repeat, the research item and the level, joined by periods, under every rule version. A trap is a host failure. Never publish its partial output.

Use canonical JSON per [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) for cross-target comparison and request fingerprints. No floats, duplicate keys, exponent notation or ambiguous integer conversions. Amounts are canonical unsigned base-10 strings of up to 256 digits. All numeric JSON fields are integers within the interoperable range. IDs in the simulation use ASCII. A SHA-256 digest from a standard library covers the canonical payload excluding its digest. A digest identifies bytes and does not authorize a grant.

## Settlement and arithmetic

Ticks count whole seconds from the machine's creation. The host carries subsecond elapsed fractions across callbacks. Time never moves backward. Accumulate exact **milli-units** internally. State exposes whole Operations and Cycles plus separate residues from 0 through 999. Prices always consume whole Cycles. For a constant interval, add rate in milli-units times credited seconds to the prior residue. Divide by 1,000 with floor and persist the remainder. Use arbitrary precision intermediates, check the persisted bound before commit and fail closed on overflow. Under rules 1 and 2 sum bonus points within a category and multiply the resulting rational factors across categories. Under rule 3 each entry is a factor of its own. Floor once to a milli-unit rate. Display abbreviations never enter prices, replays or comparisons.

At tick t first integrate the preceding half-open interval. Expire boosts, finish due jobs ordered by slot then start ID, evaluate milestones, run eligible automation in stable priority order, then process manual decisions in journal order. A due milestone is granted once by feature and threshold. Re-evaluate unlocks after each decision.

**Milestone boundaries.** A threshold crossing is a scheduled boundary like a job completion. Let M be the threshold, A the settled total including its residue and R the positive rate per second, all in milli-units. The crossing is ceil((M − A) / R) seconds ahead unless an earlier boundary changes the rate. Compute it again after every rate change. Record the unlock at that tick. A threshold already met on entry to the interval is due at the current tick. At a zero rate there is no crossing. Thresholds reached on the same tick apply in catalog order. A research unlock comes before a stage unlock. An unlock from a threshold uses the unlocked feature's stable ID as its source. It never uses the event, upload or evaluation that revealed it. Splitting an interval, resuming a chunk or returning later cannot change the tick or source.

Automatic research that lacks funds sleeps until the earliest whole funded tick or another rate change. A manual change to automation schedules its first check next tick. Search for the next boundary analytically. Skip constant spans in one step. Never run an automation loop without advancing time or decreasing a finite budget.

The away cap limits income, not passage of time. From rule 2 on the allowance is the catalog's base plus the time that the owned coolers add. A project or cooldown can finish after a cap. Already authorized automation can spend existing funds while capped. An absence opens at its first positive away interval. At that tick, copy the allowance in force into the state beside the seconds used. Those two values govern income until the absence ends. A split, chunk, wait or catalog migration preserves both. A new catalog's allowance, higher or lower, starts with the next absence. Remove the record when a positive active interval or a manual decision ends the absence. A manual decision is any journal event other than a wait marker. A migration is not one. Each timed effect has a unique source. Arriving at an already-settled tick cannot fire it again.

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

The stages keep the order and the factors of the Machines rules. Their thresholds are 10^3, 10^4, 6 × 10^6, 6 × 10^9, 8 × 10^15, 1.5 × 10^20, 8 × 10^26 and 1.2 × 10^37 Operations.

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

## Checking the pace

A balance simulator plays the published catalog through the engine with a scripted player who buys what adds the most production for its price. Under rule 3 this player also saves for the next milestone and for the parts that a closed design needs, when that is worth more. It counts the different parts, upgrades and designs bought on each day, and the longest time between two that were never bought before. A day is 24 hours from the start, the last one ends with the last stage, and the time from the last new purchase to the last stage counts as a wait. It confirms the high-level design's pace targets before a catalog is published. The regular player starts with 20 minutes and then opens the game seven times a day for three minutes, at 8:00, 10:00, 12:30, 15:00, 18:00, 20:00 and 22:00. The light player starts with 10 minutes and visits four times for one minute, the keen one with an hour and 11 visits of seven minutes. The targets apply to the regular player, and the others show the spread. Leaving out the research plan means that the player starts every project by hand during a visit. A plan with several projects is no faster than repeating one project and switching in time: it spares the player that attention. The [simulator](../../../engine/balance/simulator.ts) replaced an earlier estimate and agreed with it.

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

## Open Questions & Future Decisions

Rust is the selected engine. Its use in production still depends on the measurements that need an iPhone and a staging Worker, see [the engine decision](decisions/portable-engine.md). The numbers of machines.2 come from an estimate. The simulator has to confirm the pace and the 10% rule before the catalog is fixed, and they may change slightly for that. Eras after Machines require new data and approval before their mechanics become active.

## Relies on

- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-PUB-004) — Consumes approved prices, caps and effect definitions. Pinned by `engine/test/contract.test.ts › the engine is tested with the published foundation rules`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently, Time as input, and Every purchase improves the machine.
