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
- [ ] **ECO-CON-021**: When a host calls quote for an allowed action under rule 3, the engine shall return, for the machine before and after the action, the Operations and Cycle rates, the share of base throughput of each part, the Operations and Cycle rates during paid time away without Overclock, the away allowance, the full length and both factors of Overclock, the share of part prices that is left after discounts and the share of research time that is left.
- [ ] **ECO-CON-022**: When a host calls quote for the start of a project under rule 3, the engine shall return the seconds that the level would take.
- [ ] **ECO-CON-023**: When a host calls quote for an allowed action under rule 3, the engine shall return the bonus that each growing design of the catalog has, or would have if it were owned, before and after the action.

## Numbers

- [x] **ECO-NUM-001**: The engine shall encode state, catalogs, events and results as RFC 8785 canonical JSON.
- [x] **ECO-NUM-002**: If input contains a duplicate key, fraction, exponent or non-canonical amount, then the engine shall return a malformed fault.
- [x] **ECO-NUM-003**: The engine shall represent each amount as a canonical unsigned decimal string of at most 256 digits.
- [x] **ECO-NUM-004**: If a result would exceed the amount limit in ECO-NUM-003, then the engine shall return a numericLimit fault and leave the supplied state unchanged.
- [x] **ECO-NUM-005**: When settling a constant-rate interval, the engine shall multiply the rate in milli-units by the credited seconds, add the prior remainder, credit whole units and keep the new remainder from 0 through 999.
- [x] **ECO-NUM-006**: The engine shall charge every price in whole Cycles.
- [x] **ECO-NUM-007**: When calculating a production rate under rule 1 or 2, the engine shall add bonuses within each category, multiply across categories and round down once to a whole milli-unit.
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

- [x] **ECO-AWAY-001**: When a solo machine enters a positive away interval with no absence open, the engine shall open an absence and copy into it the away allowance in force, which ECO-PART-013 extends under rule 2 and ECO-AWAY-008 under rule 3.
- [x] **ECO-AWAY-002**: While a solo absence is open, the engine shall credit Operations and Cycles for no more seconds than the allowance stored with that absence.
- [x] **ECO-AWAY-003**: While a solo absence is past its allowance, the engine shall continue to advance jobs, boosts, cooldowns and authorized automation.
- [x] **ECO-AWAY-004**: When a solo absence spans a wait marker, chunk boundary, continuation or catalog migration, the engine shall keep the same allowance and seconds used.
- [x] **ECO-AWAY-005**: When a positive active interval or a manual decision occurs, the engine shall end the open solo absence.
- [x] **ECO-AWAY-006**: When a new catalog changes the away allowance during a solo absence, the engine shall apply the new allowance only to an absence that opens later.
- [x] **ECO-AWAY-007**: Where the execution mode is season, the engine shall credit all elapsed time without an away allowance.
- [ ] **ECO-AWAY-008**: When a solo absence opens under rule 3, the engine shall set its allowance to the catalog's away seconds plus the seconds banked by everything that raises awaySeconds.
- [ ] **ECO-AWAY-009**: Where the execution mode is season, the engine shall apply no away factor of rule 3.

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
- [x] **ECO-RES-012**: When automatic research starts a level under any rule version, the engine shall use the start ID repeat.{item}.{level}, such as repeat.parallelism.2.

## Rule versions

- [x] **ECO-VER-001**: The engine shall evaluate every history under the rule version that its pinned catalog names.
- [x] **ECO-VER-002**: When given any published foundation.1 case, an engine that supports rule 2 shall return the same bytes as the engine that supported only rule 1.
- [x] **ECO-VER-003**: If a version 2 state is evaluated with a rule 1 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-004**: If an event has an action, item or field that its catalog's rule version does not define, then the engine shall return a malformed fault.
- [x] **ECO-VER-005**: The machines.1 catalog shall contain the start values, stages, parts, upgrades, projects, boost and plan stage given in the economy design under Machines rules.
- [x] **ECO-VER-006**: When creating a machine from machines.1, the engine shall start it at tick zero with one core, one memory bank, no power supplies, no coolers, no upgrades, 100 Cycles, zero Operations, speed 1, price level 1, no research and no plan.
- [ ] **ECO-VER-007**: When given any published case of foundation.1 or machines.1, an engine that supports rule 3 shall return the same bytes as the engine that supported only rules 1 and 2.
- [ ] **ECO-VER-008**: If a version 3 state is evaluated with a rule 1 or rule 2 catalog, then the engine shall return a versionMismatch fault.
- [ ] **ECO-VER-009**: If a host calls quote for a version 1 or version 2 state with a rule 3 catalog, then the engine shall return a versionMismatch fault.
- [ ] **ECO-VER-010**: The machines.2 catalog shall contain the start values, parts, milestones, upgrades, designs, projects, boost, plan stage and stages given in the economy design under Designs rules and in what they keep from the Machines rules.
- [ ] **ECO-VER-011**: When creating a machine from machines.2, the engine shall start it at tick zero with one core, one memory bank, no power supplies, no upgrades, no designs, 100 Cycles, zero Operations, speed 1, price level 1, no research and no plan.

## Stages under rule 2

- [x] **ECO-STAGE-001**: When a rule 2 machine reaches a stage, the engine shall multiply its speed by the stage's speed factor.
- [x] **ECO-STAGE-002**: When a rule 2 machine reaches a stage, the engine shall multiply its price level by the stage's price factor.
- [x] **ECO-STAGE-003**: When a rule 2 machine reaches a stage, the engine shall multiply its Cycle balance, including the remainder, by the stage's price factor.
- [x] **ECO-STAGE-004**: When a rule 2 machine with a research plan reaches a stage, the engine shall multiply the plan's ceiling by the stage's price factor.
- [x] **ECO-STAGE-005**: When a rule 2 machine reaches a stage, the engine shall credit all time through that tick at the rate that held before the stage.
- [x] **ECO-STAGE-006**: When a rule 2 machine reaches several stages on one tick, the engine shall apply every change of one stage before the next, in catalog order.
- [x] **ECO-STAGE-007**: When a rule 2 machine reaches the stage that opens power, the engine shall raise its power supplies to the number of its cores, and shall leave a larger number unchanged.
- [x] **ECO-STAGE-008**: When a stage raises the number of power supplies, the engine shall emit an effect of kind grant with the stage as its source, supply as its target and the new number of supplies as its level.
- [x] **ECO-STAGE-009**: When a rule 2 machine reaches a stage, the engine shall leave the paid price, due tick and bonus of a running project and the end and cooldown of Overclock unchanged.
- [x] **ECO-STAGE-010**: The engine shall apply the factors of each stage at most once in a machine's history.
- [x] **ECO-STAGE-011**: When the factors of a rule 2 stage are applied, the engine shall emit that stage's unlock or advance effect without a Cycles amount.
- [x] **ECO-STAGE-012**: When reaching a stage would need more power supplies than the catalog limit under ECO-STAGE-007, the engine shall grant them all.
- [ ] **ECO-STAGE-013**: When a rule 3 machine reaches a stage, the engine shall meet every requirement from ECO-STAGE-001 to ECO-STAGE-012 (what reaching a stage does) as for a rule 2 machine.

## Parts under rule 2

- [x] **ECO-PART-001**: While a rule 2 machine runs, the engine shall set base throughput to the sum of what its cores, its memory and, once the stage that opens power is reached, its power supplies contribute.
- [x] **ECO-PART-002**: The engine shall calculate the contribution of a rule 2 machine's power supplies as their number times the catalog's supply rate times 10,000 plus its efficiency points, divided by 10,000, without rounding, before the upgrades of ECO-UP-003 (upgrades of a part).
- [x] **ECO-PART-003**: When calculating the Operations or Cycle rate of a rule 2 machine, the engine shall multiply base throughput by 10,000 plus the production points, divide by 10,000, multiply by speed and by that resource's Overclock factor, and round down only once, to a whole milli-unit.
- [x] **ECO-PART-004**: When a host calls quote for an allowed action under rule 2, the engine shall also return the machine's present rates.
- [x] **ECO-PART-005**: When a player buys levels of core, memory or power supply under rule 2, the engine shall charge for each level the part's base price times the square of the level before it times the price level.
- [x] **ECO-PART-006**: When a player buys coolers under rule 2, the engine shall charge for each cooler the base price times the square of the new cooler level times the price level.
- [x] **ECO-PART-007**: If the balance cannot pay for every level of a rule 2 purchase, then the engine shall reject the whole purchase with insufficientCycles.
- [x] **ECO-PART-008**: When a rule 2 purchase succeeds, the engine shall emit one purchase effect with the total price and the final level.
- [x] **ECO-PART-009**: If a rule 2 purchase would raise a part, cooler or upgrade above its catalog limit, then the engine shall reject the whole purchase with maxLevel.
- [x] **ECO-PART-010**: If a player buys a part, cooler or upgrade whose opening stage a rule 2 machine has not reached, then the engine shall reject the purchase with locked.
- [x] **ECO-PART-011**: If a rule 2 purchase names fewer than 1 or more than 1,000 levels, then the engine shall return a malformed fault.
- [x] **ECO-PART-012**: When a host calls quote for an allowed rule 2 purchase, the engine shall return the largest number of levels of that part, cooler or upgrade that the balance can pay for, up to 1,000 and up to its limit.
- [x] **ECO-PART-013**: When a solo absence opens under rule 2, the engine shall set its allowance to the catalog's away seconds plus the owned coolers times the catalog's cooler seconds.
- [x] **ECO-PART-014**: When the worked example under Entering from foundation.1 in the economy design is evaluated, the engine shall return every balance, rate, price and supply count that the example states.
- [x] **ECO-PART-015**: When a host calls quote for an allowed action under rule 2, the engine shall return, for the machine before and after the action, the share of base throughput that each part contributes, in basis points rounded down, and shall list power only once the stage that opens it is reached.
- [x] **ECO-PART-016**: When a player starts a ready Overclock under rule 2, the engine shall multiply Operations and Cycle production by the catalog's boost factors for the time that ECO-UP-006 sets, at no cost.
- [x] **ECO-PART-017**: If a player starts Overclock under rule 2 before the catalog's cooldown has passed since the previous start, then the engine shall reject it with cooling.
- [x] **ECO-PART-018**: When a player buys levels of core, memory, power supply or an upgrade that raises a part or Operations on a machines.1 machine, the engine shall raise its Operations rate.
- [x] **ECO-PART-019**: When a player buys levels of an upgrade that raises Cycles on a machines.1 machine, the engine shall raise its Cycle rate.
- [x] **ECO-PART-020**: When a project level completes on a machines.1 machine, the engine shall raise its Operations and Cycle rates.
- [ ] **ECO-PART-021**: When a player buys a part, upgrade or design under rule 3, the engine shall meet ECO-PART-007 (all or nothing), ECO-PART-008 (one purchase effect), ECO-PART-009 (last level), ECO-PART-010 (opening stage) and ECO-UP-002 (banked bonus) as for a rule 2 machine.
- [ ] **ECO-PART-022**: If a rule 3 purchase names fewer than 1 level, then the engine shall return a malformed fault.
- [ ] **ECO-PART-023**: When a host calls quote for an allowed rule 3 purchase, the engine shall return the largest number of levels that the balance can pay for, up to the limit of what is bought and without another bound.

## Upgrades under rule 2

- [x] **ECO-UP-001**: When a player buys levels of an upgrade under rule 2, the engine shall charge for each level n the upgrade's base price times n raised to its price power times the price level.
- [x] **ECO-UP-002**: When a player buys levels of an upgrade under rule 2, the engine shall add the bonus that the catalog in force states for each level to the points banked for that upgrade.
- [x] **ECO-UP-003**: While a rule 2 machine runs, the engine shall multiply the contribution of cores, memory and power supplies each by 10,000 plus the points of the upgrades that raise that part, divided by 10,000, without rounding.
- [x] **ECO-UP-004**: While a rule 2 machine runs, the engine shall multiply its Operations rate by 10,000 plus its Operations points, divided by 10,000, before the rounding of ECO-PART-003 (one rounding per rate).
- [x] **ECO-UP-005**: While a rule 2 machine runs, the engine shall multiply its Cycle rate by 10,000 plus its Cycle points, divided by 10,000, before the rounding of ECO-PART-003 (one rounding per rate).
- [x] **ECO-UP-006**: When a player starts Overclock under rule 2, the engine shall make it last the catalog's boost seconds plus the seconds banked by upgrades that raise Overclock.
- [x] **ECO-UP-007**: When a player buys levels of an upgrade that raises Overclock while Overclock runs, the engine shall move the end of the running Overclock later by the seconds that those levels add.
- [x] **ECO-UP-008**: When a player starts Overclock under rule 2 while it still runs, the engine shall accept the start once the cooldown has passed and set the end to the later of the present end and the end of the new start.
- [x] **ECO-UP-009**: When Overclock is started again while it still runs, the engine shall emit one end effect, at the final end and with the latest start as its source.
- [x] **ECO-UP-010**: When the example under Upgrades in the economy design is evaluated, the engine shall return the prices and rates that the example states.

## Research under rule 2

- [x] **ECO-LAB-001**: When a player starts level n of a project under rule 2, the engine shall charge its base price times n raised to its price power times the price level.
- [x] **ECO-LAB-002**: When a player starts level n of a project under rule 2, the engine shall schedule its completion after the project's seconds times n.
- [x] **ECO-LAB-003**: When a project level completes under rule 2, the engine shall add the job's bonus points to the points banked for that project.
- [x] **ECO-LAB-004**: While a rule 2 machine runs, the engine shall use the sum of the points banked by its production projects as production points and the sum of those banked by its efficiency projects as efficiency points.
- [x] **ECO-LAB-005**: If a player starts a project whose opening stage a rule 2 machine has not reached, then the engine shall reject it with locked.
- [x] **ECO-LAB-006**: If a player starts a rule 2 project beyond its last level, counting a running one, then the engine shall reject it with maxLevel.
- [ ] **ECO-LAB-007**: When a player starts a project under rule 3, the engine shall meet ECO-LAB-001 (price), ECO-LAB-003 (banked bonus), ECO-LAB-005 (opening stage) and ECO-LAB-006 (last level) as for a rule 2 machine.
- [ ] **ECO-LAB-008**: When level n of a project starts under rule 3, the engine shall schedule its completion after the project's seconds times n times every researchTime factor in force, rounded up once.
- [ ] **ECO-LAB-009**: When a purchase or a finished project changes the research time of a rule 3 machine while a project runs, the engine shall multiply the remaining seconds of that project by the new share of research time, divide by the old one and round up.

## Research plans under rule 2

- [x] **ECO-PLAN-001**: While a research plan is set and the slot is free, the engine shall select the first project in the plan that is open, below its last level and not priced above the plan's ceiling.
- [x] **ECO-PLAN-002**: When a project is selected under ECO-PLAN-001, the engine shall start its next level on the first tick with enough Cycles.
- [x] **ECO-PLAN-003**: While the project selected under ECO-PLAN-001 lacks funds, the engine shall start no other project from the plan.
- [x] **ECO-PLAN-004**: When a player sets a research plan, the engine shall make its first automatic check on the next tick.
- [x] **ECO-PLAN-005**: When a player sets a research plan while another is set, the engine shall replace the earlier plan.
- [x] **ECO-PLAN-006**: When a player turns a research plan off, the engine shall leave the current job running.
- [x] **ECO-PLAN-007**: When a player turns a research plan off while none is set, the engine shall accept the decision without changing research, balances or levels.
- [x] **ECO-PLAN-008**: If a player sets a plan with several projects before the stage that opens such plans, then the engine shall reject it with locked.
- [x] **ECO-PLAN-009**: If a player sets a plan with one project that is not open before the stage that opens plans with several projects, then the engine shall reject it with locked.
- [x] **ECO-PLAN-010**: When a player sets a plan after the stage that opens plans with several projects, the engine shall accept projects that are in the catalog but not open yet.
- [x] **ECO-PLAN-011**: If a plan is empty, repeats a project or names one that the catalog does not have, then the engine shall return a malformed fault.
- [x] **ECO-PLAN-012**: When no project in a plan can start, the engine shall keep the plan set.
- [x] **ECO-PLAN-013**: When a stage opens a project while the engine waits for funds for a later project of the plan, the engine shall select again under ECO-PLAN-001 (first possible project).
- [ ] **ECO-PLAN-014**: While a rule 3 machine runs, the engine shall meet every requirement from ECO-PLAN-001 to ECO-PLAN-013 (research plans) as for a rule 2 machine.

## Moving a save from rule 1 to rule 2

- [x] **ECO-ENTER-001**: When a version 1 state is evaluated with a rule 2 catalog, the engine shall convert it to version 2 at the same tick before settling any time.
- [x] **ECO-ENTER-002**: When converting a version 1 state, the engine shall keep its tick, Operations and their remainder, core and memory levels, Overclock and cooldown, open absence and unlock records.
- [x] **ECO-ENTER-003**: When converting a version 1 state, the engine shall keep the Parallelism level, its banked points and a running job as those of the Parallelism project.
- [x] **ECO-ENTER-004**: When converting a version 1 state, the engine shall start from speed 1 and price level 1 and apply each stage the state had already unlocked, in catalog order, as when a machine reaches it.
- [x] **ECO-ENTER-005**: When applying an already unlocked stage under ECO-ENTER-004, the engine shall emit an effect of kind advance and add no second unlock record.
- [x] **ECO-ENTER-006**: When the stages of ECO-ENTER-004 are applied, the engine shall unlock every further stage whose threshold the machine already meets, at the same tick.
- [x] **ECO-ENTER-007**: When converting a version 1 state, the engine shall set no research plan, no coolers and no upgrades.
- [x] **ECO-ENTER-008**: When a version 1 state is converted, the engine shall give the machine production rates no lower than before.

## Bonuses under rule 3

- [ ] **ECO-GAIN-001**: While a rule 3 machine runs, the engine shall set the contribution of a part to the number owned times the part's rate, times 2 for each milestone that number has reached, times the factor of every owned entry that raises that part, without rounding.
- [ ] **ECO-GAIN-002**: While a rule 3 machine runs, the engine shall set base throughput to the sum of the contributions of its cores, its memory and, once the stage that opens power is reached, its power supplies.
- [ ] **ECO-GAIN-003**: When calculating the Operations or Cycle rate of a rule 3 machine, the engine shall multiply base throughput by speed, by the factor of every owned entry that raises production or that resource and, while Overclock runs, by the stored Overclock factor of that resource, and round down only once, to a whole milli-unit.
- [ ] **ECO-GAIN-004**: The engine shall apply each owned upgrade, design and project of a rule 3 machine whose bonus is in points as a factor of its own, of 10,000 plus its points divided by 10,000, or of 10,000 minus its points divided by 10,000 for partPrices and researchTime.
- [ ] **ECO-GAIN-005**: While a rule 3 machine owns a design that grows with a part, the engine shall set the points of that design to its banked bonus for every full step of that part owned, up to the design's highest value.
- [ ] **ECO-GAIN-006**: While a rule 3 machine owns a design that grows with research, the engine shall count one more than the number of finished research levels of all projects.
- [ ] **ECO-GAIN-007**: While a rule 3 machine owns a design that raises levels, the engine shall multiply the points of every owned upgrade that has points, other than one that raises partPrices or researchTime, by the factor of that design, without rounding.
- [ ] **ECO-GAIN-008**: When a rule 3 machine owns at least the number of a part that a milestone names, the engine shall count that milestone for that part, however the parts were obtained.
- [ ] **ECO-GAIN-009**: While a rule 3 machine earns during paid time away in solo mode, the engine shall multiply its Operations and Cycle rates by the factor of every owned entry that raises away, before the one rounding of ECO-GAIN-003 (one rounding per rate).
- [ ] **ECO-GAIN-010**: While a rule 3 machine is active, the engine shall apply no factor of an entry that raises away.
- [ ] **ECO-GAIN-011**: When a player buys levels of a part on a machines.2 machine, the engine shall raise its Operations and Cycle rates.
- [ ] **ECO-GAIN-012**: When a player buys levels of an upgrade or a design, or a project level completes, on a machines.2 machine, the engine shall raise at least one of the Operations rate, the Cycle rate, the income while away, the away allowance and the length or strength of Overclock, or lower part prices or research time.
- [ ] **ECO-GAIN-013**: When the worked example under Designs rules in the economy design is evaluated, the engine shall return every contribution, rate and price that the example states.

## Prices under rule 3

- [ ] **ECO-COST-001**: When a player buys levels of a part under rule 3, the engine shall add for each level the part's base price times the square of the level before it, multiply the sum by the price level and by every partPrices factor in force before the purchase, and round up once.
- [ ] **ECO-COST-002**: When a player buys levels of an upgrade under rule 3, the engine shall charge for each level n the base price times the upgrade's growth divided by 10 to the power n minus 1, rounded down, times the price level.
- [ ] **ECO-COST-003**: When a player buys a design, the engine shall charge its base price times the price level.
- [ ] **ECO-COST-004**: When a rule 3 machine reaches a stage, the engine shall quote every price of an upgrade, design and project as exactly the price before the stage times the stage's price factor, and every price of a part as no more than that.
- [ ] **ECO-COST-005**: When a host calls quote or evaluate for one billion levels of a part under rule 3, the engine shall answer within 100 milliseconds on the project's build computer.

## Designs

- [ ] **ECO-DES-001**: While a machine does not own a design and has not reached its stage or owns fewer of any part than it needs, the engine shall reject its purchase with locked.
- [ ] **ECO-DES-002**: When a player buys a design, the engine shall add it to the owned designs with the bonus that the catalog in force states.
- [ ] **ECO-DES-003**: If a player buys a design that the machine owns, or more than one level of a design, then the engine shall reject the purchase with maxLevel.

## Overclock under rule 3

- [ ] **ECO-OC-001**: When a player starts a ready Overclock under rule 3, the engine shall set its full length to the catalog's boost seconds plus all banked overclockSeconds, times every overclockLength factor, rounded down once, at no cost.
- [ ] **ECO-OC-002**: When a player starts Overclock under rule 3, the engine shall store as its factors the catalog's boost factors times every overclock factor, in basis points and rounded down once each.
- [ ] **ECO-OC-003**: When a purchase or a finished project makes the full length of Overclock greater while Overclock runs, the engine shall move its end later by the difference between the new and the old full length.
- [ ] **ECO-OC-004**: When a purchase or a finished project makes Overclock stronger while it runs, the engine shall raise each stored factor to the value a new start would have, and shall never lower one.
- [ ] **ECO-OC-005**: When a player starts Overclock under rule 3 while it still runs, the engine shall meet ECO-UP-008 (later end) and ECO-UP-009 (one end effect), and shall keep the larger of the present and the new value of each factor.
- [ ] **ECO-OC-006**: If a player starts Overclock under rule 3 before the catalog's cooldown has passed since the previous start, then the engine shall reject it with cooling.

## Moving a save to rule 3

- [ ] **ECO-MOVE-001**: When a version 2 state is evaluated with a rule 3 catalog, the engine shall convert it to version 3 at the same tick before settling any time.
- [ ] **ECO-MOVE-002**: When converting a version 2 state, the engine shall keep its tick, balances and remainders, speed, price level, parts, upgrade levels and points, finished research, running project, cooldown, open absence and unlock records.
- [ ] **ECO-MOVE-003**: When converting a version 2 state, the engine shall turn its coolers, if it has any, into the cooler upgrade with the same level and 900 seconds banked for each.
- [ ] **ECO-MOVE-004**: When converting a version 2 state with a running Overclock, the engine shall keep its end and multiply its factors by 10,000.
- [ ] **ECO-MOVE-005**: When an evaluation or a quote starts from any state with a rule 3 catalog, the engine shall raise the banked bonus of every owned upgrade, design and project to its level, counted up to the catalog's last level, times the catalog's bonus if that is more, and shall never lower one.
- [ ] **ECO-MOVE-006**: When an evaluation or a quote starts from any state with a rule 3 catalog, the engine shall raise the bonus promised by a running project whose level the catalog still has to the catalog's bonus if that is more, and shall never lower it.
- [ ] **ECO-MOVE-007**: When converting a version 2 state, the engine shall apply no stage factor again and shall unlock every further stage whose threshold is met, at the same tick.
- [ ] **ECO-MOVE-008**: When a version 1 state is evaluated with a rule 3 catalog, the engine shall apply ECO-ENTER-001 to ECO-ENTER-007 (moving to rule 2) with the stages of that catalog and then convert the result to version 3 in the same evaluation.
- [ ] **ECO-MOVE-009**: When a version 1 or version 2 state is converted to version 3, the engine shall give the machine production rates, an away allowance and a full length and strength of Overclock no lower than before.
- [ ] **ECO-MOVE-010**: When converting a version 2 state, the engine shall set no research plan.
- [ ] **ECO-MOVE-011**: When an evaluation raises bonuses under ECO-MOVE-005 (banked bonuses), the engine shall leave the end and factors of a running Overclock and the due tick of a running project unchanged.
- [ ] **ECO-MOVE-012**: When an evaluation starts from any state with a rule 3 catalog, the engine shall return its upgrades, designs and research in the order of that catalog.

## Pace

- [x] **ECO-PACE-001**: The balance simulator shall play the published catalog bytes through the shipped engine.
- [x] **ECO-PACE-002**: When the balance simulator plays a catalog that is ready for publication, the regular player defined in the economy design shall reach new stages at the times required by the Pace metric in the high-level design.
- [x] **ECO-PACE-003**: When the balance simulator plays machines.1 and leaves out any one upgrade, coolers, low-power design, pipelining or the research plan, so that the player starts every project by hand, the regular player defined in the economy design shall reach the last stage later by at least the share required by the Pace metric in the high-level design.
- [ ] **ECO-PACE-004**: When the balance simulator plays a rule 3 catalog that is ready for publication and leaves out any one upgrade, design, project or the research plan, the regular player defined in the economy design shall reach the last stage later by at least the share required by the Pace metric in the high-level design.
- [ ] **ECO-PACE-005**: When the balance simulator plays a rule 3 catalog that is ready for publication, the regular player shall buy as many different parts, upgrades and designs on every day until the last stage as the Pace metric in the high-level design requires, and shall wait no longer than it allows for one never bought before or, after the last of them, for the last stage.
- [ ] **ECO-PACE-006**: When the balance simulator plays a rule 3 catalog, its scripted player shall also consider buying up to the next milestone of a part and buying the parts that a closed design needs together with that design.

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
