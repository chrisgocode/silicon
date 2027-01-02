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
- [x] **ECO-CON-014**: If a host calls quote for an action that is not allowed, then the engine shall return the reason evaluate would give for rejecting it at the same state and tick, with the values of ECO-CON-029 (a job on offer) where that applies.
- [x] **ECO-CON-015**: When a host calls quote, the engine shall leave the supplied state and tick unchanged.
- [x] **ECO-CON-016**: The engine shall use only its call input and shall not read a clock, network, file, locale or source of randomness.
- [x] **ECO-CON-017**: When given identical input bytes, every supported engine build shall return byte-identical canonical output on iOS, in the Worker and in the balance simulator.
- [x] **ECO-CON-018**: If an evaluation's input is larger than 1 MiB, then the engine shall return a fault without evaluating it.
- [x] **ECO-CON-019**: The deployment shall reuse no engine instance for two evaluations at the same time.
- [x] **ECO-CON-020**: When several rejection reasons apply to one event, the engine shall return the first that applies of locked, maxLevel, slotBusy, cooling, priceChanged and insufficientCycles.
- [x] **ECO-CON-021**: When a host calls quote for an allowed action under rule 3, the engine shall return, for the machine before and after the action, the Operations and Cycle rates, the share of base throughput of each part, the Operations and Cycle rates during paid time away without Overclock, the away allowance, the full length and both factors of Overclock, the share of part prices that is left after discounts and the share of research time that is left.
- [x] **ECO-CON-022**: When a host calls quote for the start of a project under rule 3, the engine shall return the seconds that the level would take.
- [x] **ECO-CON-023**: When a host calls quote for an allowed action under rule 3, the engine shall return the bonus that each growing design of the catalog has, or would have if it were owned, before and after the action.
- [x] **ECO-CON-024**: When several rejection reasons apply to one event under rule 4, the engine shall return the first that applies in the order of ECO-CON-020 (locked to insufficientCycles), followed by insufficientInsights.
- [x] **ECO-CON-025**: When a host calls quote for an allowed action under rule 4, the engine shall return everything that ECO-CON-021 to ECO-CON-023 (values before and after, project seconds, growing bonuses) name, and also the number of research slots and the bonus of each growing skill before and after the action.
- [x] **ECO-CON-026**: When a host calls quote for learning a skill that the machine can learn, the engine shall return its cost in Insights and no price in Cycles.
- [x] **ECO-CON-027**: When a host calls quote for a rebuild that the machine can make, the engine shall return the cost in Insights of all skills named and the values of ECO-CON-025 (values under rule 4) after the whole rebuild.
- [x] **ECO-CON-028**: When a host calls quote for an allowed action under rule 5, the engine shall return everything that ECO-CON-025 (values under rule 4) names, for four parts, and the number of jobs that can run at once and the factors of the pay and the speed of jobs, before and after.
- [x] **ECO-CON-029**: When a host calls quote for the start of a job that is on offer, the engine shall return its size, its pay with every bonus in force, the seconds until it is done at the present work rate without Overclock, rounded up and at most the seconds of its length, and the Insights it would pay, and shall return the same values together with the reason slotBusy while no slot is free.
- [x] **ECO-CON-030**: When a host calls quote for a Breakthrough that can be chosen, the engine shall return the values of ECO-CON-028 (values under rule 5) before and after the choice, and no price.

## Numbers

- [x] **ECO-NUM-001**: The engine shall encode state, catalogs, events and results as RFC 8785 canonical JSON.
- [x] **ECO-NUM-002**: If input contains a duplicate key, fraction, exponent or non-canonical amount, then the engine shall return a malformed fault.
- [x] **ECO-NUM-003**: The engine shall represent each amount as a canonical unsigned decimal string of at most 256 digits, of at most 1,024 under rule 8 and of at most 4,096 from rule 9 on.
- [x] **ECO-NUM-004**: If a result under rule 1 to 8 would exceed the amount limit in ECO-NUM-003, then the engine shall return a numericLimit fault and leave the supplied state unchanged.
- [x] **ECO-NUM-005**: When settling a constant-rate interval, the engine shall multiply the rate in milli-units by the credited seconds, add the prior remainder, credit whole units and keep the new remainder from 0 through 999.
- [x] **ECO-NUM-006**: The engine shall charge every price in whole Cycles.
- [x] **ECO-NUM-007**: When calculating a production rate under rule 1 or 2, the engine shall add bonuses within each category, multiply across categories and round down once to a whole milli-unit.
- [x] **ECO-NUM-008**: When the same history is divided into intervals at any whole-second points, the engine shall produce the same balances and remainders as the undivided history.
- [x] **ECO-NUM-009**: If the Cycles, the Operations, the speed or a rate of a rule 9 or later machine would exceed the amount limit in ECO-NUM-003, then the engine shall keep it at the largest amount and shall go on evaluating.
- [x] **ECO-NUM-010**: If lab time that a rule 9 or later machine is paid, or the lab time that it keeps, would exceed 2^53 − 1 seconds, then the engine shall keep it at that number and shall go on evaluating.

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
- [x] **ECO-AWAY-008**: When a solo absence opens under rule 3, the engine shall set its allowance to the catalog's away seconds plus the seconds banked by everything that raises awaySeconds.
- [x] **ECO-AWAY-009**: Where the execution mode is season, the engine shall apply no away factor of rule 3.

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
- [x] **ECO-VER-007**: When given any published case of foundation.1 or machines.1, an engine that supports rule 3 shall return the same bytes as the engine that supported only rules 1 and 2.
- [x] **ECO-VER-008**: If a version 3 state is evaluated with a rule 1 or rule 2 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-009**: If a host calls quote for a version 1 or version 2 state with a rule 3 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-010**: The machines.2 catalog shall contain the start values, parts, milestones, upgrades, designs, projects, boost, plan stage and stages given in the economy design under Designs rules and in what they keep from the Machines rules.
- [x] **ECO-VER-011**: When creating a machine from machines.2, the engine shall start it at tick zero with one core, one memory bank, no power supplies, no upgrades, no designs, 100 Cycles, zero Operations, speed 1, price level 1, no research and no plan.
- [x] **ECO-VER-012**: While a machine runs under rule 4, the engine shall meet every requirement that names a rule 3 machine, state, catalog, purchase or project, except where a requirement that names rule 4 says otherwise.
- [x] **ECO-VER-013**: When given any published case of foundation.1, machines.1 or machines.2, an engine that supports rule 4 shall return the same bytes as the engine that supported only rules 1 to 3.
- [x] **ECO-VER-014**: If a version 4 state is evaluated with a rule 1, rule 2 or rule 3 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-015**: If a host calls quote for a version 1, version 2 or version 3 state with a rule 4 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-016**: The machines.3 catalog shall contain the steps, Insights, skills, goals and stronger designs given in the economy design under Skills rules and, for everything else, the values of machines.2.
- [x] **ECO-VER-017**: When creating a machine from machines.3, the engine shall start it as ECO-VER-011 (start of machines.2) states, with no steps, no Insights, no skills, no rebuild available, orders allowed for parts, upgrades and designs with a reserve of 5,000 basis points, and Logic Gate as its goal.
- [x] **ECO-VER-018**: The machines.4 catalog shall contain the upgrades, goals, limits of parts and skills given in the economy design under Gentler prices and, for everything else, the values of machines.3.
- [x] **ECO-VER-019**: While a machine runs under rule 5, the engine shall meet every requirement that names a rule 2, rule 3 or rule 4 machine, state, catalog, purchase or project, as far as it holds for rule 4, except where a requirement that names rule 5 says otherwise.
- [x] **ECO-VER-020**: When given any published case of foundation.1, machines.1, machines.2, machines.3 or machines.4, an engine that supports rule 5 shall return the same bytes as the engine that supported only rules 1 to 4.
- [x] **ECO-VER-021**: If a version 5 state is evaluated with a catalog of rule 1 to 4, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-022**: If a host calls quote for a state of version 1 to 4 with a rule 5 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-023**: The networks.1 catalog shall contain the parts, milestones, stages, upgrades, designs, projects, branches, jobs, Challenge and Breakthroughs given in the economy design under Networks rules and, for everything else, the values of machines.4.
- [x] **ECO-VER-024**: When creating a machine from networks.1, the engine shall start it as ECO-VER-017 (start of machines.3) states, with no links, no jobs, no Challenge, no Breakthroughs, no lab time left over and automatic jobs on.
- [x] **ECO-VER-025**: If a rule 6 catalog has a stage whose price factor is not 1, or a version 6 state has a price level that is not 1, then the engine shall return a malformed fault for the catalog and an invalidState fault for the state.
- [x] **ECO-VER-026**: When creating a machine from networks.2, the engine shall start it as ECO-VER-024 (start of networks.1) states.
- [x] **ECO-VER-027**: The networks.2 catalog shall contain the goals, factors, prices, needs and strengths given in the economy design under Fixed prices and, for everything else, the values of networks.1.
- [x] **ECO-VER-028**: When given any published case of a catalog of rule 1 to 5, an engine that supports rule 6 shall return the same bytes as the engine that supported only rules 1 to 5.
- [x] **ECO-VER-029**: If a version 6 state is evaluated with a catalog of rule 1 to 5, or a host calls quote for a state of version 1 to 5 with a rule 6 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-030**: The engine shall meet for rule 6 every requirement that names rule 5, except where one that names rule 6 says otherwise.
- [x] **ECO-VER-031**: The engine shall evaluate a rule 7 catalog with a version 7 state, and one of version 1 to 6 that it moves first, by the rules of fixed prices and those of this version.
- [x] **ECO-VER-032**: If a rule 7 catalog has no companions, a rule 5 or 6 catalog has any, or a version 7 state names a companion or a result that the catalog does not have, then the engine shall return a malformed fault for the catalog and an invalidState fault for the state.
- [x] **ECO-VER-033**: The awakening.1 catalog shall contain the companions, pairs, goals, prices, needs and strengths given in the economy design under Awakening rules and, for everything else, the values of networks.2.
- [x] **ECO-VER-034**: When given any published case of a catalog of rule 1 to 6, an engine that supports rule 7 shall return the same bytes as the engine that supported only rules 1 to 6.
- [x] **ECO-VER-035**: If a version 7 state is evaluated with a catalog of rule 1 to 6, or a host calls quote for a state of version 1 to 6 with a rule 7 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-036**: When creating a machine from awakening.1, the engine shall start it as ECO-VER-026 (start of networks.2) states, without companions, results or a next job.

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
- [x] **ECO-STAGE-013**: When a rule 3 machine reaches a stage, the engine shall meet every requirement from ECO-STAGE-001 to ECO-STAGE-012 (what reaching a stage does) as for a rule 2 machine.
- [x] **ECO-STAGE-014**: When a rule 6 machine reaches a stage, the engine shall multiply its speed by the stage's speed factor and shall leave its price level, Cycle balance, remainder, the ceiling of its plan and every running job unchanged.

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
- [x] **ECO-PART-021**: When a player buys a part, upgrade or design under rule 3, the engine shall meet ECO-PART-007 (all or nothing), ECO-PART-008 (one purchase effect), ECO-PART-009 (last level), ECO-PART-010 (opening stage) and ECO-UP-002 (banked bonus) as for a rule 2 machine.
- [x] **ECO-PART-022**: If a rule 3 purchase names fewer than 1 level, then the engine shall return a malformed fault.
- [x] **ECO-PART-023**: When a host calls quote for an allowed rule 3 purchase, the engine shall return the largest number of levels that the balance can pay for, up to the limit of what is bought and without another bound.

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
- [x] **ECO-LAB-007**: When a player starts a project under rule 3, the engine shall meet ECO-LAB-001 (price), ECO-LAB-003 (banked bonus), ECO-LAB-005 (opening stage) and ECO-LAB-006 (last level) as for a rule 2 machine.
- [x] **ECO-LAB-008**: When level n of a project starts under rule 3, the engine shall schedule its completion after the project's seconds times n times every researchTime factor in force, rounded up once.
- [x] **ECO-LAB-009**: When a purchase or a finished project changes the research time of a rule 3 machine while a project runs, the engine shall multiply the remaining seconds of that project by the new share of research time, divide by the old one and round up.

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
- [x] **ECO-PLAN-014**: While a rule 3 machine runs, the engine shall meet every requirement from ECO-PLAN-001 to ECO-PLAN-013 (research plans) as for a rule 2 machine.
- [x] **ECO-PLAN-015**: If a player sets a research plan while none is set and has not learned the skill that the catalog names for plans, then the engine shall reject it with locked.
- [x] **ECO-PLAN-016**: When a rebuild drops the skill that the catalog names for plans, the engine shall turn the research plan off and leave running projects alone.
- [x] **ECO-PLAN-017**: When a player without the skill for plans replaces a research plan that is set, the engine shall meet ECO-PLAN-005 to ECO-PLAN-011 (setting a plan) as if the skill were learned.
- [x] **ECO-PLAN-018**: If a rule 4 catalog names a skill for plans that its tree does not have, then the engine shall return a malformed fault.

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

- [x] **ECO-GAIN-001**: While a rule 3 machine runs, the engine shall set the contribution of a part to the number owned times the part's rate, times 2 for each milestone that number has reached, times the factor of every owned entry that raises that part, without rounding.
- [x] **ECO-GAIN-002**: While a rule 3 machine runs, the engine shall set base throughput to the sum of the contributions of its cores, its memory and, once the stage that opens power is reached, its power supplies.
- [x] **ECO-GAIN-003**: When calculating the Operations or Cycle rate of a rule 3 machine, the engine shall multiply base throughput by speed, by the factor of every owned entry that raises production or that resource and, while Overclock runs, by the stored Overclock factor of that resource, and round down only once, to a whole milli-unit.
- [x] **ECO-GAIN-004**: The engine shall apply each owned upgrade, design and project of a rule 3 machine whose bonus is in points as a factor of its own, of 10,000 plus its points divided by 10,000, or of 10,000 minus its points divided by 10,000 for partPrices and researchTime.
- [x] **ECO-GAIN-005**: While a rule 3 machine owns a design that grows with a part, the engine shall set the points of that design to its banked bonus for every full step of that part owned, up to the design's highest value.
- [x] **ECO-GAIN-006**: While a rule 3 machine owns a design that grows with research, the engine shall count one more than the number of finished research levels of all projects.
- [x] **ECO-GAIN-007**: While a rule 3 machine owns a design that raises levels, the engine shall multiply the points of every owned upgrade that has points, other than one that raises partPrices or researchTime, by the factor of that design, without rounding.
- [x] **ECO-GAIN-008**: When a rule 3 machine owns at least the number of a part that a milestone names, the engine shall count that milestone for that part, however the parts were obtained.
- [x] **ECO-GAIN-009**: While a rule 3 machine earns during paid time away in solo mode, the engine shall multiply its Operations and Cycle rates by the factor of every owned entry that raises away, before the one rounding of ECO-GAIN-003 (one rounding per rate).
- [x] **ECO-GAIN-010**: While a rule 3 machine is active, the engine shall apply no factor of an entry that raises away.
- [x] **ECO-GAIN-011**: When a player buys levels of a part on a machines.2 machine, the engine shall raise its Operations and Cycle rates.
- [x] **ECO-GAIN-012**: When a player buys levels of an upgrade or a design, or a project level completes, on a machines.2 machine, the engine shall raise at least one of the Operations rate, the Cycle rate, the income while away, the away allowance and the length or strength of Overclock, or lower part prices or research time.
- [x] **ECO-GAIN-013**: When the worked example under Designs rules in the economy design is evaluated, the engine shall return every contribution, rate and price that the example states.
- [x] **ECO-GAIN-014**: When a player buys levels of a part, upgrade or design, or a project level completes, on a machines.3 machine, the engine shall meet ECO-GAIN-011 and ECO-GAIN-012 (every purchase adds something) as for a machines.2 machine.

## Prices under rule 3

- [x] **ECO-COST-001**: When a player buys levels of a part under rule 3, the engine shall add for each level the part's base price times the square of the level before it, multiply the sum by the price level and by every partPrices factor in force before the purchase, and round up once.
- [x] **ECO-COST-002**: When a player buys levels of an upgrade under rule 3, the engine shall charge for each level n the base price times the upgrade's growth divided by 10 to the power n minus 1, rounded down, times the price level.
- [x] **ECO-COST-003**: When a player buys a design, the engine shall charge its base price times the price level.
- [x] **ECO-COST-004**: When a rule 3 machine reaches a stage, the engine shall quote every price of an upgrade, design and project as exactly the price before the stage times the stage's price factor, and every price of a part as no more than that.
- [x] **ECO-COST-005**: When a host calls quote or evaluate for one billion levels of a part under rule 3, the engine shall answer within 100 milliseconds on the project's build computer.
- [x] **ECO-COST-006**: While a rule 6 machine owns the same number of an item and the same discounts, the engine shall quote the same price for it at every stage.

## Designs

- [x] **ECO-DES-001**: While a machine does not own a design and has not reached its stage or owns fewer of any part than it needs, the engine shall reject its purchase with locked.
- [x] **ECO-DES-002**: When a player buys a design, the engine shall add it to the owned designs with the bonus that the catalog in force states.
- [x] **ECO-DES-003**: If a player buys a design that the machine owns, or more than one level of a design, then the engine shall reject the purchase with maxLevel.

## Overclock under rule 3

- [x] **ECO-OC-001**: When a player starts a ready Overclock under rule 3, the engine shall set its full length to the catalog's boost seconds plus all banked overclockSeconds, times every overclockLength factor, rounded down once, at no cost.
- [x] **ECO-OC-002**: When a player starts Overclock under rule 3, the engine shall store as its factors the catalog's boost factors times every overclock factor, in basis points and rounded down once each.
- [x] **ECO-OC-003**: When a purchase or a finished project makes the full length of Overclock greater while Overclock runs, the engine shall move its end later by the difference between the new and the old full length.
- [x] **ECO-OC-004**: When a purchase or a finished project makes Overclock stronger while it runs, the engine shall raise each stored factor to the value a new start would have, and shall never lower one.
- [x] **ECO-OC-005**: When a player starts Overclock under rule 3 while it still runs, the engine shall meet ECO-UP-008 (later end) and ECO-UP-009 (one end effect), and shall keep the larger of the present and the new value of each factor.
- [x] **ECO-OC-006**: If a player starts Overclock under rule 3 before the catalog's cooldown has passed since the previous start, then the engine shall reject it with cooling.

## Moving a save to rule 3

- [x] **ECO-MOVE-001**: When a version 2 state is evaluated with a rule 3 catalog, the engine shall convert it to version 3 at the same tick before settling any time.
- [x] **ECO-MOVE-002**: When converting a version 2 state, the engine shall keep its tick, balances and remainders, speed, price level, parts, upgrade levels and points, finished research, running project, cooldown, open absence and unlock records.
- [x] **ECO-MOVE-003**: When converting a version 2 state, the engine shall turn its coolers, if it has any, into the cooler upgrade with the same level and 900 seconds banked for each.
- [x] **ECO-MOVE-004**: When converting a version 2 state with a running Overclock, the engine shall keep its end and multiply its factors by 10,000.
- [x] **ECO-MOVE-005**: When an evaluation or a quote starts from any state with a rule 3 catalog, the engine shall raise the banked bonus of every owned upgrade, design and project to its level, counted up to the catalog's last level, times the catalog's bonus if that is more, and shall never lower one.
- [x] **ECO-MOVE-006**: When an evaluation or a quote starts from any state with a rule 3 catalog, the engine shall raise the bonus promised by a running project whose level the catalog still has to the catalog's bonus if that is more, and shall never lower it.
- [x] **ECO-MOVE-007**: When converting a version 2 state, the engine shall apply no stage factor again and shall unlock every further stage whose threshold is met, at the same tick.
- [x] **ECO-MOVE-008**: When a version 1 state is evaluated with a rule 3 catalog, the engine shall apply ECO-ENTER-001 to ECO-ENTER-007 (moving to rule 2) with the stages of that catalog and then convert the result to version 3 in the same evaluation.
- [x] **ECO-MOVE-009**: When a version 1 or version 2 state is converted to version 3, the engine shall give the machine production rates, an away allowance and a full length and strength of Overclock no lower than before.
- [x] **ECO-MOVE-010**: When converting a version 2 state, the engine shall set no research plan.
- [x] **ECO-MOVE-011**: When an evaluation raises bonuses under ECO-MOVE-005 (banked bonuses), the engine shall leave the end and factors of a running Overclock and the due tick of a running project unchanged.
- [x] **ECO-MOVE-012**: When an evaluation starts from any state with a rule 3 catalog, the engine shall return its upgrades, designs and research in the order of that catalog.

## Steps and Insights

- [x] **ECO-STEP-001**: When production causes the Operations of a rule 4 machine to meet the threshold of its next step, the engine shall record that step on the first whole second on which the settled total meets it.
- [x] **ECO-STEP-002**: When a rule 4 machine reaches a stage, the engine shall record every step before that stage that was not reached yet, and then the stage's first step, in catalog order on the same tick.
- [x] **ECO-STEP-003**: When a stage and a further step are reached on one tick, the engine shall apply every change of the stage before it records the step.
- [x] **ECO-STEP-004**: When a step is recorded, the engine shall add the Insights that the catalog in force states for it to the Insights earned.
- [x] **ECO-STEP-005**: The engine shall record each step at most once in a machine's history and shall never lower the number of steps reached.
- [x] **ECO-STEP-006**: When a further step is recorded, the engine shall leave production, prices, balances and timers unchanged.
- [x] **ECO-STEP-007**: When a step is reached in play, the engine shall emit one effect with the stage and the number of the step as its source and the Insights it paid.
- [x] **ECO-STEP-008**: While a rule 4 machine runs, the engine shall take as Insights to spend the Insights earned less the kept cost of every learned skill, and this shall never be below zero.
- [x] **ECO-STEP-009**: When the same history is evaluated in different pieces or at a later time, the engine shall record the same tick for every step.

## Skills

- [x] **ECO-SKILL-001**: When a player learns a skill, the engine shall add it to the learned skills with its cost and the bonus of each of its effects from the catalog in force.
- [x] **ECO-SKILL-002**: If the machine has earned no Insights, has learned no skill in the place before, or has learned the other skill of the same place, then the engine shall reject learning a skill with locked.
- [x] **ECO-SKILL-003**: If a skill raises doublings while no part has reached a milestone, projects while no project level with points other than points off has finished, levels while no upgrade whose points it would raise is owned, or supply before power is open, then the engine shall reject learning it with locked.
- [x] **ECO-SKILL-004**: If a player learns a skill that is already learned, then the engine shall reject it with maxLevel.
- [x] **ECO-SKILL-005**: If the quoted Insights differ from the cost of the skill in the catalog in force, then the engine shall reject learning it with priceChanged.
- [x] **ECO-SKILL-006**: If a skill costs more than the Insights to spend, then the engine shall reject learning it with insufficientInsights.
- [x] **ECO-SKILL-007**: The engine shall apply each effect of a learned skill as an upgrade or design with the same effect, as a factor of its own under ECO-GAIN-004 (one factor for each entry).
- [x] **ECO-SKILL-008**: While a rule 4 machine has a skill that grows with a part or with research, the engine shall set its bonus as ECO-GAIN-005 (growth with a part) and ECO-GAIN-006 (growth with research) do for a design.
- [x] **ECO-SKILL-009**: While a rule 4 machine has a skill that grows with designs, the engine shall count one more than the number of designs owned.
- [x] **ECO-SKILL-010**: While a rule 4 machine has a skill that grows with skills, the engine shall count every learned skill, including that one.
- [x] **ECO-SKILL-011**: While a rule 4 machine has a skill that raises doublings, the engine shall count each milestone that a part has reached as 2 times the factor of that skill, without rounding.
- [x] **ECO-SKILL-012**: While a rule 4 machine has a skill that raises projects, the engine shall multiply the points of every finished project, other than one that raises partPrices or researchTime, by the factor of that skill, without rounding.
- [x] **ECO-SKILL-013**: While several owned designs and learned skills raise levels, the engine shall multiply the points that ECO-GAIN-007 (stronger upgrades) names by the factor of each of them.
- [x] **ECO-SKILL-014**: When a player learns a skill while Overclock or a project runs, the engine shall meet ECO-OC-003 (longer), ECO-OC-004 (stronger) and ECO-LAB-009 (shorter project) as for a purchase.
- [x] **ECO-SKILL-015**: When a player learns a skill on a machines.3 machine in solo mode, the engine shall raise at least one of the Operations rate, the Cycle rate, the income while away, the away allowance, the length or strength of Overclock, the number of research slots and the number of automatic starts or orders in a full absence, or lower part prices or research time.
- [x] **ECO-SKILL-016**: When the worked example of a skill under Skills rules in the economy design is evaluated, the engine shall return every contribution and rate that the example states.

## Rebuilding the tree

- [x] **ECO-REB-001**: When a player rebuilds the tree while a rebuild is available, the engine shall replace the learned skills with exactly those that the decision names, in one step.
- [x] **ECO-REB-002**: When a rule 4 machine reaches a stage from Adder on, the engine shall make a rebuild available, and shall make no second one available while one is unused.
- [x] **ECO-REB-003**: When a rebuild drops at least one learned skill, the engine shall make the rebuild unavailable until ECO-REB-002 (a new stage) provides one.
- [x] **ECO-REB-004**: When a rebuild drops no learned skill, the engine shall leave the rebuild available.
- [x] **ECO-REB-005**: If no rebuild is available, or a named skill would be locked under ECO-SKILL-002 (places) with the other named skills learned, or under ECO-SKILL-003 (nothing to act on), then the engine shall reject the rebuild with locked.
- [x] **ECO-REB-006**: If the quoted Insights differ from the cost of all named skills, then the engine shall reject the rebuild with priceChanged.
- [x] **ECO-REB-007**: If the named skills cost more than the Insights earned, then the engine shall reject the rebuild with insufficientInsights.
- [x] **ECO-REB-008**: When a rebuild names a skill that is already learned, the engine shall keep the cost and bonuses held for it, and shall use that cost in the total.
- [x] **ECO-REB-009**: When a player rebuilds the tree, the engine shall leave balances, parts, upgrades, designs, finished projects, steps, Insights earned and the settings for orders unchanged, and the research plan too unless ECO-PLAN-016 (a dropped skill) applies.
- [x] **ECO-REB-010**: When a rebuild changes the length or strength of Overclock or the research time, the engine shall never end a running Overclock earlier, weaken it or make a running project take longer.
- [x] **ECO-REB-011**: When a rebuild drops a skill that adds a research slot while every slot works, the engine shall let each running project finish and shall start another only when fewer projects run than there are slots.
- [x] **ECO-REB-012**: If a rebuild names a skill twice or one that the catalog does not have, then the engine shall return a malformed fault.

## Two research slots

- [x] **ECO-SLOT-001**: While a rule 4 machine runs, the engine shall allow as many projects at once as 1 plus the bonus of every learned skill that raises labs.
- [x] **ECO-SLOT-002**: If a player starts a project while as many projects run as there are slots, then the engine shall reject it with slotBusy.
- [x] **ECO-SLOT-003**: When a project starts under rule 4, the engine shall start the first level of it that is neither finished nor running.
- [x] **ECO-SLOT-004**: When several projects are due on one tick under rule 4, the engine shall finish them in the order in which they started.
- [x] **ECO-SLOT-005**: While a research plan is set and a slot is free under rule 4, the engine shall meet ECO-PLAN-001 to ECO-PLAN-003 (first possible project), counting running levels as done, and shall start at most one project on each tick.
- [x] **ECO-SLOT-006**: When the research time of a rule 4 machine falls, the engine shall shorten the remaining seconds of each running project under ECO-LAB-009 (shorter project).
- [x] **ECO-SLOT-007**: The engine shall never finish a level of a project before a lower level of the same project.

## Automation while away

- [x] **ECO-AUTO-001**: While a rule 4 machine is active, runs in season mode or is past the tick on which its away allowance was used up, the engine shall place no order and start no Overclock by itself.
- [x] **ECO-AUTO-002**: While a rule 4 machine has a skill that raises autoOverclock, the engine shall start Overclock when an absence has used half the interval, rounded down, and after every further full interval, as long as paid time is left after that tick.
- [x] **ECO-AUTO-003**: If Overclock is still cooling when it would start by itself, then the engine shall skip that start.
- [x] **ECO-AUTO-004**: When Overclock starts by itself, the engine shall meet ECO-OC-001 to ECO-OC-005 (rules of a start) as for a start by the player.
- [x] **ECO-AUTO-005**: While a rule 4 machine has a skill that raises orders, the engine shall place an order each time an absence has used a further full interval of paid time, including one that ends with the allowance.
- [x] **ECO-AUTO-006**: When paid time ends before an interval is full, the engine shall place no order for that interval.
- [x] **ECO-AUTO-007**: When an order is placed, the engine shall leave in the balance the reserved share of the Cycles held before the order, rounded up to whole Cycles.
- [x] **ECO-AUTO-008**: When an order may buy designs, the engine shall go once through the designs in catalog order and buy each open one that the rest pays for.
- [x] **ECO-AUTO-009**: When an order may buy upgrades, the engine shall then buy one level at a time of the cheapest upgrade that is open and below its last level, the first in catalog order on equal prices, until its price is more than a third of the rest or 100 levels are bought.
- [x] **ECO-AUTO-010**: When an order may buy parts, the engine shall then divide the rest equally among the parts that are open and below their last level, rounded down, and buy as many levels of each as its share pays for, in catalog order.
- [x] **ECO-AUTO-011**: If the player does not allow a kind of purchase, then the engine shall skip that step of an order and leave its money to the later steps.
- [x] **ECO-AUTO-012**: When an order buys something, the engine shall apply the price, limit, opening and immediate effect of that purchase as if the player had bought it on that tick.
- [x] **ECO-AUTO-013**: When the machine places an order or starts Overclock by itself, the engine shall keep the absence open with the same allowance and seconds used.
- [x] **ECO-AUTO-014**: While a research plan waits for the price of a project, the engine shall place orders without keeping that price back.
- [x] **ECO-AUTO-015**: When several changes fall on one tick under rule 4, the engine shall end boosts, finish projects, apply stages, record steps, start projects of the plan, start Overclock by itself, place orders and then apply decisions of the player, in that order.
- [x] **ECO-AUTO-016**: While several learned skills give an interval of the same kind, the engine shall use the shortest.
- [x] **ECO-AUTO-017**: When the interval changes during an absence, the engine shall next act at the first point of the new interval that is later than the seconds already used.
- [x] **ECO-AUTO-018**: When an absence is evaluated in any number of pieces, the engine shall make the same automatic starts and orders with the same contents as in one piece.
- [x] **ECO-AUTO-019**: When the machine starts Overclock by itself or an order buys something, the engine shall emit an effect whose source is auto.overclock or auto.orders followed by the tick, one for each thing bought, with its total price and the levels bought.
- [x] **ECO-AUTO-020**: When a player changes the settings for orders, the engine shall keep the choice for parts, upgrades and designs and the reserve in the state.
- [x] **ECO-AUTO-021**: If a player changes the settings for orders without a learned skill that raises orders, then the engine shall reject it with locked.
- [x] **ECO-AUTO-022**: When a player sets the values that already hold for orders, the engine shall accept the decision and change nothing else.
- [x] **ECO-AUTO-023**: If a reserve is above 9,000 basis points, then the engine shall return a malformed fault.
- [x] **ECO-AUTO-024**: When an evaluation reaches its event allowance, the engine shall not divide an order between two results.

## Levels that compound

- [x] **ECO-COMP-001**: When a machine gains levels of an upgrade that compounds, by a purchase or an order, the engine shall for each level multiply 10,000 plus the points banked by 10,000 plus the bonus of one level, divide by 10,000, round down and bank the result less 10,000.
- [x] **ECO-COMP-002**: When a machine gains levels of an upgrade that does not compound, the engine shall add the bonus of each level to the points banked.
- [x] **ECO-COMP-003**: When a machine gains the same levels of an upgrade in any number of purchases, the engine shall bank the same points.
- [x] **ECO-COMP-004**: When a catalog makes an upgrade compound that a machine owns, the engine shall raise its level to the first one whose points, counted from the first level on, reach its present points, at most to the limit, and bank the larger of both.
- [x] **ECO-COMP-005**: If a rule 3 catalog has an upgrade that compounds, or a rule 4 catalog has one that raises awaySeconds, overclockSeconds, partPrices or researchTime, or states that an upgrade does not compound, then the engine shall return a malformed fault.
- [x] **ECO-COMP-006**: When given any published case of foundation.1, machines.1, machines.2 or machines.3, an engine that supports compounding shall return the same bytes as the engine before it.

## Goals that move

- [x] **ECO-GOAL-001**: While a rule 4 machine runs, the engine shall keep in its state the next stage and that stage's threshold, or the last stage once every stage is reached.
- [x] **ECO-GOAL-002**: When an evaluation or a quote starts with a rule 4 catalog that gives the kept stage a higher threshold, the engine shall multiply Operations, Cycles, both remainders with their carry, speed, price level and the ceiling of a research plan by one factor before it raises bonuses, unlocks stages, records steps or settles time.
- [x] **ECO-GOAL-003**: The engine shall take as the factor of ECO-GOAL-002 (a higher threshold) the smallest whole number that is at least the new threshold divided by the kept one.
- [x] **ECO-GOAL-004**: When the catalog gives the kept stage the same or a lower threshold, the engine shall multiply nothing and keep the threshold of the catalog.
- [x] **ECO-GOAL-005**: When a threshold rises, the engine shall leave the share of the way to the next stage no smaller than before.
- [x] **ECO-GOAL-006**: When a machine moves with its goal, the engine shall emit one effect that names the stage and the factor.
- [x] **ECO-GOAL-007**: When a machine moves with its goal, the engine shall leave parts, upgrades, designs, projects, timers, steps, Insights and the paid price of running projects unchanged.
- [x] **ECO-GOAL-008**: When an evaluation or a quote starts from a version 6 state with a catalog that gives the kept stage a higher threshold, the engine shall multiply Operations by the new threshold divided by the kept one, rounded up to a whole milli-unit, and shall leave Cycles, speed, parts, jobs and a running Challenge unchanged.

## Moving a save to rule 4

- [x] **ECO-MOVE-013**: When a version 3 state is evaluated with a rule 4 catalog, the engine shall convert it to version 4 at the same tick before settling any time.
- [x] **ECO-MOVE-014**: When converting a version 3 state, the engine shall keep everything it holds, with a running project as the only entry of the list of running projects.
- [x] **ECO-MOVE-015**: When converting a version 3 state, the engine shall set no research plan and no skills, allow orders for parts, upgrades and designs with a reserve of 5,000 basis points, and make one rebuild available.
- [x] **ECO-MOVE-016**: When converting a version 3 state, the engine shall take the thresholds that the catalog lists for rule 3 as the kept ones and then meet ECO-GOAL-002 (a higher threshold).
- [x] **ECO-MOVE-017**: When a version 3 state has moved with its goal, the engine shall raise its banked bonuses, unlock every further stage whose threshold is met, and record every step reached with its Insights, in that order and at the same tick.
- [x] **ECO-MOVE-018**: When recording steps during a conversion, the engine shall emit one effect with the total Insights in place of one for each step.
- [x] **ECO-MOVE-019**: When a version 1 or version 2 state is evaluated with a rule 4 catalog, the engine shall convert it to version 3 with the thresholds that the catalog lists for rule 3 and then to version 4, in the same evaluation.
- [x] **ECO-MOVE-020**: When a state of an earlier version is converted to version 4, the engine shall give the machine production rates of at least the factor of its goal times the earlier ones, and an away allowance and a full length and strength of Overclock no lower than before.
- [x] **ECO-MOVE-021**: When an evaluation or a quote starts from a version 4 state, the engine shall meet ECO-MOVE-005 (banked bonuses), ECO-MOVE-006 (promised bonus of every running project), ECO-MOVE-011 (running timers) and ECO-MOVE-012 (catalog order) for upgrades, designs, projects and skills.
- [x] **ECO-MOVE-022**: When a rule 4 catalog gives a learned skill a shorter interval, the engine shall use the shorter one, and shall keep the present one if the new one is longer.
- [x] **ECO-MOVE-023**: When a rule 4 catalog lowers the cost of a learned skill, the engine shall lower the kept cost to the new one, and shall never raise it.
- [x] **ECO-MOVE-024**: When a rule 4 catalog pays more Insights for the steps already reached than a version 4 state has earned, the engine shall raise the Insights earned to that sum, and shall never lower them.
- [x] **ECO-MOVE-025**: When the example of a machine at Computer under Skills rules in the economy design enters rule 4, the engine shall return every balance, factor and number of Insights that the example states.
- [x] **ECO-MOVE-026**: When a machine that has reached a stage enters rule 4 with fewer Operations than that stage's threshold, the engine shall keep the stage and count every step up to that stage's first one as reached.
- [x] **ECO-MOVE-027**: If a rule 4 catalog has a stage that it does not list for rule 3, then the engine shall not take that stage as the goal of a state of an earlier version, and shall give the machine the next stage of the catalog as its goal once it has moved.

## Numbers of parts under rule 5

- [x] **ECO-COUNT-001**: The engine shall hold the numbers of cores, memory, supplies and links of a rule 5 machine, the levels of every purchase, the needs of a design and the milestones as amounts of ECO-NUM-003 (exact decimal strings).
- [x] **ECO-COUNT-002**: When a player buys levels of a part under rule 5, the engine shall charge the price of ECO-COST-001 (sum of all levels) exactly, for any number of levels up to the part's limit.
- [x] **ECO-COUNT-003**: If a purchase under rule 5 names zero levels or a number that is not a canonical amount, or a purchase under an earlier rule names an amount in place of an integer, then the engine shall return a malformed fault.
- [x] **ECO-COUNT-004**: When a host calls quote for an allowed purchase of parts under rule 5, the engine shall return the largest number of levels that the balance can pay for as an exact amount.
- [x] **ECO-COUNT-005**: When a host calls quote or evaluate for 10^20 levels of a part, the engine shall answer within 100 milliseconds on the project's build computer.
- [x] **ECO-COUNT-006**: While a design or skill grows with a part under rule 5, the engine shall count full steps of that part from its exact number, up to the highest value.

## Links

- [x] **ECO-LINK-001**: While a rule 5 machine has reached the stage that opens links, the engine shall add the contribution of its links to base throughput as ECO-GAIN-001 (contribution of a part) and ECO-GAIN-002 (sum of the parts) do for the other parts.
- [x] **ECO-LINK-002**: When a rule 5 machine reaches a stage that opens a part, the engine shall raise the number of that part to the number of its cores, shall leave a larger number unchanged, and shall emit the effect of ECO-STAGE-008 (grant) with that part as its target.
- [x] **ECO-LINK-003**: While a rule 5 machine has not reached the stage that opens links, the engine shall reject buying one with locked.
- [x] **ECO-LINK-004**: When a player buys levels of any of the four parts on a networks.1 machine that has opened it, the engine shall raise its Operations and Cycle rates.
- [x] **ECO-LINK-005**: When a player buys levels of an upgrade or a design, a project level completes or a Breakthrough is chosen on a networks.1 machine, the engine shall meet ECO-GAIN-012 (every purchase adds something), counting more pay or faster work of jobs as well.

## Stages and designs under rule 5

- [x] **ECO-NET-001**: When a solo absence opens under rule 5, the engine shall set its allowance to that of ECO-AWAY-008 (base and banked seconds) plus the away seconds of every stage reached.
- [x] **ECO-NET-002**: When a rule 5 machine reaches a stage with away seconds during an absence, the engine shall leave the allowance of that absence unchanged.
- [x] **ECO-NET-003**: When a player buys a design with two effects, the engine shall bank a bonus for each and apply each as a factor of its own under ECO-GAIN-004 (one factor for each entry).
- [x] **ECO-NET-004**: While a rule 5 machine has an upgrade, design, skill or Breakthrough that raises link, the engine shall multiply only the contribution of its links by that factor.

## Branches that split

- [x] **ECO-PATH-001**: If the machine has learned no skill in the place that the catalog names as the opener of a skill's place, then the engine shall reject learning that skill with locked, in place of the rule on the place before in ECO-SKILL-002.
- [x] **ECO-PATH-002**: While a rule 5 catalog names no openers for a branch, the engine shall take for each place the one before it.
- [x] **ECO-PATH-003**: When a player learns the first skill of a branch that splits, the engine shall allow the first skill of each of its paths, in any order.
- [x] **ECO-PATH-004**: While a rule 5 machine has not reached the step that opens a branch, the engine shall reject learning any of its skills with locked.
- [x] **ECO-PATH-005**: When a skill with two effects has at least one that ECO-SKILL-003 (something to act on) or ECO-PATH-006 (jobs) allows, the engine shall allow learning it under rule 5.
- [x] **ECO-PATH-006**: If every effect of a skill raises taskPay, taskWork or autoTasks while the machine has not reached the stage that opens jobs, then the engine shall reject learning it with locked.
- [x] **ECO-PATH-007**: When a player learns a skill on a networks.1 machine in solo mode, the engine shall meet ECO-SKILL-015 (every skill adds something), counting job slots, the pay and speed of jobs and their automatic start as well.
- [x] **ECO-PATH-008**: If a rebuild of a rule 5 machine names a skill whose opener under ECO-PATH-001 (places) or ECO-PATH-002 (no openers named) is not among the named skills, or one that ECO-PATH-004 (closed branch) or ECO-PATH-006 (jobs) locks, then the engine shall reject it with locked, in place of the rule on places in ECO-REB-005.

## Jobs

“Job” means the work that the contract calls task. “Normal production” means the Operations rate without Overclock and without away factors, rounded down to a whole milli-unit. “Work rate” means normal production, times the catalog's Overclock count while Overclock runs, times every taskWork factor in force, rounded down once to a whole milli-unit.

- [x] **ECO-TASK-001**: When a player starts a job, the engine shall add it to the running jobs with its kind, its start ID, the seconds of its length, a size of those seconds times normal production, no work done, and its pay under ECO-TASK-002 (Cycles) or ECO-TASK-003 (lab time), at no cost, and shall emit an effect that names the kind.
- [x] **ECO-TASK-002**: When a job that pays Cycles starts, the engine shall fix its pay at the seconds of its length times what the machine earns alone in a second times the share that the catalog gives for its length, rounded down once to a whole milli-Cycle.
- [x] **ECO-TASK-003**: When a job that pays lab time starts, the engine shall fix its pay at the seconds of its length times the share that the catalog gives for it, rounded down once to a thousandth of a second.
- [x] **ECO-TASK-004**: The engine shall take as what a machine earns alone the Cycle rate during paid time away without Overclock and, while a skill starts Overclock by itself, that rate times the Overclock factor for Cycles less one, times the share of the interval that one Overclock lasts, at most all of it.
- [x] **ECO-TASK-005**: While a second is credited to a rule 5 machine, active or away, the engine shall add to the work done of every running job the work rate, or its size divided by its seconds, rounded up to a whole milli-unit, if that is more, and shall leave Operations and Cycles as they would be without jobs.
- [x] **ECO-TASK-006**: While no seconds are credited, the engine shall add nothing to a running job.
- [x] **ECO-TASK-007**: When the work done of a job reaches its size, the engine shall finish it on that tick, remove it, add one to the count of its kind and emit an effect with what it paid.
- [x] **ECO-TASK-008**: When a job finishes, the engine shall multiply its fixed pay by every taskPay factor in force on that tick, round down once, to a thousandth of a Cycle or to a whole second of lab time, and add it to the Cycle balance or to the lab time.
- [x] **ECO-TASK-009**: When a job of a kind finishes for the first time in a machine's history, the engine shall add the Insights of that kind to the Insights earned, emit an effect that names the kind and the Insights, and never add them again.
- [x] **ECO-TASK-010**: While a job runs and every second is credited, the engine shall finish it no later than the seconds of its length after its start.
- [x] **ECO-TASK-011**: The engine shall offer exactly one kind of each length: among the kinds of that length that do not run, the one finished least often, the first in catalog order on equal numbers.
- [x] **ECO-TASK-012**: If a player starts a kind that is not on offer, or before the stage that opens jobs, then the engine shall reject it with locked.
- [x] **ECO-TASK-013**: If a player starts a job while as many run as 1 plus the bonus of every learned skill that raises taskSlots, then the engine shall reject it with slotBusy.
- [x] **ECO-TASK-014**: When several jobs finish on one tick, the engine shall finish them in the order in which they started.
- [x] **ECO-TASK-015**: When a rule 5 machine reaches a stage, the engine shall multiply the size and the work done of every running job, and the pay of each that pays Cycles, by the stage's price factor.
- [x] **ECO-TASK-016**: When a machine moves with its goal under ECO-GOAL-002 (a higher threshold), the engine shall multiply the size and the work done of every running job, and the pay of each that pays Cycles, by the same factor.
- [x] **ECO-TASK-017**: When a rebuild lowers the work rate, the engine shall leave the size, the work done and the pay of every running job unchanged and shall still meet ECO-TASK-010 (never longer than its length).
- [x] **ECO-TASK-018**: When a rebuild drops a skill that adds a job slot while every slot works, the engine shall let each running job finish and shall start another only when fewer run than there are slots.
- [x] **ECO-TASK-019**: When the same history is evaluated in different pieces, the engine shall give every running job the same work done and finish it on the same tick.
- [x] **ECO-TASK-020**: The engine shall accept no decision that cancels a running job.
- [x] **ECO-TASK-021**: When the worked example of a job under Networks rules in the economy design is evaluated, the engine shall return every size, pay and time that the example states.
- [x] **ECO-TASK-022**: When a player drops skills with a rebuild and learns them again, the engine shall finish no running job earlier than it would have without both.

## Lab time

- [x] **ECO-HOURS-001**: When lab time is paid or left over and a project runs, the engine shall take it off the project that ends first, the one started first on equal ends, down to one remaining second, and then off the next one.
- [x] **ECO-HOURS-002**: While lab time is left that no running project can use, the engine shall keep it without a limit, and shall use it from the tick after a project has started.
- [x] **ECO-HOURS-003**: When lab time shortens a project, the engine shall finish that project on a later tick than the one on which the lab time was used.

## Automatic jobs

- [x] **ECO-NEXT-001**: While a rule 5 machine is away in solo mode with a learned skill that raises autoTasks, automatic jobs on and a free slot, the engine shall start, at the end of each credited second, the kind among the three on offer that was finished least often, the first in catalog order on equal numbers, as long as paid time is left after that tick.
- [x] **ECO-NEXT-002**: The engine shall start at most one job by itself on each tick.
- [x] **ECO-NEXT-003**: While automatic jobs are off, no skill raises autoTasks, the machine is active, or its away allowance is used up, the engine shall start no job by itself.
- [x] **ECO-NEXT-004**: When the machine starts a job by itself, the engine shall use auto.task followed by a period and the tick as its start ID and keep the absence open with the same allowance and seconds used.
- [x] **ECO-NEXT-005**: When a player turns automatic jobs on or off, the engine shall keep that in the state, and shall change nothing else if it already holds.
- [x] **ECO-NEXT-006**: If a player turns automatic jobs on or off without a learned skill that raises autoTasks, then the engine shall reject it with locked.
- [x] **ECO-NEXT-007**: If a setting for automatic jobs is neither on nor off, then the engine shall return a malformed fault.
- [x] **ECO-NEXT-008**: When a rebuild drops the skill that raises autoTasks, the engine shall let running jobs go on and keep the setting.
- [x] **ECO-NEXT-009**: When an absence is evaluated in any number of pieces, the engine shall start the same jobs by itself on the same ticks as in one piece.

## The Grand Challenge

- [x] **ECO-CHAL-001**: When a rule 5 machine reaches the stage that a Challenge names while no other runs, the engine shall start that Challenge on the same tick, copy its goal from the catalog in force into the state and emit an effect that names it.
- [x] **ECO-CHAL-002**: While a second is credited and a Challenge runs, the engine shall add to its work done normal production, times the catalog's Overclock count while Overclock runs, without any taskWork factor.
- [x] **ECO-CHAL-003**: When a job finishes while a Challenge runs, the engine shall add the catalog's share of the Challenge's goal to its work done, rounded down once to a thousandth of an Operation.
- [x] **ECO-CHAL-004**: When the work done of a Challenge reaches its goal, the engine shall finish it on that tick, add it to the finished ones and emit an effect that names it.
- [x] **ECO-CHAL-005**: When a later Challenge opens while an earlier one runs, the engine shall start it on the tick after the earlier one has finished.
- [x] **ECO-CHAL-006**: When the catalog in force gives a running Challenge another goal, the engine shall keep the goal in the state.
- [x] **ECO-CHAL-007**: When a machine moves with its goal under ECO-GOAL-002 (a higher threshold), the engine shall multiply the goal and the work done of a running Challenge by the same factor.
- [x] **ECO-CHAL-008**: When a rule 5 machine reaches a stage, the engine shall leave the goal and the work done of a running Challenge unchanged.
- [x] **ECO-CHAL-009**: The engine shall never lower the work done of a Challenge and shall finish each Challenge at most once in a machine's history.

## Breakthroughs

- [x] **ECO-BREAK-001**: While a machine has finished more Challenges than it has chosen Breakthroughs, the engine shall allow choosing any Breakthrough that a finished Challenge offers and that is not chosen yet.
- [x] **ECO-BREAK-002**: If no choice is open, or the Challenge that offers a Breakthrough is not finished, then the engine shall reject choosing it with locked.
- [x] **ECO-BREAK-003**: If a player chooses a Breakthrough that the machine has, then the engine shall reject it with maxLevel.
- [x] **ECO-BREAK-004**: When a player chooses a Breakthrough, the engine shall add it to the chosen ones with the bonus of each of its effects, at no cost, and apply each as a factor of its own under ECO-GAIN-004 (one factor for each entry), and shall emit an effect that names it.
- [x] **ECO-BREAK-005**: When a player chooses a Breakthrough while Overclock, a project or a job runs, the engine shall meet ECO-SKILL-014 (effects on what runs) as for a skill.
- [x] **ECO-BREAK-006**: The engine shall accept no decision that takes a chosen Breakthrough back.

## Companions

- [x] **ECO-MATE-001**: When a rule 7 machine records the step that a companion names, the engine shall add that companion with the average number of lessons of the companions that were there before the tick, rounded down, or none if there were none, and shall emit an effect of kind companionArrived that names it.
- [x] **ECO-MATE-002**: When several companions arrive on one tick, the engine shall add them in catalog order, all with the same number of lessons.
- [x] **ECO-MATE-003**: While a companion is there, the engine shall apply each of its effects as a factor of its own under ECO-GAIN-004 (one factor for each entry), from the tick on which it arrived.
- [x] **ECO-MATE-004**: The engine shall accept no decision that takes a companion or its lessons away.
- [x] **ECO-MATE-005**: While an effect of a companion, pair or Breakthrough grows with coolers, running, newDesigns or newSteps, the engine shall multiply its bonus by one more than the levels of the upgrades that raise awaySeconds, the running projects, the owned designs that open with the first stage that brings a companion or later, or, for newSteps, by the number of steps reached from that stage on and at least one.
- [x] **ECO-MATE-006**: When Overclock starts while companions or pairs raise overclockLabs, the engine shall add to the lab time that is left over, for each second by which the end of Overclock moves, their points divided by 10,000, rounded down once, and shall state these seconds in the effect.
- [x] **ECO-MATE-007**: When something other than a start makes a running Overclock longer, the engine shall add no lab time.
- [x] **ECO-MATE-008**: When a player or an order buys levels of an upgrade while companions or pairs raise refunds, the engine shall require and take the full price, then give back the price less the price × 10,000 ÷ (10,000 + points), rounded down, and shall state what came back in the effect.
- [x] **ECO-MATE-009**: While something raises companions, the engine shall multiply the points of every companion by each of these factors and round down once.
- [x] **ECO-MATE-010**: When a host calls quote for an allowed action under rule 7, the engine shall return everything that ECO-CON-028 (values under rule 5) names, and also the present points of every effect of each companion that is there or that the catalog names, before and after the action, and what a bought upgrade gives back.

## Lessons

- [x] **ECO-LESSON-001**: When a job finishes that trains a companion, the engine shall add the lessons that the catalog gives for its length to that companion and state both in the effect.
- [x] **ECO-LESSON-002**: The engine shall take as the level of a companion the largest L for which every × L × (L − 1) ÷ 2 is at most its lessons, and as the points of each of its effects those of the catalog × (10,000 + levelBps × (L − 1)) ÷ 10,000, rounded down.
- [x] **ECO-LESSON-003**: When lessons bring a companion to a higher level, the engine shall emit one effect of kind companionLevel with the new level.
- [x] **ECO-LESSON-004**: The engine shall give each job on offer the companion whose number, counted from 0 among those that are there, is the number of its kind in the catalog plus the number of times that kind was finished, modulo their number, and shall take the next one instead while a shorter offer has it and another is free.
- [x] **ECO-LESSON-005**: When a player starts a job with a companion that is there, the engine shall train that companion, also if the offer had another one.
- [x] **ECO-LESSON-006**: When a decision to start a job names no companion, the engine shall train the one that ECO-LESSON-004 gives the offer, or none if no companion is there.
- [x] **ECO-LESSON-007**: If a decision names a companion that is not there, then the engine shall reject it with locked, and if it names one that the catalog does not have, then the engine shall return a malformed fault.
- [x] **ECO-LESSON-008**: When a host calls quote for a job on offer under rule 7, the engine shall return the values of ECO-CON-029 (a job on offer) and the companion and the lessons.

## The next job

- [x] **ECO-QUEUE-001**: When a player chooses the next job, the engine shall keep its kind and companion with the ID of the decision, in place of any earlier choice, also while every slot is busy.
- [x] **ECO-QUEUE-002**: If the kind named as the next job would not be on offer without an earlier choice, then the engine shall reject the decision with locked.
- [x] **ECO-QUEUE-003**: While a next job is chosen, a slot is free and paid time is left, the engine shall start it at the end of the next credited second, with the ID of the decision as its start ID and before any automatic job, whether the machine is active or away, and shall then hold no next job.
- [x] **ECO-QUEUE-004**: While a next job is chosen, the engine shall not take its kind for an automatic job.
- [x] **ECO-QUEUE-005**: When a player starts the kind that is the next job, the engine shall start it once and hold no next job.
- [x] **ECO-QUEUE-006**: While the player has chosen a companion for a job before, the engine shall take for an automatic job the offer with the companion that was chosen last, or the one of ECO-NEXT-001 (done least often) if no offer has it.
- [x] **ECO-QUEUE-007**: While a companion that raises ownTask is there and its kind of job does not run, the engine shall start that kind at the end of the next credited second in solo mode while paid time is left, whether the machine is active or away, with own.task followed by a period and the tick as its start ID, training the companion with the fewest lessons, the first in catalog order on equal numbers.
- [x] **ECO-QUEUE-008**: The engine shall never offer a kind of job that belongs to a companion, shall not count it as using a slot, and shall reject a decision that names it with locked.
- [x] **ECO-QUEUE-009**: When a job that belongs to a companion finishes, the engine shall multiply its pay by the points of ownTask on top of ECO-TASK-008 (bonuses of the pay).
- [x] **ECO-QUEUE-010**: When an absence or a visit is evaluated in any number of pieces, the engine shall start the same jobs on the same ticks with the same companions as in one piece.
- [x] **ECO-QUEUE-011**: While the stage that a kind of job names is not reached, the engine shall not offer that kind, and if a catalog of rule 5 or 6 names one for a kind, or any catalog names one that it does not have, then the engine shall return a malformed fault.

## Pairs

- [x] **ECO-PAIR-001**: When a player chooses a result of a pair whose two companions are there and that has none yet, the engine shall hold its cost in Insights, keep the bonus of each of its effects, apply each as a factor of its own and emit an effect of kind pairChosen.
- [x] **ECO-PAIR-002**: If a companion of the pair is missing, then the engine shall reject the choice with locked.
- [x] **ECO-PAIR-003**: If the pair has that result already, then the engine shall reject the choice with maxLevel.
- [x] **ECO-PAIR-004**: When a player chooses the other result of a pair while an exchange is free, the engine shall replace the result and its bonuses, keep the cost that is held, ask for 0 Insights, use up the exchange and emit an effect of kind pairExchanged.
- [x] **ECO-PAIR-005**: If a player chooses the other result of a pair while no exchange is free, then the engine shall reject it with locked.
- [x] **ECO-PAIR-006**: When a rule 7 machine reaches a stage, the engine shall make one exchange free, and never more than one.
- [x] **ECO-PAIR-007**: The engine shall take as Insights to spend, and as Insights that a rebuild can use, those earned less what the results of pairs hold, and for spending also less the kept cost of every skill.
- [x] **ECO-PAIR-008**: If the quoted Insights differ from the cost, or fewer are left than it costs, then the engine shall reject the choice with priceChanged or insufficientInsights.
- [x] **ECO-PAIR-009**: When a player chooses a result while Overclock, a project or a job runs, the engine shall meet ECO-SKILL-014 (effects on what runs) as for a skill.

## Order on one tick under rule 5

- [x] **ECO-ORDER-001**: When several changes fall on one tick under rule 5, the engine shall end boosts, finish projects, finish jobs and count the Challenge, apply stages, record steps, use lab time, start a job by itself, start projects of the plan, start Overclock by itself, place orders and then apply decisions of the player, in that order.
- [x] **ECO-ORDER-002**: When a job finishes on the tick on which a stage is reached, the engine shall pay it before the stage multiplies the balance.
- [x] **ECO-ORDER-003**: When several things are due on one tick of a rule 7 machine, the engine shall apply them in this order: Overclock ends, projects end, jobs end with their lessons, stages, steps with the companions they bring, lab time, the job of a companion, the chosen next job, an automatic job, the plan, automatic Overclock, orders.

## Moving a save to rule 5

- [x] **ECO-MOVE-028**: When a version 4 state is evaluated with a rule 5 catalog, the engine shall convert it to version 5 at the same tick before settling any time.
- [x] **ECO-MOVE-029**: When converting a version 4 state, the engine shall keep everything it holds, the research plan and learned skills included, with the numbers of parts as amounts and the bonus of each design as a list of one.
- [x] **ECO-MOVE-030**: When converting a version 4 state, the engine shall set no links, no jobs, no Challenge, no Breakthroughs and no lab time, and automatic jobs on.
- [x] **ECO-MOVE-031**: When a version 4 state has been converted, the engine shall meet ECO-GOAL-002 (a higher threshold), raise its banked bonuses, unlock every further stage whose threshold is met with all its changes, and record every step reached with its Insights, in that order and at the same tick.
- [x] **ECO-MOVE-032**: When a state of an earlier version is evaluated with a rule 5 catalog, the engine shall convert it to version 4 with the thresholds of that catalog and then to version 5, in the same evaluation.
- [x] **ECO-MOVE-033**: When a state of an earlier version is converted to version 5, the engine shall give the machine production rates, an away allowance and a full length and strength of Overclock no lower than ECO-MOVE-020 (moving to rule 4) requires.
- [x] **ECO-MOVE-034**: When an evaluation or a quote starts from a version 5 state, the engine shall meet ECO-MOVE-021 to ECO-MOVE-024 (what a later catalog may change), for each effect of a design and of a Breakthrough as well.
- [x] **ECO-MOVE-035**: When a rule 5 catalog gives an owned design a second effect, the engine shall add that effect with the catalog's bonus.
- [x] **ECO-MOVE-036**: When a conversion to version 5 unlocks the stage that starts a Challenge, the engine shall start that Challenge at the same tick with no work done.

## Moving a save to rule 6

- [x] **ECO-MOVE-037**: When a version 5 state is evaluated with a rule 6 catalog, the engine shall set at the same tick its speed to the product of the speed factors of every stage reached, or to the old speed divided by the old price level and rounded up if that is more, and its price level to 1.
- [x] **ECO-MOVE-038**: When a state moves to rule 6, the engine shall multiply every number of parts by the old speed divided by the new one, rounded up, and by 20, and shall never lower the rates while present or away.
- [x] **ECO-MOVE-039**: When a state moves to rule 6, the engine shall raise its Operations to the threshold of the step after the last one that it has reached, or after the last step in proportion to the threshold of the last stage, and shall never lower them.
- [x] **ECO-MOVE-040**: When a state moves to rule 6, the engine shall raise its Cycles to its Operations and the ceiling of its plan to its Cycles if they are lower, and shall leave running projects, jobs, Overclock and a running Challenge unchanged.
- [x] **ECO-MOVE-041**: When a state of version 1 to 4 is evaluated with a rule 6 catalog, the engine shall convert it to the shape of version 5 without ECO-GOAL-002 (a higher threshold) and then to version 6, in the same evaluation.
- [x] **ECO-MOVE-042**: When a state has moved to rule 6, the engine shall emit one effect of kind fixedPrices that names the stage it is heading for, before the effects of stages and steps that the move reaches.
- [x] **ECO-MOVE-043**: When the worked example of the move in the economy design is evaluated, the engine shall return every number that the example states.

## Outposts

- [x] **ECO-POST-001**: When a player opens a place whose step was recorded with a companion that is there and leads no outpost, the engine shall hold its cost in Insights, bank its share, start the outpost with no climb and no growth, and emit an effect of kind outpostOpened that names the place and the companion.
- [x] **ECO-POST-002**: If the step of the place is not recorded, or the companion is not there or leads another outpost, then the engine shall reject the opening with locked.
- [x] **ECO-POST-003**: If the place is already open, then the engine shall reject the opening with maxLevel.
- [x] **ECO-POST-004**: If the quoted Insights differ from the cost of the place, or fewer are left than it costs, then the engine shall reject the opening with priceChanged or insufficientInsights.
- [x] **ECO-POST-005**: When a second is credited in solo mode, the engine shall add one second of growth to every outpost that can grow, and while Overclock runs and the stage from which it counts was reached the Overclock count of jobs instead of one.
- [x] **ECO-POST-006**: When the growth of an outpost reaches the seconds of its next climb, the engine shall take these off, count the climb and emit an effect of kind outpostStage with the number of stages reached, at most once on a tick for each outpost.
- [x] **ECO-POST-007**: While the stage that brings layers is not reached, an outpost that has made every climb of the first layer shall not grow, and the engine shall add the growth that was left when it finished to the spare seconds.
- [x] **ECO-POST-008**: While the stage that brings layers is reached, the engine shall let every outpost climb without an end, with the seconds of the later layers from the climb that follows the first layer on, in the same order for each layer, which has one climb more than the first.
- [x] **ECO-POST-009**: The engine shall multiply production for each outpost by (10,000 + share) ÷ 10,000 to the power of its stages, up to one more than the climbs of the first layer, and for every stage above that by one factor of 1 + share × those stages ÷ 10,000, where share is the banked one × the factor of everything that raises outposts, rounded down, and the result for each outpost is rounded down to millionths.
- [x] **ECO-POST-010**: While a companion leads an outpost, the engine shall apply each of its effects for leading as a factor of its own under ECO-GAIN-004 (one factor for each entry), with the bonus of the catalog × the stages that the outpost has reached as its points, whatever its lessons and whatever raises companions.
- [x] **ECO-POST-011**: While a companion leads an outpost, the engine shall apply everything else that the companion does as if it led none.
- [x] **ECO-POST-012**: When a job starts while there is an outpost, the engine shall keep with it as its push the seconds from ECO-CON-029 (a job on offer) at that moment × the push of the catalog ÷ 10,000, rounded up.
- [x] **ECO-POST-013**: When a job with a push finishes, the engine shall add the push to the growth of the outpost that its companion leads if that one can grow, or else to the one with the fewest climbs among those that can, the first in catalog order on equal numbers, or else to the spare seconds, and shall name the outpost and the seconds in the effect.
- [x] **ECO-POST-014**: While there are spare seconds and an outpost can grow, the engine shall add all of them at the end of the next credited second to the one with the fewest climbs, the first in catalog order on equal numbers.
- [x] **ECO-POST-015**: When a player names another companion for an outpost while a change of leader is free, the engine shall let it lead with the climbs and growth unchanged, let the former leader lead the outpost that the new one led before, if any, use up the change and emit an effect of kind leaderChanged.
- [x] **ECO-POST-016**: If no change of leader is free, the outpost is not open or the companion is not there, then the engine shall reject a change with locked, and if the companion leads this outpost already, with maxLevel.
- [x] **ECO-POST-017**: When a rule 8 machine reaches a stage, the engine shall make one change of leader free, and never more than one.
- [x] **ECO-POST-018**: The engine shall take the Insights that outposts hold off those to spend and off those that a rebuild can use, as ECO-PAIR-007 (Insights of pairs) states.
- [x] **ECO-POST-019**: When jobs, climbs and a stage fall on one tick, the engine shall pay every job, then give every push, then let the outposts climb in catalog order, and then reach the stage.
- [x] **ECO-POST-020**: When an absence or a visit is evaluated in any number of pieces, the engine shall reach the same climbs on the same ticks as in one piece.
- [x] **ECO-POST-021**: When a host calls quote under rule 8, the engine shall also return for every open outpost its factor for production in millionths rounded down, the points of its leader, its climbs and the longest time until its next climb, before and after an allowed action.
- [x] **ECO-POST-022**: The engine shall take as the longest time until a climb the fewest seconds after which the growth of one second for each second, together with the pushes that the running jobs would give this outpost as things stand, each when it ends at the latest without Overclock, reaches what is missing, and shall return none for an outpost that cannot grow.
- [x] **ECO-POST-023**: When a host calls quote for a job on offer under rule 8 while there is an outpost, the engine shall name the outpost that ECO-POST-013 (target of a push) gives as things stand, or none if no outpost can grow.
- [x] **ECO-POST-024**: When a player opens an outpost or changes a leader, or an outpost climbs, while Overclock, a project or a job runs, the engine shall meet ECO-SKILL-014 (effects on what runs) as for a skill.
- [x] **ECO-POST-025**: When a catalog that raises the share or lowers the cost of a place takes effect for a save, the engine shall give an open outpost the higher share and the lower cost, and shall never lower a share or raise a cost.

## Moving a save to rule 8

- [x] **ECO-VER-037**: The engine shall evaluate a rule 8 catalog with a version 8 state, and one of version 1 to 7 that it moves first, by the rules of Awakening and those of this version.
- [x] **ECO-VER-038**: If a rule 8 catalog has no outposts or a companion without an effect for leading, an earlier catalog has either, or a version 8 state names a place or a leader that the catalog does not have or one leader twice, then the engine shall return a malformed fault for the catalog and an invalidState fault for the state.
- [x] **ECO-VER-039**: The expansion.1 catalog shall contain the places, climbs, goals, prices, needs and strengths given in the economy design under Expansion rules and, for everything else, the values of awakening.1.
- [x] **ECO-VER-040**: When given any published case of a catalog of rule 1 to 7, an engine that supports rule 8 shall return the same bytes as the engine that supported only rules 1 to 7.
- [x] **ECO-VER-041**: If a version 8 state is evaluated with a catalog of rule 1 to 7, or a host calls quote for a state of version 1 to 7 with a rule 8 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-042**: When creating a machine from expansion.1, the engine shall start it as ECO-VER-036 (start of awakening.1) states, without outposts, spare seconds or a free change of leader.
- [x] **ECO-VER-043**: The engine shall meet for rule 8 every requirement that names rule 7, except where one that names rule 8 says otherwise.
- [x] **ECO-VER-044**: When an evaluation under rule 8 has produced 900,000 ÷ (400 + 4 × the digits of the Cycles) effects, rounded down, or 1,500, then the engine shall yield as ECO-CON-005 (a full answer) states.
- [x] **ECO-MOVE-047**: When a version 7 state is evaluated with a rule 8 catalog, the engine shall keep every field, open no place by itself, and then reach the stages and steps that its Operations meet, with their factors, Insights and one free change of leader.
- [x] **ECO-MOVE-048**: When a state of version 1 to 6 is evaluated with a rule 8 catalog, the engine shall meet ECO-MOVE-044 and ECO-MOVE-045 (moving to rule 7) with the stages of that catalog and then ECO-MOVE-047, in the same evaluation.
- [x] **ECO-MOVE-049**: When a decision was made under rule 7 and is evaluated after the move to expansion.1, the engine shall accept it in the same form and at the same price as without the move, unless the move itself changed what the machine has.

## Universes

- [x] **ECO-UNI-001**: While a place for universes is open and no universe has begun, the engine shall begin none until the player has chosen a pair.
- [x] **ECO-UNI-002**: When a player chooses a pair whose laws are open, whose line is free in the star in which the next universe would begin, with the number of the universes that have begun plus one, the engine shall keep it as the next pair in place of an earlier choice.
- [x] **ECO-UNI-003**: If no place for universes is open, a law of the pair is not open, or the number is not that of the next universe, then the engine shall reject the choice of a pair with locked, and if the line is taken, with maxLevel.
- [x] **ECO-UNI-004**: At the end of each credited second in solo mode with paid time left, while a place is free and the player has chosen a pair or a universe has begun before, the engine shall begin one universe in each free place and emit an effect of kind universeStarted that names its laws and its number.
- [x] **ECO-UNI-005**: When a universe begins, the engine shall take the chosen pair if it is still free in the star in which the universe begins, and otherwise the proposal, and shall forget the choice.
- [x] **ECO-UNI-006**: The engine shall propose the law with the most taken lines in that star among the open laws that have a free line there, from the second star on the heart chosen last before all others if it has one, and the first in catalog order on equal numbers, together with the first other open law in catalog order whose line with it is free.
- [x] **ECO-UNI-007**: The engine shall let the next universe begin in the first star that has a free line, and while every free line of a star belongs to a law that is not open, in no later star.
- [x] **ECO-UNI-008**: While a star has no free line among the open laws and is not full, the engine shall repeat its lit lines one after the other, and shall give for a repeated line the factor of the universe and neither a line nor a mark.
- [x] **ECO-UNI-009**: When a universe begins in the first star, the engine shall take as its amount the entry of the list of that star at the number of universes that have begun there before, and shall begin none while the list has no such entry.
- [x] **ECO-UNI-010**: When a universe begins in a later star, the engine shall take as its amount the first amount of that star × the share of its place in the order ÷ 10,000, rounded up, where the first amount of a star beyond the list is the last listed one multiplied by the published factor once for each star after it.
- [x] **ECO-UNI-011**: When a second is credited in solo mode, the engine shall add to every running universe the normal Operations of ECO-CHAL-002 (work of a Challenge), with the same count for Overclock.
- [x] **ECO-UNI-012**: When the progress of a universe reaches its amount, the engine shall end it on that second, multiply the speed of the machine by the factor for its star and emit an effect of kind universeFinished that names its laws and the number of lit lines of its star.
- [x] **ECO-UNI-013**: When a universe ends whose line was dark, the engine shall light the line and add one mark to each of its laws.
- [x] **ECO-UNI-014**: When the fifth line of a law in one star is lit, the engine shall add five marks to that law and emit an effect of kind lawFilled.
- [x] **ECO-UNI-015**: When the fifteenth line of a star is lit, the engine shall count the star as full, multiply speed by the factor of a full star, make one rebuild, one exchange among pairs and one change of leader free, and emit an effect of kind starFilled with the number of the star.
- [x] **ECO-UNI-016**: While a machine has more full stars than hearts, the engine shall allow choosing any law as a heart, any number of times, add the heart, remember the law as the last one chosen and emit an effect of kind heartChosen, and otherwise shall reject the choice with locked.
- [x] **ECO-UNI-017**: The engine shall take as the gift of a law (10,000 + points of a line × marks) ÷ 10,000 × the factor of a heart to the power of its hearts, without rounding.
- [x] **ECO-UNI-018**: The engine shall multiply by the gift of a law what the law raises: all production, Operations, Cycles, both while away or both while Overclock runs, and shall divide the prices of parts by it.
- [x] **ECO-UNI-019**: While a law raises what the machine makes during Overclock, the engine shall count its gift in the pay of jobs for the time in which Overclock runs by itself, and shall leave the strength of Overclock unchanged.
- [x] **ECO-UNI-020**: While a machine has full stars, the engine shall allow as many Breakthroughs as the finished Challenges and the full stars together, each from those of ECO-BREAK-001 (offered by a finished Challenge).
- [x] **ECO-UNI-021**: When jobs, climbs, universes and a stage fall on one tick, the engine shall meet ECO-POST-019 (order on one tick) and end the universes after the climbs and before the stage, in the order in which they began, and shall begin new ones after everything else that starts by itself.
- [x] **ECO-UNI-022**: When an absence or a visit is evaluated in any number of pieces, the engine shall reach the same universes on the same ticks as in one piece.
- [x] **ECO-UNI-023**: When a host calls quote under rule 9, the engine shall also return, before and after an allowed action, every running universe with its laws, star, amount, progress and the seconds until it ends without Overclock at the present production, the number, laws, star and amount of the next one if one can begin, the number of places and the gift of every law in millionths, rounded down, as text.
- [x] **ECO-UNI-024**: When a catalog changes amounts, factors, points or hearts, the engine shall leave the amount of a running universe and the speed already gained unchanged and shall apply the points and hearts of the catalog in force to all marks and hearts, and the release service shall reject a catalog that lowers either.

## The big tree

- [x] **ECO-TREE-001**: If a place of a rule 10 branch needs several others and a skill is missing in any of them, then the engine shall reject learning a skill of that place with locked.
- [x] **ECO-TREE-002**: While a place that is needed holds a choice, the engine shall accept either side of it.
- [x] **ECO-TREE-003**: While a machine has not reached the step that a skill names, the engine shall reject learning it with locked, and shall let a skill without one open with its branch.
- [x] **ECO-TREE-004**: When a player learns a skill with levels, the engine shall add one level to it, hold everything paid for it as its cost, and emit an effect of kind learned with its level.
- [x] **ECO-TREE-005**: The engine shall take as the price of level n of a skill with levels its cost × (the factor of the catalog)^(n − 1), rounded down to tens once at the end, and never maxLevel as the reason to reject one.
- [x] **ECO-TREE-006**: While a skill with levels is at level n, the engine shall count each of its effects as n factors of their own.
- [x] **ECO-TREE-007**: If a rebuild under rule 10 names anything but the learned skills with any number of them exchanged for the other side of their choice, then the engine shall reject it with locked.
- [x] **ECO-TREE-008**: When a rebuild under rule 10 keeps a skill with levels, the engine shall keep its level and everything paid for it.
- [x] **ECO-TREE-009**: If a skill raises headStart before the first outpost is open, bothResults before any pair has a result, or youngLaws before the first universe has begun, and nothing else that could act, then the engine shall reject learning it with locked.
- [x] **ECO-TREE-010**: When a player learns a skill of tree.1 on a machine that has just reached its step and may learn it, the engine shall change a rate, a price, an amount, a number of slots, a time or something that the machine holds within the first absence of a day after it.

### Perks

- [x] **ECO-PERK-001**: If a machine has not reached the step that a perk names, then the engine shall reject learning it with locked.
- [x] **ECO-PERK-002**: When a player learns a perk, the engine shall do what ECO-TREE-004 (a skill with levels) and ECO-TREE-006 (a factor for each level) say of a skill with levels.
- [x] **ECO-PERK-003**: The engine shall take as the price of level n of a perk its cost × (its factor)^(n − 1), rounded down to a whole Insight once at the end.
- [x] **ECO-PERK-004**: If a perk has as many levels as its catalog gives it, then the engine shall reject learning it with maxLevel.
- [x] **ECO-PERK-005**: While the step that frees perks is not reached, if the next level of a perk is higher than the levels of a stage times the stages reached from that of its step on, then the engine shall reject learning it with locked.
- [x] **ECO-PERK-006**: The engine shall not count perks among the learned skills that an effect grows with.
- [x] **ECO-PERK-007**: When a rebuild names the learned perks as ECO-TREE-007 (a rebuild only swaps sides) asks, the engine shall keep their levels and everything paid for them.
- [x] **ECO-PERK-008**: If a state holds more levels of a perk than the catalog in force opens, then the engine shall keep them and their effect.

### Gifts

- [x] **ECO-GIFT-001**: The engine shall reckon a gift of so many seconds as what the machine earns alone in that time at the moment of the gift, as ECO-TASK-003 (pay of a job) does, without the share of the length and without anything that raises the pay of jobs.
- [x] **ECO-GIFT-002**: When the engine pays a gift, it shall emit an effect of kind gift with the ID of what caused it, the skill, the Cycles paid and the number of gifts that it joins.
- [x] **ECO-GIFT-003**: While a machine has a skill that raises partyPay, the engine shall pay one gift of that many seconds for every doubling that a purchase brings a part past, by hand or by order, after the purchase.
- [x] **ECO-GIFT-004**: While a machine has a skill that raises climbPay, the engine shall pay one gift of that many seconds for every climb of an outpost.
- [x] **ECO-GIFT-005**: When a player learns a skill that raises partyPay or climbPay, the engine shall pay one such gift at once.

### Parts and upgrades

- [x] **ECO-FREE-001**: While a machine has a skill that raises freeParts, the engine shall add to a purchase of n parts n × the points ÷ 10,000 more, rounded down, without charging for them, and shall leave out those that would pass the limit.
- [x] **ECO-FREE-002**: When a purchase brings free parts, the engine shall price it by the number owned before it and the number paid for alone, and shall state the free ones in its effect, and in a quote before the purchase.
- [x] **ECO-FREE-003**: While a machine has a skill that raises freeLevels, the engine shall give every upgrade whose stage is reached the points that so many more levels would have, compounding if the upgrade does, and shall leave its level, its price and its last level unchanged.
- [x] **ECO-FREE-004**: While a machine has a skill that raises projectLevels, the engine shall allow so many more levels of every project with fewer than 1,000 levels, by hand and by plan, and shall leave every other project unchanged.

### Overclock and time away

- [x] **ECO-BURN-001**: While Overclock runs, a rule 10 state shall hold the tick from which it has run without a break, and a start while it runs shall not change that tick.
- [x] **ECO-BURN-002**: While a machine has a skill that raises burn, the engine shall multiply both factors of a running Overclock by 1 plus the points for each of 600, 1,200 and 1,800 seconds that it has run without a break.
- [x] **ECO-BURN-003**: While a machine has a skill that raises overclockWork, the engine shall add its number to the count of ECO-TASK-005 (work of a second during Overclock) for jobs, Challenges and universes.
- [x] **ECO-BURN-004**: While a machine has a skill that raises firstHour, the engine shall multiply the Operations and the Cycles of the first 3,600 credited seconds of each absence by 1 plus its points, and shall leave the work of jobs, Challenges and universes unchanged.
- [x] **ECO-BURN-005**: When an absence with at least one credited second ends, neither Overclock nor its wait runs and the machine has a skill that raises welcome, the engine shall start Overclock on that tick before anything else with the source auto.return and the tick, and shall start no wait.

### Orders under rule 10

- [x] **ECO-HAND-001**: When a player with a skill that raises orderNow places an order, the engine shall buy at that tick what an automatic order with the settings of the player would buy, with the ID of the decision as its source.
- [x] **ECO-HAND-002**: If the machine has no skill that raises orderNow, then the engine shall reject the order with locked, and if the order would buy nothing, with insufficientCycles.
- [x] **ECO-HAND-003**: While a machine has a skill that raises smartOrders, each part that an order buys shall come with the share of ECO-FREE-001 (free parts) raised by the points of that skill, and a part that the player buys shall not.
- [x] **ECO-HAND-004**: When a host calls quote for an order that can be placed, the engine shall also return the effects that the order would have.

### Jobs under rule 10

- [x] **ECO-STAMP-001**: While a machine has a skill that raises stampPay, the engine shall pay double for every finished job whose number that one divides, counting the finished jobs of all kinds except those that belong to a companion.
- [x] **ECO-STAMP-002**: When the player starts a job or chooses the next one, a rule 10 state shall hold with the running job that the player chose it.
- [x] **ECO-STAMP-003**: While a machine has a skill that raises chosenPay, the engine shall multiply the pay of a job that the player chose by 1 plus its points, and shall show the pay so in a quote for a job on offer.
- [x] **ECO-STAMP-004**: While a machine has a skill that raises alsoTrains, when a job has given its lessons the engine shall give the same lessons to the companion that then has the fewest, the first in catalog order on equal numbers, and emit an effect of kind lessons with that companion.
- [x] **ECO-STAMP-005**: While a machine has a skill that raises ownTasks, the engine shall keep so many more of the jobs running that belong to a companion, in catalog order, and shall otherwise keep one.
- [x] **ECO-STAMP-006**: While a machine has a skill that raises lessons, the engine shall multiply the lessons of every job by 1 plus its points, rounded down, and show them so in a quote.
- [x] **ECO-STAMP-007**: While a machine has a skill that raises lessonStep, the engine shall take its number off the lessons that ECO-LESSON-002 (levels) asks for each level.
- [x] **ECO-STAMP-008**: When a player learns a skill that raises lessonStep, the engine shall give every companion that gains no level by it the lessons that are missing to its next level.
- [x] **ECO-STAMP-009**: While a machine has a skill that raises bothResults, the engine shall also count the result that the player did not choose for a pair that has one, with the share of its points that the skill names, rounded down.

### Outposts under rule 10

- [x] **ECO-CLIMB-001**: When a player learns a skill that raises headStart, the engine shall let every open outpost climb so many times at once without losing growth, and shall add the seconds of the next climb to the spare ones for an outpost that has finished.
- [x] **ECO-CLIMB-002**: While a machine has a skill that raises headStart, when an outpost opens the engine shall let it climb so many times at once.
- [x] **ECO-CLIMB-003**: While a machine has a skill that raises climbSpeed, the engine shall take as the seconds of every climb those of the catalog × 10,000 ÷ (10,000 + its points), rounded up.
- [x] **ECO-CLIMB-004**: While a machine has a skill that raises outpostWork, the engine shall add its number to the seconds of growth that a second of Overclock gives to outposts.
- [x] **ECO-CLIMB-005**: While a machine has a skill that raises homeLeaders, every companion that leads no outpost shall give what it raises as a leader for the average number of stages of all outposts, rounded down, × the points of the skill, rounded down.

### Universes under rule 10

- [x] **ECO-DAWN-001**: While a machine has a skill that raises dawn, a universe shall begin with that share of its amount done, rounded down.
- [x] **ECO-DAWN-002**: When a player learns a skill that raises dawn, the engine shall add that share of its amount to every running universe, but leave at least a thousandth of an Operation to do.
- [x] **ECO-DAWN-003**: While a machine has a skill that raises youngLaws, each of the two laws of every running universe shall count so many more marks.
- [x] **ECO-DAWN-004**: While a machine has a skill that raises worldPlaces and a place for universes is open, the engine shall let so many more universes run at once.
- [x] **ECO-DAWN-005**: While a machine has a skill that raises weakLaw, when a universe ends and has given its own marks the engine shall add so many marks, one by one, to the open law with the fewest, the first in catalog order on equal numbers.
- [x] **ECO-DAWN-006**: When a player learns a skill that raises weakLaw, the engine shall give the marks of ECO-DAWN-005 (weakest law) for every universe that has ended.
- [x] **ECO-DAWN-007**: While a machine has a skill that raises laws, the engine shall multiply the gift of every law by 1 plus its points, also that of a law without a mark.

### What skills grow with

- [x] **ECO-GROW-001**: While a skill of a rule 10 machine grows with challenges, tasks, layers or universes, the engine shall count one step more than the Challenges that are finished, the jobs that are finished, the layers that all outposts have finished together, or the universes that have ended.
- [x] **ECO-GROW-002**: While a skill of a rule 10 machine grows with mateLevels or posts, the engine shall count exactly the levels of all companions together or the open outposts.
- [x] **ECO-GROW-003**: While a skill of a rule 10 machine raises boosted or companions, the engine shall count it beside the gift of the law or the companions and Breakthroughs that raise the same.

### Insights that never end

- [x] **ECO-PAY-001**: When a rule 10 machine reaches a step, the engine shall pay its Insights and add them to what steps have paid.
- [x] **ECO-PAY-002**: When a universe ends under rule 10, the engine shall pay the Insights that the catalog names for it, and those for a full star if it fills one, and emit an effect of kind insights for each.
- [x] **ECO-PAY-003**: When a rule 10 catalog pays more in all for the steps or for the universes and stars of a machine than these have paid, the engine shall pay the difference once and emit an effect of kind insights that names steps or universes.

## Moving a save to rule 9

- [x] **ECO-VER-045**: The engine shall evaluate a rule 9 catalog with a version 9 state, and one of version 1 to 8 that it moves first, by the rules of Expansion and those of this version.
- [x] **ECO-VER-046**: If a rule 9 catalog has no universes, does not have exactly six laws or exactly 15 shares, or an earlier catalog has universes or a later doubling of parts, or a version 9 state names a law that the catalog does not have or a line twice, then the engine shall return a malformed fault for the catalog and an invalidState fault for the state.
- [x] **ECO-VER-047**: The infinite.1 catalog shall contain the laws, amounts, factors, goals, prices, needs and strengths given in the economy design under Infinite rules and, for everything else, the values of expansion.1.
- [x] **ECO-VER-048**: When given any published case of a catalog of rule 1 to 8, an engine that supports rule 9 shall return the same bytes as the engine that supported only rules 1 to 8.
- [x] **ECO-VER-049**: If a version 9 state is evaluated with a catalog of rule 1 to 8, or a host calls quote for a state of version 1 to 8 with a rule 9 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-050**: When creating a machine from infinite.1, the engine shall start it as ECO-VER-042 (start of expansion.1) states, without a universe, a full star, a mark or a heart.
- [x] **ECO-VER-051**: The engine shall meet for rule 9 every requirement that names rule 8, except where one that names rule 9 says otherwise.
- [x] **ECO-VER-052**: While a rule 9 machine owns more of a part than the last listed milestone, the engine shall count one more doubling for every further number of zeros that the catalog states.
- [x] **ECO-VER-053**: The infinite.2 catalog shall contain the values of infinite.1, except for its ID, its minimum client build and the first stage as the one that opens plans with several projects.
- [x] **ECO-VER-054**: The price of the last level of every project of infinite.2 shall be below 10^1000.
- [x] **ECO-VER-055**: The infinite.3 catalog shall contain the goals that the economy design gives under A shorter Server and, for everything else except its ID, the values of infinite.2.
- [x] **ECO-MOVE-050**: When a version 8 state is evaluated with a rule 9 catalog, the engine shall keep every field, begin no universe, and then reach the stages and steps that its Operations meet, with their factors and Insights.
- [x] **ECO-MOVE-051**: When a state of version 1 to 7 is evaluated with a rule 9 catalog, the engine shall meet ECO-MOVE-048 (moving to rule 8) with the stages of that catalog and then ECO-MOVE-050 (moving to rule 9), in the same evaluation.
- [x] **ECO-MOVE-052**: When a decision was made under rule 8 and is evaluated after the move to infinite.1, the engine shall accept it in the same form and at the same price as without the move, unless the move itself changed what the machine has.

## Moving a save to rule 10

- [x] **ECO-VER-056**: The engine shall evaluate a rule 10 catalog with a version 10 state, and one of version 1 to 9 that it moves first, by the rules of Infinite and those of this version.
- [x] **ECO-VER-057**: If a rule 10 catalog has no list of needs for a branch, no Insights for universes or no list of earlier Insights, or a catalog of an earlier rule has any of these, a step or levels of a skill, or a word that only rule 10 knows, then the engine shall return a malformed fault.
- [x] **ECO-VER-058**: If a version 10 state holds a level of a skill without levels, none of one that has them, an Overclock that began later than its tick, or more Insights paid than it has received, then the engine shall return an invalidState fault.
- [x] **ECO-VER-059**: The tree.1 catalog shall contain the skills, prices, steps, strengths and Insights given in the economy design under Big tree rules and, for everything else, the values of infinite.3.
- [x] **ECO-VER-060**: When given any published case of a catalog of rule 1 to 9, an engine that supports rule 10 shall return the same bytes as the engine that supported only rules 1 to 9.
- [x] **ECO-VER-061**: If a version 10 state is evaluated with a catalog of rule 1 to 9, or a host calls quote for a state of version 1 to 9 with a rule 10 catalog, then the engine shall return a versionMismatch fault.
- [x] **ECO-VER-062**: The engine shall meet for rule 10 every requirement that names rule 9, except where one that names rule 10 says otherwise.
- [x] **ECO-VER-063**: The tree.2 catalog shall contain the goals that the economy design gives under A shorter Workstation and, for everything else except its ID, the values of tree.1.
- [x] **ECO-VER-064**: If a catalog of an earlier rule than 10 has perks, a skill of the tree has a highest level, or a list of perks is empty, names a step that no stage has, opens no level for a stage or has a perk without a factor above one, without a step, with a growing effect, with a highest level of 0 or with the ID of a skill, then the engine shall return a malformed fault.
- [x] **ECO-VER-065**: When given any published case of a catalog without perks, an engine that supports perks shall return the same bytes as the engine before it.
- [x] **ECO-VER-066**: The perks.1 catalog shall contain the perks that the economy design gives under Perks, the amounts of universes given there and, for everything else except its ID and its minimum build, the values of tree.2.
- [x] **ECO-VER-067**: The perks.2 catalog shall contain the amounts of universes that the economy design gives under Even late stars, none of them above that of perks.1, and, for everything else except its ID, the values of perks.1.
- [x] **ECO-MOVE-053**: When a version 9 state is evaluated with a rule 10 catalog, the engine shall keep every field, take the steps of the list of earlier Insights as paid, pay what ECO-PAY-003 (the difference) states, and then reach the stages and steps that its Operations meet.
- [x] **ECO-MOVE-054**: When a state of version 1 to 8 is evaluated with a rule 10 catalog, the engine shall meet ECO-MOVE-051 (moving to rule 9) with the stages of that catalog and then ECO-MOVE-053, in the same evaluation.
- [x] **ECO-MOVE-055**: When a decision was made under rule 9 and is evaluated after the move to tree.1, the engine shall accept it in the same form and at the same price as without the move, unless the move itself changed what the machine has.
- [x] **ECO-MOVE-056**: While a skill that grows with the number of skills reaches its highest bonus, a skill learned later shall leave it unchanged.

## Moving a save to rule 7

- [x] **ECO-MOVE-044**: When a version 6 state is evaluated with a rule 7 catalog, the engine shall keep every field, add no companion that its steps have not brought, and then reach the stages and steps that its Operations meet, with their factors, Insights and companions.
- [x] **ECO-MOVE-045**: When a state of version 1 to 5 is evaluated with a rule 7 catalog, the engine shall meet ECO-MOVE-037 to ECO-MOVE-042 (moving to fixed prices) with the stages of that catalog and then ECO-MOVE-044, in the same evaluation.
- [x] **ECO-MOVE-046**: When a decision was made under rule 6 and is evaluated after the move to awakening.1, the engine shall accept it in the same form and at the same price as without the move, unless the move itself changed what the machine has.

## Daily

- [x] **ECO-DAY-001**: The daily.1 catalog shall contain the kinds of goals, their amounts and steps, the pay of a goal and the prizes that the economy design gives under Daily, and, for everything else except its ID, its rule version and its minimum build, the values of perks.2.
- [x] **ECO-DAY-002**: If a catalog of an earlier rule than 11 has an entry daily, one of rule 11 has none, or the entry has no goal a day, no pay, no kind, a kind twice, an amount of 0, amounts or prizes out of order, a prize without a value, a step that no stage has or an item that no kind counts, then the engine shall return a malformed fault.
- [x] **ECO-DAY-003**: When a player sends startDaily with a number of seconds from 0 to 604,800 and Daily is open and has not started, the engine shall keep the distance of the weeks that the number gives and deal the goals of the first day at once.
- [x] **ECO-DAY-004**: If startDaily comes before the step that opens Daily or after Daily has started, then the engine shall refuse it with locked, and if its number is above 604,800 it shall return a malformed fault.
- [x] **ECO-DAY-005**: While Daily has started, the engine shall begin a day every 86,400 machine seconds and a week every seventh day, counted from the distance kept by ECO-DAY-003 (start), whatever the activity, the allowance or the rate of the machine.
- [x] **ECO-DAY-006**: When a day begins, the engine shall replace the goals of the day before by new ones, as many as the catalog names or as many as are on offer.
- [x] **ECO-DAY-007**: When the engine deals a goal, it shall take the first kind on offer from the kept place on, going round the list of kinds once, and shall keep the place behind it.
- [x] **ECO-DAY-008**: The engine shall offer a kind only while its step is reached, its last step is not, no goal of today has it, and the machine has as many steps, projects, upgrades and designs or stages of outposts left as the goal asks for, and for companions at least one of them.
- [x] **ECO-DAY-009**: When the engine deals a goal, it shall fix its amount from the last entry of its kind whose step is reached, and an amount in seconds as the Cycles or Operations that the machine makes alone in that time at that moment.
- [x] **ECO-DAY-010**: While a goal is unfinished, the engine shall add to it what its kind counts under the economy design, whether the player or the automation did it, up to its amount.
- [x] **ECO-DAY-011**: The engine shall not count free levels of parts and upgrades toward a goal.
- [x] **ECO-DAY-012**: When a goal reaches its amount, the engine shall, in the same machine second and after everything else due in it, pay the Cycles that the machine makes alone in the catalog's seconds for a goal, count it for the week and emit an effect of kind goalFinished with its kind, its number in the week and the Cycles.
- [x] **ECO-DAY-013**: When the number of goals finished in the week reaches one that the catalog gives a prize, the engine shall keep that prize as waiting, with its Cycles or Insights fixed at that moment.
- [x] **ECO-DAY-014**: When a player opens a waiting prize, the engine shall pay it once and emit an effect of kind prize with its number of goals and what it paid, and shall refuse openPrize with locked if that prize does not wait.
- [x] **ECO-DAY-015**: When a week begins, the engine shall pay every prize that still waits, emit the effect of ECO-DAY-014 (prize) for each, and count the goals of the week from zero, after the goals finished in that second and before it deals new ones.
- [x] **ECO-DAY-016**: When a player swaps an unfinished goal of today, the engine shall put the next kind under ECO-DAY-007 (turns) in its place with nothing done, and shall refuse swapGoal with locked if today has no such goal, it is finished or no other kind is on offer.
- [x] **ECO-DAY-017**: The engine shall return the same state and effects for a span with Daily however the span is divided.
- [x] **ECO-DAY-018**: The output for the present machine shall name the Cycles that a goal would pay now and what each prize would be worth now.
- [x] **ECO-DAY-019**: If a state of version 11 has no entry daily, an earlier state has one, or the entry names an unknown kind or a kind twice, more done than its amount, an amount of 0, a place outside the list, a distance outside the week or a prize for more goals than the week has, then the engine shall return an invalidState fault.
- [x] **ECO-DAY-020**: The engine shall meet for rule 11 every requirement that names rule 9 or rule 10, except where one that names rule 11 says otherwise.
- [x] **ECO-DAY-021**: When given any published case of a catalog before daily.1, an engine that supports rule 11 shall return the same bytes as the engine before it.
- [x] **ECO-DAY-022**: When a version 10 state is evaluated with a rule 11 catalog, the engine shall keep every field, pay nothing for passed steps again and add an entry daily without goals, prizes or a start.
- [x] **ECO-DAY-023**: When a state of version 1 to 9 is evaluated with a rule 11 catalog, the engine shall meet ECO-MOVE-054 (moving to rule 10) and then ECO-DAY-022 in the same evaluation.

### Season pass

- [x] **ECO-PASS-001**: The season.1 catalog shall contain the track, levels, goals, rewards and seasons that the economy design gives under Season pass, and, for everything else except its ID, its rule version and its minimum build, the values of daily.1.
- [x] **ECO-PASS-002**: If a catalog of an earlier rule than 12 has an entry pass, one of rule 12 has none, or the entry has no season, a season or track twice, a season of an unknown track, or a track without a week, without a level, with a level or an extra reward that takes no goal or pays not exactly one of seconds, steps and the medal, or with more than one medal or one after the last level, then the engine shall return a malformed fault.
- [x] **ECO-PASS-003**: When Daily starts under rule 12, the engine shall begin the first season under ECO-PASS-011 (order), which ends with the number of weeks of its track after the next beginning of a week, or after this moment if a week begins now.
- [x] **ECO-PASS-004**: When a goal is finished, the engine shall count it for the season, after paying the goal and laying its prize ready.
- [x] **ECO-PASS-005**: When the goals of the season complete a level without the medal, the engine shall keep its reward as waiting, with the Cycles that the machine makes alone in the seconds of that level or so many times the Insights of a step as it names, fixed at that moment, and emit an effect of kind passLevel with the season and the level.
- [x] **ECO-PASS-006**: When the goals of the season complete the level with the medal, the engine shall add the season and its number to the medals once and emit the effect of ECO-PASS-005 (level).
- [x] **ECO-PASS-007**: When as many goals as the track names for extra were finished after the last level or after the last such reward, the engine shall keep the reward of extra as in ECO-PASS-005 (level) as waiting, numbered on from the last level, without an effect of kind passLevel.
- [x] **ECO-PASS-008**: When a player sends collectPass, the engine shall pay every waiting reward once in the order of the levels and emit for each an effect of kind passReward with its level and what it paid, and shall refuse collectPass with locked if none waits.
- [x] **ECO-PASS-009**: When a week begins, the engine shall pay every reward that still waits, with the effects of ECO-PASS-008 (collecting), after the prizes of Daily and before it deals new goals.
- [x] **ECO-PASS-010**: When the last week of a season has ended, the engine shall emit an effect of kind passEnded with the season and the level reached, and begin the next season in the same second with no goals and the weeks of its own track.
- [x] **ECO-PASS-011**: The engine shall take as the next season the first one in the catalog's list that this player has not had, or else the one that is longest ago, and keep those that the player had.
- [x] **ECO-PASS-012**: The engine shall return the same state and effects for a span with a season however the span is divided.
- [x] **ECO-PASS-013**: The output for the present machine shall name for each kind of reward of the present season, once and in the order of its levels, what it would pay now, and a quote of collectPass the sum of what waits.
- [x] **ECO-PASS-014**: If a state of version 12 has no entry pass, an earlier state has one, or the entry has number 0, a season that the catalog lacks, weeks while Daily has not started or none while it has, more weeks than its season can have, goals or rewards without weeks, a reward for a level that was not reached or gives the medal, rewards out of order, a reward with both Cycles and Insights or neither, a medal of a later season, of an unknown one or twice, or among the seasons that were played the present one, one twice, or as many as its number, then the engine shall return an invalidState fault.
- [x] **ECO-PASS-015**: The engine shall meet for rule 12 every requirement that names rule 9, rule 10 or rule 11, except where one that names rule 12 says otherwise.
- [x] **ECO-PASS-016**: When given any published case of a catalog before season.1, an engine that supports rule 12 shall return the same bytes as the engine before it.
- [x] **ECO-PASS-017**: When a version 11 state is evaluated with a rule 12 catalog, the engine shall keep every field, and add an entry pass with the first season of the list, number 1, no goals, no rewards, no medals and nothing played, which begins under ECO-PASS-003 (start) at this moment if Daily has started.
- [x] **ECO-PASS-018**: When a state of version 1 to 10 is evaluated with a rule 12 catalog, the engine shall meet ECO-DAY-022 and ECO-DAY-023 (entering rule 11) and then ECO-PASS-017 in the same evaluation.

### Rule 13: XP from everything

- [ ] **ECO-XP-001**: The season.2 catalog shall contain the XP of each level and deed, the steps and the amounts that the economy design gives under XP from everything, keep the goals of each level for saves that move, and have for everything else except its ID, its versions and its minimum build the values of season.1.
- [ ] **ECO-XP-002**: If a catalog of an earlier rule than 13 names a step that opens the season, gains or the XP of a level, one of rule 13 lacks one of them, a deed stands twice, gives no XP, has no amount, an amount of zero, a step that the catalog lacks, steps that do not rise or an end at or before its first step, or a track gives goals to some of its levels only, then the engine shall return a malformed fault.
- [ ] **ECO-XP-003**: When a deed of the catalog's list happens, the engine shall count it for the season with the last amount whose step is reached at that moment, and not count it before the first.
- [ ] **ECO-XP-004**: While the step that opens the season is not reached, the engine shall add XP and complete no level. When it is reached, the engine shall complete at once every level for which the XP suffices, with the rewards of that moment.
- [ ] **ECO-XP-005**: The engine shall count as deeds a new stage, a new step, a finished goal of Daily, a bought design, a skill level, a finished project, a finished job, a part doubled by its number, an Overclock that the player starts, a finished Challenge, a companion that arrives, an opened outpost, a stage of an outpost, a finished universe and a full star, whether the player or the machine causes them, and shall count nothing that only the entry into a new rule brings.
- [ ] **ECO-XP-006**: Where an amount takes several deeds, the engine shall give the XP once for each full amount and keep the rest, also when a season ends.
- [ ] **ECO-XP-007**: When a player exchanges skills for the other side of their choice, the engine shall give no XP.
- [ ] **ECO-XP-008**: The engine shall add the XP of a moment after its goals are paid, and complete every level that it fills in their order, each with its own reward and effect.
- [ ] **ECO-XP-009**: When Daily starts, the engine shall give the season its weeks under ECO-PASS-003 (start) and keep its XP, its waiting rewards and, if it has any XP, its material.
- [ ] **ECO-XP-010**: When a season ends, the engine shall begin the next one without XP.
- [ ] **ECO-XP-011**: While a reward after the last level waits, the engine shall add the next one of the same kind to it under the later number, so that the rewards that wait are never more than the levels and one.
- [ ] **ECO-XP-012**: The engine shall meet for rule 13 every requirement that names an earlier rule from 9 on, except that XP takes the place of goals wherever one of them counts goals for a level, and return the same state and effects however a span is divided.
- [ ] **ECO-XP-013**: If a season of a version 13 state has goals, lacks XP or the counts of deeds, has counts out of order, twice or of zero, a reward of a level that is not reached or not open, or a medal of the present season without its level, or a version 12 state has any of them, then the engine shall return an invalidState fault.
- [ ] **ECO-XP-014**: When a version 12 state is evaluated with a rule 13 catalog, the engine shall keep every field, and turn the goals of the season into the XP of the levels that they completed and the same share of the next one, without an effect, a reward or a medal for it.
- [ ] **ECO-XP-015**: When a state of version 1 to 11 is evaluated with a rule 13 catalog, the engine shall meet the entry into rule 12 and then begin the season without XP.
- [ ] **ECO-XP-016**: When given any published case of a catalog before season.2, an engine that supports rule 13 shall return the same bytes as the engine before it.

## Pace

- [x] **ECO-PACE-001**: The balance simulator shall play the published catalog bytes through the shipped engine.
- [x] **ECO-PACE-002**: When the balance simulator plays a catalog that is ready for publication, the regular player defined in the economy design shall reach new stages at the times required by the Pace metric in the high-level design.
- [x] **ECO-PACE-003**: When the balance simulator plays machines.1 and leaves out any one upgrade, coolers, low-power design, pipelining or the research plan, so that the player starts every project by hand, the regular player defined in the economy design shall reach the last stage later by at least the share required by the Pace metric in the high-level design.
- [x] **ECO-PACE-004**: When the balance simulator plays a rule 3 catalog that is ready for publication and leaves out any one upgrade, design, project or the research plan, the regular player defined in the economy design shall reach the last stage later by at least the share required by the Pace metric in the high-level design.
- [x] **ECO-PACE-005**: When the balance simulator plays a rule 3 catalog that is ready for publication, the regular player shall buy at least ten different parts, upgrades and designs on every day until the last stage, and shall wait no longer than two days for one never bought before or, after the last of them, for the last stage.
- [x] **ECO-PACE-006**: When the balance simulator plays a rule 3 catalog, its scripted player shall also consider buying up to the next milestone of a part and buying the parts that a closed design needs together with that design.
- [x] **ECO-PACE-007**: When the balance simulator plays a rule 4 catalog that is ready for publication, the regular player shall learn skills as the economy design defines and shall reach new stages at the times required by the Pace metric in the high-level design.
- [x] **ECO-PACE-008**: When the balance simulator plays a rule 4 catalog that is ready for publication, the regular player shall buy, or have ordered by the machine, at least ten different parts, upgrades and designs on every day until the last stage, and shall wait no longer than 36 hours for something never had before, skills included, or after the last of them for the last stage.
- [x] **ECO-PACE-009**: When the balance simulator plays a rule 4 catalog that is ready for publication and leaves out any one upgrade, design, project or the research plan, the regular player shall reach the last stage at least 10% later.
- [x] **ECO-PACE-010**: When the balance simulator plays a rule 4 catalog that is ready for publication with a player who learns the skill for research plans and then completes the branch of a skill first, leaving out that skill, and any later one that only shortens its interval, with their Insights unspent shall make this player reach the last stage at least 10% later, for each skill and both choices of a place.
- [x] **ECO-PACE-011**: When the balance simulator plays a rule 4 catalog that is ready for publication with a player who learns the skill for research plans and then completes one branch first, that player shall reach the last stage at most a quarter later than the regular player, for every branch.
- [x] **ECO-PACE-012**: When the balance simulator moves a machine of a rule 3 or rule 4 catalog to the rule 4 catalog that would replace it, at each of eight moments spread over the era, that machine shall reach its next stage no later than without the move.
- [x] **ECO-PACE-013**: When the balance simulator plays a rule 4 catalog that is ready for publication with a player who learns Automation first and keeps the first settings for orders, that player shall find something affordable to buy on at least nine of ten visits after the first day.
- [x] **ECO-PACE-014**: When the balance simulator plays a rule 6 catalog that is ready for publication, it shall ask every question on four calendars, with all visits 18 and 6 minutes earlier and later, and shall use the mean of the four differences.
- [x] **ECO-PACE-015**: When the balance simulator plays a rule 6 catalog that is ready for publication, the regular player shall go from the last step of Supercomputer to the last step of Neural Network in 8 to 12 days, which is called the time for the Networks era below.
- [x] **ECO-PACE-016**: When the balance simulator plays a rule 6 catalog that is ready for publication, the regular player shall meet ECO-PACE-008 (ten different things a day and something never had before) on each of the four calendars during the Networks era, with at most 24 hours in place of 36, and shall never wait longer than 12 hours for a stage, a step or something never had before, new kinds of jobs left out.
- [x] **ECO-PACE-017**: When the balance simulator plays a rule 6 catalog that is ready for publication and leaves out any one upgrade, design or project of the Networks era, the regular player shall need at least 10% longer for that era.
- [x] **ECO-PACE-018**: When the balance simulator plays a rule 6 catalog that is ready for publication with a player who learns the Networking branch first, leaving out any one of its skills with its Insights unspent shall make this player need at least 10% longer for the Networks era, for both choices of a place.
- [x] **ECO-PACE-019**: When the balance simulator plays a rule 6 catalog that is ready for publication with a player who learns the Networking branch first, that player shall need at most a quarter longer for the Networks era than the regular player, whichever of its paths comes first.
- [x] **ECO-PACE-020**: When the balance simulator plays the first four branches of infinite.3 with a player who goes for the choice of any one branch or of all branches first, that player shall reach the last step of Supercomputer at most a quarter later than the regular player.
- [x] **ECO-PACE-021**: When the balance simulator plays a rule 6 catalog that is ready for publication, a player who does no jobs shall need at least 10% longer for the Networks era than the regular player and at most twice as long, and a player who chooses no Breakthrough shall need at least 10% longer.
- [x] **ECO-PACE-022**: When the balance simulator plays a rule 6 catalog that is ready for publication, a player who prefers jobs that pay Cycles, and one who prefers jobs that pay lab time, each taking another offer when none of that kind is there, shall need at most 15% longer for the Networks era than the regular player.
- [x] **ECO-PACE-023**: When the balance simulator plays a rule 6 catalog that is ready for publication, players who choose different Breakthroughs first shall need times for the Networks era that differ by at most 10%.
- [x] **ECO-PACE-024**: When the balance simulator moves a machine of a rule 4 catalog to the rule 6 catalog that would replace it, at each of eight moments before its last step, that machine shall reach its next stage no later than without the move.
- [x] **ECO-PACE-025**: When the balance simulator moves a machine that has waited after the last step of Supercomputer to a rule 6 catalog, after 14, 30, 60 and 120 days, that machine shall enter at the same or a later step the longer it has waited, and shall still have at least three days of the Networks era before it.
- [x] **ECO-PACE-026**: When the balance simulator plays tree.2, ECO-PACE-009 (every purchase matters), ECO-PACE-010 (every skill matters) and ECO-PACE-011 (no bad branch) shall hold for the first four branches and for everything that opens before Data Center, measured up to the last step of Supercomputer and averaged over twelve starting times spread over the day, except that Load balancing, Cluster, Wide memory, Power planes and Faster rhythm shall matter by at least 7%.
- [x] **ECO-PACE-027**: When the balance simulator plays a rule 6 catalog that is ready for publication with a player who takes the other skill of any one choice of the first four branches, or of all of them, from the start of the Networks era, that player shall need a time for the era that differs from that of the regular player by at most 10%.
- [x] **ECO-PACE-028**: When the balance simulator plays networks.2 with each of the regular, light and keen player, one with two visits a day of three minutes, one with two of one minute and a regular one who always buys the cheapest thing, that player shall reach every step no later than with networks.1.
- [x] **ECO-PACE-029**: When the balance simulator moves a machine of networks.1 to networks.2 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-030**: When the balance simulator plays networks.2 with the keen player, who looks every 15 seconds, that player shall never wait longer than 20 minutes from any moment of the first hour for something never had before or a step.
- [x] **ECO-PACE-031**: When the balance simulator plays networks.2, the regular player shall buy at least 500 times, by hand or by order, within 24 hours after each stage from Computer on.
- [x] **ECO-PACE-032**: When the balance simulator plays a rule 7 catalog that is ready for publication, the regular player shall go from the last step of Neural Network to the last step of Planetary Computer in 10 to 14 days, which is called the time for the Awakening era below.
- [x] **ECO-PACE-033**: When the balance simulator plays a rule 7 catalog that is ready for publication, the regular player shall buy at least ten different parts, upgrades and designs on every day of the Awakening era, and shall never wait longer than 24 hours for something never had before, nor longer than 12 for a stage, a step or something never had before. Companions and results of pairs count as something new, new kinds of jobs do not.
- [x] **ECO-PACE-034**: When the balance simulator plays a rule 7 catalog that is ready for publication and leaves out any one upgrade, design or project of the Awakening era, the regular player shall need at least 10% longer for that era.
- [x] **ECO-PACE-035**: When the balance simulator plays a rule 7 catalog that is ready for publication in which one companion never arrives, with its lessons going to the others and its pair without a result, the regular player shall need at least 10% longer for the Awakening era, for every companion.
- [x] **ECO-PACE-036**: When the balance simulator plays a rule 7 catalog that is ready for publication with a player who takes no result for one pair, that player shall need at least 10% longer for the Awakening era than one who takes a result, for each pair and each of its two results.
- [x] **ECO-PACE-037**: When the balance simulator plays a rule 7 catalog that is ready for publication, taking the other result of any one pair shall change the time for the Awakening era by at most 10%.
- [x] **ECO-PACE-038**: When the balance simulator plays a rule 7 catalog that is ready for publication in which no job gives a lesson, the regular player shall need at least 10% longer for the Awakening era.
- [x] **ECO-PACE-039**: When the balance simulator plays a rule 7 catalog that is ready for publication with players who always prefer another companion, their times for the Awakening era shall differ by at most 10%.
- [x] **ECO-PACE-040**: When the balance simulator plays a rule 7 catalog that is ready for publication in which no companion arrives, the regular player shall need at most three and three quarter times as long for the Awakening era.
- [x] **ECO-PACE-041**: When the balance simulator plays a rule 7 catalog that is ready for publication, a player who chooses no Breakthrough at the second Challenge shall need at least 10% longer for the Awakening era, and players who choose different ones shall need times that differ by at most 10%.
- [x] **ECO-PACE-042**: When the balance simulator moves a machine of networks.2 to awakening.1 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-043**: When the balance simulator moves a machine that has waited after the last step of Neural Network to awakening.1, after 14, 30, 60 and 120 days, that machine shall enter at the same or a later step the longer it has waited, and shall still have at least three days of the Awakening era before it.
- [x] **ECO-PACE-044**: When the balance simulator plays awakening.1 up to the last step of Neural Network, every player of ECO-PACE-028 (no step later than before) shall reach every step on the same tick as with networks.2.

- [x] **ECO-PACE-045**: When the balance simulator plays a rule 8 catalog that is ready for publication, the regular player shall need between ten and fourteen days from the last step of Planetary Computer to that of Interstellar Network.
- [x] **ECO-PACE-046**: When the balance simulator plays a rule 8 catalog that is ready for publication, the regular player shall buy at least ten different parts, upgrades and designs on every day of the Expansion era, and shall never wait longer than 24 hours for something never had before, nor longer than 13 for a stage, a step or something never had before.
- [x] **ECO-PACE-047**: When the balance simulator plays a rule 8 catalog that is ready for publication and leaves out any one upgrade, design, project or place of the Expansion era, the regular player shall need at least 10% longer for that era.
- [x] **ECO-PACE-048**: When the balance simulator plays a rule 8 catalog that is ready for publication with players who send the same companion to every place first and the others in catalog order, one player for each companion, their times for the Expansion era shall differ by at most 10%.
- [x] **ECO-PACE-049**: When the balance simulator plays a rule 8 catalog that is ready for publication in which no leader has an effect for leading, the regular player shall need at least 10% longer for the Expansion era.
- [x] **ECO-PACE-050**: When the balance simulator plays a rule 8 catalog that is ready for publication, a player who chooses no Breakthrough at the third Challenge shall need at least 10% longer for the Expansion era, and players who choose different ones shall need times that differ by at most 10%.
- [x] **ECO-PACE-051**: When the balance simulator plays a rule 8 catalog that is ready for publication, a regular player who opens a place during a visit shall see at least six climbs within three minutes, shall not have finished the first outpost before the last step of Lunar Grid, and shall wait at most 16 hours between two climbs from the first opening to the end of the era.
- [x] **ECO-PACE-052**: When the balance simulator moves a machine of awakening.1 to expansion.1 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-053**: When the balance simulator moves a machine that has waited after the last step of Planetary Computer to expansion.1, after 14, 30, 60 and 120 days, that machine shall enter at the same or a later step the longer it has waited, and shall still have at least three days of the Expansion era before it.
- [x] **ECO-PACE-054**: When the balance simulator plays expansion.1 up to the last step of Planetary Computer, every player of ECO-PACE-028 (no step later than before) shall reach every step on the same tick as with awakening.1.

- [x] **ECO-PACE-055**: When the balance simulator plays a rule 9 catalog that is ready for publication, the regular player shall need between eight and eleven days from the last step of Interstellar Network to that of Digital Singularity.
- [x] **ECO-PACE-056**: When the balance simulator plays a rule 9 catalog that is ready for publication, the regular player shall buy at least ten different parts, upgrades and designs on every day of the Infinite era, and shall never wait longer than 24 hours for something never had before, nor longer than 13 for a stage, a step, the end of a universe or something never had before.
- [x] **ECO-PACE-057**: When the balance simulator plays a rule 9 catalog that is ready for publication and leaves out any one upgrade, design, project or skill of the Infinite era, all universes, or the gifts of all laws, the regular player shall need at least 10% longer for that era.
- [x] **ECO-PACE-058**: When the balance simulator plays a rule 9 catalog that is ready for publication, a player who chooses no Breakthrough at the fourth Challenge shall need at least 10% longer for the Infinite era, and players who choose different ones shall need times that differ by at most 10%.
- [x] **ECO-PACE-059**: When the balance simulator plays a rule 9 catalog that is ready for publication, the first universe of the second star shall pass a millionth of its amount within three minutes, no universe that begins before the last step of Digital Singularity shall take longer than 30 hours, and the first star shall have at least nine lines at the last step of Digital Singularity and be full at most four days later.
- [x] **ECO-PACE-060**: When the balance simulator plays infinite.1 for the regular, the light and the keen player from the last step of Digital Singularity through 30 stars, every star shall take each of them between four and eleven days, and no star shall take less than three quarters or more than four thirds of the time of the star before it.
- [x] **ECO-PACE-061**: When the balance simulator plays infinite.1 after the last step of Digital Singularity, a regular player whose third star gives neither its factor nor a heart shall need at least 10% longer for the next star, and so shall one for whom the universes of that star give nothing.
- [x] **ECO-PACE-062**: When the balance simulator plays infinite.1 after the last step of Digital Singularity, players who choose the same law as every heart, one player for each law, and one who takes them in turn shall need times for ten stars that differ by at most 10%.
- [x] **ECO-PACE-063**: When the balance simulator moves a machine of expansion.1 to infinite.1 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-064**: When the balance simulator moves a machine that has waited after the last step of Interstellar Network to infinite.1, after 14, 30, 60 and 120 days, that machine shall enter at the same or a later step the longer it has waited, and after 14 days shall still have at least one day of the Infinite era before it.
- [x] **ECO-PACE-065**: When the balance simulator plays infinite.1 up to the last step of Interstellar Network, every player of ECO-PACE-028 (no step later than before) shall reach every step before Interstellar Network on the same tick as with expansion.1, and the steps of that stage no later.
- [x] **ECO-PACE-066**: When the balance simulator plays infinite.2 up to the last step of Supercomputer, every player of ECO-PACE-028 (no step later than before) shall reach every step up to the first of Computer no later than with infinite.1, and every later step at most 1% later.
- [x] **ECO-PACE-067**: When the balance simulator plays infinite.3 up to the last step of Supercomputer, every player of ECO-PACE-028 (no step later than before) shall reach every step no later than with infinite.2, and Data Center at least a day earlier.
- [x] **ECO-PACE-068**: When the balance simulator plays infinite.3, the regular, the light and the keen player and one with three visits a day of 30 minutes shall need at most 1.75 days for Server and at most 2.5 for Supercomputer, and none of them shall wait longer than 18 hours between two steps of these stages.
- [x] **ECO-PACE-069**: When the balance simulator moves a machine of infinite.2 to infinite.3 at each of eight moments between Workstation and Data Center, that machine shall reach every later step up to the first of Data Center no later than without the move.

- [x] **ECO-PACE-070**: When the balance simulator plays tree.1 and nothing is bought with money, the regular player shall reach the last step of Digital Singularity between day 25 and day 32, and the light and the keen player no later than with infinite.3.
- [x] **ECO-PACE-071**: When the balance simulator plays tree.1, from day 10 to the last step of Digital Singularity the regular player shall never wait longer than 48 hours for a skill learned for the first time.
- [x] **ECO-PACE-072**: When the balance simulator plays tree.1 without the new skills of any one branch, with their Insights unspent, the regular player shall reach the last step of Digital Singularity at least half a day later, or the tenth full star when the branch is Intelligence or Singularity.
- [x] **ECO-PACE-073**: When the balance simulator plays tree.1 with players who learn the new skills of one branch before those of the others, one player for each branch, they shall reach the last step of Digital Singularity at times that differ by at most 10% from that of the regular player.
- [x] **ECO-PACE-074**: When the balance simulator plays tree.1 after the last step of Digital Singularity, a player who has one level more of any one crown shall fill the next star in at most ten elevenths of the time.
- [x] **ECO-PACE-075**: When the balance simulator plays tree.1 through 30 stars without bought Insights, every star after the first shall take the regular player between four and nine days, and no star less than three quarters or more than four thirds of the time of the star before it.
- [x] **ECO-PACE-076**: When the balance simulator adds 1,000 or 10,000 Insights to a machine on day 11, that machine shall reach every later step no later than without them, and with 10,000 no star up to the thirtieth shall take less than a day.
- [x] **ECO-PACE-077**: When the balance simulator moves a machine of infinite.3 to tree.1 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-078**: When the balance simulator plays tree.1 up to the first step of Neural Network, every player of ECO-PACE-028 (no step later than before) shall reach every step on the same tick as with infinite.3.
- [x] **ECO-PACE-079**: When the balance simulator plays tree.2 up to the first step of Data Center, every player of ECO-PACE-028 (no step later than before) shall reach every step no later than with tree.1, and Server at least an hour earlier.
- [x] **ECO-PACE-080**: When the balance simulator plays tree.2, the regular, the light and the keen player, each starting at midnight and at 9 in the morning, and one with three visits a day of 30 minutes shall need at most 16 hours for Workstation and at most 37 for Server, and none of them shall wait longer than 12 hours between two steps of these stages.
- [x] **ECO-PACE-081**: When the balance simulator moves a machine of tree.1 to tree.2 at each of eight moments between Workstation and Data Center, that machine shall reach every later step up to the first of Data Center no later than without the move.
- [x] **ECO-PACE-082**: When the balance simulator plays perks.1 up to the first step of Neural Network, every player of ECO-PACE-028 (no step later than before) shall reach every step on the same tick as with tree.2.
- [x] **ECO-PACE-083**: When the balance simulator plays perks.1 and nothing is bought with money, the regular player shall reach the last step of Digital Singularity between day 17 and day 23, and the light and the keen player no later than with tree.2.
- [x] **ECO-PACE-084**: When the balance simulator plays perks.1 without any one perk, with its Insights unspent for it, the regular player shall reach the steps after Neural Network I later on average, or the third full star when the perk is Operations or Universes.
- [x] **ECO-PACE-085**: When the balance simulator plays perks.1 with a player who buys every open perk before any skill, that player shall reach the last step of Digital Singularity at least three days sooner than the regular player without perks.
- [x] **ECO-PACE-086**: When the balance simulator adds 1,000 or 10,000 Insights to a machine of perks.1 on day 11, that machine shall reach every later step no later than without them, and the last one no later with 10,000 than with 1,000.
- [x] **ECO-PACE-087**: When the balance simulator plays perks.1, from day 11 to the last step of Digital Singularity the regular player shall never wait longer than 24 hours for a new skill or a level of a perk.
- [x] **ECO-PACE-088**: When the balance simulator plays perks.1 through 30 stars without bought Insights, every star after the first shall take the regular player between four and nine days, and no star less than three quarters or more than four thirds of the time of the star before it.
- [x] **ECO-PACE-089**: When the balance simulator moves a machine of tree.2 to perks.1 at each of twelve moments spread over the game, that machine shall reach every later step no later than without the move.
- [x] **ECO-PACE-090**: When the balance simulator plays perks.2 through 60 stars without bought Insights, every star from the 46th on shall take the regular player between four and eight days.
- [x] **ECO-PACE-091**: When the balance simulator plays daily.1 with a regular player who opens every prize and never swaps a goal, that player shall reach the last step of Digital Singularity no later and at most three days sooner than one who never starts Daily.
- [x] **ECO-PACE-092**: When the balance simulator plays daily.1 with the light player, that player shall reach no stage later than without Daily.
- [x] **ECO-PACE-093**: When the balance simulator plays daily.1 from the last step of Digital Singularity through 20 stars, a regular player who opens every prize shall fill every star sooner after that step than one who never starts Daily, shall fill the twentieth in at most four fifths of the time, and shall need at most ten days for any one star.
- [x] **ECO-PACE-094**: When the balance simulator plays daily.1 with a regular player who never swaps a goal, that player shall finish at least 30 goals in every full week before the last step.
- [x] **ECO-PACE-095**: The regular player who finishes every goal and collects every reward under season.1 shall reach the ending at most one and a half days sooner than under daily.1 and no stage later.
- [x] **ECO-PACE-096**: The regular player under season.1 shall reach the last level of each season within its first 30 full days.
- [ ] **ECO-PACE-097**: The regular player who collects every reward under season.2 shall reach the ending at most a day sooner than under season.1 and no stage later, and shall need at least six hours for the way to Computer.
- [ ] **ECO-PACE-098**: The regular and the light player under season.2 shall reach the last level of every season before its last week, and with at least four days to spare if they never finish a goal of Daily.
- [ ] **ECO-PACE-099**: The regular player who never finishes a goal shall earn in the first full week under season.2 at least as much XP as in a full week after the ending.

## Engine selection

- [ ] **ECO-PERF-001**: When 1,000 warmed single purchases and quotes run on the oldest supported iPhone, the candidate engine shall finish each native call within 8 milliseconds at the 95th percentile.
- [x] **ECO-PERF-002**: When a staging Worker evaluates 128 ordinary decisions, the candidate engine shall use at most 30 milliseconds of CPU at the 95th percentile.
- [x] **ECO-PERF-003**: When evaluating 365 days with no decisions, timers or automation, the candidate engine shall use one income interval, one more for each milestone crossed and at most one capped interval.
- [x] **ECO-PERF-004**: When packaged for the Worker, the candidate engine shall keep the full Worker bundle at or below 12 MiB uncompressed and startup at or below 500 milliseconds.
- [ ] **ECO-PERF-005**: When eight 128-event requests overlap in staging, the candidate engine shall keep total isolate memory at or below 96 MiB.
- [ ] **ECO-PERF-006**: If a candidate engine fails ECO-CON-017 or any ECO-PERF requirement, then the project shall not use it in production.
- [x] **ECO-PERF-007**: When evaluating a full absence of a rule 4 machine with eight orders of 100 upgrade levels each and eight automatic starts of Overclock, the engine shall finish within 100 milliseconds on the project's build computer.
- [x] **ECO-PERF-008**: When evaluating a full absence of a rule 5 machine of twelve hours with twelve orders of 100 upgrade levels each, twelve automatic starts of Overclock and two job slots that the machine fills by itself with jobs of the shortest length, the engine shall finish within 100 milliseconds on the project's build computer.
- [x] **ECO-PERF-009**: When a staging Worker evaluates 128 ordinary decisions of a rule 5 machine, the engine shall use at most 30 milliseconds of CPU at the 95th percentile.

- [x] **ECO-PERF-010**: When evaluating a full absence of a rule 8 machine of twenty-four hours with five outposts, twenty-four orders of 100 upgrade levels each, automatic starts of Overclock and every job slot filled by the machine itself, the engine shall finish within 200 milliseconds on the project's build computer.
- [x] **ECO-PERF-011**: When evaluating a full absence of a rule 9 machine of twenty-four hours after 50 full stars, with five outposts, two running universes, twenty-four orders of 100 upgrade levels each, automatic starts of Overclock and every job slot filled by the machine itself, the engine shall finish within 200 milliseconds on the project's build computer.
- [x] **ECO-PERF-012**: When evaluating a full absence of a rule 10 machine of twenty-four hours after 50 full stars with every skill learned, five outposts, three running universes, forty-eight orders of 100 upgrade levels each, automatic starts of Overclock and every job slot filled by the machine itself, the engine shall finish within 200 milliseconds on the project's build computer.
- [x] **ECO-PERF-013**: When evaluating the absence of ECO-PERF-012 (rule 10) under rule 11 with Daily started, the engine shall finish within 200 milliseconds on the project's build computer.

## Later rules

- [D] **ECO-EXT-003**: Where a rule version supports random rewards, the engine shall derive every draw from a declared, versioned sequence and draw order.
