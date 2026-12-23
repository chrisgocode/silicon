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
| quote | Same state and catalog, one proposed action at the current state time | Price, changed effective rate and rejection reason. Under rule 1 also the limiting resource. Under rule 2 also the present rate, the share of production that each part makes before and after, and for a purchase the largest number of levels the balance can pay for. The proposal carries no price. No elapsed time or side effects |

Each input is a UTF-8 JSON value with the public contract's SimulationState, Catalog and LocalEvent shapes. The host removes transport metadata, supplies only validated timing, and attaches a versioned execution context. Execution context includes mode (solo, season or benchmark), rule ID, initial tick, target tick, event allowance, prior continuation and trusted grant references. A continuation binds input digest, state, next event index, elapsed position, residual cap, scheduler phase and effect ordinal. Accept only host-stored continuations. One engine build serves every supported rule version and picks the rules from the catalog. Adding a version leaves the output bytes of the earlier ones unchanged. No portable pointer, wall clock, database, filesystem, network, locale, random source or asynchronous callback enters the engine.

Return a discriminated result. **complete** includes state and ordered effects. Each effect has source ID, kind, stable target ID, tick, ordinal and exact delta or granted level. **yield** includes a continuation and effects already staged. **reject** carries input index and one of insufficientCycles, maxLevel, cooling, slotBusy, locked or priceChanged. When several apply, return the first of locked, maxLevel, slotBusy, cooling, priceChanged and insufficientCycles. **fault** covers versionMismatch, malformed, numericLimit, invalidState or exhaustedMemory. Discard partial publication on rejection or fault. A host may resume staged work on yield. An evaluation without a state creates a new machine from the catalog. An automatic research start uses the ID repeat, the research item and the level, joined by periods, under every rule version. A trap is a host failure. Never publish its partial output.

Use canonical JSON per [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) for cross-target comparison and request fingerprints. No floats, duplicate keys, exponent notation or ambiguous integer conversions. Amounts are canonical unsigned base-10 strings of up to 256 digits. All numeric JSON fields are integers within the interoperable range. IDs in the simulation use ASCII. A SHA-256 digest from a standard library covers the canonical payload excluding its digest. A digest identifies bytes and does not authorize a grant.

## Settlement and arithmetic

Ticks count whole seconds from the machine's creation. The host carries subsecond elapsed fractions across callbacks. Time never moves backward. Accumulate exact **milli-units** internally. State exposes whole Operations and Cycles plus separate residues from 0 through 999. Prices always consume whole Cycles. For a constant interval, add rate in milli-units times credited seconds to the prior residue. Divide by 1,000 with floor and persist the remainder. Use arbitrary precision intermediates, check the persisted bound before commit and fail closed on overflow. Sum bonus points within a category. Multiply the resulting rational factors across categories and floor once to a milli-unit rate. Display abbreviations never enter prices, replays or comparisons.

At tick t first integrate the preceding half-open interval. Expire boosts, finish due jobs ordered by slot then start ID, evaluate milestones, run eligible automation in stable priority order, then process manual decisions in journal order. A due milestone is granted once by feature and threshold. Re-evaluate unlocks after each decision.

**Milestone boundaries.** A threshold crossing is a scheduled boundary like a job completion. Let M be the threshold, A the settled total including its residue and R the positive rate per second, all in milli-units. The crossing is ceil((M − A) / R) seconds ahead unless an earlier boundary changes the rate. Compute it again after every rate change. Record the unlock at that tick. A threshold already met on entry to the interval is due at the current tick. At a zero rate there is no crossing. Thresholds reached on the same tick apply in catalog order. A research unlock comes before a stage unlock. An unlock from a threshold uses the unlocked feature's stable ID as its source. It never uses the event, upload or evaluation that revealed it. Splitting an interval, resuming a chunk or returning later cannot change the tick or source.

Automatic research that lacks funds sleeps until the earliest whole funded tick or another rate change. A manual change to automation schedules its first check next tick. Search for the next boundary analytically. Skip constant spans in one step. Never run an automation loop without advancing time or decreasing a finite budget.

The away cap limits income, not passage of time. Under rule 2 the allowance is the catalog's base plus the time that the owned coolers add. A project or cooldown can finish after a cap. Already authorized automation can spend existing funds while capped. An absence opens at its first positive away interval. At that tick, copy the allowance in force into the state beside the seconds used. Those two values govern income until the absence ends. A split, chunk, wait or catalog migration preserves both. A new catalog's allowance, higher or lower, starts with the next absence. Remove the record when a positive active interval or a manual decision ends the absence. A manual decision is any journal event other than a wait marker. A migration is not one. Each timed effect has a unique source. Arriving at an already-settled tick cannot fire it again.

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

### Checking the pace

A balance simulator plays the published catalog through the engine with a scripted player who buys what adds the most production for its price. It confirms the high-level design's pace targets before a catalog is published. The regular player starts with 20 minutes and then opens the game seven times a day for three minutes, at 8:00, 10:00, 12:30, 15:00, 18:00, 20:00 and 22:00. The light player starts with 10 minutes and visits four times for one minute, the keen one with an hour and 11 visits of seven minutes. The targets apply to the regular player, and the others show the spread. Leaving out the research plan means that the player starts every project by hand during a visit. A plan with several projects is no faster than repeating one project and switching in time: it spares the player that attention. The [simulator](../../../engine/balance/simulator.ts) replaced an earlier estimate and agreed with it.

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
| Rule versions | One engine for both | Freeze the old engine as a second library | Old histories need one build that is tested against the published cases of both. |

## Open Questions & Future Decisions

Rust is the selected engine. Its use in production still depends on the measurements that need an iPhone and a staging Worker, see [the engine decision](decisions/portable-engine.md). Eras after Machines require new data and approval before their mechanics become active.

## Relies on

- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-PUB-004) — Consumes approved prices, caps and effect definitions. Pinned by `engine/test/contract.test.ts › the engine is tested with the published foundation rules`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently, Time as input, and Every purchase improves the machine.
