# Economy · Requirements

Requirements for the [economy design](economy-design.md). “The engine” means the simulation engine on every host. “The host” means the app, the player object or the balance simulator that calls it.

## Engine contract

- [x] **ECO-CON-001**: When a host calls describe, the engine shall return its ABI major version, engine build, supported state formats, supported rule versions, feature flags and buffer limits.
- [x] **ECO-CON-002**: When a host calls evaluate, the engine shall return exactly one of complete, yield, reject or fault.
- [x] **ECO-CON-003**: When an evaluation returns complete, the engine shall include the state at the target tick and every effect in tick and ordinal order.
- [x] **ECO-CON-004**: The engine shall give every effect a source ID, kind, target ID, tick, ordinal and exact delta or granted level, except that ECO-STAGE-011 leaves the balance change of a stage to the catalog.
- [x] **ECO-CON-005**: When an evaluation uses its event allowance before reaching the target tick, the engine shall return yield with a continuation and the effects produced so far.
- [x] **ECO-CON-006**: When a host resumes an evaluation through any number of continuations, the engine shall produce the same final state and effects as one uninterrupted evaluation of the same input.
- [x] **ECO-CON-007**: If a continuation's input digest does not match the supplied input, then the engine shall return a fault.
- [x] **ECO-CON-008**: If an event is not allowed by the pinned rules, then the engine shall return reject with that event's index and one of insufficientCycles, maxLevel, cooling, slotBusy, locked or priceChanged.
- [x] **ECO-CON-009**: If an event's quoted cost differs from the cost under its pinned catalog, then the engine shall reject that event with priceChanged.
- [x] **ECO-CON-010**: If input is malformed, uses an unsupported version, contains an invalid state or exceeds a memory limit, then the engine shall return a fault that names the matching cause.
- [x] **ECO-CON-011**: If an evaluation returns reject or fault, then the host shall publish none of that evaluation's effects.
- [x] **ECO-CON-012**: If the engine traps or panics, then the host shall discard that engine instance and publish none of its output.
- [x] **ECO-CON-013**: When a host calls quote for an allowed action, the engine shall return the price and the resulting effective rates, and under rule 1 the limiting resource.
- [x] **ECO-CON-014**: If a host calls quote for an action that is not allowed, then the engine shall return the reason evaluate would give for rejecting it at the same state and tick.
- [x] **ECO-CON-015**: When a host calls quote, the engine shall leave the supplied state and tick unchanged.
- [x] **ECO-CON-016**: The engine shall use only its call input and shall not read a clock, network, file, locale or source of randomness.
- [x] **ECO-CON-017**: When given identical input bytes, every supported engine build shall return byte-identical canonical output on iOS, in the Worker and in the balance simulator.
- [x] **ECO-CON-018**: If an evaluation's input is larger than 1 MiB, then the engine shall return a fault without evaluating it.
- [x] **ECO-CON-019**: The deployment shall reuse no engine instance for two evaluations at the same time.
- [x] **ECO-CON-020**: When several rejection reasons apply to one event, the engine shall return the first that applies of locked, maxLevel, slotBusy, cooling, priceChanged and insufficientCycles.

## Numbers

- [x] **ECO-NUM-001**: The engine shall encode state, catalogs, events and results as RFC 8785 canonical JSON.
- [x] **ECO-NUM-002**: If input contains a duplicate key, fraction, exponent or non-canonical amount, then the engine shall return a malformed fault.
- [x] **ECO-NUM-003**: The engine shall represent each amount as a canonical unsigned decimal string of at most 256 digits.
- [x] **ECO-NUM-004**: If a result would exceed the amount limit in ECO-NUM-003, then the engine shall return a numericLimit fault and leave the supplied state unchanged.
- [x] **ECO-NUM-005**: When settling a constant-rate interval, the engine shall multiply the rate in milli-units by the credited seconds, add the prior remainder, credit whole units and keep the new remainder from 0 through 999.
- [x] **ECO-NUM-006**: The engine shall charge every price in whole Cycles.
- [x] **ECO-NUM-007**: When calculating a production rate, the engine shall add bonuses within each category, multiply across categories and round down once to a whole milli-unit.
- [x] **ECO-NUM-008**: When the same history is divided into intervals at any whole-second points, the engine shall produce the same balances and remainders as the undivided history.

## Time and ordering

- [x] **ECO-TIME-001**: The engine shall measure time in whole seconds since the machine was created and shall never move a machine to an earlier tick.
- [x] **ECO-TIME-002**: When several changes fall on one tick, the engine shall settle the preceding interval, expire boosts, finish due jobs, apply milestones, run automation and then apply manual decisions, in that order.
- [x] **ECO-TIME-003**: When several jobs are due on one tick, the engine shall finish them by slot and then by start ID.
- [x] **ECO-TIME-004**: When several manual decisions fall on one tick, the engine shall apply them in journal order.
- [x] **ECO-TIME-005**: When a boost expires or a job finishes, the engine shall use the earlier rate through that tick and the new rate only afterward.
- [x] **ECO-TIME-006**: When evaluation resumes at a tick already settled, the engine shall not repeat an effect already produced for that tick.
- [x] **ECO-TIME-007**: While no rate change, timer, milestone, automation check or decision is due, the engine shall settle the whole span in one step.
- [x] **ECO-TIME-008**: When evaluating automation, the engine shall advance time or use part of its finite event allowance on every iteration.

## Milestones

- [x] **ECO-MILE-001**: When production causes Operations to reach a milestone threshold, the engine shall record the unlock at the first whole second on which the settled total meets the threshold.
- [x] **ECO-MILE-002**: When a production rate changes before a predicted milestone tick, the engine shall calculate that milestone tick again from the new rate.
- [x] **ECO-MILE-003**: When a milestone threshold is already met at the start of an evaluation or after a migration, the engine shall record the unlock at the current tick.
- [x] **ECO-MILE-004**: The engine shall grant each feature and threshold pair at most once per machine history.
- [x] **ECO-MILE-005**: When recording a threshold unlock, the engine shall store the unlocked feature's stable ID as its source together with the tick and catalog ID.
- [x] **ECO-MILE-006**: When the same history is evaluated in different chunks or at a later time, the engine shall record the same source and tick for every milestone.
- [x] **ECO-MILE-007**: When several milestones are reached on one tick, the engine shall apply them in catalog order.
- [x] **ECO-MILE-008**: When a research unlock and a stage unlock fall on one tick under rule 1, the engine shall record the research unlock first.

## Away income

- [x] **ECO-AWAY-001**: When a solo machine enters a positive away interval with no absence open, the engine shall open an absence and copy into it the away allowance in force, which ECO-PART-013 extends under rule 2.
- [x] **ECO-AWAY-002**: While a solo absence is open, the engine shall credit Operations and Cycles for no more seconds than the allowance stored with that absence.
- [x] **ECO-AWAY-003**: While a solo absence is past its allowance, the engine shall continue to advance jobs, boosts, cooldowns and authorized automation.
- [x] **ECO-AWAY-004**: When a solo absence spans a wait marker, chunk boundary, continuation or catalog migration, the engine shall keep the same allowance and seconds used.
- [x] **ECO-AWAY-005**: When a positive active interval or a manual decision occurs, the engine shall end the open solo absence.
- [x] **ECO-AWAY-006**: When a new catalog changes the away allowance during a solo absence, the engine shall apply the new allowance only to an absence that opens later.
- [x] **ECO-AWAY-007**: Where the execution mode is season, the engine shall credit all elapsed time without an away allowance.

## Foundation machine

- [x] **ECO-RULE-001**: When creating a machine from foundation.1, the engine shall start at tick zero with one core, one memory bank, 100 Cycles, zero Operations, zero remainders and no research.
- [x] **ECO-RULE-002**: While a foundation.1 machine runs, the engine shall set base throughput per second to the lesser of cores times 8 and memory banks times 12.
- [x] **ECO-RULE-003**: While a foundation.1 machine runs, the engine shall set the base Cycle rate equal to base throughput.
- [x] **ECO-RULE-004**: When reporting the limiting resource of a foundation.1 machine, the engine shall name the smaller capacity, or both when they are equal.
- [x] **ECO-RULE-005**: When a player buys one foundation.1 core, the engine shall charge 40 times the square of the current core level.
- [x] **ECO-RULE-006**: When a player buys one foundation.1 memory bank, the engine shall charge 30 times the square of the current memory level.
- [x] **ECO-RULE-007**: If a foundation.1 purchase would raise cores or memory above level 1,000, then the engine shall reject it with maxLevel.
- [x] **ECO-RULE-008**: When a player starts a ready foundation.1 Overclock, the engine shall triple Operations production and double Cycle production for the next 10 seconds at no cost.
- [x] **ECO-RULE-009**: If a player starts Overclock less than 120 seconds after the previous foundation.1 start, then the engine shall reject it with cooling.
- [x] **ECO-RULE-010**: When a foundation.1 machine first reaches 1,000 Operations, the engine shall unlock Parallelism research and the Logic Gate stage.
- [x] **ECO-RULE-011**: When a foundation.1 machine first reaches 10,000 Operations, the engine shall unlock the Register stage.
- [x] **ECO-RULE-012**: When the worked history in the economy design is evaluated, the engine shall return 40 Operations and 100 Cycles after the purchase at tick 5, 460 Operations and 400 Cycles at tick 20, and a Logic Gate unlock at tick 65.
- [x] **ECO-RULE-013**: When an absence opens under foundation.1, the engine shall set its allowance to 7,200 seconds.

## Research and repeat

- [x] **ECO-RES-001**: When a player starts Parallelism level n under foundation.1, the engine shall charge 200 times n Cycles and schedule completion after 180 times n seconds.
- [x] **ECO-RES-002**: When a Parallelism level completes under foundation.1, the engine shall add 500 basis points to both production rates.
- [x] **ECO-RES-003**: If a player starts research while the only slot is occupied, then the engine shall reject it with slotBusy.
- [x] **ECO-RES-004**: If a player starts Parallelism before its unlock or beyond level 10 under foundation.1, then the engine shall reject it with locked or maxLevel respectively.
- [x] **ECO-RES-005**: While research repeat is enabled under rule 1 and the slot is free, the engine shall start the next level on the first tick with enough Cycles if its price is within the player's ceiling.
- [x] **ECO-RES-006**: When a player enables or changes research repeat under rule 1, the engine shall make its first automatic check on the next tick.
- [x] **ECO-RES-007**: When the next research price under rule 1 exceeds the player's ceiling or the level limit is reached, the engine shall start no further automatic research.
- [x] **ECO-RES-008**: When a player disables research repeat under rule 1, the engine shall leave the current job running.
- [x] **ECO-RES-009**: While research repeat under rule 1 lacks funds, the engine shall schedule its next check at the earliest funded tick or rate change.
- [x] **ECO-RES-010**: If a player enables research repeat under rule 1 before Parallelism is unlocked, then the engine shall reject it with locked.
- [x] **ECO-RES-011**: When a player disables research repeat that is already off under rule 1, the engine shall accept the decision without changing research, balances or levels.
- [ ] **ECO-RES-012**: When automatic research starts a level under any rule version, the engine shall use the start ID repeat.{item}.{level}, such as repeat.parallelism.2.

## Rule versions

- [ ] **ECO-VER-001**: The engine shall evaluate every history under the rule version that its pinned catalog names.
- [ ] **ECO-VER-002**: When given any published foundation.1 case, an engine that supports rule 2 shall return the same bytes as the engine that supported only rule 1.
- [ ] **ECO-VER-003**: If a version 2 state is evaluated with a rule 1 catalog, then the engine shall return a versionMismatch fault.
- [ ] **ECO-VER-004**: If an event has an action, item or field that its catalog's rule version does not define, then the engine shall return a malformed fault.
- [ ] **ECO-VER-005**: The machines.1 catalog shall contain the start values, stages, parts, upgrades, projects, boost and plan stage given in the economy design under Machines rules.
- [ ] **ECO-VER-006**: When creating a machine from machines.1, the engine shall start it at tick zero with one core, one memory bank, no power supplies, no coolers, no upgrades, 100 Cycles, zero Operations, speed 1, price level 1, no research and no plan.

## Stages under rule 2

- [ ] **ECO-STAGE-001**: When a rule 2 machine reaches a stage, the engine shall multiply its speed by the stage's speed factor.
- [ ] **ECO-STAGE-002**: When a rule 2 machine reaches a stage, the engine shall multiply its price level by the stage's price factor.
- [ ] **ECO-STAGE-003**: When a rule 2 machine reaches a stage, the engine shall multiply its Cycle balance, including the remainder, by the stage's price factor.
- [ ] **ECO-STAGE-004**: When a rule 2 machine with a research plan reaches a stage, the engine shall multiply the plan's ceiling by the stage's price factor.
- [ ] **ECO-STAGE-005**: When a rule 2 machine reaches a stage, the engine shall credit all time through that tick at the rate that held before the stage.
- [ ] **ECO-STAGE-006**: When a rule 2 machine reaches several stages on one tick, the engine shall apply every change of one stage before the next, in catalog order.
- [ ] **ECO-STAGE-007**: When a rule 2 machine reaches the stage that opens power, the engine shall raise its power supplies to the number of its cores, and shall leave a larger number unchanged.
- [ ] **ECO-STAGE-008**: When a stage raises the number of power supplies, the engine shall emit an effect of kind grant with the stage as its source, supply as its target and the new number of supplies as its level.
- [ ] **ECO-STAGE-009**: When a rule 2 machine reaches a stage, the engine shall leave the paid price, due tick and bonus of a running project and the end and cooldown of Overclock unchanged.
- [ ] **ECO-STAGE-010**: The engine shall apply the factors of each stage at most once in a machine's history.
- [ ] **ECO-STAGE-011**: When the factors of a rule 2 stage are applied, the engine shall emit that stage's unlock or advance effect without a Cycles amount.
- [ ] **ECO-STAGE-012**: When reaching a stage would need more power supplies than the catalog limit under ECO-STAGE-007, the engine shall grant them all.

## Parts under rule 2

- [ ] **ECO-PART-001**: While a rule 2 machine runs, the engine shall set base throughput to the sum of what its cores, its memory and, once the stage that opens power is reached, its power supplies contribute.
- [ ] **ECO-PART-002**: The engine shall calculate the contribution of a rule 2 machine's power supplies as their number times the catalog's supply rate times 10,000 plus its efficiency points, divided by 10,000, without rounding, before the upgrades of ECO-UP-003 (upgrades of a part).
- [ ] **ECO-PART-003**: When calculating the Operations or Cycle rate of a rule 2 machine, the engine shall multiply base throughput by 10,000 plus the production points, divide by 10,000, multiply by speed and by that resource's Overclock factor, and round down only once, to a whole milli-unit.
- [ ] **ECO-PART-004**: When a host calls quote for an allowed action under rule 2, the engine shall also return the machine's present rates.
- [ ] **ECO-PART-005**: When a player buys levels of core, memory or power supply under rule 2, the engine shall charge for each level the part's base price times the square of the level before it times the price level.
- [ ] **ECO-PART-006**: When a player buys coolers under rule 2, the engine shall charge for each cooler the base price times the square of the new cooler level times the price level.
- [ ] **ECO-PART-007**: If the balance cannot pay for every level of a rule 2 purchase, then the engine shall reject the whole purchase with insufficientCycles.
- [ ] **ECO-PART-008**: When a rule 2 purchase succeeds, the engine shall emit one purchase effect with the total price and the final level.
- [ ] **ECO-PART-009**: If a rule 2 purchase would raise a part, cooler or upgrade above its catalog limit, then the engine shall reject the whole purchase with maxLevel.
- [ ] **ECO-PART-010**: If a player buys a part, cooler or upgrade whose opening stage a rule 2 machine has not reached, then the engine shall reject the purchase with locked.
- [ ] **ECO-PART-011**: If a rule 2 purchase names fewer than 1 or more than 1,000 levels, then the engine shall return a malformed fault.
- [ ] **ECO-PART-012**: When a host calls quote for an allowed rule 2 purchase, the engine shall return the largest number of levels of that part, cooler or upgrade that the balance can pay for, up to 1,000 and up to its limit.
- [ ] **ECO-PART-013**: When a solo absence opens under rule 2, the engine shall set its allowance to the catalog's away seconds plus the owned coolers times the catalog's cooler seconds.
- [ ] **ECO-PART-014**: When the worked example under Entering from foundation.1 in the economy design is evaluated, the engine shall return every balance, rate, price and supply count that the example states.
- [ ] **ECO-PART-015**: When a host calls quote for an allowed action under rule 2, the engine shall return, for the machine before and after the action, the share of base throughput that each part contributes, in basis points rounded down, and shall list power only once the stage that opens it is reached.
- [ ] **ECO-PART-016**: When a player starts a ready Overclock under rule 2, the engine shall multiply Operations and Cycle production by the catalog's boost factors for the time that ECO-UP-006 sets, at no cost.
- [ ] **ECO-PART-017**: If a player starts Overclock under rule 2 before the catalog's cooldown has passed since the previous start, then the engine shall reject it with cooling.
- [ ] **ECO-PART-018**: When a player buys levels of core, memory, power supply or an upgrade that raises a part or Operations on a machines.1 machine, the engine shall raise its Operations rate.
- [ ] **ECO-PART-019**: When a player buys levels of an upgrade that raises Cycles on a machines.1 machine, the engine shall raise its Cycle rate.
- [ ] **ECO-PART-020**: When a project level completes on a machines.1 machine, the engine shall raise its Operations and Cycle rates.

## Upgrades under rule 2

- [ ] **ECO-UP-001**: When a player buys levels of an upgrade under rule 2, the engine shall charge for each level n the upgrade's base price times n raised to its price power times the price level.
- [ ] **ECO-UP-002**: When a player buys levels of an upgrade under rule 2, the engine shall add the bonus that the catalog in force states for each level to the points banked for that upgrade.
- [ ] **ECO-UP-003**: While a rule 2 machine runs, the engine shall multiply the contribution of cores, memory and power supplies each by 10,000 plus the points of the upgrades that raise that part, divided by 10,000, without rounding.
- [ ] **ECO-UP-004**: While a rule 2 machine runs, the engine shall multiply its Operations rate by 10,000 plus its Operations points, divided by 10,000, before the rounding of ECO-PART-003 (one rounding per rate).
- [ ] **ECO-UP-005**: While a rule 2 machine runs, the engine shall multiply its Cycle rate by 10,000 plus its Cycle points, divided by 10,000, before the rounding of ECO-PART-003 (one rounding per rate).
- [ ] **ECO-UP-006**: When a player starts Overclock under rule 2, the engine shall make it last the catalog's boost seconds plus the seconds banked by upgrades that raise Overclock.
- [ ] **ECO-UP-007**: When a player buys levels of an upgrade that raises Overclock while Overclock runs, the engine shall move the end of the running Overclock later by the seconds that those levels add.
- [ ] **ECO-UP-008**: When a player starts Overclock under rule 2 while it still runs, the engine shall accept the start once the cooldown has passed and set the end to the later of the present end and the end of the new start.
- [ ] **ECO-UP-009**: When Overclock is started again while it still runs, the engine shall emit one end effect, at the final end and with the latest start as its source.
- [ ] **ECO-UP-010**: When the example under Upgrades in the economy design is evaluated, the engine shall return the prices and rates that the example states.

## Research under rule 2

- [ ] **ECO-LAB-001**: When a player starts level n of a project under rule 2, the engine shall charge its base price times n raised to its price power times the price level.
- [ ] **ECO-LAB-002**: When a player starts level n of a project under rule 2, the engine shall schedule its completion after the project's seconds times n.
- [ ] **ECO-LAB-003**: When a project level completes under rule 2, the engine shall add the job's bonus points to the points banked for that project.
- [ ] **ECO-LAB-004**: While a rule 2 machine runs, the engine shall use the sum of the points banked by its production projects as production points and the sum of those banked by its efficiency projects as efficiency points.
- [ ] **ECO-LAB-005**: If a player starts a project whose opening stage a rule 2 machine has not reached, then the engine shall reject it with locked.
- [ ] **ECO-LAB-006**: If a player starts a rule 2 project beyond its last level, counting a running one, then the engine shall reject it with maxLevel.

## Research plans under rule 2

- [ ] **ECO-PLAN-001**: While a research plan is set and the slot is free, the engine shall select the first project in the plan that is open, below its last level and not priced above the plan's ceiling.
- [ ] **ECO-PLAN-002**: When a project is selected under ECO-PLAN-001, the engine shall start its next level on the first tick with enough Cycles.
- [ ] **ECO-PLAN-003**: While the project selected under ECO-PLAN-001 lacks funds, the engine shall start no other project from the plan.
- [ ] **ECO-PLAN-004**: When a player sets a research plan, the engine shall make its first automatic check on the next tick.
- [ ] **ECO-PLAN-005**: When a player sets a research plan while another is set, the engine shall replace the earlier plan.
- [ ] **ECO-PLAN-006**: When a player turns a research plan off, the engine shall leave the current job running.
- [ ] **ECO-PLAN-007**: When a player turns a research plan off while none is set, the engine shall accept the decision without changing research, balances or levels.
- [ ] **ECO-PLAN-008**: If a player sets a plan with several projects before the stage that opens such plans, then the engine shall reject it with locked.
- [ ] **ECO-PLAN-009**: If a player sets a plan with one project that is not open before the stage that opens plans with several projects, then the engine shall reject it with locked.
- [ ] **ECO-PLAN-010**: When a player sets a plan after the stage that opens plans with several projects, the engine shall accept projects that are in the catalog but not open yet.
- [ ] **ECO-PLAN-011**: If a plan is empty, repeats a project or names one that the catalog does not have, then the engine shall return a malformed fault.
- [ ] **ECO-PLAN-012**: When no project in a plan can start, the engine shall keep the plan set.
- [ ] **ECO-PLAN-013**: When a stage opens a project while the engine waits for funds for a later project of the plan, the engine shall select again under ECO-PLAN-001 (first possible project).

## Moving a save from rule 1 to rule 2

- [ ] **ECO-ENTER-001**: When a version 1 state is evaluated with a rule 2 catalog, the engine shall convert it to version 2 at the same tick before settling any time.
- [ ] **ECO-ENTER-002**: When converting a version 1 state, the engine shall keep its tick, Operations and their remainder, core and memory levels, Overclock and cooldown, open absence and unlock records.
- [ ] **ECO-ENTER-003**: When converting a version 1 state, the engine shall keep the Parallelism level, its banked points and a running job as those of the Parallelism project.
- [ ] **ECO-ENTER-004**: When converting a version 1 state, the engine shall start from speed 1 and price level 1 and apply each stage the state had already unlocked, in catalog order, as when a machine reaches it.
- [ ] **ECO-ENTER-005**: When applying an already unlocked stage under ECO-ENTER-004, the engine shall emit an effect of kind advance and add no second unlock record.
- [ ] **ECO-ENTER-006**: When the stages of ECO-ENTER-004 are applied, the engine shall unlock every further stage whose threshold the machine already meets, at the same tick.
- [ ] **ECO-ENTER-007**: When converting a version 1 state, the engine shall set no research plan, no coolers and no upgrades.
- [ ] **ECO-ENTER-008**: When a version 1 state is converted, the engine shall give the machine production rates no lower than before.

## Pace

- [ ] **ECO-PACE-001**: The balance simulator shall play the published catalog bytes through the shipped engine.
- [ ] **ECO-PACE-002**: When the balance simulator plays a catalog that is ready for publication, the regular player defined in the economy design shall reach new stages at the times required by the Pace metric in the high-level design.
- [ ] **ECO-PACE-003**: When the balance simulator leaves out any one upgrade, coolers, low-power design, pipelining or the research plan, so that the player starts every project by hand, the regular player defined in the economy design shall reach the last stage later by at least the share required by the Pace metric in the high-level design.

## Engine selection

- [ ] **ECO-PERF-001**: When 1,000 warmed single purchases and quotes run on the oldest supported iPhone, the candidate engine shall finish each native call within 8 milliseconds at the 95th percentile.
- [x] **ECO-PERF-002**: When a staging Worker evaluates 128 ordinary decisions, the candidate engine shall use at most 30 milliseconds of CPU at the 95th percentile.
- [x] **ECO-PERF-003**: When evaluating 365 days with no decisions, timers or automation, the candidate engine shall use one income interval, one more for each milestone crossed and at most one capped interval.
- [x] **ECO-PERF-004**: When packaged for the Worker, the candidate engine shall keep the full Worker bundle at or below 12 MiB uncompressed and startup at or below 500 milliseconds.
- [ ] **ECO-PERF-005**: When eight 128-event requests overlap in staging, the candidate engine shall keep total isolate memory at or below 96 MiB.
- [ ] **ECO-PERF-006**: If a candidate engine fails ECO-CON-017 or any ECO-PERF requirement, then the project shall not use it in production.

## Later rules

- [D] **ECO-EXT-001**: Where a rule version supports nested worlds, the engine shall allocate no more than 10,000 basis points of the parent's capacity across all children.
- [D] **ECO-EXT-002**: Where a rule version supports nested worlds, the engine shall apply each child's return on the next boundary from its state in the prior interval.
- [D] **ECO-EXT-003**: Where a rule version supports random rewards, the engine shall derive every draw from a declared, versioned sequence and draw order.
