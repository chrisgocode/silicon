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

Use canonical JSON per [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) for cross-target comparison and request fingerprints. No floats, duplicate keys, exponent notation or ambiguous integer conversions. Amounts are canonical unsigned base-10 strings of up to 256 digits, and of up to 1,024 from rule 8 on. All numeric JSON fields are integers within the interoperable range. IDs in the simulation use ASCII. A SHA-256 digest from a standard library covers the canonical payload excluding its digest. A digest identifies bytes and does not authorize a grant.

An engine instance keeps the catalog of its last quote. A screen asks up to 140 questions about one machine, and reading the catalog again took most of the time of each. It is only used for a call whose catalog has the same bytes and whose other parts are canonical. Every other call is read in full, so an answer never depends on an earlier one. Pinned by `engine/test/awakening.test.ts › an answer never depends on what was asked before`.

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

**Automatic research is a skill now.** The catalog names a skill that opens research plans, here Faster labs, the first of Intelligence. Until a player learns it, every level is started by hand and a plan is locked. The stage for plans with several projects stays Computer until [infinite.2](#research-plans-from-the-first-stage). Three rules keep a plan from vanishing without the player's doing:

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

## Networks rules

Catalog networks.1 uses rule 5 and state 5. It keeps everything in the Skills rules that this section does not change. It adds the fourth section, five stages, jobs, a Grand Challenge, Breakthroughs and a fifth branch, and it lets the number of a part grow without a practical limit. Every number below is catalog data from a trial with a changed copy of the engine. Phase 5 may tune prices, thresholds and strengths. The rules around them stay.

On the wire a job is called **task**, because `job` already names a running research project there. This section says job for what the player sees.

### Parts without a limit

The numbers of cores, memory, supplies and links are Amounts, exact decimal strings like Cycles. So are the levels of a purchase, the needs of a design, the milestones and the levels of a part in an effect. Levels of upgrades and projects stay integers. A regular machine owns 10^12 of each part when the era begins and a few times 10^24 at its end. The catalog limits a part at 10^60.

A purchase of 10^20 parts costs as much work as one of ten, because the price is a closed formula and the largest affordable number is found by doubling and then halving the range. A design or skill that grows with a part must name a highest value.

**Doublings come back.** machines.4 has its last milestone at 5 million. New ones stand at 10^12 and at every further power of ten up to 10^19. No earlier one moves.

### Links

| Part | From | Price of level n, before the price level | Effect of one |
|---|---|---|---|
| Link | Data Center | 30 × (n − 1)² | 30,000,000 Operations per second |

**A stage that opens a part raises its number to the number of cores**, as Adder does for supplies. The grant is an effect with the part as its target. The other three parts have designs, upgrades and skills from two eras behind them, which multiply what they make by about ten million. A link starts with none of that, so it needs a high rate of its own. Network then makes a quarter of production on arrival. In the trial every part leads at some time. By the end links make most of it, because two late designs, a skill and one of the Breakthroughs can favor them. Phase 5 looks at that again.

### Stages

| Stage | Threshold, step I | Step II | Step III | Step IV | Step V | Speed × | Prices × | Insights for each step |
|---|---|---|---|---|---|---|---|---|
| Data Center | 7.5 × 10^49 | 5.8 × 10^52 | 6 × 10^53 | 8.7 × 10^54 | 10^56 | 100 | 80 | 6 |
| Edge Network | 5.6 × 10^56 | 7.4 × 10^59 | 1.1 × 10^61 | 10^62 | 1.3 × 10^63 | 100 | 80 | 5 |
| Compute Grid | 6.3 × 10^63 | 2.2 × 10^67 | 4.5 × 10^68 | 3.5 × 10^69 | 5.7 × 10^70 | 100 | 80 | 4 |
| Quantum Computer | 3.6 × 10^71 | 1.1 × 10^76 | 1.4 × 10^78 | 6.1 × 10^80 | 1.3 × 10^82 | 100 | 80 | 2 |
| Neural Network | 5.3 × 10^83 | 5.4 × 10^88 | 3.2 × 10^90 | 4.3 × 10^95 | 2.2 × 10^97 | 250 | 200 | 1 |

The stages of machines.4 keep their factors, and those up to Workstation also their thresholds and steps. **Server and Supercomputer open sooner.** With their old goals Server took a regular player four days in which little new happened. Now it takes three and Supercomputer less than two.

| Shortened stage | Threshold, step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|
| Server | 4.3 × 10^29 | 4.4 × 10^39 | 10^42 | 1.5 × 10^43 | 10^44 |
| Supercomputer | 3.4 × 10^44 | 1.4 × 10^47 | 5.5 × 10^47 | 3.8 × 10^48 | 10^49 |

A stage can carry **awaySeconds**. Compute Grid has 14,400, so the allowance is the base, plus the coolers, plus those of every reached stage: twelve hours with all coolers. A machine that is away when it reaches Compute Grid keeps the allowance of that absence, as always.

Server and Supercomputer pay 5 Insights for each step instead of 4. A save that has passed them gets the difference with the move. The steps up to Supercomputer V then pay 68, enough for the whole of the first four branches, so nobody has to choose between finishing them and starting Networking. In the trial a player who put Networking first needed a third longer before. Now the order makes no difference. The first two stages of the era pay the most, so the Networking branch fills while links are new. Neural Network pays only one Insight for each step. The last era brings the next branch, and until the Awakening era more of them would have nothing to buy.

### Upgrades, designs and projects

Upgrades compound and grow by 13 tenths, up to 1,000 levels, like those of machines.4.

| Section | Upgrade | From | Base | Raises | Each level |
|---|---|---|---|---|---|
| Network | Fiber optics | Data Center | 1.7 × 10^35 | link | 200 |
| Compute | Virtualization | Data Center | 1.7 × 10^35 | operations | 150 |
| Network | Smart routing | Edge Network | 1.5 × 10^40 | link | 200 |
| Memory | Edge cache | Edge Network | 1.5 × 10^40 | cycles | 100 |
| Network | Smart grid | Compute Grid | 4.2 × 10^45 | production | 100 |
| Network | Faster decoding | Quantum Computer | 10^51 | production | 150 |
| Network | Learning rate | Neural Network | 2.3 × 10^59 | production | 200 |

**A design can have two effects**, as a skill can. With four sections a design for one part alone matters by only 5 to 9%. Most of those for parts therefore strengthen two sections at once.

| Design | From | Needs | Base | Raises | Bonus |
|---|---|---|---|---|---|
| Backbone | Data Center | 9.9 × 10^11 links | 1.8 × 10^35 | link | 35,000 |
| Blade servers | Data Center | 1.6 × 10^12 cores, 1.8 × 10^12 memory | 5.9 × 10^37 | core and memory | 30,000 each |
| Cold aisles | Data Center | 5.1 × 10^12 supplies | 10^39 | core and supply | 30,000 each |
| Cloud region | Data Center | 2.8 × 10^13 cores, 2.1 × 10^13 memory, 2.1 × 10^13 supplies, 2.1 × 10^13 links | 5.6 × 10^40 | production | 4,000 |
| Edge nodes | Edge Network | 4.7 × 10^13 links | 7.1 × 10^41 | memory and link | 30,000 each |
| Battery banks | Edge Network | 1.4 × 10^14 supplies | 9.6 × 10^42 | memory and supply | 30,000 each |
| Content delivery | Edge Network | 3.5 × 10^14 links, 7.6 × 10^14 memory | 1.6 × 10^44 | cycles | 10,000 |
| Equipment leasing | Edge Network | 10^15 cores, 1.3 × 10^15 supplies | 6.4 × 10^44 | partPrices | 5,500 |
| Accelerator cards | Compute Grid | 3.2 × 10^15 cores | 8.2 × 10^46 | core and supply | 40,000 each |
| Shared grid | Compute Grid | 1.5 × 10^16 links | 5.2 × 10^48 | production | 5,000 |
| Volunteer computing | Compute Grid | 5.1 × 10^16 cores, 3.6 × 10^16 links | 5.2 × 10^49 | away | 6,000 |
| Distributed storage | Compute Grid | 1.4 × 10^17 memory | 1.2 × 10^51 | cycles | 10,000 |
| Qubit array | Quantum Computer | 4.3 × 10^17 cores | 4.6 × 10^52 | core and memory | 60,000 each |
| Entangled links | Quantum Computer | 3.3 × 10^18 links | 10^56 | supply and link | 30,000 each |
| Cryostat | Quantum Computer | 2.4 × 10^19 supplies | 2.3 × 10^57 | overclock | 10,000 |
| Surface code | Quantum Computer | 1.2 × 10^20 cores, 1.3 × 10^20 memory | 1.2 × 10^60 | production | 12,000 |
| Deep layers | Neural Network | 6.5 × 10^20 cores | 6.8 × 10^62 | production | 16,000 |
| Synapses | Neural Network | 1.5 × 10^21 links | 2.9 × 10^63 | memory and link | 40,000 each |
| Self-wiring | Neural Network | 9.1 × 10^20 cores, 1.3 × 10^21 memory, 8.8 × 10^20 supplies, 2.5 × 10^21 links | 3.5 × 10^64 | production | 20,000 |
| Reward signals | Neural Network | 5.5 × 10^22 memory | 7.3 × 10^68 | cycles | 70,000 |

| Project | From | Level n costs, before the price level | Level n takes | Raises | Each level | Levels |
|---|---|---|---|---|---|---|
| Network theory | Data Center | 20,000,000 × n² | 3,600 × n seconds | cycles | 700 | 20 |
| Quantum algorithms | Quantum Computer | 20,000,000 × n² | 3,600 × n seconds | production | 700 | 20 |

Both stand before Distributed computing in the list, because that one never ends.

### Branches that split

Under rule 4 a branch is a row: every skill waits for the one before it. From rule 5 on a branch can split. Each place names the place that opens it, or none for the first. A skill needs a learned skill in the place that opens its own. A catalog that names nothing still means a row.

**All five branches of networks.1 have the same shape.** The first skill opens two paths. One is two skills long. The other has one skill and ends in the choice of two. The places keep their numbers and costs, so the order in which the scripted player learns stays valid.

| Branch | First | The plain path | The path to the choice |
|---|---|---|---|
| Architecture | Dense layout | Wide memory, Power planes | Better masks, then Twin machine or Perfect scaling |
| Efficiency | Long burst | Hot burst, Energy recovery | Night mode, then Deep sleep or Red line |
| Intelligence | Faster labs | Shared notes, Refinement | Second lab, then Quick studies or Thorough studies |
| Automation | Automatic orders | Automatic Overclock, Faster rhythm | Self-tuning, then Autopilot or Working together |
| Networking | More lanes | Second job, Good reputation | Automatic jobs, then Link bundles or Priority lanes |

Every skill was behind its new opener in the old row too. So no save holds a skill without the one that opens it, and entering rule 5 changes nothing that was learned. Some skills can now be learned sooner. Leaving out a skill for a measurement hands what it opens to the place before it.

In the trial no order became a trap. Up to Supercomputer V, going for the choice of one branch or of all first took between 7% less and 15% more time than one place after the other. In the Networks era the order of the branches and of the paths of Networking changes the length by at most 1%.

### The Networking branch

| Place, cost | Opened by | Skill | Raises | Bonus |
|---|---|---|---|---|
| 1, 11 | the branch | More lanes | link, production | 20,000 and 3,000 |
| 2, 14 | 1 | Second job | taskSlots, cycles | 1 and 3,000 |
| 3, 18 | 2 | Good reputation | taskPay | 10,000 |
| 4, 22 | 1 | Automatic jobs | autoTasks, away | 1 and 3,000 |
| 5, 26 | 4 | Link bundles | link, production | 30,000 and 5,000 |
| 5, 26 | 4 | Priority lanes | taskWork, production | 10,000 and 7,000 |

Link bundles also raises production, because links are still weak when the branch opens. Without that, going straight for it cost 39% more time.

A branch can name the step that opens it, here `dataCenter.2`. Until then none of its skills can be learned. The branch costs 91 and the tree 155. The steps up to Neural Network V pay 158, so a player who never does a job can still learn every skill. The nine kinds of jobs pay 9 more. The 12 that are left wait for the next era.

The vocabulary grows by link and by four words for skills. A Breakthrough may use taskPay and taskWork as well.

| Raises | Bonus | Effect |
|---|---|---|
| taskSlots | number | Adds jobs that run at once |
| taskPay | points | Multiplies the pay of every job that finishes, in Cycles and in lab time |
| taskWork | points | Multiplies how much every second counts for jobs |
| autoTasks | 1 | The machine starts the next job by itself while the player is away |

A skill with two effects can be learned as soon as one of them has something to act on. taskPay, taskWork and autoTasks have something to act on from Edge Network on, so Good reputation waits for that stage.

### Skills that become stronger

Three of the older choices were uneven: with the same strengths as before, one side ended the era up to three days sooner. networks.1 raises the weak sides. Power planes rises too, because Server and Supercomputer open earlier here and it would otherwise delay the end by just under 10%.

| Skill | Raises | Before | networks.1 |
|---|---|---|---|
| Twin machine | production | 10,000 | 25,000 |
| Power planes | supply | 27,500 | 30,000 |
| Autopilot | production | 5,000 | 12,000 |
| Quick studies | researchTime | 5,000 | 7,500 |

No skill becomes weaker. A player who learned one of the four gets the new strength when the save moves to networks.1. With these numbers, taking the other side of any one choice, or of all of them, changes the length of the era by at most 7%.

### Jobs

Jobs open with Edge Network. There are nine kinds, three for each length.

| Length | Work, seconds | Pay in Cycles | Pay in lab time | Kinds that pay Cycles | Kind that pays lab time |
|---|---|---|---|---|---|
| Short | 3,600 | 15% | 80% | Weather, Traffic | Web search |
| Medium | 10,800 | 13.5% | 80% | Crash test, Speech | Proteins |
| Long | 28,800 | 12% | 80% | Primes, Galaxies | Medicine |

**A job is measured in normal production.** Normal production is the Operations rate without Overclock and without the away factors. A job started now has a size of its seconds × the normal production of this moment. Each paid second adds the normal production of that second to it, twice while Overclock runs, and multiplied by taskWork. A paid second always adds at least the size divided by the seconds, rounded up. So a job never takes longer than its length while the machine runs, also after a swap of skills that weakens the machine, and a stronger machine or Overclock finishes it sooner. All Operations go to the player as well.

Counting every Operation would not work. At the end of the era a machine makes a hundred times as much while away, and up to 28 times as much under Overclock. In the first trial an eight-hour job was done after a few minutes, and nobody could have chosen a length by when they come back.

**The pay is what the machine earns alone.** Take the Cycle rate during paid time away without Overclock. If a skill starts Overclock by itself, add what this brings on average: the rate × (the Overclock factor for Cycles − 1) × the share of an interval that one Overclock lasts, at most all of it. Multiply by the seconds and the share in the table. Lab time is the seconds × its share. Size and pay are fixed when the job starts, and taskPay is applied when it finishes. Overclock finishes jobs early, so a player who always has one running earns about a quarter more Cycles than the machine makes by itself. The first design paid three times as much, and without jobs the era took three times as long.

**Three offers, one for each length.** Each is the kind of that length that was done least often and is not running. On equal numbers catalog order decides: Weather, Traffic, Web search, Proteins, Crash test, Speech, Primes, Galaxies, Medicine. The offers follow from the count of finished jobs, so the state does not store them, nothing about them is random, and two devices show the same three. Starting a job is a decision that names its kind. It is locked before Edge Network and for a kind that is not on offer, and rejected as slotBusy without a free slot. It costs nothing. There is no way to cancel one, and no need: another job never pays more for waiting. Shrinking a running job after a swap of skills was rejected: a player could drop the strong skills, learn them again and finish an eight-hour job in minutes. The smallest amount for a second keeps the promise without that. The work of one second is rounded down once to a whole thousandth, so that a history gives the same result however it is divided.

A finished job leaves the list, pays at that tick and raises the count of its kind. **The first time that a kind is done it pays 1 Insight.** If several finish on one tick, the order in which they started decides.

**Lab time** shortens the running project that ends first by up to all but its last second, then the next one. What is left over is kept in the state and used as soon as a project runs. So lab time is never lost, and a project still finishes at a boundary of its own. A project that starts on a tick uses it from the next tick on.

**Reaching a stage** multiplies the size and the work done of every running job by the price factor, and the pay of each that pays Cycles, as it does with the Cycle balance. Lab time stays as it is, because research takes no less time after a stage. The next second then counts at the new speed. A goal that moves multiplies the same values by its factor. In both cases a running job loses nothing.

**Automatic jobs** are on or off, and on at first. While the skill is learned, a free slot during paid time away takes one of the three offers at the end of the next paid second, the one whose kind was done least often, one start for each tick and only while paid time is left. A setting for the length was dropped: in the trial short, medium and long ended the era within 2% of each other, so it would have been a question without an answer. The start has the source `auto.task` with the tick, joined by a period. Even with every skill and constant Overclock the shortest job takes about seven minutes, so an absence holds a limited number of starts. If the skill is dropped by a rebuild, running jobs go on and the setting is kept.

### The Grand Challenge

The First Thought starts by itself with Quantum Computer. Its goal is 2 × 10^79 of normal production, counted as for a job with Overclock twice, but without taskWork. Every job that finishes meanwhile adds 0.5% of the goal. It counts only in paid time and never loses anything. The state copies the goal at the start, so a later catalog cannot move it away. Only the factor of a moving goal multiplies both the goal and the work done.

Challenges run one at a time in catalog order. If a later one opens while the one before still runs, it starts on the tick after that one is done. For a regular player The First Thought takes just under two days and ends about half a day before Neural Network.

### Breakthroughs

Every finished Challenge opens one choice. It offers all Breakthroughs of finished Challenges that are not chosen yet. The choice waits as long as the player likes, costs nothing and cannot be undone. The number of open choices is the number of finished Challenges less the number of chosen Breakthroughs, so nothing else has to be stored.

| Breakthrough | Raises | Bonus |
|---|---|---|
| Photonic links | link | 60,000 |
| Stacked circuits | doublings | 560 |
| Error-free qubits | taskPay, taskWork | 15,000 and 10,000 |

A Breakthrough acts at once, like a skill. Its bonuses are banked and only rise with a later catalog. The next Challenge brings a new one beside the two that are left.

### The order on one tick

Boosts end, projects finish, jobs finish and the Challenge counts, stages, steps, lab time, automatic jobs, plan, automatic Overclock, orders. A job that finishes on the tick of a stage is therefore paid before the stage multiplies the balance, and it is multiplied with it.

A purchase and a grant say how many the machine owns afterwards, and an order how many it bought, as Amounts. Job, Challenge and choice add these effects: taskStarted, taskFinished with the Cycles or seconds paid, insights with the kind for a first time, challengeStarted, challengeFinished and breakthroughChosen. A quote for a job returns its size, its pay with every bonus in force, the seconds it takes at the present work rate without Overclock, at most its length, and its Insights. While no slot is free it returns the same values together with slotBusy, so the player can compare the offers before one ends. Every other quote also returns how many jobs can run at once and the factors of taskPay and taskWork, before and after. A skill or Breakthrough that only helps jobs shows its gain there. The describe operation names the new state format and rule.

### What state 5 keeps

State 5 holds the fields of state 4 with two changes: the parts are Amounts and include links, and each owned design keeps a list of bonuses. It adds:

- running jobs, each with its kind, start ID, seconds, and in thousandths its size, work done and pay
- the number of finished jobs of each kind
- lab time that is left over
- whether jobs start by themselves
- the running Challenge with its goal and the work done, and the finished ones
- the chosen Breakthroughs with their bonuses

### Entering rule 5

A version 4 state enters at zero elapsed time:

1. Copy everything, learned skills included. Numbers of parts become Amounts and the bonus of a design becomes a list of one. There are no links, jobs, Challenge or Breakthroughs. Automatic jobs are on.
2. **Keep the plan**, because every project in it has the same price and levels in networks.1. The new projects do not join by themselves.
3. Compare goals as always. No goal of machines.4 rises, so the factor is 1. The goals of Server and Supercomputer are lower now, and a machine that has already passed one gets it at once. A machine that had reached Supercomputer now heads for Data Center.
4. Unlock every stage whose threshold is met, in catalog order with all its factors, and pay the steps. The grant of links happens with Data Center, whether the stage is reached now or later.
5. New milestones count from now on. They only multiply.

A version 1, 2 or 3 state first enters rule 4 as described above, with the thresholds of networks.1, and then rule 5, in the same evaluation. The bonuses of learned skills rise to those of networks.1 where these are higher, in the first case and in this one. No state returns to an earlier rule version.

**A machine that has waited at Supercomputer keeps its lead.** It passes what it has earned at the first moment and gets the grants, multipliers and Insights of all of it. The stages lie far enough apart that a long wait does not use up the era.

| Waited until day | Operations | Enters at | Rest of the era |
|---|---|---|---|
| 14 | 10^52 | Data Center I | 9.7 days |
| 30 | 10^53 | Data Center II | 8 days |
| 60 | 10^54 | Data Center III | 6.9 days |
| 120 | 10^55 | Data Center IV | 4.9 days |

### Worked example of a job

A machine makes 1,000 Operations and 800 Cycles a second in normal production. While away it earns ten times that, and Overclock multiplies Cycles by 5. A skill starts Overclock every hour for half an hour.

- A medium job started now has a size of 10,800 × 1,000 = 10,800,000 Operations.
- Alone the machine earns 8,000 Cycles a second, plus 8,000 × 4 × ½ = 16,000 on average from Overclock. The job pays 24,000 × 10,800 × 13.5% = 34,992,000 Cycles.
- Every hour alone counts 1,800 × 1,000 + 1,800 × 2,000 = 5,400,000. The job is done after two hours. In that time the machine itself has earned 172,800,000.
- If the machine reaches a stage after one hour, size, work done and pay grow 80 times. 432,000,000 of 864,000,000 are left, and the machine now makes 100,000 a second. In normal production that takes 4,320 seconds, before it was 5,400.

## Fixed prices

Catalog networks.2 uses rule 6 and state 6. It keeps everything in the Networks rules that this section does not change.

**A price rises only when you buy.** Under rules 2 to 5 a stage multiplied production by 100 and every price, the balance, a plan's ceiling and running jobs by 80. What was left was 1.25 times, about an hour of normal play, and the first visits after a stage brought fewer purchases than a usual one. No comparable game ties its prices to a stage.

### What a stage does

Reaching a stage multiplies speed by the stage's factor. It changes no price, no balance, no ceiling and no job. Everything else stays: the unlock, the grant of a part that opens, the Insights and the time away of a stage.

**Every stage from Register on gives 10 times.** With 3 times several items matter by only 3%. With 100 times upgrades run into their limit of 1,000 levels.

The fields stay as they are, so that a catalog and a save keep one shape. The price factor of every stage is 1 and the price level of a state is always 1. A catalog or state with another number is refused.

**Things that open later have prices for their time.** They are in the catalog from the start and never change.

### Goals

| Stage | Speed × | Step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|---|
| Logic Gate | 1 | 1,000 |  |  |  |  |
| Register | 10 | 10,000 |  |  |  |  |
| Adder | 10 | 8,500,000 | 6.6 × 10^7 | 5 × 10^8 |  |  |
| Processor | 10 | 4 × 10^9 | 4 × 10^11 | 2.4 × 10^13 |  |  |
| Computer | 10 | 1.4 × 10^18 | 1.4 × 10^21 | 2.9 × 10^21 |  |  |
| Workstation | 10 | 1.9 × 10^23 | 9.1 × 10^26 | 1.4 × 10^29 |  |  |
| Server | 10 | 2.5 × 10^30 | 2.5 × 10^38 | 4.3 × 10^41 | 5 × 10^44 | 7 × 10^45 |
| Supercomputer | 10 | 1.8 × 10^47 | 7.5 × 10^50 | 3.4 × 10^53 | 1.4 × 10^54 | 3.5 × 10^55 |
| Data Center | 10 | 3.7 × 10^56 | 7.8 × 10^58 | 1.4 × 10^62 | 7.1 × 10^63 | 5.6 × 10^64 |
| Edge Network | 10 | 10^65 | 10^68 | 1.7 × 10^69 | 1.1 × 10^70 | 5.1 × 10^70 |
| Compute Grid | 10 | 8 × 10^70 | 2.9 × 10^74 | 5.2 × 10^75 | 5.9 × 10^76 | 2.6 × 10^77 |
| Quantum Computer | 10 | 6.6 × 10^77 | 6.6 × 10^84 | 3 × 10^86 | 10^88 | 2.2 × 10^89 |
| Neural Network | 10 | 1.4 × 10^90 | 2.7 × 10^95 | 5 × 10^98 | 6.5 × 10^102 | 3.4 × 10^104 |

The First Thought needs 1.4 × 10^86 Operations. Insights, jobs and the seconds away are those of networks.1.

### Prices

Growth, limits and what each entry raises are those of networks.1. So are the prices of parts. Only Load balancing ends at 960 levels in place of 1,000, so that its numbers stay exact. Nobody comes near that in the eras there are. One link makes 3 × 10^11 Operations per second, so that Network again makes a quarter of production on arrival.

| Upgrade | From | First level | Each level |
|---|---|---|---|
| Clock speed | Register | 12,000 | 200 |
| Branch prediction | Processor | 3 × 10^7 | 100 |
| Vector units | Workstation | 9.8 × 10^10 | 100 |
| Load balancing | Server | 1.5 × 10^13 | 240 |
| Bandwidth | Register | 9,600 | 200 |
| Prefetching | Processor | 2.5 × 10^7 | 100 |
| Cache | Computer | 1.2 × 10^9 | 100 |
| Error correction | Server | 1.5 × 10^13 | 230 |
| Voltage regulators | Adder | 510,000 | 200 |
| Coolers | Processor | 10^7 | 900 |
| Capacitors | Processor | 1.5 × 10^7 | 15 |
| Voltage | Computer | 1.6 × 10^9 | 200 |
| Standby power | Workstation | 9.8 × 10^10 | 200 |
| Hot-swap power | Server | 1.5 × 10^13 | 230 |
| Fiber optics | Data Center | 1.4 × 10^54 | 200 |
| Virtualization | Data Center | 1.4 × 10^54 | 150 |
| Smart routing | Edge Network | 1.2 × 10^62 | 200 |
| Edge cache | Edge Network | 1.2 × 10^62 | 100 |
| Smart grid | Compute Grid | 10^68 | 100 |
| Faster decoding | Quantum Computer | 5.3 × 10^74 | 150 |
| Learning rate | Neural Network | 1.8 × 10^86 | 200 |

| Design | From | Needs | Price | Bonus |
|---|---|---|---|---|
| Copper wiring | The start | 2 cores | 240 | 20,000 |
| Refresh circuit | The start | 3 memory | 1,100 | 20,000 |
| Shared bus | Register | 25 memory | 180,000 | 100 for every memory bank, at most 25,000 |
| Trench capacitor | Register | 29 cores | 550,000 | 10,000 |
| Carry lookahead | Adder | 54 cores | 1.3 × 10^7 | 25,000 |
| Common ground | Adder | 53 supplies | 2.2 × 10^10 | 50 for every supply, at most 25,000 |
| Batch production | Processor | 4,300 memory | 3.6 × 10^14 | 6,000 |
| Heat sink | Processor | 2,000 supplies | 6 × 10^15 | 6,000 |
| Scheduler | Processor | 5,000 cores | 5 × 10^16 | 3,500 |
| Dual rail | Processor | 7,000 supplies | 1.2 × 10^17 | 30,000 |
| Sleep mode | Computer | 110,000 supplies | 1.4 × 10^21 | 4,000 |
| Paging | Computer | 1.9 × 10^7 memory | 3.5 × 10^22 | 25,000 |
| Dual socket | Workstation | 10^8 cores | 1.8 × 10^25 | 15,000 |
| Refined process | Workstation | 5.8 × 10^8 memory | 1.8 × 10^26 | 1,000 |
| Shared knowledge | Workstation | 1.1 × 10^9 memory | 7.2 × 10^26 | 100 for every finished research |
| Power grid | Workstation | 1.3 × 10^9 cores | 3 × 10^27 | 150 for every 10,000 cores, at most 30,000 |
| Rack power | Server | 2.3 × 10^10 supplies | 5.2 × 10^31 | 40,000 |
| Bulk contract | Server | 1.5 × 10^11 memory | 2.2 × 10^34 | 6,000 |
| Night shift | Server | 2.1 × 10^12 supplies | 3.8 × 10^36 | 5,000 |
| Memory pool | Server | 5.7 × 10^12 memory | 2.6 × 10^38 | 58,000 |
| Cluster | Server | 5.9 × 10^13 cores | 3.6 × 10^41 | 85,000 |
| Mesh | Server | 3.5 × 10^14 cores, 3.8 × 10^14 supplies, 4.1 × 10^14 memory | 3.8 × 10^42 | 10,000 |
| Fabric | Supercomputer | 5.1 × 10^15 cores, 5.8 × 10^15 memory, 5.5 × 10^15 supplies | 4.3 × 10^46 | 20,000 |
| Backbone | Data Center | 4.1 × 10^18 links | 2.9 × 10^55 | 35,000 |
| Blade servers | Data Center | 1.5 × 10^19 cores, 1.7 × 10^19 memory | 7.1 × 10^58 | 40,000 and 40,000 |
| Cold aisles | Data Center | 1.5 × 10^20 supplies | 2.5 × 10^60 | 40,000 and 40,000 |
| Cloud region | Data Center | 7.2 × 10^20 cores, 5 × 10^20 memory, 4.9 × 10^20 supplies, 5.3 × 10^20 links | 4.5 × 10^61 | 4,000 |
| Edge nodes | Edge Network | 2.2 × 10^21 links | 1.2 × 10^64 | 30,000 and 30,000 |
| Battery banks | Edge Network | 5.9 × 10^21 supplies | 2.6 × 10^65 | 40,000 and 40,000 |
| Content delivery | Edge Network | 2 × 10^22 links, 2 × 10^22 memory | 2.1 × 10^66 | 10,000 |
| Equipment leasing | Edge Network | 4.3 × 10^22 cores, 4.5 × 10^22 supplies | 3.5 × 10^67 | 5,700 |
| Accelerator cards | Compute Grid | 1.8 × 10^23 cores | 6.4 × 10^69 | 50,000 and 50,000 |
| Shared grid | Compute Grid | 1.6 × 10^24 links | 1.6 × 10^72 | 5,000 |
| Volunteer computing | Compute Grid | 10^25 cores, 6.3 × 10^24 links | 3.2 × 10^73 | 6,000 |
| Distributed storage | Compute Grid | 2 × 10^25 memory | 2.6 × 10^74 | 10,000 |
| Qubit array | Quantum Computer | 4.3 × 10^25 cores | 5.5 × 10^76 | 60,000 and 60,000 |
| Entangled links | Quantum Computer | 1.9 × 10^27 links | 2.1 × 10^81 | 36,000 and 36,000 |
| Cryostat | Quantum Computer | 1.2 × 10^28 supplies | 1.8 × 10^83 | 10,000 |
| Surface code | Quantum Computer | 4.8 × 10^28 cores, 4.3 × 10^28 memory | 2.8 × 10^84 | 12,000 |
| Deep layers | Neural Network | 2.8 × 10^29 cores | 10^88 | 18,000 |
| Synapses | Neural Network | 3.2 × 10^30 links | 6.9 × 10^90 | 40,000 and 40,000 |
| Self-wiring | Neural Network | 1.8 × 10^31 cores, 2.6 × 10^31 memory, 1.9 × 10^31 supplies, 4.6 × 10^31 links | 6.5 × 10^93 | 26,000 |
| Reward signals | Neural Network | 5.3 × 10^32 memory | 2.1 × 10^97 | 80,000 |

Designs stand in the order of their prices, because the app shows the next three that are closed. Fabric opens with Supercomputer, which had nothing new to buy. Scheduler opens with Processor. Heat sink, Scheduler and Dual rail are priced for the first hour of someone who stays: they come after about 15, 25 and 40 minutes.

| Project | From | First level |
|---|---|---|
| Parallelism | Logic Gate | 200 |
| Lithography | Processor | 4,000,000 |
| Low-power design | Computer | 8.1 × 10^7 |
| Pipelining | Workstation | 1.6 × 10^10 |
| Cooling theory | Workstation | 9.8 × 10^9 |
| Network theory | Data Center | 2.8 × 10^53 |
| Quantum algorithms | Quantum Computer | 10^74 |
| Distributed computing | Server | 5.2 × 10^12 |

| Skill or Breakthrough | networks.1 | networks.2 |
|---|---|---|
| Wide memory | 22,500 | 33,000 |
| Power planes | 30,000 | 40,000 |
| Twin machine | 25,000 | 33,000 |
| Good reputation | 10,000 | 11,000 |
| Photonic links | 60,000 | 75,000 |
| Stacked circuits | 560 | 600 |
| Error-free qubits | 15,000 and 10,000 | 16,000 and 10,000 |

Nothing became weaker.

### Goals under fixed prices

When a later catalog of rule 6 raises the goal that a machine is heading for, Operations are multiplied by the new goal over the old one, rounded up. The share of the way stays. Nothing else changes, because larger production and larger prices would tie prices to the stage again. The release tests make sure that no moment of a game gets slower.

### Entering rule 6

A state of version 5 enters at zero elapsed time:

1. **Speed becomes that of a new machine at this stage:** the product of the factors of every stage reached, or the old speed over the old price level, if that is more. The price level becomes 1.
2. **Parts make up for the difference.** Every number of parts is multiplied by the old speed over the new one, rounded up, and by 20. Production, while present and away, is never lower than before. The factor of 20 came from trials: without it some steps would come up to eight hours later than without the move.
3. **The next step is reached at once.** Operations become its goal, if they are lower. After the last step they grow with the goal of the last stage.
4. Cycles are at least as many as the Operations. That is about what a new machine has earned by then.
5. A plan stays set. Its ceiling is at least the balance.
6. Running projects, Overclock, jobs and the Challenge go on as they are. A job is done sooner, because the machine is stronger.
7. Raise banked bonuses, unlock stages and pay steps as always. One effect of kind fixedPrices comes before all others.

A state of version 1 to 4 first takes the shape of version 5 as described above, without moving with its goal, and then follows the same steps in the same evaluation. No state returns to an earlier rule version.

### Worked example of the move

A machine at Processor has speed 1,000 and price level 640 before Processor and 100,000 and 51,200 after it. It owns 200 cores and 150 memory banks and has 10^10 Operations, one step reached at Processor.

- The factors of Register, Adder and Processor are 10 each, so speed becomes 1,000.
- Parts grow 100,000 ÷ 1,000 × 20 = 2,000 times: 400,000 cores and 300,000 memory banks.
- The next step is Processor II. The machine has 4 × 10^11 Operations and at least as many Cycles.
- A level of Clock speed costs 12,000 at first and 1,500 × 51,200 = 76,800,000 before the move.

## Awakening rules

Catalog awakening.1 uses rule 7 and state 7. It keeps everything in the Networks rules and in Fixed prices that this section does not change. No price, goal, strength or limit of networks.2 changes.

### Companions

A catalog of rule 7 lists the companions in the order in which they arrive. Each has an ID, a name, the step that brings it and its effects.

| Companion | Arrives with | Raises | Grows with |
|---|---|---|---|
| Dynamo | Artificial Intelligence I | production | |
| Frost | Artificial Intelligence III | production | coolers |
| Pulse | General Intelligence I | overclockLabs | |
| Hunch | General Intelligence III | cycles | running |
| Chorus | Superintelligence I | ownTask | |
| Quirk | Superintelligence III | production | newDesigns |
| Atlas | Autonomous Factory I | refunds | |
| Echo | Autonomous Factory III | taskPay | |
| Void | Planetary Network III | production | newSteps |

**A companion arrives when its step is recorded.** It gets as many lessons as the others have on average, rounded down. Several that arrive on one tick get the same number. From then on each of its effects is a factor of its own, like that of a design. Nothing takes a companion away.

The vocabulary grows by four words for what is raised and four for what something grows with. Only companions, pairs and Breakthroughs of rule 7 may use them.

| Raises | Effect |
|---|---|
| overclockLabs | Every second that a new Overclock adds gives this share of a second as lab time |
| ownTask | The machine does the job of this companion, which pays more by these points |
| refunds | A bought upgrade gives Cycles back |
| companions | Multiplies the points of every companion |

| Grows with | Counts |
|---|---|
| coolers | The levels of all upgrades that raise awaySeconds, and one more |
| running | The projects that run, and one more |
| newDesigns | The owned designs that open with the first stage that brings a companion or later, and one more |
| newSteps | The steps reached from that stage on |

One more is always counted, so a companion helps from its first second, also a player who owns no cooler.

**Pulse gives lab time when Overclock starts.** Speeding up every project for as long as Overclock lasts would need a stop on every second. Instead the start counts the seconds by which the end of Overclock moves. A second Overclock started while one runs only adds what is new. Lab time then works as [for jobs](#jobs): it shortens the project that ends first, and what is left over is kept. An Overclock that a purchase or skill makes longer gives none.

**Hunch raises the Cycle rate while projects run.** The rate only counts in paid time, so a month away brings nothing extra although projects go on.

**Atlas gives back a part of what an upgrade costs.** With p points and a price of c Cycles that is c less c × 10,000 ÷ (10,000 + p), rounded down. The price stays as it is, and the player needs the whole of it. So two devices never disagree on a price, and no number of points makes an upgrade free. Orders get the same.

### Lessons and levels

A finished job gives lessons to one companion: 2 for a short job, 5 for a medium one, 10 for a long one. A short job gives more for each hour, because a machine under constant Overclock would otherwise always learn most from long ones.

A companion with level L needs L × `every` more lessons for the next one. So level L is reached at every × L × (L − 1) ÷ 2 lessons. The points of its effects are those of the catalog, more by `levelBps` for each level above the first, rounded down, then multiplied by every bonus that raises companions, rounded down. Only the number of lessons is kept in the state. The release service makes sure that a later catalog makes no companion weaker.

### Whom a job trains

**Every offer has the face of one companion.** Number the kinds of jobs and the companions that are there from 0 in catalog order. The face of an offer is the one whose number is the kind's number plus the number of times that kind was done, modulo the number of companions. If a shorter offer has that face already, the next one follows, as long as there is one that is free. So the face of an offer changes only when a job of that kind is done, not while the player looks at it, and within twelve jobs every companion has its turn.

The decision to start a job names the companion. A decision without one, as an older app wrote it, trains the face. The engine accepts any companion that is there: two devices can show other faces after a sync, and a job that the player started must not get lost for that.

**A new kind of job may wait for its stage.** With `from` a kind names the stage from which it is on offer. Before that it is as if the catalog did not have it, so the jobs of the earlier eras stay as they were. Only a catalog of rule 7 may use it.

### The next job

By this era a free slot is rare, because jobs start by themselves. A new decision, **nextTask**, names a kind on offer and a companion, and works while every slot is busy. The machine keeps one such choice. A later one replaces it. While it waits its kind is no longer on offer for automatic jobs. As soon as a slot is free, the chosen job starts at the end of the next paid second, before any automatic one, also while the app is open.

**Automatic jobs stay with the companion that the player chose last.** Among the offers they take the one with its face. If there is none, or the player never chose, they take the kind done least often, as before.

### The job of a companion

Chorus has a kind of job of its own, Harmony, with the length and pay of a medium job. It is never on offer and uses no slot. Whenever it does not run, it starts at the end of the next paid second, also while the app is open. It trains the companion with the fewest lessons, the first in catalog order on equal numbers. Its pay grows by the points of ownTask, on top of everything else that raises the pay of jobs. It counts for the Challenge like any other job.

A kind that is on offer would have been simpler to explain. But it would take an offer away while the player looks at it, and three short jobs at once would leave none.

### Pairs

| Pair | Result | Raises |
|---|---|---|
| Pulse and Frost | Overclock is stronger | overclock |
| | Coolers count double | production, with coolers |
| Hunch and Quirk | Research is faster | researchTime |
| | New designs add more | production, with newDesigns |
| Dynamo and Atlas | Parts cost less | partPrices |
| | Everything runs faster | production |
| Echo and Chorus | Jobs are faster | taskWork |
| | Jobs pay more | taskPay |

When both companions are there, the decision **choosePair** takes one of the two results. It costs Insights, which the state holds like those of a skill. The bonuses are banked like those of a skill. Every new stage allows one free exchange of one result for the other of the same pair. It costs nothing, keeps what was paid and uses up the exchange. Rebuilding the skill tree neither returns nor uses the Insights of pairs, so what can be spent there is what was earned less what the pairs hold.

Each step of the era pays 1 Insight and a result costs 6. A player who has bought the whole tree and never did a job enters the era with 3. General Intelligence I, the first complete pair, is the sixth step.

### Stages, upgrades, designs and projects

<!-- awakening-tables -->
| Stage | Speed × | Step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|---|
| Artificial Intelligence | 10 | 3.6 × 10^105 | 8.6 × 10^108 | 2.8 × 10^112 | 8 × 10^114 | 4 × 10^116 |
| General Intelligence | 10 | 5.1 × 10^117 | 10^122 | 4.5 × 10^124 | 7.9 × 10^126 | 2 × 10^128 |
| Superintelligence | 10 | 1.1 × 10^129 | 2.1 × 10^131 | 1.4 × 10^133 | 1.3 × 10^134 | 1.2 × 10^135 |
| Autonomous Factory | 10 | 3.3 × 10^135 | 1.1 × 10^138 | 2.8 × 10^140 | 1.1 × 10^142 | 3.3 × 10^143 |
| Planetary Network | 10 | 5.4 × 10^144 | 1.1 × 10^148 | 8.4 × 10^150 | 4.6 × 10^152 | 4.1 × 10^154 |
| Planetary Computer | 10 | 1.1 × 10^156 | 2 × 10^160 | 6.5 × 10^163 | 7 × 10^166 | 4 × 10^168 |

Every step pays 1 Insight. The First Choice needs 1.2 × 10^145 Operations, and each job that finishes counts 0.5% of that.

| Upgrade | From | Raises | First level | Each level | Limit |
|---|---|---|---|---|---|
| Artificial neurons | Artificial Intelligence | core | 2.6 × 10^103 | 210 | 650 |
| Deep learning | General Intelligence | operations | 4.4 × 10^115 | 100 | 850 |
| Context window | General Intelligence | memory | 4.4 × 10^115 | 320 | 650 |
| Fusion power | Superintelligence | supply | 7.6 × 10^125 | 335 | 650 |
| Robot workers | Autonomous Factory | cycles | 9.4 × 10^131 | 100 | 1,000 |
| Laser links | Planetary Network | operations | 3.8 × 10^141 | 260 | 850 |
| Planetary clock | Planetary Computer | production | 5.4 × 10^151 | 150 | 1,000 |

Prices rise by 30% for each level and bonuses compound, as for the upgrades before them. The limits keep the stored points exact. **Ten older upgrades reach their last level between 10^118 and 10^127 Cycles.** So Compute, Memory and Power each get a new one just before or after that. Network keeps growing with Fiber optics and Smart routing.

| Design | From | Needs | Price | Raises |
|---|---|---|---|---|
| Attention | Artificial Intelligence | 4.3 × 10^36 supplies | 1.7 × 10^109 | core 9,000, supply 81,000 |
| Embeddings | Artificial Intelligence | 1.1 × 10^38 cores | 3.5 × 10^112 | production 5,400 |
| Chain of thought | Artificial Intelligence | 3 × 10^38 links | 1.7 × 10^114 | cycles 7,500 |
| World model | General Intelligence | 7.5 × 10^39 memory | 7.1 × 10^118 | memory 36,000, link 9,000 |
| Common sense | General Intelligence | 6.3 × 10^41 cores, 6.6 × 10^41 memory | 5.8 × 10^123 | production 6,000 |
| Curiosity | General Intelligence | 2 × 10^42 links | 1.5 × 10^125 | production 6,000 |
| Self-repair | Superintelligence | 1.1 × 10^43 supplies | 9 × 10^128 | supply 280,000 |
| Self-improvement | Superintelligence | 1.5 × 10^44 cores | 8.1 × 10^130 | production 7,000 |
| Robot arms | Autonomous Factory | 7.9 × 10^44 cores, 1.1 × 10^45 supplies | 6.3 × 10^133 | partPrices 6,500 |
| Assembly line | Autonomous Factory | 9.2 × 10^46 memory | 6.2 × 10^137 | production 7,500 |
| Solar farms | Autonomous Factory | 3.4 × 10^47 supplies | 2.6 × 10^139 | cycles 7,000, supply 50,000 |
| Satellites | Planetary Network | 4.4 × 10^48 links | 2.4 × 10^144 | link 54,000 |
| Ocean cables | Planetary Network | 5.6 × 10^50 links, 3 × 10^50 memory | 9.9 × 10^148 | link 50,000 |
| Mantle power | Planetary Computer | 5.6 × 10^51 supplies, 5 × 10^51 cores | 4 × 10^153 | production 18,000 |
| One machine | Planetary Computer | 5.5 × 10^53 cores, 6.1 × 10^53 memory, 6.1 × 10^53 supplies, 1.4 × 10^54 links | 1.5 × 10^159 | production 28,000 |

**Each section leads for a while.** Compute leads in Artificial Intelligence, Memory in General Intelligence, Power from Superintelligence to Autonomous Factory and Network after it. The section that a design improves is chosen for that. Without it one section would make everything and the upgrades of the others would be worth nothing.

| Project | From | Raises | Each level | First level | Seconds | Levels |
|---|---|---|---|---|---|---|
| Learning theory | Artificial Intelligence | production | 340 | 5.3 × 10^102 | 3,600 | 20 |
| Theory of mind | Superintelligence | cycles | 400 | 1.5 × 10^125 | 3,600 | 20 |
| Robotics | Autonomous Factory | production | 400 | 1.8 × 10^131 | 3,600 | 20 |
| Planet engineering | Planetary Network | production | 500 | 7.7 × 10^140 | 3,600 | 20 |

Distributed computing stays the last project of the list, because it never ends.

| Companion | Raises, at level 1 |
|---|---|
| Dynamo | production 700 |
| Frost | production 25 for every cooler |
| Pulse | overclockLabs 4,200 |
| Hunch | cycles 260 for every running project |
| Chorus | ownTask 700 |
| Quirk | production 50 for every new design |
| Atlas | refunds 1,900 |
| Echo | taskPay 800 |
| Void | production 170 for every new step |

`every` is 20 lessons and `levelBps` is 1,000. A companion ends the era near level 9.

| Pair | Result | Raises |
|---|---|---|
| Pulse and Frost | Hotter Overclock | overclock 3,800 |
|  | Cold rooms | production 115 for every cooler |
| Hunch and Quirk | Good guesses | researchTime 7,500 |
|  | Wild ideas | production 330 for every new design |
| Dynamo and Atlas | Mass production | partPrices 6,700 |
|  | Full speed | production 5,600 |
| Echo and Chorus | In step | taskWork 10,000 |
|  | Encore | taskPay 14,000 |

Joined minds raises companions by 4,500 and production by 7,600. With companions alone it would be worth much less than the older two.

Jobs get one more kind of each length: Translation (short), Robot walk (medium) and Climate (long). Translation opens with Artificial Intelligence, Robot walk with Autonomous Factory and Climate with Planetary Network. All pay Cycles, and 1 Insight the first time. Harmony, the job of Chorus, is a medium one that pays Cycles. Parts double five more times, at 10^36, 10^41, 10^46, 10^51 and 10^56, which is more than anybody owns on arrival. The limit of a part is 10^120.
<!-- /awakening-tables -->

### The second Grand Challenge

The First Choice starts with Autonomous Factory. It brings the Breakthrough **Joined minds**, which makes every companion stronger, beside the two that were not chosen the first time.

### The order on one tick

Boosts end, projects finish, jobs finish with their lessons and the Challenge counts, stages, steps with the companions they bring, lab time, the job of a companion, the chosen next job, automatic jobs, plan, automatic Overclock, orders.

The new effects are companionArrived, companionLevel with the new level, pairChosen and pairExchanged. taskFinished also names the companion and the lessons, boostStarted the lab time, and a purchase the Cycles that came back.

### What state 7 keeps

State 7 holds the fields of state 6 and adds the companions with their lessons, the chosen results of pairs with their cost and bonuses, whether an exchange is free, the chosen next job, the companion chosen last, and for each running job the companion it trains. State 5 and 6 never hold any of these.

### Entering rule 7

A state of version 6 enters at zero elapsed time. Everything stays as it is. It then reaches the stages and steps it has earned, in catalog order with all their factors and Insights, and meets their companions. A plan stays set. Decisions that a device made before the move keep their form and stay valid, because no price, discount or number of parts changes.

A state of version 1 to 5 first moves to [fixed prices](#entering-rule-6) with the stages of awakening.1, in the same evaluation. No state returns to an earlier rule version.

## Expansion rules

Catalog expansion.1 uses rule 8 and state 8. It keeps everything in the Awakening rules that this section does not change. No price, goal, strength or limit of awakening.1 changes.

### Amounts of 1,024 digits

Under rule 8 an amount can have 1,024 digits instead of 256, in the catalog, the state, a decision and a result. Under every earlier rule the limit stays, so old answers do not change. An answer with many long amounts would exceed 1 MiB, so under rule 8 the engine pauses after 900,000 ÷ (400 + 4 × digits of the Cycles) effects, and at the latest after 1,500.

### Outposts

A catalog of rule 8 lists the places in the order in which they open. Each has an ID, a name, the step that opens it, a cost in Insights and a share for each stage. The catalog also has the share of a job's time that counts as its push, the seconds of each climb of the first layer, 19 of them, those of every later layer, one more because its transistor is a stage too, the stage from which Overclock counts and the stage from which there are layers.

**The decision openOutpost names a place and a companion.** The place opens with its step. The companion must be there and lead nothing else. The cost is held like that of a skill, and the share is banked. The step that opens a place pays at least its cost.

**An outpost counts its climbs.** At 0 it is at Transistor, at 19 at Planetary Computer. Every credited second adds a second of growth, and two while Overclock runs from Dyson Swarm on, by the same number as for jobs. When the growth reaches the seconds of the next climb, these are taken off and the climb is counted. An outpost climbs at most once on a tick. If there is enough for another climb, that follows a second later, so the work of one call stays bounded.

**After the last climb of the first layer an outpost is finished** until the machine reaches the stage that brings layers. Then it climbs again, 20 times for each layer, with the seconds of later layers. The first of them brings the transistor of the new layer. A finished outpost does not grow. What was left over when it finished is kept as spare seconds.

**What an outpost gives.** With c climbs it has reached c + 1 stages. Its factor for production is (1 + share) to the power of these stages, up to 20 of them. Every stage of a later layer adds the share once: the factor is multiplied by 1 + share × stages above 20. The share is the banked one, raised by whatever raises outposts and rounded down. The factor itself is rounded down to millionths, so the machine counts with exactly what a quote shows, and the numbers stay short.

**What its leader gives.** Each companion has effects for leading, which raise what its own effect raises. Their points are the bonus of the catalog × the stages reached. They are a factor of their own, and neither levels nor Joined minds change them.

### Pushes

When a job starts while there is an outpost, the engine keeps the seconds that it would take from now on at most without Overclock: its size divided by the present work for each second, rounded up, and never more than its length. The share of this time that the catalog names for pushes is the push. When the job finishes, these seconds go to one outpost: the one that the job's companion leads if it can grow, or else the one with the fewest climbs, the first on equal numbers. If none can grow, they are added to the spare seconds. Spare seconds go to the outpost with the fewest climbs at the end of the next credited second in which one can grow.

The full length of the job would be simpler. But jobs become up to eight times as fast through skills and results, and the choice of a skill made weeks ago would decide how fast outposts grow. The whole time would still be too much. Several jobs run side by side day and night, so in the trial they pushed by 200 hours a day while an outpost grows by 24.

### Changing a leader

Every new stage allows one free change of a leader, for all outposts together. **leadOutpost** names an outpost and a companion. If this companion already leads another one, the two trade places. The outpost keeps its climbs.

### The order on one tick

As under rule 7, with one addition: after all jobs have finished with their lessons and pushes, outposts climb in catalog order. A climb therefore never changes what a job of the same tick pays. Then come stages and everything else.

The new effects are outpostOpened with the companion, outpostStage with the number of stages reached, and leaderChanged with the companion. taskFinished also names the outpost and the seconds it was pushed.

### What a quote says

Beside everything under rule 7 it gives for every open outpost its factor in millionths, the points of its leader and the longest time until the next climb. That time counts the growth of every second without Overclock and the pushes of the jobs that run now, each at the latest time at which it ends. For a job on offer it names the outpost that would be pushed as things stand.

### What state 8 keeps

State 8 holds the fields of state 7 and adds the outposts with their leader, climbs, growth, held cost and banked share, the spare seconds and whether a change of leader is free. A running job keeps its push. Earlier states never hold any of these.

### Entering rule 8

A state of version 7 enters at zero elapsed time with nothing changed. It then reaches the stages and steps it has earned, and every place whose step it has passed can be opened. A state of version 1 to 6 first takes the steps of [rule 7](#entering-rule-7) with the stages of expansion.1, in the same evaluation. No state returns to an earlier rule version.

### Stages, upgrades, designs and projects of the era

<!-- expansion-tables -->
| Stage | Speed × | Step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|---|
| Orbital Computer | 10 | 2.3 × 10^169 | 4 × 10^179 | 1.6 × 10^182 | 2.7 × 10^183 | 1.9 × 10^184 |
| Lunar Grid | 10 | 1.5 × 10^185 | 4.8 × 10^194 | 2.4 × 10^198 | 2.2 × 10^199 | 1.7 × 10^200 |
| Dyson Swarm | 10 | 5.7 × 10^200 | 2.3 × 10^210 | 3 × 10^212 | 2.6 × 10^213 | 2.3 × 10^214 |
| Matrioshka Brain | 10 | 9.9 × 10^214 | 1.7 × 10^225 | 5.5 × 10^228 | 3.3 × 10^230 | 4.5 × 10^232 |
| Interstellar Network | 10 | 6.4 × 10^233 | 2.7 × 10^248 | 2.3 × 10^253 | 3.4 × 10^254 | 2.8 × 10^255 |

The first step of each stage pays 6 Insights, which is what its place costs, and every other step 1. From Lunar Grid on the machine works alone for 12 more hours, 24 in all.

| Place | Opens with | Cost | Share for each stage |
|---|---|---|---|
| Orbit | Orbital Computer I | 6 | 1,200 |
| Moon | Lunar Grid I | 6 | 1,200 |
| Sun | Dyson Swarm I | 6 | 1,200 |
| Jupiter | Matrioshka Brain I | 6 | 1,200 |
| Proxima | Interstellar Network I | 6 | 1,200 |

The climbs of the first layer take 12 s, 18 s, 24 s, 30 s, 42 s, 54 s, 3 min, 12 min, 45 min, 3 h, 9 h, 18 h, 24 h, 28 h, 34 h, 40 h, 48 h, 54 h, 60 h. Those of every later layer take 1 min, 10 min, 1 h, 2 h, 3 h, 4 h, 6 h, 8 h, 10 h, 12 h, 14 h, 16 h, 18 h, 20 h, 22 h, 24 h, 26 h, 28 h, 30 h, 32 h. Later layers start with Matrioshka Brain, and Overclock counts for outposts from Dyson Swarm on. A push is 2,500 basis points of a job's time.

| Companion | Raises as a leader, for each stage |
|---|---|
| Dynamo | production 500 |
| Frost | production 500 |
| Pulse | overclockLabs 1,000 |
| Hunch | cycles 550 |
| Chorus | ownTask 2,000 |
| Quirk | production 500 |
| Atlas | refunds 1,650 |
| Echo | taskPay 640 |
| Void | production 500 |

**All leaders give about the same.** Whoever a player sends first, the era takes about as long. A leader raises what the companion raises at home, but without counting anything else, so its value is easy to read on its page.

| Upgrade | From | Raises | First level | Each level | Limit |
|---|---|---|---|---|---|
| Vacuum chips | Orbital Computer | production | 2.5 × 10^163 | 40 | 300 |
| Moon glass | Lunar Grid | memory | 1.3 × 10^178 | 350 | 650 |
| Phased arrays | Lunar Grid | link | 1.3 × 10^178 | 386 | 600 |
| Sun tracking | Dyson Swarm | supply | 2.7 × 10^192 | 405 | 570 |
| Starlight | Dyson Swarm | operations | 2.7 × 10^192 | 120 | 850 |
| Waste heat | Matrioshka Brain | cycles | 2 × 10^205 | 100 | 850 |
| Light sails | Interstellar Network | production | 1.3 × 10^223 | 130 | 850 |

Prices rise by 30% for each level and bonuses compound. The limits keep the stored points exact.

| Design | From | Needs | Price | Raises |
|---|---|---|---|---|
| Solar wings | Orbital Computer | 3.2 × 10^57 supplies | 4.1 × 10^170 | supply 45,000 |
| Docking ring | Orbital Computer | 7.7 × 10^58 cores | 2.4 × 10^174 | production 6,500 |
| Orbital forge | Orbital Computer | 5.9 × 10^59 cores, 6.5 × 10^59 memory | 2.6 × 10^176 | cycles 9,500 |
| Ice mine | Lunar Grid | 8.2 × 10^61 memory | 6.2 × 10^183 | memory 250,000 |
| Mass driver | Lunar Grid | 9.4 × 10^63 supplies | 1.2 × 10^189 | cycles 11,300 |
| Far side dish | Lunar Grid | 5.8 × 10^64 links | 1.2 × 10^192 | link 90,000 |
| Sun collectors | Dyson Swarm | 2.9 × 10^66 supplies | 3.4 × 10^197 | supply 350,000 |
| Heliograph | Dyson Swarm | 3.8 × 10^68 links | 7.7 × 10^202 | link 190,000 |
| Star lifting | Dyson Swarm | 1.3 × 10^69 cores, 1.8 × 10^69 supplies | 2 × 10^203 | production 19,000 |
| Inner shell | Matrioshka Brain | 2.5 × 10^71 cores | 1.7 × 10^212 | production 50,000 |
| Shell mirrors | Matrioshka Brain | 1.2 × 10^73 links | 2.8 × 10^216 | link 310,000 |
| Star mind | Matrioshka Brain | 2.1 × 10^74 cores, 2.3 × 10^74 memory | 2.1 × 10^220 | production 50,000 |
| Pulsar clock | Interstellar Network | 4.1 × 10^77 links, 3.4 × 10^77 supplies | 3.4 × 10^230 | production 52,000 |
| Laser sails | Interstellar Network | 5.4 × 10^80 cores, 5.9 × 10^80 memory, 5.9 × 10^80 supplies, 6.1 × 10^80 links | 3 × 10^240 | production 90,000 |

| Project | From | Raises | Each level | First level | Seconds | Levels |
|---|---|---|---|---|---|---|
| Orbital mechanics | Orbital Computer | production | 300 | 5.1 × 10^162 | 3,600 | 20 |
| Solar physics | Dyson Swarm | cycles | 1,300 | 5.5 × 10^191 | 3,600 | 20 |
| Star engineering | Matrioshka Brain | production | 2,200 | 4.1 × 10^204 | 3,600 | 20 |
| Relativity | Interstellar Network | production | 2,500 | 2.6 × 10^222 | 3,600 | 20 |

Distributed computing stays the last project of the list.

The Long Call starts with Matrioshka Brain, needs 8.7 × 10^237 Operations, and each job that finishes counts 0.5% of that. It brings the Breakthrough Light bridges, which raises outposts by 2,200, beside those that were not chosen before.

Jobs get one more kind of each length: Star map (short) with Orbital Computer, Asteroids (medium) with Lunar Grid and Exoplanets (long) with Dyson Swarm. All pay Cycles, and 1 Insight the first time. Parts double four more times, at 10^61, 10^66, 10^71 and 10^76. The limit of a part is 10^120.
<!-- /expansion-tables -->

## Infinite rules

Catalog infinite.1 uses rule 9 and state 9. It keeps everything in the Expansion rules that this section does not change. No price, goal, strength or limit of expansion.1 changes, except that a part can be bought further.

### Amounts of 4,096 digits

Under rule 9 an amount can have 4,096 digits. Under every earlier rule its limit stays. **At the limit a machine stops growing instead of refusing to count:** Cycles, Operations, speed and every rate stay at the largest amount. **Lab time does the same** at 2^53 − 1 seconds, the largest whole number that every part of the system reads exactly. After the last project nothing uses it up, and a regular machine fills it at about the 93rd star. Every other whole number of a state is far from that limit by then. That is a safety net. The ladder below fills the room in more than five years, and a later rule can widen it.

**Parts double without an end.** After the last number that the catalog lists, a part doubles again at every further so many zeros, as the catalog says, up to its limit.

### Universes

A catalog of rule 9 lists the six laws in their order, the steps that open the places in which universes run, the amounts, and three factors: that of a universe in the first star, of one in a later star and of a full star.

**A pair of laws is a line, and 15 lines are a star.** Stars are numbered from 1. A line of a star is taken while its universe runs and once it is lit. A law without a step of its own opens with the first place. Lines of laws that are not open yet cannot be taken.

**The star in which the next universe begins** is the first one that has a free line. A star whose free lines all belong to laws that are not open yet lets no later star begin. Until the law opens, universes repeat a line that is lit: one by one, in the order in which the lines were lit. A repeated line gives its factor and nothing else.

**The decision chooseUniverse names a pair and the number of the universe,** one more than have begun. The pair is kept as the next one. It is refused if that universe has begun already, if a law is not open or if the line is taken. So of two choices for the same number the later one counts until the universe begins.

**A universe begins at the end of a credited second** in which a place is free, if the player has chosen a pair or any universe has begun before. Without a choice, or if its line has been taken meanwhile, it takes the proposal. The proposal finishes a law: of the laws that still have a free line it takes the one with the most taken ones, the heart that was chosen last before all others from the second star on, and the first in the catalog on equal numbers. The partner is the first in the catalog whose line is free.

**The amount of a universe** depends on its star and on how many have begun in that star before it, and on nothing else. The first star has a list of its own that is longer than 15, because lines can repeat there. If that list ends, no universe begins until a law opens. For every later star the catalog names the amount of the first universe and 15 shares of it, one for each place in the order. After the last star that it names, the first amount grows by one published factor from star to star. A universe that runs keeps its amount when a catalog changes.

Amounts are published as a whole number and its zeros, so a list for years stays short.

**What counts.** A credited second adds normal production, and twice of it while Overclock runs, as for a Challenge. What the machine makes more of while the player is away does not count, and neither does what the laws add to Overclock. A season has no universes.

**When a universe is done** its factor multiplies the speed of the machine, as a stage does. If its line was dark, it is lit, and each of its two laws gets a mark. The fifth line of a law in one star brings five more marks, which doubles what the star gave this law. The fifteenth line makes the star full: its factor multiplies speed, and one rebuild of the skills, one exchange among pairs and one change of leader are free. Each full star also allows one more Breakthrough from those that a finished Challenge offers.

**Each full star allows one heart.** The decision chooseHeart names a law. Any law can be chosen any number of times. The choice can wait, also through several stars, and nothing else waits for it.

**The gift of a law** is one factor: 1 + points of a line × marks ÷ 10,000, times the factor of a heart for each heart. It is never rounded. It multiplies what the law raises.

| Raises | What it multiplies |
|---|---|
| production | All production |
| operations | Operations |
| cycles | Cycles |
| away | Both while the player is away |
| boosted | Both while Overclock runs. The strength of Overclock itself stays, so it never outgrows a whole number. The pay of a job counts it as it counts Overclock |
| partPrices | It divides the prices of parts |

Marks alone would fade: the tenth star adds a tenth to them. Hearts do not, because each multiplies.

### The order on one tick

As under rule 8, with one addition: after the outposts have climbed, universes that are done end in the order in which they began. Then come stages and steps, and at the end of the tick, after the jobs that start by themselves, universes begin in free places.

The new effects are universeStarted, universeFinished and lawFilled, which name the laws, starFilled with the number of the star, and heartChosen with the law. universeFinished also has the number of lines that the star then has.

### What a quote says

Beside everything under rule 8 it gives for every running universe its laws, star, amount, what is done and the seconds until it ends without Overclock at the present production, for the next one its number, laws, star and amount, how many places there are, and for every law its gift in millionths, as text, because no whole number would hold it for long.

### What state 9 keeps

State 9 holds the fields of state 8 and one more, the universes: how many have begun and ended, the number of full stars, every star that is not full with its lit lines and how many began in it, the running ones with their laws, star, amount and progress, the next pair if the player chose one, the marks and hearts of every law, and the law that was chosen last. Its size does not grow with the number of universes.

### Entering rule 9

A state of version 8 enters at zero elapsed time with nothing changed and without a universe. It then reaches the stages and steps it has earned. Parts that are past a new doubling have it at once. A state of version 1 to 7 first takes the steps of [rule 8](#entering-rule-8) with the stages of infinite.1, in the same evaluation. No state returns to an earlier rule version.

### Research plans from the first stage

Catalog infinite.2 is infinite.1 with one change: the stage that opens plans with several projects is Logic Gate, the first one. So only the skill Faster labs opens research plans, and whoever has it can plan every project at once. Before, a player with the skill could plan one project until Computer, although Processor opens a second one. Nothing about this change is stronger or cheaper. A plan that is set stays as it is, and the player adds what they want.

From Computer on both lists play the same. What was checked about the pace of infinite.1 after that stage therefore holds for infinite.2 from the same state.

**No price limit any more.** The rules still know a ceiling for the price of a level. The app offers none, because a forgotten limit stops research without a visible reason, and the order of the plan already says what matters more. Every plan that the app sets has a ceiling above every price: 10^1000 from rule 8 on, 10^200 under rules 2 to 7. The last level of the dearest project of infinite.2 costs less than 10^323. A plan with a lower ceiling is raised to 10^1000 when its save [moves to new rules](../content/content-design.md#migration-and-rollback).

### A shorter Server

Catalog infinite.3 is infinite.2 with other goals for Server and Supercomputer. Nothing else changes, no price, strength or Insight.

Server took a regular player two and a half to three days, and players with fewer or longer visits up to four and a half. No other stage takes that long before Quantum Computer. It lies between the second and the fifth day, when most players decide whether they go on. Its first steps stood far apart and its last ones needed nothing but waiting: between step III and step IV a player with three visits a day saw nothing new for more than a day.

| Step | infinite.2 | infinite.3 |
|---|---|---|
| Server I | 2.5 × 10^30 | 2.5 × 10^30 |
| Server II | 2.5 × 10^38 | 6 × 10^35 |
| Server III | 4.3 × 10^41 | 10^39 |
| Server IV | 5 × 10^44 | 3 × 10^41 |
| Server V | 7 × 10^45 | 8 × 10^42 |
| Supercomputer I | 1.8 × 10^47 | 2 × 10^44 |
| Supercomputer II | 7.5 × 10^50 | 1.5 × 10^48 |
| Supercomputer III | 3.4 × 10^53 | 3 × 10^51 |
| Supercomputer IV | 1.4 × 10^54 | 4 × 10^53 |
| Supercomputer V | 3.5 × 10^55 | 1.5 × 10^55 |

**Both stages change together.** With lower goals for Server alone its wait moved into Supercomputer, whose second step then took a day. The steps are measured so that one comes about every seven hours. Server now takes about a day and a half and Supercomputer two, and everything after them comes about a day and a half to two days sooner. From Data Center on the goals are the old ones, so each later stage takes as long as before.

**Four skills fall just short of a tenth.** Measured again under the new goals and up to the last step of Supercomputer, every upgrade, design and project before Data Center still matters by at least 10%, and so do all skills but these:

| Skill | Matters by |
|---|---|
| Faster rhythm | 8.2% |
| Second lab | 9.4% |
| Dense cores | 9.7% |
| Wide memory | 9.9% |

The rule stays, and this is an open gap (ECO-PACE-026). A shorter stretch leaves these late skills less time to pay off. Stronger values did not close it: the output is a sum of sections, so whatever one section gains makes the others count for less. Of 143 other sets of strengths that were tried, each left at least one item below 10%, often further below. The goals cannot be much lower either: with Supercomputer V at 8 × 10^54, Paging, Power grid, Memory pool and Cluster fell to between 9 and 10% as well.

**A save that waits in one of these stages reaches at once what it has earned.** Lower goals take nothing away, so the machine keeps its Operations and Cycles and receives the steps with their Insights.

### The ladder

**The amounts are measured, not calculated.** A machine turns ten times the strength into about 40 times the Operations, because Cycles buy parts and parts double. It also grows by itself through its outposts. If the amounts rise by more than both together, universes take longer and longer. If they rise by less, they run away. The balance simulator plays the regular player star by star and sets each amount so that a universe takes the time planned for its place: a few hours for the first of a star and most of a day for the last. The factor after the last measured star follows from the exact growth of the parts.

**Outposts keep the ladder stable.** They grow by hours, so a machine that is ahead has less from them at the same star and falls back to the pace. A machine ten times as strong is about a sixth faster and stays so.

### Stages, upgrades, designs and projects of the last era

<!-- infinite-tables -->
| Stage | Speed × | Step I | Step II | Step III | Step IV | Step V |
|---|---|---|---|---|---|---|
| Galactic Intelligence | 10 | 1.9 × 10^256 | 4 × 10^262 | 2 × 10^269 | 4.5 × 10^272 | 1.1 × 10^275 |
| Black Hole Computer | 10 | 9.5 × 10^275 | 6 × 10^282 | 2.3 × 10^286 | 1.9 × 10^288 | 7.2 × 10^289 |
| Reality Simulator | 10 | 4.1 × 10^291 | 1.7 × 10^297 | 5.3 × 10^299 | 2.2 × 10^302 | 5.9 × 10^303 |
| Universe Engine | 10 | 5.9 × 10^305 | 5.9 × 10^313 | 5.7 × 10^318 | 7.3 × 10^322 | 1.2 × 10^327 |
| Digital Singularity | 10 | 8.6 × 10^328 | 2 × 10^339 | 4.1 × 10^343 | 1.9 × 10^346 | 2.9 × 10^347 |

The first steps of the five stages pay 10, 20, 20, 20, 10 Insights and every other step 3.

| Upgrade | From | Raises | First level | Each level | Limit |
|---|---|---|---|---|---|
| Star lanes | Galactic Intelligence | production | 1.9 × 10^244 | 60 | 300 |
| Frozen time | Black Hole Computer | memory | 8.1 × 10^264 | 110 | 850 |
| Bent light | Black Hole Computer | cycles | 8.1 × 10^264 | 70 | 850 |
| World heat | Reality Simulator | away | 9.3 × 10^280 | 70 | 850 |
| Finer grain | Reality Simulator | operations | 9.3 × 10^280 | 90 | 850 |
| Ripples | Universe Engine | cycles | 5.8 × 10^294 | 100 | 850 |
| World seeds | Universe Engine | production | 5.8 × 10^294 | 90 | 850 |
| Mirrors | Digital Singularity | production | 6.6 × 10^319 | 120 | 850 |

Prices rise by 30% for each level and bonuses compound. The limits keep the stored points exact.

| Design | From | Needs | Price | Raises |
|---|---|---|---|---|
| Dark matter wells | Galactic Intelligence | 7.7 × 10^84 supplies | 5.4 × 10^251 | production 35,000 |
| Spiral arms | Galactic Intelligence | 2.3 × 10^86 cores | 5.7 × 10^256 | production 40,000 |
| Star ledger | Galactic Intelligence | 1.8 × 10^89 memory | 2.5 × 10^264 | cycles 25,000 |
| Horizon archive | Black Hole Computer | 1.6 × 10^90 memory | 5.8 × 10^268 | memory 40,000,000 |
| Glowing ring | Black Hole Computer | 3.1 × 10^92 cores, 3.5 × 10^92 supplies | 5 × 10^273 | production 45,000 |
| Shortcut | Black Hole Computer | 3.5 × 10^93 links | 4.7 × 10^277 | cycles 30,000 |
| Thinking sand | Reality Simulator | 4 × 10^96 cores | 2.9 × 10^287 | operations 60,000 |
| Pocket sun | Reality Simulator | 5.1 × 10^97 supplies | 2.3 × 10^289 | away 40,000 |
| Glass globe | Reality Simulator | 7.1 × 10^98 cores, 1.7 × 10^99 memory | 2.1 × 10^293 | production 50,000 |
| World bridges | Universe Engine | 3.8 × 10^101 links | 5.2 × 10^301 | cycles 45,000 |
| World tree | Universe Engine | 2.6 × 10^103 cores, 2.9 × 10^103 supplies | 2.3 × 10^307 | production 60,000 |
| Endless shelf | Universe Engine | 1.9 × 10^105 memory | 2.6 × 10^312 | memory 150,000 |
| The old lab | Digital Singularity | 9.7 × 10^108 links, 9.7 × 10^108 supplies | 3.8 × 10^323 | production 90,000 |
| The first switch | Digital Singularity | 1.6 × 10^113 cores, 4.1 × 10^113 memory, 1.8 × 10^113 supplies, 1.8 × 10^113 links | 4.9 × 10^335 | production 150,000 |

| Project | From | Raises | Each level | First level | Seconds | Levels |
|---|---|---|---|---|---|---|
| Galactic history | Galactic Intelligence | production | 2,500 | 9.6 × 10^243 | 3,600 | 20 |
| Time studies | Reality Simulator | cycles | 2,500 | 4.6 × 10^280 | 3,600 | 20 |
| World building | Universe Engine | production | 2,800 | 2.9 × 10^294 | 3,600 | 20 |
| First causes | Digital Singularity | production | 3,000 | 3.3 × 10^319 | 3,600 | 20 |

The branch Singularity opens with Galactic Intelligence II. Each of its skills costs 30 Insights.

| Skill | After | Raises |
|---|---|---|
| Self-rewriting |  | production 50,000 |
| Foresight | Self-rewriting | cycles 50,000 |
| Many eyes | Foresight | operations 60,000 |
| Long patience | Self-rewriting | away 60,000 |
| One thought | Long patience | production 60,000 |
| Every thought | Long patience | cycles 70,000 |

The Edge starts with Universe Engine, needs 1.8 × 10^327 Operations, and each job that finishes counts 0.5% of that. It brings the Breakthrough Perfect copies, which raises levels by 800, beside those that were not chosen before. Jobs get one more kind of each length: Star names (short) with Galactic Intelligence, Old light (medium) with Black Hole Computer, Small worlds (long) with Reality Simulator. All pay Cycles, and 1 Insight the first time.

Parts double at 10^81 and 10^86 and then at every fifth zero more. The limit of a part is 10^1300.

### Laws, universes and stars

| Law | Opens with | Raises | Each mark | Each heart × |
|---|---|---|---|---|
| Low gravity | Galactic Intelligence I | partPrices | 2,000 | 4 |
| Two suns | Galactic Intelligence I | boosted | 2,000 | 4 |
| Many moons | Galactic Intelligence I | operations | 2,000 | 2.3 |
| Giant animals | Black Hole Computer I | production | 2,000 | 1.8 |
| Long nights | Reality Simulator I | away | 2,000 | 4 |
| Rich ground | Universe Engine I | cycles | 2,000 | 4 |

Places for universes open with Galactic Intelligence I and Universe Engine I. A universe of the first star multiplies speed by 15, one of a later star by 2, and a full star by 10.

The amounts of the first star, in the order in which its universes begin:

|  | +1 | +2 | +3 | +4 | +5 | +6 |
|---|---|---|---|---|---|---|
| 0 | 2 × 10^256 | 3.8 × 10^267 | 7 × 10^273 | 6.5 × 10^281 | 1.6 × 10^287 | 7.5 × 10^295 |
| 6 | 4.1 × 10^305 | 2 × 10^313 | 8.7 × 10^317 | 8 × 10^326 | 8 × 10^331 | 6.5 × 10^339 |
| 12 | 4 × 10^340 | 2.2 × 10^346 | 4.3 × 10^348 | 4.3 × 10^350 | 4.3 × 10^352 | 4.3 × 10^354 |
| 18 | 4.3 × 10^356 | 4.3 × 10^358 | 4.3 × 10^360 | 4.3 × 10^362 | 4.3 × 10^364 | 4.3 × 10^366 |

The first amounts of the stars after it, up to star 30. From then on each is 1.3 × 10^9 times the one before.

|  | +1 | +2 | +3 | +4 | +5 | +6 |
|---|---|---|---|---|---|---|
| 1 | 1.6 × 10^356 | 2 × 10^371 | 5.8 × 10^383 | 2.2 × 10^395 | 1.66 × 10^406 | 1.78 × 10^416 |
| 7 | 1.32 × 10^426 | 1.5 × 10^436 | 1.18 × 10^446 | 5 × 10^455 | 2.8 × 10^465 | 1.28 × 10^475 |
| 13 | 3.2 × 10^484 | 1.36 × 10^494 | 5.2 × 10^503 | 1.02 × 10^513 | 3.2 × 10^522 | 9.8 × 10^531 |
| 19 | 2 × 10^541 | 5.4 × 10^550 | 1.3 × 10^560 | 2 × 10^569 | 4.8 × 10^578 | 1.14 × 10^588 |
| 25 | 1.9 × 10^597 | 4.6 × 10^606 | 7.2 × 10^615 | 1.28 × 10^625 | 2.6 × 10^634 |  |

The 15 universes of such a star need 1, 20, 7,000, 35,000, 285,000, 800,000, 4,600,000, 1.45 × 10^7, 7 × 10^7, 2.3 × 10^8, 1.1 × 10^9, 3.55 × 10^9, 1.9 × 10^10, 6 × 10^10, 6 × 10^11 times its first amount.
<!-- /infinite-tables -->

## Big tree rules

Catalog tree.1 uses rule 10 and state 10. It keeps everything in the Infinite rules that this section does not change. No price, goal or strength of infinite.3 changes, except the Insights that steps pay, a cap on Working together and the amounts of universes from the second star on. The [drawing](../../ideas/skill-map.html) shows the whole tree, and the [study](../../ideas/skill-map-study.md) holds the measurements.

### A tree with two ways to a crown

**A skill can have a step of its own.** Until that step is reached it cannot be learned. A skill without one opens with its branch, as before. No skill opens before the one that it needs.

**A place can need two others.** Under rules 5 to 9 each place names one opener. From rule 10 on it names a list, and a skill must be learned in every place of it. Only a crown needs two. If a listed place is a choice, either side will do. So nobody has to change an old choice to get on.

| Branch | After the third place | After the choice | Dead ends | Crown needs |
|---|---|---|---|---|
| The six branches of today | a1, then a2 | b1, then b2 | a3, after a1 | a2 and b2 |

| Branch | First way | Second way | Dead ends | Crown needs |
|---|---|---|---|---|
| Companions and Outposts | 1, 2, 3, a1 | 1, 4, b1 | a2 after 3, b2 after 4 | a1 and b1 |

The third place is the end of the plain path. In Efficiency and Automation that is Energy recovery and Faster rhythm.

**Counted in all, 90 skills.** Six choices close one skill each, so one player can own 84.

### The new skills

<!-- tree-tables -->
| Branch | Place | Skill | Raises | Insights | Opens with |
|---|---|---|---|---:|---|
| Architecture | a1 | Full crates | freeParts 10,000 | 50 | Neural Network I |
|  | a2 | Head start | freeLevels 1 | 300 | Orbital Computer I |
|  | a3 | Tall stacks | production 7,500 | 800 | Orbital Computer I |
|  | b1 | Opening party | partyPay 7,200 | 40 | Neural Network I |
|  | b2 | Round numbers | doublings 200 | 300 | Orbital Computer I |
| Efficiency | a1 | Slow burn | burn 1,000 | 50 | Neural Network I |
|  | a2 | Bright sparks | overclock 20 for each of research, at most 10,000 | 240 | Orbital Computer I |
|  | a3 | Triple time | overclockWork 1 | 800 | Orbital Computer I |
|  | b1 | First hour | firstHour 5,000 | 30 | Neural Network I |
|  | b2 | Cold air | away 200 for each of coolers | 300 | Orbital Computer I |
| Intelligence | a1 | Great answers | operations 1,000 for each of challenges | 40 | Neural Network I |
|  | a2 | New physics | operations 10,000 | 600 | Orbital Computer I |
|  | a3 | Two steps further | projectLevels 2 | 900 | Orbital Computer I |
|  | b1 | Busy minds | operations 500 for each of running | 30 | Neural Network I |
|  | b2 | Third lab | labs 1, researchTime 2,500 | 400 | Orbital Computer I |
| Automation | a1 | Warm welcome | welcome 1, overclock 1,500 | 40 | Neural Network I |
|  | a2 | Smart spending | smartOrders 5,000 | 300 | Orbital Computer I |
|  | a3 | Perpetual motion | cycles 7,500 | 800 | Orbital Computer I |
|  | b1 | Shopping list | orderNow 1, cycles 1,000 | 30 | Neural Network I |
|  | b2 | Quick errands | orders 1,800, away 1,500 | 240 | Orbital Computer I |
| Networking | a1 | Stamp card | stampPay 5 | 30 | Neural Network I |
|  | a2 | Third job | taskSlots 1 | 400 | Orbital Computer I |
|  | a3 | Hand-picked | chosenPay 10,000 | 240 | Orbital Computer I |
|  | b1 | Regulars | production 100 for every 50 of tasks | 40 | Neural Network I |
|  | b2 | Express jobs | taskWork 5,000 | 800 | Orbital Computer I |
| Companions | 1 | Good company | companions 1,500 | 30 | Artificial Intelligence I |
|  | 2 | Shared lunch | alsoTrains 1 | 50 | Artificial Intelligence III |
|  | 3 | Duet | ownTasks 1 | 80 | Superintelligence I |
|  | 4 | Both ways | bothResults 5,000 | 60 | General Intelligence I |
|  | a1 | Quick learners | lessonStep 5 | 100 | Autonomous Factory III |
|  | a2 | Family | companions 2,500 | 600 | Planetary Computer I |
|  | b1 | Your pick | anyFace 1, lessons 5,000 | 70 | Superintelligence III |
|  | b2 | Old friends | production 100 for every 4 of mateLevels | 240 | Planetary Network I |
| Outposts | 1 | Better rockets | headStart 1 | 90 | Lunar Grid I |
|  | 2 | Tailwind | climbSpeed 2,500 | 240 | Lunar Grid III |
|  | 3 | Sunny side | outpostWork 1 | 360 | Dyson Swarm I |
|  | 4 | Care packages | climbPay 7,200 | 240 | Lunar Grid II |
|  | a1 | Home team | homeLeaders 2,000 | 520 | Interstellar Network I |
|  | a2 | Growth rings | production 500 for each of layers | 1,000 | Galactic Intelligence I |
|  | b1 | Star charts | operations 1,000 for each of posts | 360 | Matrioshka Brain I |
|  | b2 | Free trade | cycles 4,500, taskPay 4,500 | 900 | Interstellar Network III |
| Singularity | a1 | Early dawn | dawn 2,000 | 400 | Galactic Intelligence II |
|  | a2 | Young worlds | youngLaws 1 | 600 | Black Hole Computer I |
|  | a3 | Three worlds | worldPlaces 1 | 1,200 | Universe Engine III |
|  | b1 | Full sky | production 500 for each of universes | 400 | Galactic Intelligence II |
|  | b2 | Third law | weakLaw 1 | 900 | Reality Simulator I |
<!-- /tree-tables -->

**Working together stops at 31 skills.** It adds 5% for each learned skill, and with 84 of them it would be worth more than a crown. Today a player can own 30 skills, which is 150%. So nobody loses anything by the cap.

**What changed against the approved list.** Afterglow is gone. It should have kept half of Overclock's strength while none runs. Late in the trial one Overclock lasted 53 minutes and started every hour, so there was hardly a minute left for it. Bright sparks takes its place at the same price: each research level makes Overclock 0.2% stronger, up to twice as strong. Your pick and Both ways have traded prices, so that no skill costs less than the one before it.

### New words

The catalog combines these words as before, so numbers and even whole skills can change without a new engine. All of them are for skills only.

| Raises | Bonus | Effect |
|---|---|---|
| freeParts | points | Each bought part brings this share of another one. 10,000 is one for one |
| freeLevels | number | Every open upgrade works as if it had so many more levels |
| partyPay | seconds | Each doubling that a part passes pays this much time in Cycles |
| firstHour | points | Operations and Cycles during the first hour of an absence |
| burn | points | Overclock gets this much stronger after 10, 20 and 30 minutes |
| overclockWork | number | Added to the 2 with which Overclock counts for jobs, Challenges and universes |
| projectLevels | number | Added to the last level of every project that has an end |
| orderNow | 1 | Opens the decision placeOrder |
| smartOrders | points | Every part that an order buys brings this share more of it, free |
| welcome | 1 | Overclock starts when the player returns |
| stampPay | number | Each job with a number that this divides pays double |
| chosenPay | points | The pay of jobs that the player chose |
| alsoTrains | 1 | A job also trains the companion with the fewest lessons |
| ownTasks | number | More jobs of a companion's own at once |
| lessonStep | number | Taken off the lessons between two levels |
| lessons | points | The lessons of every job |
| anyFace | 1 | The player may send any companion. Only the app reads it |
| bothResults | points | The result of a pair that was not chosen gives this share of its bonus |
| headStart | number | Climbs that every outpost gets at once |
| climbSpeed | points | Divides the seconds of a climb |
| outpostWork | number | Added to the 2 with which Overclock counts for outposts |
| homeLeaders | points | The share that a companion without an outpost gives as a leader |
| climbPay | seconds | Each climb pays this much time in Cycles |
| dawn | points | The share of its amount with which a universe begins |
| youngLaws | number | Marks that each law of a running universe counts already |
| worldPlaces | number | More universes at once |
| weakLaw | number | Marks for the weakest law with each finished universe |
| laws | points | The gift of every law |

boosted and companions may now be raised by a skill too. Free energy uses boosted and not overclock, because the strength of Overclock is a whole number that levels without an end would outgrow.

Six things are new to grow with. Like the older ones they count one more than there is, so the skill helps from its first second. Two exceptions are noted.

| Grows with | Counts |
|---|---|
| challenges | Finished Challenges, and one more |
| tasks | All finished jobs, and one step more |
| mateLevels | The levels of all companions together, exactly |
| posts | Outposts, exactly |
| layers | Finished layers of all outposts, and one more |
| universes | Finished universes, and one more |

### How each one works

**Time in Cycles** is always reckoned like the [pay of a job](#jobs): what the machine earns alone in so many seconds, with the average of automatic Overclock, without anything that raises the pay of jobs. So neither a visit nor a running Overclock changes a gift.

- **Full crates.** A purchase of n parts pays for n and brings n × the share more, rounded down. The price still follows the number owned, so the same money buys about a quarter more parts and not twice as many. Free parts that would pass the limit are left out. Orders and Next count the free parts. Parts that come with a stage are not bought and bring none.
- **Head start.** The free level counts for the effect alone. It moves neither the price nor the last level, and it exists only while the upgrade is open. An upgrade that compounds does so once more.
- **Opening party.** If one purchase passes several doublings, each pays, and one effect joins them. Only purchases pay, by hand or by order. Learning it pays one party at once. Each number of a part pays once, because parts never become fewer.
- **First hour.** It counts credited seconds of the absence, which the state holds already. The end of the hour is one more stop on the way. Jobs, Challenges and universes do not see it.
- **Slow burn.** The pay of jobs and the gifts reckon automatic Overclock with these steps. Overclock remembers the tick at which it began. A start while it runs does not set that back. The steps stand at 600, 1,200 and 1,800 seconds and add up to 30%. They multiply the strength that was banked at the start.
- **Triple time and Sunny side** change one number each. They act on the next credited second, also within a running Overclock.
- **Two steps further.** A project without an end, which is one with 1,000 levels or more, is not touched. A plan goes on by itself when new levels appear.
- **Shopping list.** placeOrder runs the [order](#automation-while-away) of an absence once, at this tick, with the player's reserve and switches. It costs nothing and may be repeated. Designs, upgrades and parts that cannot be paid are left out. An order that would buy nothing is refused as insufficientCycles.
- **Smart spending.** Every part that an order buys brings more of the same kind without being paid for, exactly like Full crates and counted together with it. It holds for automatic orders and for one placed by hand, never for a purchase of the player. An earlier version let orders choose the part that raises Operations most at that moment. Measured, that made the game slower, because it starved the parts that later designs need.
- **Warm welcome.** When an absence ends, Overclock starts as if the player had pressed the key, unless it runs or cools. It has the source `auto.return` with the tick and does not use up the wait. An absence without a credited second starts none, so opening the app again and again gives nothing.
- **Stamp card.** Count the finished jobs of all kinds except a companion's own. The fifth, tenth and so on pays double, in Cycles or in lab time. Nothing new has to be stored. If several jobs end on one tick, the order in which they started decides, as before.
- **Hand-picked.** A running job keeps whether the player started or queued it. The promise is made at the start, so a quote for an offer shows the doubled pay.
- **Shared lunch.** After the job's companion has learned, the one with the fewest lessons learns the same. If that is the same one, it learns twice.
- **Duet.** A second kind, Counterpoint, belongs to Chorus beside Harmony. Both have the length and pay of a medium job, and both start by themselves. A catalog lists a companion's own jobs in order, and ownTasks opens the next one. Counterpoint pays 1 Insight the first time like every kind.
- **Quick learners.** A level needs 15 lessons for each level before it and not 20. Learning it lifts every companion by at least one level: whoever gains none gets the lessons that are missing. Those who arrive later start with the average, as before.
- **Your pick.** The engine has always accepted any companion that is here. The app offers the choice once anyFace is learned.
- **Both ways** waits until one pair has a result. The other result counts with half of its points, rounded down. Swapping stays free once for each stage, and decides which half is whole.
- **Better rockets.** Every open outpost climbs once at once and keeps its growth within the stage. An outpost that opens later begins one climb further. One that is finished gets its next climb as spare seconds. It waits for the first outpost.
- **Tailwind.** The seconds of a climb × 10,000 ÷ (10,000 + points), rounded up. An outpost that has grown enough climbs on the next tick, one climb for each tick as before.
- **Home team.** Each companion without an outpost gives its leader bonus for the average number of stages of all outposts, rounded down, times the share. Whoever starts to lead gives the whole bonus instead.
- **Care packages.** Learning it sends one. A climb that Better rockets gives sends one too.
- **Early dawn.** A universe begins with a fifth of its amount done. Learning it gives every running one a fifth, at most what is missing but one. So a universe still ends at a second that counts.
- **Young worlds** waits for the first universe. Its marks count only while the universe runs and are replaced by the real ones at the end. A repeated line counts too.
- **Three worlds.** The third place begins like the second. Choices name the number of the universe, so nothing about them changes.
- **Third law.** At the end of a universe the open law with the fewest marks gets one, the first in the catalog on equal numbers. Learning it gives the marks of all finished ones at once, one by one in the same way. No line is lit by it. Marks given stay.

### Crowns

**A crown has levels without an end.** Level 1 costs 1,000 Insights. Level n costs 1,000 × 1.25^(n−1), rounded down to tens: 1,000, 1,250, 1,560, 1,950, 2,440 and so on. The decision learn names the crown and the price, as for a skill, and can be repeated. The state keeps its level and everything paid for it.

**Each level multiplies:** n levels of a bonus b give (1 + b)^n. A crown opens with Digital Singularity V, the ending.

| Crown | Raises | In words |
|---|---|---|
| Perfect chip, Architecture | production 7,500 | Production +75% for each level |
| Free energy, Efficiency | boosted 20,000 | Overclock ×3 for each level |
| Deep thought, Intelligence | operations 20,000 | Operations ×3 for each level |
| Self-made, Automation | away 20,000 | While away ×3 for each level |
| Everywhere, Networking | taskPay 20,000 | Jobs pay ×3 for each level |
| Best friends, Companions | companions 2,500 | Companions +25% for each level |
| New home, Outposts | cycles 20,000 | Cycles ×3 for each level |
| All worlds, Singularity | laws 2,500 | All six laws +25% for each level, also one without a line yet |

**Each level brings the next star at least a tenth sooner,** as the 10% rule asks. Measured after the sixth star with one level each: Perfect chip 14%, Free energy 10%, Deep thought 17%, Self-made 10%, Everywhere 17%, Best friends 18%, New home 10%, All worlds 16%.

### Insights that never end

| Comes from | Insights |
|---|---|
| Each step of Neural Network, Artificial Intelligence, General Intelligence, Superintelligence | 20, 24, 28, 32 |
| Each step of Autonomous Factory, Planetary Network, Planetary Computer | 36, 40, 45 |
| Each step of Orbital Computer, Lunar Grid, Dyson Swarm, Matrioshka Brain | 60, 70, 80, 90 |
| Each step from Interstellar Network to Digital Singularity | 100 |
| Each finished universe | 40 |
| Each full star | 600 more |

Steps before Neural Network pay what they paid. The steps after it pay 5,625 together, so the 46 new skills, 16,240 together, ask for choices for a long time. Buying nothing, a regular player has 37 of them at the ending.

**The far skills cost twice as much as first planned.** That holds for every one that was planned at 120 or more, and Three worlds costs 1,200. At the first prices the trial learned all of them before the ending and reached it on day 24, so nothing was left to save for. Now it ends on day 26.

**Whoever has passed a step already gets the difference.** State 10 keeps how many Insights steps and universes have paid in all. When a catalog pays more for something that is reached, the machine receives what is missing, once. For a save that comes from rule 9 tree.1 lists what each step paid there. A catalog can never pay less for a step that it already had.

### Stars keep their time

Under the amounts of infinite.3 a player with these skills filled the second and third star in 2.3 and 1.6 days. The promise is 5 to 8. The amounts from the second star on are therefore measured again, [star by star as before](#the-ladder), for a player who buys no Insights and raises the crown that helps most. The first star keeps its amounts, because the ending lies in it. A universe that runs at the move keeps its amount too. The 15 universes of a star need the same multiples of its first amount as before.

The first amounts of the stars after the first, in their order:

| | +1 | +2 | +3 | +4 | +5 | +6 | +7 | +8 | +9 | +10 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1.9 × 10^363 | 1.3 × 10^381 | 1.4 × 10^395 | 1.3 × 10^408 | 8.2 × 10^419 | 7 × 10^431 | 1.9 × 10^443 | 1.8 × 10^455 | 6.9 × 10^465 | 1.2 × 10^477 |
| 11 | 5.1 × 10^487 | 1.4 × 10^498 | 4.8 × 10^508 | 1.2 × 10^519 | 3.2 × 10^529 | 7.3 × 10^539 | 2.2 × 10^550 | 3.6 × 10^560 | 5.4 × 10^570 | 2.6 × 10^580 |
| 21 | 5 × 10^590 | 5.3 × 10^600 | 3.4 × 10^610 | 3.9 × 10^620 | 5.4 × 10^630 | 4.8 × 10^640 | 1.6 × 10^650 | 2.2 × 10^660 | 1.2 × 10^670 | 2 × 10^679 |
| 31 | 2.1 × 10^689 | 1.1 × 10^699 | 3.4 × 10^708 | 1.8 × 10^718 | 1.6 × 10^728 | 1.8 × 10^738 | 3.4 × 10^747 | 1.9 × 10^757 | 6.6 × 10^766 | 1.9 × 10^776 |
| 41 | 1.1 × 10^786 | 2.6 × 10^795 | 7.6 × 10^804 | 2.3 × 10^814 | 7.9 × 10^823 | 2.5 × 10^833 | 7.9 × 10^842 | 3.2 × 10^852 | 1.1 × 10^862 | 3.9 × 10^871 |
| 51 | 1.2 × 10^881 | 3.2 × 10^890 | 6.4 × 10^899 | 1.3 × 10^909 | 2.2 × 10^918 | 4.2 × 10^927 | 8.3 × 10^936 | 1.7 × 10^946 | 3.7 × 10^955 | 7.9 × 10^964 |
| 61 | 1.7 × 10^974 | 3.5 × 10^983 | 7.4 × 10^992 | 1.5 × 10^1002 | 3.2 × 10^1011 | 6.6 × 10^1020 | 1.3 × 10^1030 | 2.7 × 10^1039 | 5.4 × 10^1048 | 1.1 × 10^1058 |
| 71 | 2.2 × 10^1067 | 4.3 × 10^1076 | 8.4 × 10^1085 | 1.6 × 10^1095 | 3.2 × 10^1104 | 6.1 × 10^1113 | 1.2 × 10^1123 | 2.3 × 10^1132 | 4.3 × 10^1141 | 8.1 × 10^1150 |
| 81 | 1.5 × 10^1160 | 2.9 × 10^1169 | 5.3 × 10^1178 | 9.9 × 10^1187 | 1.8 × 10^1197 | 3.4 × 10^1206 | 6.2 × 10^1215 | 1.1 × 10^1225 | 2.1 × 10^1234 | 3.8 × 10^1243 |
| 91 | 6.8 × 10^1252 | 1.2 × 10^1262 | 2.2 × 10^1271 | 3.9 × 10^1280 | 7 × 10^1289 | 1.2 × 10^1299 | 2.2 × 10^1308 | 3.9 × 10^1317 | 6.9 × 10^1326 | 1.2 × 10^1336 |

From then on each is 1.7 × 10^9 times the one before.

Stars 2 to 42 were set one after the other so that each takes about 5.9 days. The ladder up to star 60 was measured, and its growth goes on from there. It falls slowly, because every level of a crown costs a quarter more than the last, so that levels come ever more rarely.

**Whoever has more crowns fills stars faster,** and that is what crowns are for. The ladder does not run away from anybody: with 10,000 Insights added on day 11, thirty stars still take more than a day each.

### The order on one tick

As under rule 9. A climb pays its package, a job its stamp and a doubling its party at the moment it happens, so a stage of the same tick does not change them. Warm welcome acts on the tick on which the absence ends, before the first decision.

The new effects are gift with what caused it, the skill, the Cycles paid and their number, lessons with the companion that learned beside the first, and insights with the universe or star that paid them, or with steps or universes for a difference. Learning a crown gives learned with its level. Full crates adds the free parts to what a purchase reports.

### What a quote says

Beside everything under rule 9: for a crown the price of its next level, for parts the free ones, for a running Overclock the points that Slow burn adds now, and for placeOrder what it would buy, in the form of an order's effects. A quote for a skill compares before and after as always. Skills whose worth is an event, such as Opening party, give the Cycles of one such gift.

### What state 10 keeps

State 10 holds the fields of state 9 and adds the level of every crown, the tick at which the running Overclock began, whether a running or waiting job was chosen by the player, and the Insights paid by steps and by universes. The gifts of Third law are ordinary marks.

### Entering rule 10

A state of version 9 enters at zero elapsed time. Every learned skill, choice and bonus stays. It receives the difference for the steps, universes and stars it has reached. It then reaches whatever it has earned. Working together keeps what it has banked and grows up to its cap. A state of version 1 to 8 first takes the steps of [rule 9](#entering-rule-9) with the stages of tree.1, in the same evaluation. No state returns to an earlier rule version.

**A rebuild can only swap sides.** From rule 10 on it names the learned skills, with any choice turned to its other side, and nothing else. Otherwise somebody could drop a skill that gives something at once, such as Better rockets, and learn it again with every star. The app has never offered more than the swap.

### A shorter Workstation

Catalog tree.2 is tree.1 with other goals from Workstation to the first step of Supercomputer. Nothing else changes, no price, strength or Insight.

Workstation took a regular player about 18 hours, and two thirds of it passed between its last step and Server, where nothing new came. It lies on the first and second day, when most players decide whether they go on.

| Step | tree.1 | tree.2 |
|---|---|---|
| Workstation II | 9.1 × 10^26 | 2 × 10^26 |
| Workstation III | 1.4 × 10^29 | 10^28 |
| Server I | 2.5 × 10^30 | 10^29 |
| Server II | 6 × 10^35 | 6 × 10^33 |
| Server III | 10^39 | 2 × 10^37 |
| Server IV | 3 × 10^41 | 5 × 10^39 |
| Server V | 8 × 10^42 | 3 × 10^41 |
| Supercomputer I | 2 × 10^44 | 10^43 |

**Server changes with it.** With lower goals for Workstation alone its wait moved into Server, where single steps then took up to 14 hours. Now Workstation takes a regular player about eight hours, without a night about seven, and Server a little more than a day. Everything after them comes about half a day sooner. From Supercomputer II on the goals are the old ones.

**The 10% rule is measured more carefully from here on.** Until now four calendars decided, which lay within 36 minutes of each other. A step that is reached just before or just after a night moved one upgrade from 9.9% to 6.6%, so the result said more about the calendar than about the upgrade. Now it is the average of twelve players who start at every second hour of the day. Two such averages can still differ by one percent.

**Five of 68 cases stay just below 10%,** and tree.1 had at least five as well:

| Left out | tree.1 | tree.2 |
|---|---:|---:|
| Wide memory, in a tree that begins with Architecture | 10.8% | 7.7% |
| Load balancing | 8.3% | 9.0% |
| Power planes, in a tree that begins with Architecture | 12.3% | 9.4% |
| Faster rhythm, in a tree that begins with Automation | 8.5% | 9.6% |
| Cluster | 8.3% | 9.95% |

Memory pool and Error correction were below 10% in tree.1 and are above it now. Stronger bonuses for the weak ones were tried in three rounds. Each round pushed others down, to between 6.6% and 8.6%, because all of them share one machine. So the strengths stay as they are, and these five may matter by as little as 7%.

**Lower goals for Supercomputer were tried and dropped.** With them Data Center came almost a day sooner, but nine upgrades and skills fell to between 7% and 9.8%, because a shorter stretch leaves them less time to pay off.

**A save that waits in one of these stages reaches at once what it has earned,** as with [a shorter Server](#a-shorter-server).

### How the tree is measured

- **Each of the 46 must change a number or a page at the moment it is learned.** Tests learn it on a machine that has just reached its step and compare.
- **The new skills of a branch are measured together.** Leaving them all out must delay the ending by at least half a day. Intelligence and Singularity count at the tenth full star instead, because a regular player learns their strongest skills only after the ending. Without them that star came eight and eleven days later in the trial. The time of one skill alone says little here, because the others make up for it.
- **Today's 36 skills keep the 10% rule,** measured within their own era as before.
- **No order is a trap.** Whichever branch a player fills first, the ending stays within a tenth.
- **The ending of a regular player who buys nothing comes between day 25 and day 32,** and from day 10 on a new skill is never more than two days away.
- **The longest answer of the engine stays within its present limits,** because six new counters and the gifts add work to every evaluation.

## Perks

Catalog perks.1 is tree.2 with a list of perks and other amounts for the stars. It stays with rule 10 and state 10: a perk is a skill with levels that stands beside the tree, so the decision learn, its price in Insights, its effects, a rebuild and a merge work as they do for a crown. An engine from before refuses a list with perks, and the minimum build keeps such an app on older rules. The reasons are in the [high-level design](../../high-level-design.md#perks), the measurements in the [study](../../ideas/perks-study.md).

### The list

<!-- perk-tables -->
| Perk | Raises | Insights | Levels | Opens with |
|---|---|---:|---:|---|
| Operations | operations 2,000 | 4 | | Neural Network I |
| Cycles | cycles 1,000 | 4 | | Neural Network I |
| Parts | production 1,000 | 5 | 10 | Neural Network I |
| Overclock | overclock 1,000 | 5 | 10 | Neural Network I |
| Away | away 1,000 | 5 | 15 | Neural Network I |
| Research | projects 200 | 5 | 15 | Neural Network I |
| Jobs | taskPay 1,000 | 5 | 15 | Neural Network I |
| Companions | companions 1,000 | 10 | 10 | Artificial Intelligence I |
| Outposts | climbSpeed 1,000 | 20 | 10 | Lunar Grid I |
| Universes | laws 1,000 | 30 | 10 | Galactic Intelligence II |

### Prices

Level n costs the first price × 1.35^(n−1), rounded down to a whole Insight once at the end: 4, 5, 7, 9, 13, 17, 24. Crowns go on rounding to tens. That would give a price of 4 nothing to grow by.

### How far a perk goes

**Each stage opens two more levels.** The stages count from the one whose step opens the perk, so a perk starts with two. Levels that are not open yet are locked. From Digital Singularity V on, the ending, there is no such limit, and only the number in the table ends a perk.

**Why not all levels at once.** In the trial 10,000 bought Insights then brought the ending later than 1,000, because the player put them into the last, dear levels and lacked them for strong skills. Two levels for each stage also leave every stage something to buy.

### What perks do not do

**Perks are not skills of the tree.** Effects that grow with the number of learned skills count the tree only, and so does the number on the page. Otherwise ten cheap first levels would be worth ten skills.

**A perk is never taken back.** A rebuild names it like every other learned skill and keeps its levels and everything paid for it. A later list may open more levels, but never fewer, and never at a higher price.

### How perks are measured

- **The first eleven days stay the same.** Up to Neural Network every kind of player reaches every step on the same second as without perks.
- **Each perk must help by itself.** Without it the steps up to the ending come later on average. Operations and Universes are made for what comes after and count at the third star.
- **Perks are no trap.** Whoever always buys perks first still ends sooner than without any, and more bought Insights never end later than fewer.
- **The 10% rule stays with the tree of today and the crowns.** A level for four Insights cannot be a tenth of an era.
- **Stars keep their time.** Perks make a machine stronger, so the amounts from the second star on are measured again, as for [the big tree](#stars-keep-their-time).

### The stars with perks

The first amounts of the stars after the first, in their order:

| | +1 | +2 | +3 | +4 | +5 | +6 | +7 | +8 | +9 | +10 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 2 × 10^367 | 1.5 × 10^385 | 2.1 × 10^400 | 6.1 × 10^415 | 4.8 × 10^428 | 2.1 × 10^440 | 3 × 10^451 | 4.5 × 10^462 | 5.3 × 10^473 | 4.2 × 10^484 |
| 11 | 4.5 × 10^495 | 6 × 10^506 | 3.6 × 10^517 | 6.2 × 10^529 | 6 × 10^539 | 8.6 × 10^549 | 5.2 × 10^560 | 1.2 × 10^571 | 1.1 × 10^581 | 1.4 × 10^591 |
| 21 | 2.5 × 10^601 | 6.7 × 10^611 | 1.1 × 10^622 | 1.5 × 10^632 | 1.7 × 10^642 | 9.7 × 10^651 | 5.2 × 10^661 | 8 × 10^671 | 4.8 × 10^681 | 2 × 10^691 |
| 31 | 3.3 × 10^701 | 1.1 × 10^712 | 5.1 × 10^721 | 1.7 × 10^731 | 1.1 × 10^741 | 4.8 × 10^750 | 2.8 × 10^760 | 1.2 × 10^770 | 3.9 × 10^779 | 7.1 × 10^788 |
| 41 | 3.8 × 10^798 | 3.9 × 10^807 | 2.9 × 10^817 | 8.7 × 10^826 | 3 × 10^836 | 9.4 × 10^845 | 3 × 10^855 | 1.2 × 10^865 | 4.1 × 10^874 | 1.5 × 10^884 |
| 51 | 4.5 × 10^893 | 1.2 × 10^903 | 2.4 × 10^912 | 4.9 × 10^921 | 8.3 × 10^930 | 1.6 × 10^940 | 3.1 × 10^949 | 6.4 × 10^958 | 1.4 × 10^968 | 3 × 10^977 |
| 61 | 6.4 × 10^986 | 1.3 × 10^996 | 2.8 × 10^1005 | 5.6 × 10^1014 | 1.2 × 10^1024 | 2.5 × 10^1033 | 4.9 × 10^1042 | 1 × 10^1052 | 2 × 10^1061 | 4.1 × 10^1070 |
| 71 | 8.3 × 10^1079 | 1.6 × 10^1089 | 3.2 × 10^1098 | 6 × 10^1107 | 1.2 × 10^1117 | 2.3 × 10^1126 | 4.5 × 10^1135 | 8.7 × 10^1144 | 1.6 × 10^1154 | 3 × 10^1163 |
| 81 | 5.6 × 10^1172 | 1.1 × 10^1182 | 2 × 10^1191 | 3.7 × 10^1200 | 6.8 × 10^1209 | 1.3 × 10^1219 | 2.3 × 10^1228 | 4.1 × 10^1237 | 7.9 × 10^1246 | 1.4 × 10^1256 |
| 91 | 2.6 × 10^1265 | 4.5 × 10^1274 | 8.3 × 10^1283 | 1.5 × 10^1293 | 2.6 × 10^1302 | 4.5 × 10^1311 | 8.3 × 10^1320 | 1.5 × 10^1330 | 2.6 × 10^1339 | 4.5 × 10^1348 |

From then on each is 1.7 × 10^9 times the one before.

Stars 2 to 44 were set one after the other so that each takes about 5.9 days. Later ones keep the distance to the amounts of tree.2 that the 44th has.

## Even late stars

Catalog perks.2 is perks.1 with lower amounts from the 46th star on. Under perks.1 the stars from the 46th to the 52nd took 7 to 10.5 days, because their amounts were not measured but kept a fixed distance to those of tree.2. Now every star up to the hundredth is set on its own, so that it takes about 5.9 days. No amount is higher than before. A star that already runs keeps its amount, as at every move.

The first amount of each star:

| | +0 | +1 | +2 | +3 | +4 | +5 | +6 | +7 | +8 | +9 |
|---|---|---|---|---|---|---|---|---|---|---|
| 46 | 1.6 × 10^836 | 5.5 × 10^845 | 1.1 × 10^855 | 2.8 × 10^864 | 9.3 × 10^873 | 1.8 × 10^883 | 4.3 × 10^892 | 8.3 × 10^901 | 2.2 × 10^911 | 1 × 10^921 |
| 56 | 2 × 10^930 | 4.4 × 10^939 | 4.3 × 10^948 | 4.1 × 10^958 | 7.5 × 10^967 | 1.2 × 10^977 | 1.6 × 10^986 | 7.2 × 10^995 | 5.3 × 10^1004 | 1.9 × 10^1014 |
| 66 | 3.1 × 10^1023 | 6.6 × 10^1032 | 1.2 × 10^1042 | 3.2 × 10^1051 | 2.3 × 10^1060 | 8.4 × 10^1069 | 1.2 × 10^1079 | 3.6 × 10^1088 | 6.7 × 10^1097 | 9.5 × 10^1106 |
| 76 | 3.9 × 10^1116 | 8.2 × 10^1125 | 8.8 × 10^1134 | 1.3 × 10^1144 | 2.1 × 10^1153 | 6.1 × 10^1162 | 5.7 × 10^1171 | 1.2 × 10^1181 | 1.5 × 10^1190 | 1.8 × 10^1199 |
| 86 | 8.1 × 10^1208 | 5.5 × 10^1217 | 9.3 × 10^1226 | 2.1 × 10^1236 | 1.7 × 10^1245 | 4.6 × 10^1254 | 5.8 × 10^1263 | 3.6 × 10^1272 | 2.5 × 10^1282 | 2.7 × 10^1291 |
| 96 | 2.5 × 10^1300 | 4.6 × 10^1309 | 1.9 × 10^1319 | 1.7 × 10^1328 | 3.1 × 10^1337 | 5 × 10^1346 |  |  |  |  |

From then on each is 1.6 × 10^9 times the one before.

## Daily

Catalog daily.1 uses rule 11 and state 11. It keeps everything of perks.2 and adds goals for each day and prizes for each week. The reasons are in the [high-level design](../../high-level-design.md#daily), the measurements in the [study](../../ideas/daily-study.md).

### What the catalog says

The catalog's entry **daily** names the step that opens Daily, how many goals a day has, how many seconds of income a goal pays, the kinds of goals and the prizes. daily.1 opens with Computer I, has five goals a day, and a goal pays 10 minutes of income.

The kinds, in the order in which they take turns:

<!-- daily-kinds -->
| Kind | Counts | Amount | Offered |
|---|---|---|---|
| Parts | Paid levels of parts | 100 | From Computer I |
| Overclock | Starts of Overclock | 5 | From Computer I |
| Projects | Finished projects | 10, from Orbital Computer I 50 | From Computer I |
| Steps | Steps reached | 1 | From Computer I until the last step |
| Spend | Cycles paid for parts, upgrades, designs and projects | 4 hours of income | From Computer I |
| Jobs | Finished jobs | 10 | From Compute Grid I |
| Upgrades | Paid levels of upgrades, and designs | 50 | From Computer I |
| Operations | Operations made | 4 hours of them | From Computer I |
| Companions | Levels that companions gain | 2 | From General Intelligence I until the last step |
| Outposts | Stages that outposts climb | 10 | From Lunar Grid I |

The prizes:

| Goals finished in the week | 1 | 5 | 10 | 15 | 20 | 25 | 30 |
|---|---|---|---|---|---|---|---|
| Prize | 1 hour | 2 hours | 3 hours | 4 hours | 1 step | 2 steps | 3 steps |

Hours are hours of income. A step is the Insights that the last step reached has paid.

**Income** is always Cycles for each second under normal production, without a running Overclock, as gifts measure it, and Operations likewise. Under rule 11 an amount in hours is fixed when the goal is dealt, and a pay or prize when it is earned.

### The machine's days

**startDaily tells the engine once when a week begins.** Its number is the seconds from now to the next Monday, midnight, where the player is. The state keeps from it the distance between its own seconds and the weeks. Days start every 86,400 machine seconds and weeks every seventh day. A second startDaily is refused, and no decision changes the distance later.

Machine seconds are [credited time](../machine/machine-design.md#position-and-clock). A phone whose clock jumps gains no day, and a time zone changes nothing.

### What the state holds

**daily** exists exactly from state 11 on:

- **goals:** up to five, each with its kind, its amount and how much is done. What is done never exceeds the amount, and a goal with the full amount is finished.
- **done:** how many goals were finished this week.
- **next:** the place in the list of kinds where the next turn begins.
- **prizes:** those that wait to be opened, each with its number of goals and the exact Cycles or Insights.
- **shift:** the distance of the weeks. It is missing until Daily started.

### Taking turns

A kind is **on offer** if its step is reached, its last step is not, today has no goal of this kind, and the machine can fulfill it now:

- **Steps**, **Projects** and **Upgrades** need as many of them left as the goal asks for. An upgrade counts with every level that is left and a design that is on sale as one.
- **Companions** needs a companion, and **Outposts** outposts with enough stages ahead.

The next goal is the first kind on offer from the place **next** on, going round the list once. **next** then stands behind it. A day that finds fewer than five kinds has fewer goals. Computer has seven kinds, and the ending has eight.

**swapGoal** names a goal of today that is unfinished. The next kind takes its place with nothing done, and the kind that left can return in a later turn. Without another kind on offer a swap is refused. A swap costs nothing and can be repeated.

### Counting

Every goal counts from the moment it is dealt. Work of the automation counts like work by hand, and an Overclock that begins on the player's return like one that they start. Free levels of parts and upgrades do not count, because skills would otherwise finish a goal with one purchase. The step that a universe or a stage brings counts as any other step.

Within one machine second the engine first does everything that is due in that second as before. Then it pays finished goals in the order in which they stand:

1. The goal pays its Cycles, and **done** grows by one.
2. If a prize belongs to this number, it joins the waiting ones with its amount.

After that, if the second is the first of a day, the day turns:

1. On the first second of a week every waiting prize is paid, and **done** becomes zero.
2. The goals of the old day go, and five new ones are dealt.

After a decision finished goals are paid the same way. So a goal finished in the last second of a day still counts for that day, and a goal finished in the last second of a week still brings its prize.

Income grows with the pay of a goal only through purchases, so pay never finishes a goal by itself.

### Prizes

**openPrize** names a waiting prize by its number of goals and pays it. Prizes that are not opened lose nothing and gain nothing. The first second of the next week pays them.

Insights of prizes are like those of steps: free to spend, and never counted as steps.

### Effects and quotes

- **goalFinished** names the kind, its number in the week and the Cycles.
- **prize** names its number of goals and the Cycles or Insights, both when opened and when the week paid it.
- Dealing, swapping and starting have no effect of their own. The state shows them.
- The output for the present machine says what a goal would pay now and what each prize would be worth now.

### Entering rule 11

A state of version 10 enters at zero time with no goals, nothing done, no prizes and no shift. Nothing else changes. The app then sends startDaily. Earlier states take their former steps first. Insights that earlier moves paid for passed steps are not paid again.

### How Daily is measured

- **Goals are easy.** On every day after the first two the light player of the study, with four visits of one minute, does at least as much as each kind asks for.
- **Prizes speed the game up a little.** A regular player who finishes every goal and opens every prize reaches the ending up to three days sooner than without, and no step later.
- **Stars come sooner,** never later. With every goal finished thirty stars take about 123 days instead of 176. They are less even than without Daily, because the Insights of a week arrive at once: most take three to five days, and the longest of the thirty took 9.7.

## Season pass

Catalog season.1 uses rule 12 and state 12. It keeps everything of daily.1 and adds the free lane of the [season pass](../../high-level-design.md#season-pass). The measurements are in the [study](../../ideas/season-pass-study.md). In names of data the whole is called **pass**, because "season" alone already means the ranked competition there. The app says Season. The paid lane is not part of rule 12.

### What the catalog says about a season

**A season is data, and nothing about it is written into the app.** The catalog's entry **pass** has two lists:

- **tracks:** the length and the levels that several seasons can share. A track names its weeks, and for every level the goals that it takes and what it pays: seconds of income, steps, or the medal. At most one level gives the medal. **extra** says the same for the rewards that come again and again after the last level. What a level pays stands under **free**, so that a paid lane can stand beside it later.
- **seasons:** each with its ID, its name, its color for surfaces, a lighter one for text, and its track. Their order is the order in which a player meets them.

season.1 has one track, called standard, with these values:

<!-- pass-values -->
| Value | season.1 |
|---|---|
| Weeks | 5 |
| Goals for each of levels 1 to 10 | 2 |
| Goals for each of levels 11 to 50 | 3 |
| Reward of most levels | 1 hour of income |
| Reward of every 5th level | 1 step |
| Reward of level 50 | The medal of the season |
| Goals for one more reward after level 50 | 3 |
| Reward after level 50 | 1 hour of income |
| Seasons | Copper, Cobalt, Jade, Gold, Ruby, Amethyst, Amber, Silver, Emerald, Coral, Opal, Titanium |

Hours and steps are measured as for [Daily](#what-the-catalog-says). 

**The next season of a player is the first one in the list that this player has not had.** Whoever had them all gets the one that is longest ago. So a new season can stand anywhere: at the top everybody meets it next, at the end after all others. A season that runs never changes, see the [release checks](../content/content-design.md).

### What the state holds of a season

**pass** exists exactly from state 12 on:

- **item:** the season of the list that runs.
- **number:** which of this player's seasons it is, counted from 1.
- **goals:** how many goals were finished in this season. The level follows from it.
- **weeks:** how many beginnings of a week are left until the season ends. It is missing until Daily started.
- **rewards:** those that wait, each with its level and the exact Cycles or Insights.
- **medals:** each with its season and its number, the oldest first.
- **played:** the other seasons that this player had, each once, the one longest ago first.

### How a season runs

**The first season begins with Daily.** The list decides at that moment which one it is. A season that begins at the first second of a week lasts the weeks of its track, here five. One that begins within a week lasts for the rest of it and five more, so the first can have up to 41 days. Every later one lasts exactly its weeks.

**Each finished goal counts one,** after it was paid and its prize was laid ready. If that completes a level, its reward joins the waiting ones with the amount of that moment. A medal waits for nothing: it is there at once. After the last level the goals of extra bring one more reward each time. Its level counts on from the last one.

**collectPass pays everything that waits** in the order of the levels. It is refused if nothing waits.

**The first second of a week pays what still waits,** as it does for the prizes of Daily and right after them. So no more than one week's rewards ever wait, and the state stays small. If it is the last beginning of a week of this season, the season ends then: it joins those that were played, the next one begins with its own weeks and no goals, the number grows by one, and the medals stay.

A goal finished in the last second of a season counts for that season, because goals are paid before the week turns.

### Effects and quotes of a season

- **passLevel** names the season and the level reached. Rewards after the last level have none.
- **passReward** names the level and the Cycles or Insights, both when collected and when the week paid it.
- **passEnded** names the season that ended and the level it reached.
- The output for the present machine says for each kind of reward of the season that runs what it would pay now.

### Entering rule 12

A state of version 11 enters at zero time with the first season of the list, no goals, no rewards and no medals. If Daily has started, the season begins at this moment. Goals that were finished before do not count. Earlier states take their former steps first.

### How a season is measured

- **Nobody is late.** The regular player with every reward collected reaches the ending on day 16.6 instead of 17.4 with Daily alone, and no stage later.
- **The last level is within reach.** This player reaches level 50 in four full weeks.


## XP from everything

Catalog season.2 uses rule 13 and state 13. Only the way in which a season fills is new: instead of finished goals it counts **XP**, and nearly everything that a player does gives some. So a season can be finished without Daily, and the first days are worth as much as the late ones. Levels, rewards, medals, weeks and the order of the seasons stay as the [season pass](#season-pass) describes them. The research and the measurements are in the [study](../../ideas/season-xp-study.md).

### What gives XP

<!-- xp-values -->
| Deed | XP | Counts from |
|---|---:|---|
| New stage | 100 | The start |
| New step | 40 | The start |
| Daily goal | 30 | Computer |
| New design | 20 | The start |
| New skill | 10 | The start |
| 10 lab projects | 10 | The start |
| 50 lab projects | 10 | Orbital Computer |
| 5 jobs | 10 | Edge Network |
| 50 jobs | 10 | Orbital Computer |
| Doubled part | 5 | The start |
| Overclock | 3 | The start |
| Challenge | 100 | Quantum Computer |
| New companion | 30 | Artificial Intelligence |
| New outpost | 50 | Orbital Computer |
| 10 outpost stages | 10 | Orbital Computer |
| Universe | 40 | Galactic Intelligence |
| Full star | 100 | Galactic Intelligence |

Every level takes **200 XP**, and so does every reward after level 50. Levels fill from the step **Processor 1** on, which the first session reaches.

The catalog holds all of it. **gains** lists the deeds in the order in which the page shows them, each with its name, its XP, its amounts with the step from which each counts, and the step from which on it cannot happen any more. **from** is the step that opens the levels. A deed with an amount of several, such as ten projects, gives its XP when the tenth is finished.

**Why some deeds count in amounts.** A machine that runs by itself finishes 20 to 40 projects a day in the first week and several hundred after the ending. A fixed value for each one would make the late game worth many times the early one. The amounts grow at Orbital Computer, where those of Daily grow too.

**A skill gives its XP when it is learned.** Exchanging it for the other side of its choice gives none. No rule since tree.1 takes a skill back, so none can be learned twice.

**Buying gives no XP,** because somebody could buy the cheapest part all day. Doubling a part does. **Only an Overclock that the player starts counts,** and its rest of two minutes limits it. There is no limit per day.

### What the state holds of XP

- **xp** takes the place of goals: the XP of this season. The level follows from it.
- **counts:** what was done toward the next XP of a deed that counts several at once. Only what is not zero is there, in the order of the kinds. It goes on into the next season.

### When XP arrives

**The XP of a moment arrives at its end,** after finished goals were paid and their prizes laid ready. Each level that it fills lays its reward ready with the amount of that moment, in their order.

**Before Processor XP only adds up.** At that step every level that it fills is complete at once, so a new player opens the page with two or three rewards waiting. The five weeks still begin with Daily at Computer, because Daily brings the calendar. What was reached until then stays.

**Rewards after the last level add up.** While one waits, the next joins it under its own number. So never more than 51 wait, however long nobody collects.

### Entering rule 13

A state of version 12 keeps its level. Its goals become the XP of the levels that they completed and the same share of the next one, rounded down. That is why the levels of season.2 still say how many goals they took. Waiting rewards, medals, weeks and the seasons played stay. Earlier states begin their first season with no XP. What was done before the entry gives none in either case, because the save does not know in which season it was done.

### How XP is measured

| | Under season.1 | Under season.2 | Without any goal |
|---|---:|---:|---:|
| Regular player reaches Computer after | 10.0 hours | 8.1 hours | 8.1 hours |
| Regular player reaches the ending on day | 16.6 | 16.3 | 17.3 |
| Regular player reaches level 50 on day | not before the ending | 11.8 | 13.5 |
| Light player reaches Computer after | 18.0 hours | 14.3 hours | |
| Light player reaches the ending on day | 19.0 | 18.0 | |
| Light player reaches level 50 on day | not before the ending | 13.0 | |

So the earlier and more frequent rewards make the beginning a little faster and change nothing else. No value had to be lowered for them.

## Checking the pace

A balance simulator plays the published catalog through the engine with a scripted player who buys what adds the most production for its price. Under rule 3 this player also saves for the next milestone and for the parts that a closed design needs, when that is worth more. It counts the different parts, upgrades and designs bought on each day, and the longest time between two that were never bought before. A day is 24 hours from the start, the last one ends with the last stage, and the time from the last new purchase to the last stage counts as a wait. It confirms the high-level design's pace targets before a catalog is published. The regular player starts with 20 minutes and then opens the game seven times a day for three minutes, at 8:00, 10:00, 12:30, 15:00, 18:00, 20:00 and 22:00. The light player starts with 10 minutes and visits four times for one minute, the keen one with an hour and 11 visits of seven minutes. The targets apply to the regular player, and the others show the spread. Under rule 4 a player learns the next skill as soon as the Insights suffice: the lowest place first, then in catalog order, and the first of two. The pace targets hold for this player. **No branch is a trap:** a player who completes one branch first and then goes on as above needs at most a quarter longer for the last stage of the era. Where research plans need a skill, this player learns that skill first. Few people would play for days without automatic research once they see that two Insights bring it, and without it the measurement would show the missing plan instead of the branch. Whether a skill matters is measured with the same player, and its Insights stay unspent. The places below it stay open for this measurement. A later skill that only shortens an interval, such as Faster rhythm, is left out together with the skill that started it, because the game never offers it alone. Leaving out the research plan, or the skill that opens it, means that the player starts every project by hand during a visit. A plan with several projects is no faster than repeating one project and switching in time: it spares the player that attention. The [simulator](../../../engine/balance/simulator.ts) replaced an earlier estimate and agreed with it.

**From rule 5 on one run is not enough.** A stage reached a few seconds after a visit instead of before it delays the next purchase by hours, and over the era that grows to a day. In the trial rounding the prices alone moved the end by a day. Every question is therefore asked on four calendars, with all visits 18 and 6 minutes earlier and later. The mean of the four differences counts. In these comparisons the player looks at the machine once a minute during a visit. The scripted player takes the longest job that ends before the next visit, or the shortest, and the Breakthrough that comes first in the catalog. Under rule 7 this player takes the first result of each pair as soon as it can be paid, keeps it, and otherwise trains whoever is on the offer. Leaving out a skill keeps its Insights unspent from the moment it would have been learned.

## Extension boundaries

Stochastic drops require a new rule version and catalog validation. Outposts and universes are summaries: they take no share of the machine and hold no worlds of their own. No rule may allocate full player machines inside another one. A stochastic rule must declare a portable versioned sequence and draw order before it can enter replay. The seed for a ranked run is server-owned. The foundation has no random rewards.

[Engine selection and feasibility protocol](decisions/portable-engine.md) owns the candidate comparison, ABI and adoption gate.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Calculation ownership | One portable operation contract | Host-specific game services | The storage and HTTP layer survive an engine change. |
| Precision | Integer arithmetic with carried residues | Binary floating point or rounding on every update | Interval partitioning stays exact across devices. |
| Time | Event boundaries | Frame stepping | Offline cost follows real decisions. |
| Milestone time | Computed crossing tick | Record when the interval is next evaluated | Provenance must not depend on when somebody opened the app. |
| Away allowance | Fixed when the absence opens | Apply the newest catalog at once, or the larger of the two | The player left under one rule. A balance change cannot remove or extend income partway through. |
| Large numbers | Speed and, under rules 2 to 5, price level multiply at each stage | Prices that rise by a percentage for each level, or larger base rates | Levels stay readable, saves with hundreds of levels remain playable, and arriving at a stage is an event. |
| Saved Cycles at a stage, rules 2 to 5 | Multiplied with prices | Leave the balance alone, or grant a fixed amount | Saving up just before a stage costs the player nothing. |
| Factors in the state | Banked when a stage is reached | Recalculate from the unlocks and the present catalog | A later catalog cannot take back a multiplier that a player already has. |
| Production | The sum of all parts | The scarcest part, or the product of the sections | The scarcest part makes most purchases worthless until others follow. A product would need every price to be designed again. In a sum each purchase adds a fixed, readable amount. |
| Power on arrival | Grant as many supplies as the machine has cores | Start everyone at one supply | Reaching Adder raises production at once, and the first regulator is worth buying. |
| Three sections | One for each kind of part, with its upgrades | One long list, or sections by kind of effect | An upgrade stands beside the parts it improves. |
| Upgrade prices | Level cubed, with a last level | A percentage more for each level, or no last level | Whole numbers stay exact, the first levels are cheap, and an upgrade stays worth comparing with one more part. |
| Longer Overclock | A level adds a minute, also to a running Overclock and while away | A stronger Overclock, or a shorter wait for the next | Starting it before leaving becomes a habit worth having. The other two hardly change a day with short visits. |
| Heat | Limits paid time away | A brake on production, or a limit on Overclock | It creates a choice between nights and speed instead of one more bar to fill. |
| What a season is | An entry of the list with its name, colors and track. The save keeps its ID and the IDs of those before | One shape for all seasons with a list of names. A copy of the whole season in every save. A season by the calendar | A new season is one entry, may have its own levels, and can stand anywhere. With only a number in the save, a new entry in the middle would change what older numbers mean. A copy would grow every save and could never be corrected. |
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
| Prices at a stage | Fixed from rule 6 on. A stage multiplies speed by 10 | Prices that rise by 80 while speed rises by 100, a gentler rise, or a stage that only opens things | A price that follows the stage takes back most of what the stage gives. With 3 times several items matter by only 3%, with 100 times upgrades reach their limit. |
| Entering fixed prices | A new speed, with parts that more than make up for it | Lower goals for old saves, or keep the old rules for them | Two lists would have to be kept for ever. Without extra parts a step could come up to eight hours later. |
| Insights | Earned total less the costs kept | A balance that goes up and down | A rebuild cannot create or lose any. |
| Rebuild | One decision with the whole new tree | Take back first, then learn one by one | No moment exists in which the machine is weaker than before and after. |
| Choosing what to order | Designs, cheap upgrades, then parts in equal shares | Whatever adds most for its price | A player can predict it. The best choice needs an estimate for every kind of bonus, and in the trial it gained a regular player only a few percent. |
| When automation acts | At fixed amounts of paid time away | As soon as something is affordable | The work for one absence is bounded, and a return can be explained in a few lines. |
| Levels of upgrades | May compound, for each upgrade that says so | Always add up, or a rule version of its own | Added levels fade while their price rises. A new rule version would need a new state and a move of every save for one optional field. Older apps never see such a catalog, because it names the first build that knows the field. |
| Numbers of parts | Exact amounts without a practical limit | Much steeper prices | Steeper prices would change every machine that exists, and a purchase would soon add too little to see. |
| Size of a job | Normal production, Overclock twice | All Operations, or a clock | All Operations make a job end within minutes while away. A clock would ignore a stronger machine. |
| Pay of a job | What the machine earns alone | The present rate, or a fixed amount | The present rate during a visit is a hundredth of what the machine makes in a day. A fixed amount is too much on one day and nothing on the next. |
| Offers | Follow from the finished jobs | Stored offers, or chance | Two devices without a connection show the same three. |
| Cancelling a job | Not possible | Possible, with or without pay | A job takes nothing and always ends. Cancelling would need a rule against trying out offers. |
| Designs | Up to two effects | One effect with a larger bonus | With four sections one of them is rarely more than half of production, so a bonus for it alone fades. |
| Choice of a Breakthrough | Follows from what is finished and chosen | A stored number of choices | The two can never disagree. |
| Second lab | May work on the same project | Only on another one | Once all other projects end, a second lab without work would be a purchase for nothing. |
| Shape of a branch from rule 5 on | One skill that opens two paths, one of them ending in the choice | A row of four with a choice at its end, a free net of skills | The player chooses a direction from the second skill on, and one line shows what opens what. Every skill keeps an old opener, so no save changes. |
| Effects of companions | Always, from the arrival on | A team with places | A newcomer would sit on a bench and give nothing, and swapping before every absence would be the best way to play. |
| Training | Lessons from finished jobs | Time, Cycles, or work with a bar of its own | Choosing a job is one tap that exists already. Time would let an absence of a month finish many levels. |
| Face of an offer | Follows from finished jobs, and the decision names the companion | The three with the fewest lessons, or a free choice of nine | The first would hide a favorite for days. The second adds a second choice to every job. |
| Choosing a job while all slots are busy | One choice waits | A list, or cancelling a running job | One is enough until the next visit. A list would be one more thing to look after. |
| Results of a pair | One of two, with a free exchange at each stage | One result, so that a pair is only a payment | The four pairs are the decisions that give a machine its character. |
| Lab time of Pulse | At the start of Overclock | While Overclock runs | A rate for projects would need a stop on every second of an absence. |
| Growth of an outpost | Hours in which the machine runs | Operations | A machine that is far ahead would finish every outpost at once. |
| Growth of a universe | A published amount of Operations | Hours, or an amount that follows the present production | With hours nothing that the player buys brings a universe closer. An amount that follows production would rise with every purchase. |
| Amounts of universes | Measured star by star, then one factor | One factor from the start | One factor ignores what outposts add by themselves. In a model universes then took minutes after a few weeks. |
| Factor of a universe | Multiplies the speed of the machine | A bonus that is counted from the number of universes | A bonus that is worked out from thousands of universes would make every evaluation slower, and a later catalog could take it back. |
| Gift of a law | Marks that add up, hearts that multiply | Everything multiplies, or everything adds up | If all marks multiplied, the laws would outgrow the factors of the universes. If hearts only added up, the tenth would hardly be felt. |
| More strength from Two suns | A factor of its own while Overclock runs | A stronger Overclock | The strength of Overclock is a whole number in points and would be too large after about half a year. |
| No dark line before a law opens | A lit line repeats | Begin the next star, or wait | Two unfinished stars would confuse, and a wait gives nothing. |
| At the largest amount | The machine stops growing | The engine refuses to count | A refused save can never be played again. |
| Production of an outpost | A share of a share for 20 stages, then equal shares | Always one or the other | Equal shares alone would make the last stages of the first layer hardly noticeable. Shares of shares without an end would run away within months. |
| Strength of a leader | An equal share for each stage, apart from its own effect | A factor on the effect, or more levels | A factor on the effect of Void is worth twice as much as one on the effect of Dynamo, and one on Chorus next to nothing. |
| Push of a job | The longest time it could take when it starts | Its full length, or a part of it | See [Pushes](#pushes). |
| Target of a push | Decided when the job ends | Decided when it starts | Leaders can change in between, and an outpost can be finished. |
| Cheaper upgrades by Atlas | Cycles back | Lower prices | A purchase carries its exact price. Two devices with different levels would refuse each other's purchases. |
| Openers of a place from rule 10 on | A list, all of them needed | One opener, or any one of several | A crown stands for a whole branch. With one opener it would ask for half of it. |
| Strength of a crown level | Multiplies | Adds to the level before | Added levels fade, and a crown has no last one. |
| Price of a crown level | A quarter more each time | The same price, or double | At one price levels would run away with the stars. Doubled prices end them after a few. |
| Free parts | Brought by a purchase, at no change to its price | Half the price | Half the price is a number in a row. A second part is seen and moves the next doubling closer. |
| Gifts such as Opening party | Paid at the moment, reckoned as what the machine earns alone | A share of the present rate | The rate under Overclock is many times higher. Everybody would wait with a purchase until it runs. |
| Every fifth job | Follows from the finished jobs | Chance | Two devices without a connection agree, and nobody loses a bet. |
| Higher pay for passed steps | The difference is paid once | Only for steps to come | Who came first would be behind those who start today. |

## Open Questions & Future Decisions

Rust is the selected engine. Its use in production still depends on the measurements that need an iPhone and a staging Worker, see [the engine decision](decisions/portable-engine.md). Seasons use neither time away nor automation, so a season under rule 4 or 5 needs a catalog without skills that only help there. Infinite is the last era that is planned. A later one requires new data and approval. Selling Insights needs a decision of its own, because the [store design](../commerce/commerce-design.md) forbids a production bonus.

## Relies on

- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-PUB-004) — Consumes approved prices, caps and effect definitions. Pinned by `engine/test/contract.test.ts › the engine is tested with the published foundation rules`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently, Time as input, and Every purchase improves the machine.
