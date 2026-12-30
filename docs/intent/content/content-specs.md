# Content · Requirements

Requirements for the [content design](content-design.md). “The release service” means the Worker code that stores, activates and serves game rules.

## Published rules

- [x] **CAT-PUB-001**: The release service shall never change the bytes of a stored catalog.
- [x] **CAT-PUB-002**: If a catalog ID is submitted again with different content, then the release service shall reject it.
- [x] **CAT-PUB-003**: If a submitted digest does not match the catalog's canonical content, then the release service shall reject it.
- [x] **CAT-PUB-004**: If a catalog contains repeated IDs, unordered thresholds, unknown effects, invalid numbers, zero durations or a cooldown shorter than its boost without upgrades, then the release service shall reject it.
- [x] **CAT-PUB-005**: If a catalog has no tested migration from every supported source catalog, then the release service shall refuse to activate it.
- [x] **CAT-PUB-006**: If no compatible app build and server engine are available for a catalog, then the release service shall refuse to activate it.
- [x] **CAT-PUB-007**: The release service shall use each stable ID listed in the content design under Catalog lifecycle for the same part, upgrade, design, boost, project, stage, branch or skill in every catalog.
- [x] **CAT-PUB-008**: If a rule 2 catalog names an opening stage for a part, the cooler, an upgrade, a project or plans that is not among its stages, then the release service shall reject it.
- [x] **CAT-PUB-009**: If a stage of a rule 2 catalog has a price factor larger than its speed factor, then the release service shall reject it.
- [x] **CAT-PUB-010**: If a rule 2 catalog does not contain core, memory and supply exactly once each, then the release service shall reject it.
- [x] **CAT-PUB-011**: If a stage of a rule 2 catalog has a speed or price factor that is not a whole number of at least 1, then the release service shall reject it.
- [x] **CAT-PUB-012**: If a rule 2 catalog lowers the rate of a part, the seconds of a cooler, the away seconds or a boost factor of the catalog it would replace, then the release service shall refuse to activate it.
- [x] **CAT-PUB-013**: If a rule 2 catalog lacks a part, cooler, upgrade, project or stage of the rule 2 catalog it would replace, then the release service shall refuse to activate it.
- [x] **CAT-PUB-014**: If a rule 2 catalog opens power without a stage, or opens an upgrade or project that raises power at an earlier stage than power, then the release service shall reject it.
- [x] **CAT-PUB-015**: If one level of an upgrade or project of a rule 2 catalog could leave the rate that it raises unchanged after rounding, even at speed 1, then the release service shall reject the catalog.
- [x] **CAT-PUB-016**: When checking a rule 3 catalog, the release service shall meet CAT-PUB-008 (known opening stages), CAT-PUB-009 (price factor), CAT-PUB-010 (three parts), CAT-PUB-011 (whole factors), CAT-PUB-014 (power opens first) and CAT-PUB-015 (visible bonus) as for a rule 2 catalog, for designs as well as upgrades and projects. It shall also reject a catalog in which one level of an entry that makes Overclock longer would add less than one second to the catalog's boost seconds.
- [x] **CAT-PUB-017**: If a rule 3 catalog uses one ID for two of its parts, upgrades, designs and projects, then the release service shall reject it.
- [x] **CAT-PUB-018**: If a rule 3 catalog has a price growth of 10 tenths or less, an upgrade with more than 1,000 levels, a name that is empty, longer than 40 characters or not printable, or milestones that do not rise, then the release service shall reject it.
- [x] **CAT-PUB-019**: If a design needs a part that its stage has not opened, or more of a part than that part's limit, then the release service shall reject the catalog.
- [x] **CAT-PUB-020**: If a design that grows would have a bonus of zero with exactly the parts it needs, then the release service shall reject the catalog.
- [x] **CAT-PUB-021**: If one entry that lowers part prices or research time could reach 9,000 points or more with all its levels or steps, then the release service shall reject the catalog.
- [x] **CAT-PUB-022**: If anything but a design raises levels in a rule 3 catalog, then the release service shall reject the catalog.
- [x] **CAT-PUB-023**: If a rule 3 catalog lowers the rate of a part, the away seconds, the length of Overclock without upgrades or a boost factor of any rule 2 or rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-024**: If a rule 3 catalog removes a milestone of any rule 3 catalog whose saves would move to it or moves one to a higher number, then the release service shall refuse to activate it.
- [x] **CAT-PUB-025**: If a rule 3 catalog gives a design that grows fewer points, at any number owned, than any rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-026**: If a rule 3 catalog lacks a part, upgrade, design, project or stage of any catalog whose saves would move to it, or the cooler of a rule 2 catalog as an upgrade, then the release service shall refuse to activate it.
- [x] **CAT-PUB-027**: When a rule 3 catalog passes CAT-PUB-029 (same effect) and CAT-PUB-030 (discounts) and only changes bonuses that a save banks, prices, growths, limits, stage thresholds, names or the needs of designs, or only adds entries, the release service shall allow its activation.
- [x] **CAT-PUB-028**: If a rule 3 catalog has a milestone above the limit of any part, then the release service shall reject it.
- [x] **CAT-PUB-029**: If a rule 3 catalog gives an upgrade, design or project another effect, or lets a design grow with something else, start to grow or stop growing, compared with any catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-030**: If a rule 3 catalog gives less for each level of an upgrade or project that lowers part prices or research time than any rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-031**: When checking a rule 4 catalog, the release service shall meet every requirement from CAT-PUB-016 to CAT-PUB-030 (checks of a rule 3 catalog) as for a rule 3 catalog, for skills as well as designs where they name designs, except that CAT-PUB-039 (who may raise what) replaces CAT-PUB-022.
- [x] **CAT-PUB-032**: If a rule 4 catalog uses one ID for two of its parts, upgrades, designs, projects, branches and skills, then the release service shall reject it.
- [x] **CAT-PUB-033**: If the thresholds of a rule 4 catalog's stages and steps do not rise in catalog order, then the release service shall reject it.
- [x] **CAT-PUB-034**: If a rule 4 catalog has a branch without a place, a place without a skill or with more than two, a skill that costs nothing, or a skill without an effect or with more than two, then the release service shall reject it.
- [x] **CAT-PUB-035**: If one branch of a rule 4 catalog, with the more expensive skill of each place, costs more Insights than all steps together pay, then the release service shall reject the catalog.
- [x] **CAT-PUB-036**: If a skill grows with anything but a part, research, designs or skills, or would have a bonus of zero as soon as it can be learned, then the release service shall reject the catalog.
- [x] **CAT-PUB-037**: If a rule 4 catalog places orders at an interval below 1,800 seconds or above its away seconds, then the release service shall reject it.
- [x] **CAT-PUB-038**: If a rule 4 catalog starts Overclock at an interval below 1,800 seconds or not above the cooldown of Overclock, or if half the interval is not below its away seconds, then the release service shall reject it.
- [x] **CAT-PUB-039**: If anything but a skill raises doublings, projects, labs, orders or autoOverclock in a rule 4 catalog, or anything but a design or a skill raises levels, then the release service shall reject the catalog.
- [x] **CAT-PUB-040**: If the skills of a rule 4 catalog add more than one research slot in all, or add one while no project has at least 1,000 levels, then the release service shall reject the catalog.
- [x] **CAT-PUB-041**: If a stage of a rule 4 catalog pays its first Insights before power is open or before the first project is open, then the release service shall reject the catalog.
- [x] **CAT-PUB-042**: If the thresholds that a rule 4 catalog lists for rule 3 differ from those of any rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-043**: If a rule 4 catalog lacks a branch, skill or step of any rule 4 catalog whose saves would move to it, moves a skill to another place, or puts a new step before one that is already there, then the release service shall refuse to activate it.
- [x] **CAT-PUB-044**: If a rule 4 catalog lets a skill raise or grow with something else than in any rule 4 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-045**: When a rule 4 catalog passes every other check and raises thresholds of stages, changes costs, bonuses, intervals or Insights of skills and steps, or only adds skills and later steps, the release service shall allow its activation.
- [x] **CAT-PUB-046**: If a rule 3 catalog has an upgrade that compounds, or a rule 4 catalog has one that raises awaySeconds, overclockSeconds, partPrices or researchTime, then the release service shall reject it.
- [x] **CAT-PUB-047**: If all levels of an upgrade that compounds would together give more than a hundredth of the largest whole number in points, then the release service shall reject the catalog.
- [x] **CAT-PUB-048**: If a rule 4 catalog names a skill for research plans that its tree does not have, then the release service shall reject the catalog.
- [x] **CAT-PUB-049**: When checking a rule 5 catalog, the release service shall meet every requirement from CAT-PUB-031 to CAT-PUB-048 (checks of a rule 4 catalog) as for a rule 4 catalog, for each effect of a design as well, except where a requirement that names rule 5 says otherwise, and shall apply to Breakthroughs only the checks of their ID, name, effects and a bonus above zero, and none of cost, place or branch.
- [x] **CAT-PUB-050**: If a rule 5 catalog uses one ID for two of its parts, upgrades, designs, projects, branches, skills, kinds of jobs, Challenges and Breakthroughs, then the release service shall reject it.
- [x] **CAT-PUB-051**: If a rule 5 catalog does not contain core, memory, supply and link exactly once each, opens supply or link without a stage, or opens an upgrade, design, project or skill that raises only one part before that part, then the release service shall reject it.
- [x] **CAT-PUB-052**: If an effect of a rule 5 catalog grows with a part and names no highest value, or a design has two effects that raise the same, then the release service shall reject the catalog.
- [x] **CAT-PUB-053**: If a rule 5 catalog does not give the lengths short, medium and long in this order with rising seconds, or has for a length no more kinds than one less than all job slots together, then the release service shall reject it.
- [x] **CAT-PUB-054**: If the seconds of a length, divided by the catalog's Overclock count and by the factor of every taskWork bonus of its skills and Breakthroughs, are fewer than 300, or 200 under rule 7, then the release service shall reject the catalog.
- [x] **CAT-PUB-055**: If a job would pay less than one whole Cycle or one whole second of lab time to a machine that has just reached the stage that opens jobs, with the fewest parts that can reach it, then the release service shall reject the catalog.
- [x] **CAT-PUB-056**: If a kind of job pays lab time while no project has at least 1,000 levels, then the release service shall reject the catalog.
- [x] **CAT-PUB-057**: If anything but a skill raises taskSlots or autoTasks in a rule 5 catalog, or anything but a skill or a Breakthrough raises taskPay or taskWork, then the release service shall reject the catalog.
- [x] **CAT-PUB-058**: If a branch opens with a step that the catalog does not have, or its first skill could not be learned at that step for want of something to act on, then the release service shall reject the catalog.
- [x] **CAT-PUB-059**: If a branch names openers for only some of its places, one for its first place, or for a later place none, itself, a later one or a place with two skills, then the release service shall reject the catalog.
- [x] **CAT-PUB-060**: If fewer than three Breakthroughs would be on offer when any Challenge of a rule 5 catalog finishes, with one chosen for each Challenge before it, then the release service shall reject the catalog.
- [x] **CAT-PUB-061**: If the kinds of jobs, a Challenge or a Breakthrough of a rule 5 catalog name a stage or a Challenge that it does not have, then the release service shall reject the catalog.
- [x] **CAT-PUB-062**: The release service shall count only the Insights of steps, and not those of jobs, when it checks CAT-PUB-035 (cost of a branch) for a rule 5 catalog.
- [x] **CAT-PUB-063**: If a rule 5 catalog lacks a kind of job, Challenge or Breakthrough of any rule 5 catalog whose saves would move to it, changes the length of a kind, what it pays or what a Breakthrough raises, or lowers the away seconds of a stage, then the release service shall refuse to activate it.
- [x] **CAT-PUB-064**: If a rule 5 catalog takes an effect from a design or changes what an effect raises, compared with any catalog whose saves would move to it, then the release service shall refuse to activate it, and it shall allow a second effect for a design that had one.
- [x] **CAT-PUB-065**: If a rule 5 catalog names as the opener of a place one that was not on the way to that place in any catalog whose saves would move to it, then the release service shall refuse to activate it.
- [x] **CAT-PUB-066**: If a rule 5 catalog removes or moves a milestone of any catalog whose saves would move to it, then the release service shall refuse to activate it, and it shall allow further ones above, below and between them.
- [x] **CAT-PUB-067**: When a catalog of rule 3 or later is to be activated, the release service shall compare it with every catalog whose saves could move to it, also with one that was withdrawn after a rollback.
- [x] **CAT-PUB-068**: If a stage of a rule 6 catalog has a price factor other than 1, or its designs do not stand in the order of their prices, then the release service shall reject the catalog.
- [x] **CAT-PUB-069**: When checking or activating a rule 6 catalog, the release service shall meet every requirement from CAT-PUB-049 to CAT-PUB-067 (checks of a rule 5 catalog) as for a rule 5 catalog.
- [x] **CAT-PUB-070**: When checking or activating a rule 7 catalog, the release service shall meet CAT-PUB-068 (fixed prices) and CAT-PUB-069 (checks of a rule 5 catalog) as for a rule 6 catalog, shall count the bonuses of results of pairs in CAT-PUB-021 (discounts) and CAT-PUB-054 (shortest job), and shall not count a kind of job that belongs to a companion or one that opens later than the others in CAT-PUB-053 (kinds for all slots).
- [x] **CAT-PUB-071**: If a rule 7 catalog uses one ID for two of its parts, upgrades, designs, projects, branches, skills, kinds of jobs, Challenges, Breakthroughs, companions, pairs and results, then the release service shall reject it.
- [x] **CAT-PUB-072**: If a companion arrives with a step that the catalog does not have, with one before the stage that opens jobs, or with an earlier step than the companion listed before it, then the release service shall reject the catalog.
- [x] **CAT-PUB-073**: If anything but a companion, a result of a pair or a Breakthrough raises overclockLabs, ownTask, refunds or companions or grows with coolers, running, newDesigns or newSteps, a companion raises companions, or a companion or a result raises taskSlots, autoTasks, labs, projects, doublings, levels, orders or autoOverclock, then the release service shall reject the catalog.
- [x] **CAT-PUB-074**: If a companion that raises ownTask has not exactly one kind of job of its own, or a kind of job belongs to anything else, then the release service shall reject the catalog.
- [x] **CAT-PUB-075**: If a pair does not name two different companions of the catalog and two results, a companion is in two pairs, a companion or a result has a bonus of zero, or all pairs together cost more Insights than the steps from the arrival of the first companion on pay, then the release service shall reject the catalog.
- [x] **CAT-PUB-076**: If a rule 7 catalog lacks a companion, pair or result of any rule 7 catalog whose saves would move to it, lets a companion arrive with another step, changes what a companion or result raises or grows with, which companions make a pair or whose own a kind of job is, or opens a kind of job of an earlier catalog with a later stage, then the release service shall refuse to activate it.
- [x] **CAT-PUB-077**: If a rule 7 catalog gives a companion fewer points, at any number of lessons, than any rule 7 catalog whose saves would move to it, then the release service shall refuse to activate it.

## Activation

- [x] **CAT-ACT-001**: When a publication is confirmed under OPS-STAFF-004 (the staff confirmation step), the release service shall change the active catalog and policy revision in one operation.
- [x] **CAT-ACT-002**: If a publication names a policy revision that is no longer current, then the release service shall return 409 and leave the active catalog unchanged.
- [x] **CAT-ACT-003**: When a catalog is replaced, the release service shall keep it available for replaying existing histories.
- [x] **CAT-ACT-004**: When a catalog is rolled back, the release service shall create a new policy revision and leave migrated player states unchanged.
- [x] **CAT-ACT-005**: When a catalog is disabled, the release service shall stop new confirmations that use it while local solo play continues.
- [D] **CAT-ACT-006**: If a disabled catalog affects a season awaiting final results, then the release service shall hold that season's finalization.
- [x] **CAT-ACT-007**: While a catalog is being disabled, the release service shall report the change as pending until every already accepted replay that uses the catalog has committed or been held.
- [x] **CAT-ACT-008**: When an upload names a disabled catalog, the player object shall store and hold it until that catalog is enabled again or a compatible importer is available.
- [x] **CAT-ACT-009**: If a request disables the active catalog without activating another in the same operation, then the release service shall return 409 and change nothing.

## Distribution

- [x] **CAT-DIST-001**: When a client calls GET /v1/bootstrap, the release service shall return the server time, active catalog, catalogs that can migrate to it, minimum build, policy revision and feature availability from a primary read.
- [x] **CAT-DIST-002**: If the release service cannot establish a current policy, then it shall return 503 for bootstrap.
- [x] **CAT-DIST-003**: When a client requests a stored catalog by exact ID, the release service shall return it even after another catalog becomes active.
- [x] **CAT-DIST-004**: When a client supplies a matching ETag for a catalog, the release service shall return 304.
- [x] **CAT-DIST-005**: When a downloaded catalog fails its digest check, the app shall discard it and keep its previous catalog.
- [x] **CAT-DIST-006**: If an app build cannot use the active rules, then the release service shall identify the required build and the app shall keep its local save playable.
- [x] **CAT-DIST-007**: Every catalog bundled in the app shall have the same digest as the stored catalog with the same ID.
- [x] **CAT-DIST-008**: When a client calls GET /v1/bootstrap, the release service shall state the decision wait that is set for the environment.
- [x] **CAT-DIST-009**: If a registration for a new save names a catalog that has never been active, then the Worker shall return 409 unsupportedVersion with the active catalog's ID.

## Existing saves

- [x] **CAT-MIG-001**: When a solo state migrates to another catalog, the migration shall preserve balances, remainders, levels, tick, unlocks and their sources, active jobs, boosts, cooldowns and any open absence, apart from the bonuses that ECO-MOVE-005 and ECO-MOVE-006 raise (moving to a rule 3 or rule 4 catalog), the changes that a stage applied during the migration makes under ECO-STAGE-001 to ECO-STAGE-007 (what reaching a stage does), and the factor of ECO-GOAL-002 (a higher threshold).
- [x] **CAT-MIG-002**: While a device has pending events or an open upload, the app shall not request a catalog migration.
- [x] **CAT-MIG-003**: While a solo conflict is unresolved, the release service shall allow migration of the confirmed state.
- [x] **CAT-MIG-004**: When a solo state migrates, the migration shall turn off research repeat or the research plan until the player accepts the new prices, unless CAT-MIG-024 or CAT-MIG-027 (unchanged prices) applies.
- [x] **CAT-MIG-005**: When a new catalog lowers a level limit, the migration shall keep levels already owned and prevent purchases above the new limit.
- [x] **CAT-MIG-006**: When a new rule 1 or rule 2 catalog changes research bonuses, the migration shall keep bonuses already earned and promised by the current job.
- [x] **CAT-MIG-007**: When an old-catalog history arrives after migration, the player object shall evaluate it with its original catalog before comparing it.
- [x] **CAT-MIG-008**: The release service shall keep a catalog's replay support for at least 180 days after replacement and for as long as a known save, archive, active season or backup references it.
- [x] **CAT-MIG-009**: If a history names a catalog whose replay support is unavailable, then the player object shall hold that history without discarding it.
- [x] **CAT-MIG-010**: When bootstrap lists a save's catalog as able to migrate and the device has no unconfirmed history or open upload, the app shall request migration to the active catalog without asking the player.
- [x] **CAT-MIG-011**: When a migration between two rule 1 catalogs or between two rule 2 catalogs commits, the app shall show a short notice of the prices and limits that changed.
- [x] **CAT-MIG-012**: If a migration names a pair of catalogs without a tested migration, as after a rollback, then the player object shall return 409 unsupportedVersion and make no change.
- [x] **CAT-MIG-013**: When a solo state migrates between two rule 2 catalogs, the migration shall keep its speed, price level, upgrade points and Cycle balance, apart from the factors of stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-014**: When a new rule 2 catalog changes a stage's factors, the engine shall apply the new factors only to a machine that reaches the stage later.
- [x] **CAT-MIG-015**: While a save has never been confirmed by the server, the app shall keep it on the catalog it started with.
- [x] **CAT-MIG-016**: When a migration between two rule 3 catalogs commits, the app shall show a short notice, on every device that adopts the save, that names what is new and what the player owns that became stronger, names the next stage if it now needs more Operations, and says that nothing was taken away.
- [x] **CAT-MIG-017**: When a solo state migrates between two rule 3 catalogs, the migration shall keep its speed, price level, owned designs and Cycle balance, apart from the factors of stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-018**: When a new rule 3 catalog changes a stage's factors, the engine shall apply the new factors only to a machine that reaches the stage later.
- [x] **CAT-MIG-019**: When a solo state migrates into rule 4 or between two rule 4 catalogs, the migration shall change balances, speed and price level only by the factor of ECO-GOAL-002 (a higher threshold) and by the stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-020**: When a solo state migrates between two rule 4 catalogs, the migration shall keep its learned skills, steps, settings for orders and an available rebuild.
- [x] **CAT-MIG-021**: When a new rule 4 catalog changes a stage's factors, the engine shall apply the new factors only to a machine that reaches the stage later.
- [x] **CAT-MIG-022**: When a migration between two rule 4 catalogs commits, the app shall meet CAT-MIG-016 (a short notice), and the notice shall also name the factor if the machine moved with its goal, and the Insights received.
- [x] **CAT-MIG-023**: When a migration makes an upgrade compound that the player owns, the notice under CAT-MIG-016 shall say that levels cost less and that the player's levels rose to match their strength, and shall not name such an upgrade as stronger.
- [x] **CAT-MIG-024**: When a solo state migrates between two rule 4 catalogs that have the same projects with the same prices and levels, the migration shall keep the research plan, with its highest price raised by the factor of every other price, also if the player has not learned the skill that the new catalog names for plans.
- [x] **CAT-MIG-025**: When a migration makes research plans need a skill that the player has not learned, the notice under CAT-MIG-016 shall name that skill, and say that a plan that is set keeps running or, if none is set, that nothing else was taken away.
- [x] **CAT-MIG-026**: When a solo state migrates into rule 5 or between two rule 5 catalogs, the migration shall change balances, speed, price level, running jobs and a running Challenge only by the factor of ECO-GOAL-002 (a higher threshold) and by the stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-027**: When a solo state migrates into rule 5 or between two rule 5 catalogs and every project of its research plan keeps its price and levels, the migration shall keep the plan and shall not add new projects to it.
- [x] **CAT-MIG-028**: When a solo state migrates between two rule 5 catalogs, the migration shall keep its links, running and finished jobs, lab time left over, the setting for automatic jobs, its Challenges and its Breakthroughs, apart from what CAT-MIG-026 names.
- [x] **CAT-MIG-029**: When a migration between two rule 5 catalogs commits, the app shall meet CAT-MIG-022 (a short notice), and the notice shall also name new kinds of jobs, Challenges and Breakthroughs.
- [x] **CAT-MIG-030**: When a new rule 5 catalog changes the seconds, pay, share or Insights of jobs, the engine shall apply the new values only to a job that starts later, and the Insights to a kind that finishes for the first time later.
- [x] **CAT-MIG-031**: When a solo state migrates into rule 5 or between two rule 5 catalogs, the migration shall raise the banked bonus of every learned skill to that of the new catalog if that is more, and the card or notice of the move shall name the skills that became stronger.
- [x] **CAT-MIG-032**: When a solo state migrates into rule 6, the migration shall change its speed, price level, parts, Operations, Cycles and goal only as ECO-MOVE-037 to ECO-MOVE-040 (moving to rule 6) state and by the stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-033**: When a solo state of rule 4 or 5 migrates into rule 6, the migration shall keep its research plan.
- [x] **CAT-MIG-034**: When a solo state migrates between two rule 6 catalogs, the migration shall change balances only by ECO-GOAL-008 (a higher threshold under fixed prices) and by the stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-035**: When a solo state of rule 6 migrates into rule 7, the migration shall change nothing the machine has except by the stages, steps, Insights and companions that the new catalog makes it reach for the first time, and when one of an earlier rule does, the migration shall first meet CAT-MIG-032 (moving to rule 6) in the same move.
- [x] **CAT-MIG-036**: When a solo state migrates into rule 7 or between two rule 7 catalogs, the migration shall keep its research plan, its running jobs with the companions they train, its next job, its lessons, its results of pairs and a free exchange.
- [x] **CAT-MIG-037**: When a migration into rule 7 or between two rule 7 catalogs commits, the app shall meet CAT-MIG-029 (a short notice), and the notice shall also name every companion that arrived with the move.
