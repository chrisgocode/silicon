---
parent: high-level-design
prefix: CAT
---

# Published rules and compatibility

## Context and design philosophy

A device in airplane mode needs a complete starting economy. A six-month-old purchase needs an explanation even after a price change. Treat a catalog as immutable data, executable by a named engine rule family. The publication record and availability policy can change independently.

## Catalog lifecycle

D1 holds each Catalog under a unique ID and digest of canonical UTF-8 JSON. The document includes state and rule versions, the minimum client build, positive integer production and pricing parameters, boost, research, ordered milestone definitions and the away allowance. Foundation.1 uses the wire ID `foundation.1`, rule 1 and state 1. Machines.1 uses the wire ID `machines.1`, rule 2 and state 2, and carries the [Machines rules](../economy/economy-design.md#machines-rules): parts with prices, rates and limits, upgrades, projects, and stages with their factors. Machines.2 uses the wire ID `machines.2`, rule 3 and state 3, and carries the [Designs rules](../economy/economy-design.md#designs-rules). There each upgrade, design and project also has a **name** in English of 1 to 40 printable characters. The app describes its effect from what it raises. A catalog can therefore introduce a new upgrade that an installed app shows correctly. Machines.3 uses the wire ID `machines.3`, rule 4 and state 4, and carries the [Skills rules](../economy/economy-design.md#skills-rules). Its stages also have Insights and further steps, and it holds the tree with a name for each branch and skill, the cost and effects of each skill, and the goals of rule 3 for saves that enter from there. Machines.4 uses the wire ID `machines.4` with the same versions. Ten of its upgrades [compound](../economy/economy-design.md#levels-that-compound), which only an engine from 1.4.0 on understands. Older ones call the catalog malformed, so its minimum client build is the first app with that engine. Networks.1 uses the wire ID `networks.1`, rule 5 and state 5, and carries the [Networks rules](../economy/economy-design.md#networks-rules). It writes the needs and limits of parts as Amounts and the effects of a design as a list, and adds jobs with their lengths and kinds, Challenges and Breakthroughs. On the wire a job is a task. Networks.2 uses the wire ID `networks.2`, rule 6 and state 6, and carries [Fixed prices](../economy/economy-design.md#fixed-prices) in the same shape. Awakening.1 uses the wire ID `awakening.1`, rule 7 and state 7, and carries the [Awakening rules](../economy/economy-design.md#awakening-rules). It adds the companions with the step that brings each, the pairs with their results, the lessons of each length of job, and the kind of job that belongs to a companion. Expansion.1 uses the wire ID `expansion.1`, rule 8 and state 8, and carries the [Expansion rules](../economy/economy-design.md#expansion-rules). It adds the outposts with their places, climbs and pushes, and what each companion raises as a leader. Its amounts can have 1,024 digits instead of 256. Infinite.1 uses the wire ID `infinite.1`, rule 9 and state 9, and carries the [Infinite rules](../economy/economy-design.md#infinite-rules). Infinite.2 uses the wire ID `infinite.2` with the same versions and opens [plans with several projects](../economy/economy-design.md#research-plans-from-the-first-stage) with the first stage. It adds the universes with their laws, places, amounts and factors, and the further doublings of parts. Its amounts can have 4,096 digits. Amounts of universes are a whole number and its zeros, so a list for years stays short. Tree.1 uses the wire ID `tree.1`, rule 10 and state 10, and carries the [Big tree rules](../economy/economy-design.md#big-tree-rules). Its places name a list of openers, a skill can have a step and levels, and universes and stars pay Insights.

Stable IDs retain meaning forever: the parts core, memory, supply and cooler, the upgrades clock, vector, bandwidth, cache, regulator and capacitor, the boost overclock, the projects parallelism, lowPower and pipelining, and from machines.2 on the upgrades branch, balancing, prefetch, correction, voltage, standby and hotswap, the designs copper, refresh, bus, trench, carry, ground, batch, heatsink, dualRail, scheduler, sleep, paging, dualSocket, process, knowledge, grid, cluster, racks, pool, contract, nightShift, mesh and fabric, the projects lithography, cooling and distributed, from machines.3 on the branches architecture, efficiency, intelligence and automation and the skills dense, wide, planes, masks, twin, scaling, longBurst, hotBurst, nightMode, recovery, deepSleep, redline, labs, notes, refinement, secondLab, quick, thorough, orders, autoclock, tuning, rhythm, autopilot and teamwork, the stages logicGate, register, adder, processor, computer, workstation, server and supercomputer, and from networks.1 on the part link, the upgrades fiber, hypervisor, routing, edgeCache, smartGrid, decoding and learningRate, the designs backbone, blades, aisles, cloud, edgeNodes, batteries, delivery, leasing, accelerators, federation, volunteers, storage, qubitArray, entangled, cryostat, surfaceCode, layers, synapses, selfWiring and rewards, the projects networkTheory and quantumAlgorithms, the branch networking with the skills lanes, secondJob, reputation, autoJobs, bundles and priority, the jobs weather, traffic, search, proteins, crash, speech, primes, galaxies and medicine, the Challenge firstThought, the Breakthroughs photonic, stacked and errorFree, and the stages dataCenter, edgeNetwork, computeGrid, quantumComputer and neuralNetwork, and from awakening.1 on the upgrades neurons, deepLearning, context, fusionPower, robots, lasers and planetaryClock, the designs attention, embeddings, chainOfThought, worldModel, reasoning, curiosity, selfRepair, recursion, robotArms, conveyor, solarFarms, satellites, oceanCables, mantle and oneMind, the projects learningTheory, reasoningTheory, robotics and geoengineering, the jobs translation, robotWalk, climate and harmony, the Challenge firstChoice, the Breakthrough joinedMinds, the companions dynamo, frost, pulse, hunch, chorus, quirk, atlas, echo and void, the pairs pulseFrost, hunchQuirk, dynamoAtlas and echoChorus with the results hotStart, coldRooms, goodGuess, wildIdeas, massProduction, fullSpeed, inTime and encore, and the stages artificialIntelligence, generalIntelligence, superintelligence, autonomousFactory, planetaryNetwork and planetaryComputer, and from expansion.1 on the upgrades vacuumChips, moonGlass, phasedArrays, sunTracking, starlight, wasteHeat and lightSails, the designs solarWings, dockingRing, orbitalForge, iceMine, massDriver, farSide, collectors, heliograph, starLift, innerShell, shellMirrors, starMind, pulsarClock and laserSails, the projects orbitalMechanics, solarPhysics, starEngineering and relativity, the jobs starMap, asteroids and exoplanets, the Challenge longCall, the Breakthrough lightBridges, the places orbit, moon, sun, jupiter and proxima, and the stages orbitalComputer, lunarGrid, dysonSwarm, matrioshkaBrain and interstellarNetwork, and from infinite.1 on the upgrades starLanes, frozenTime, bentLight, worldHeat, finerGrain, ripples, worldSeeds and mirrors, the designs darkMatter, spiralArms, starLedger, horizonArchive, glowingRing, shortcut, thinkingSand, pocketSun, glassGlobe, worldBridges, worldTree, endlessShelf, oldLab and firstSwitch, the projects galacticHistory, timeStudies, worldBuilding and firstCauses, the branch singularity with the skills rewriting, foresight, manyEyes, longPatience, oneThought and everyThought, the jobs starNames, oldLight and smallWorlds, the Challenge theEdge, the Breakthrough perfectCopies, the laws lowGravity, twoSuns, manyMoons, giantAnimals, longNights and richGround, and the stages galacticIntelligence, blackHoleComputer, realitySimulator, universeEngine and digitalSingularity, and from tree.1 on the branches companions and outposts, the job counterpoint and the skills fullCrates, headStart, tallStacks, openingParty, roundNumbers, perfectChip, slowBurn, brightSparks, tripleTime, firstHour, coldAir, freeEnergy, greatAnswers, newPhysics, twoSteps, busyMinds, thirdLab, deepThought, warmWelcome, smartSpending, perpetualMotion, shoppingList, quickErrands, selfMade, stampCard, thirdJob, handPicked, regulars, expressJobs, everywhere, goodCompany, sharedLunch, duet, bothWays, quickLearners, family, yourPick, oldFriends, bestFriends, betterRockets, tailwind, sunnySide, carePackages, homeTeam, growthRings, starCharts, freeTrade, newHome, earlyDawn, youngWorlds, threeWorlds, fullSky, thirdLaw and allWorlds. Bundled defaults and fixtures come from the same reviewed document. Validate the digest against the authenticated manifest before atomically installing. Treat a cache mismatch as a failed fetch and retain the previous package.

1. A publisher stages immutable data with a reason and calculated digest. Reject ID reuse with different bytes, repeated IDs, unordered thresholds, unknown parameters or effects, invalid numeric bounds, zero durations, unsupported dependencies, cooldown shorter than the duration without upgrades, or a missing legacy transition. For rule 2 also reject a part, upgrade or project opened by a stage the catalog does not have, a stage factor below 1, and a price factor larger than the speed factor of the same stage. The last one would make a stage slow the player down. Reject as well a rule 2 catalog in which a purchase or a finished project could give nothing: one that opens power from the start, because only a stage grants power supplies, one that opens an upgrade or project for power before power itself, and one whose bonus is so small that rounding could hide it. Refuse to activate a rule 2 catalog that lowers the rate of a part, the seconds of a cooler or a boost factor of the catalog it replaces, because parts are not banked and an update never sets a machine back. Also refuse one that lacks a part, cooler, upgrade, project or stage of that catalog, because a player can own it and the save would no longer be valid. For rule 3 reject as well:
   - an ID used twice among parts, upgrades, designs and projects
   - a growth of 10 tenths or less, more than 1,000 levels of an upgrade, a name outside its bounds, or milestones that do not rise or lie above the limit of a part
   - a design that needs a part which its stage does not have yet, or a number above the limit of that part
   - a growing design whose bonus would still be zero with the numbers it needs
   - a bonus so small that rounding could hide it, as under rule 2
   - discounts of 9,000 points or more in one entry, all its levels or steps together
   - a levels bonus on anything but a design

   Refuse to activate a rule 3 catalog that lowers the rate of a part, the base allowance, the base length or a factor of Overclock, moves any milestone to a higher number, or makes a growing design weaker at any number owned. These are not banked. Refuse as well one that changes what an entry raises or what a design grows with, because a save keeps a bare number whose meaning comes from the catalog. A discount with several levels may not get weaker for each level: levels kept from the stronger one and new levels could together lower a price to nothing. Make later levels dearer or end them earlier instead. Every other bonus, price, growth, threshold and need may go up or down, because the save keeps what it has.

   For rule 4 apply every check of rule 3 and reject as well:
   - an ID used twice among parts, upgrades, designs, projects, branches and skills
   - thresholds of steps that do not rise, or a step that lies at or beyond the next stage
   - a branch or place without a skill, a place with more than two, a cost of zero, or a branch that costs more than all steps together pay
   - a skill without an effect or with more than two, or a growing one that names anything but a part, research, designs or skills, or has no effect when it can first be learned
   - doublings, projects, labs, orders or autoOverclock on anything but a skill, and levels on anything but a design or a skill
   - orders at an interval below 1,800 seconds or above the base allowance, and automatic Overclock below 1,800 seconds, not above the cooldown, or with half its interval at or above the base allowance
   - more than one research slot added in all, or one added when no project has at least 1,000 levels
   - first Insights before power or the first project is open
   - goals of rule 3 that differ from those of a rule 3 catalog whose saves would move to it

   Refuse to activate a rule 4 catalog that lacks a branch, skill or step of a rule 4 catalog whose saves would move to it, moves a skill to another place, puts a new step before an old one, or changes what a skill raises or grows with. Goals of stages may rise, because each save moves with its goal. From rule 3 to rule 4 the same holds.

   For rule 5 apply every check of rule 4 and reject as well:
   - an ID used twice among all of these and the jobs, Challenges and Breakthroughs
   - a part other than core and memory without a stage that opens it, or one that opens after an upgrade, design, project or skill for it alone
   - an effect that grows with a part and has no highest value, or a design with the same effect twice
   - lengths of jobs that are not short, medium and long with rising seconds, or a length with fewer kinds than all job slots together
   - a branch that costs more than the steps alone pay, without the Insights of jobs
   - a job that could finish within 300 seconds with every taskWork bonus and constant Overclock, or a pay that rounds to nothing for a new machine
   - lab time as pay when no project has at least 1,000 levels
   - taskSlots or autoTasks on anything but a skill, and taskPay or taskWork on anything but a skill or a Breakthrough
   - a branch that opens with a step the catalog does not have
   - a branch that names openers for only some of its places, a first place that has one, or a later place opened by itself, by one after it or by a choice
   - fewer than three Breakthroughs on offer when any Challenge finishes, with one chosen for each before it
   - a first job, Challenge or Breakthrough before its stage

   Refuse to activate a rule 5 catalog that lacks a job, Challenge or Breakthrough of a catalog whose saves would move to it, changes the length of a job or what a Breakthrough raises, or lowers the seconds away of a stage. An owned design may gain a second effect but never lose one. A place may be opened by an earlier place of the path that led to it before, but by no other, so that no save holds a skill without its opener. Milestones may be added above, below or between, but none may move or go. From rule 4 to rule 5 the same holds for everything that rule 4 has.

   For rule 6 apply every check of rule 5 and reject as well a stage that changes prices, and designs that do not stand in the order of their prices. From rule 5 to rule 6 the same holds as between two rule 5 catalogs.

   For rule 7 apply every check of rule 6 and reject as well:
   - an ID used twice among all of these and the companions, pairs and results
   - companions that do not stand in the order in which they arrive, one that arrives with a step the catalog does not have or before jobs open, or one without an effect
   - overclockLabs, ownTask, refunds or companions on anything but a companion, a result or a Breakthrough, or anything else that grows with coolers, running, newDesigns or newSteps
   - companions as the effect of a companion, because it would strengthen itself
   - ownTask on a companion without a kind of job of its own, or such a kind for any other companion
   - a pair without two different companions and two results, a companion in two pairs, or pairs that together cost more Insights than the steps from the first companion on pay
   - a length of job that gives no lesson

   A kind of job that belongs to a companion is never on offer, and one that opens with a later stage is missing before it, so neither counts when the kinds of a length are compared with the slots. The bonuses of results count with those of skills and Breakthroughs for the shortest job and for discounts. The shortest job may take 200 seconds instead of 300. The limit bounds the work for one absence, and an absence with 106 jobs takes the engine no longer than one with 32.

   Refuse to activate a rule 7 catalog that lacks a companion, pair or result of a catalog whose saves would move to it, lets a companion arrive with another step, changes what one raises or grows with or whose own a job is, opens an existing kind of job later, or makes a companion weaker at any number of lessons. A companion is not banked: its points always come from the present catalog. A result keeps its bonus like a skill, so its number may go either way.

   For rule 8 apply every check of rule 7 and reject as well:
   - an ID used twice among all of these and the places
   - places that do not stand in the order in which they open, one that opens with a step the catalog does not have or before the first companion arrives, or one that costs more Insights than its step pays
   - more places than companions, because each needs a leader of its own
   - a later layer that takes less than a day. This bounds the climbs in one absence
   - a companion without an effect for leading, or one that grows with something, takes points off a price or a time, makes jobs or Overclock longer or shorter, or opens slots. It is multiplied by the stages without an end, so it may only raise what can grow without an end
   - outposts on anything but a Breakthrough

   Refuse to activate a rule 8 catalog that lacks a place of a catalog whose saves would move to it, opens one with another step, has another number of climbs in a layer, lets a climb take longer, brings layers or the count of Overclock with a later stage, pushes for a smaller share, or makes a companion weaker as a leader or lets it raise something else. The share and the cost of a place are banked, so they may go either way.

   For rule 9 apply every check of rule 8 and reject as well:
   - an ID used twice among all of these and the laws
   - places for universes that do not stand in the order in which they open, or one that opens with a step the catalog does not have
   - a law that opens with a step the catalog does not have, or fewer than two that open with the first place, because a universe needs a pair
   - amounts of the first star, first amounts of the stars after it or shares that do not rise, a first share other than one, or a factor from star to star of less than 2, because a later universe must never be smaller
   - a factor of a universe or of a full star below 2, or a heart that does not multiply, because each of them must give something

   Refuse to activate a rule 9 catalog that lacks a law of a catalog whose saves would move to it, lists the laws in another order, lets one raise something else, gives less for a mark or a heart, opens a law or a place later, or lets parts double less often after the last listed number. A save holds a line as its two laws in the order of the catalog, and marks and hearts as bare numbers. Amounts apply to universes that begin later, and factors are banked in the speed, so both may go either way.

   For rule 10 apply every check of rule 9 and reject as well:
   - more than 90 skills in the tree
   - a field or word of rule 10 in a list of an older rule
   - a list of earlier Insights that does not name every step of rule 9
   - a list of openers that is empty anywhere but on the first place, names a place that does not stand before its own, or names a place twice
   - a skill that opens with a step the catalog does not have, or earlier than one that it needs
   - a skill that costs less than the one that opens it, except today's 36 and either side of a choice
   - a level without an end on anything but the last place of a branch, a price factor for levels of 1 or less, or one on a skill that has a step or interval as its effect, such as labs or orders
   - a word of rule 10 on anything but a skill, twice within the whole tree, or without what it acts on: ownTasks beyond the jobs that belong to companions, worldPlaces without universes, outpost words without outposts, smartOrders, orderNow or a second interval without a skill for orders on the way
   - lessonStep that leaves no lesson between two levels, or dawn of a whole universe or more
   - stampPay below 2, or freeParts above 10,000
   - a skill that grows with the number of skills without a highest bonus
   - a step, universe or star that pays fewer Insights than the one before it

   Up to three projects and three jobs can now run at once. The check for a slot that never finds work stays: each length needs as many kinds of jobs as there are slots, and one project without an end keeps every lab busy.

   Refuse to activate a rule 10 catalog that lowers what a passed step, a universe or a star pays, lets a skill open later, takes the levels off a crown, raises the price of one of its levels or makes one weaker. Bonuses are banked when a skill is learned, and those of a crown follow from its level and the present catalog.

   Compare a rule 3 to 9 catalog with every catalog whose saves can move to it, not only with the active one. After a rollback some saves are still on the catalog that was withdrawn.

   Run arithmetic, progress and migration fixtures for every supported source. Require an available compatible client and server implementation before activation.
2. The operator promotes staged content with the expected policy revision, using the [staff confirmation steps](../operations/operations-design.md#staff-controls-and-recovery). Atomically move the D1 active pointer and mark the prior version replay-only. A stale edit gets 409. Bootstrap returns the current revision, required build, catalog reference and service flags. Immutable catalog responses support ETag and If-None-Match. Never cache account results or authorization. The server resolves every submitted ID from its own registry.
3. Existing branches retain their old rules. When the requesting device has no pending events or open upload, it downloads and checks the target, then requests migration with the exact old position. It does this without asking and shows a short notice of the changed prices and limits. From rule 3 on the notice names what is new, what the player owns that became stronger and a next stage that moved further away instead, because a list of all prices would be too long. Bootstrap lists the catalogs that can migrate to the active one, so a rollback never moves a save backward. Commit a zero-time transition and retain the old checkpoint. A stale head triggers resync. An unresolved conflict does not block migration. Its comparison is refreshed afterward. If an offline device returns across that boundary, evaluate its old branch separately before comparison. Never reprice or combine across catalog boundaries.
4. Retain replay support for the lifetime of every supported save, with **at least 180 days** after replacement. A reference scan includes offline-capable installations with last known pins, active runs, archives and backups. Unseen offline copies can return later. Keep immutable source, compatible interpreter and a tested import route even after public retirement. A retired version enters a recoverable compatibility hold until a compatible importer is available. No deletion of the only replay path.

## Releasing new rules

A new installation starts on the newest catalog inside the app, also without a connection. The server accepts a new save only on a catalog that is or was active. Release a rule version in this order:

1. Deploy the server with the engine that supports it. Nothing changes for players.
2. Fix the catalog bytes, including the first app build that supports them. Bundle exactly these bytes in that build, beside the earlier catalogs.
3. Have the app build approved and ready to install.
4. Raise `RELEASED_BUILD` on the server to that build. Without it the activation is refused.
5. Activate the catalog, then release the app build.

Between activation and the update an older app asks for the update and keeps playing and syncing under the old rules. Once another device of the player has moved the save, it keeps its play until it is updated. Updated apps move their saves at the next sync, under the rules below. An installation that never connects stays on the rules it started with and stays playable. It moves the first time it connects.

### Adding a season

**A new season is data. It needs no new app and no new page.** The one page draws the name, the colors, the length, the levels and the rewards that the list gives. Adding one takes three steps:

1. **Describe it in a short file:** ID, name, two colors and the track, such as `{ "item": "frost", "name": "Frost", "color": "9fe8ff", "light": "e4f9ff", "track": "standard" }`. A season with other levels or another length brings its own track. `place` says where it stands in the order.
2. **`node scripts/add-season.mjs frost.json`** writes the next list, such as season.2. Everything else in it stays as it was, the minimum build too.
3. **Release that list** like any other. Installed apps load it with the next sync.

The checks turn down a season whose last level is out of reach, whose colors cannot be read, or whose levels pay nothing. They also turn down every change to the length, the goals or the kinds of rewards of a season that is already in a list, because somebody may be in the middle of it. Seasons may move, be renamed and recolored, and pay more.

**What gives XP is data too.** From rule 13 on the list names each deed with its XP, its amounts and its steps, and the page draws its list from that. A new list may add deeds, give more XP or ask for less. It may never give less, because players count on it in the middle of a season. Only a new kind of deed needs a new engine, because the engine has to notice it. A level keeps its XP, and also the goals it took under rule 12, which say how a save of rule 12 moves.

**What still needs a new app:** a new kind of reward, such as a look for the robot, and new pictures.

## Migration and rollback

At migration preserve balances, both residues, levels, tick, unlocked features and provenance. Preserve an open absence with its seconds used and original allowance. Migration neither ends the absence nor restarts it. The target catalog's allowance applies from the next absence. Existing job costs, scheduled completion, promised bonus and active boost multipliers and end ticks travel with the state. Preserve cooldown endpoints. Bank existing research bonus, then apply new bonuses only on future completions. Disable repeat, or a research plan, until the player accepts current prices. Between two catalogs of rule 4 or later a plan stays set if every project in it has the same prices and levels, because there is nothing new to accept. New projects do not join it. Moving into rule 9, or between two of its lists, also lifts the plan's highest price [above every price](../economy/economy-design.md#research-plans-from-the-first-stage), because the app no longer shows such a limit. Entering rule 2 from rule 1 also applies the stages already reached, as [Economy](../economy/economy-design.md#entering-from-foundation1) defines. This multiplies the Cycle balance together with every price. Entering rule 4 multiplies Operations, Cycles, speed and price level by the factor by which the next goal rises, as [Economy](../economy/economy-design.md#goals-that-move) defines, and pays the Insights of every step passed. The same factor applies between two catalogs of rule 4 or later. Entering rule 5 follows [its own steps](../economy/economy-design.md#entering-rule-5): it turns the numbers of parts into Amounts and grants links with Data Center. Entering rule 6 follows [its own steps](../economy/economy-design.md#entering-rule-6): speed becomes that of a new machine, the price level becomes 1 and parts more than make up for it. A research plan stays set, because no project costs more of the balance than before. Entering rule 7 from rule 6 [changes nothing the machine has](../economy/economy-design.md#entering-rule-7) and adds the stages and companions it has earned. An older save takes the steps of rule 6 first, in the same move. Entering rule 8 from rule 7 [changes nothing either](../economy/economy-design.md#entering-rule-8) and opens no outpost by itself. Nor does [entering rule 9](../economy/economy-design.md#entering-rule-9) from rule 8, and no universe begins by itself. Running jobs and a running Challenge keep their size, work and pay. A learned skill whose bonus the new catalog raises gets the stronger one at once. Moving between two catalogs of the same rule keeps the banked speed, price level and upgrade points, and a changed factor applies only to stages reached later. Under rule 3 a bonus that the new catalog makes stronger is raised for what is already owned, as [Economy](../economy/economy-design.md#what-the-state-keeps) defines. Entering rule 3 follows [its own steps](../economy/economy-design.md#entering-from-earlier-rules). If the new catalog adds a stage whose threshold the machine already meets, it reaches that stage at the boundary as in play. No other migration changes a balance. Every move from rule 4 on keeps learned skills, finished jobs and Breakthroughs, and an open rebuild or choice stays available. Apply newly eligible milestones once at the boundary. A lower limit never confiscates a level. Freeze further purchases above the new limit. Incompatible geometry or effects require a new interpreter and reviewed transform.

Rollback points new games to a known good catalog with a new policy revision. Never overwrite migrated state. Ship a forward corrective catalog or a separately reviewed reverse migration. A disabled release immediately stops new admission on fresh policy reads. For emergency stop, fence the affected player jobs before announcing completion, drain or quarantine admitted jobs and account for decisions already committed. Store and hold uploads that use it. Disabling the active catalog must activate another in the same operation. Hold finalization of affected competitions. Re-enable only after revalidation. Local copies remain playable. A temporary hold surfaces a reason and retry advice.

## Distribution

Serve bootstrap from a fresh D1 primary read and return 503 if freshness cannot be established. It also states how long an open app collects decisions before it sends them, from 0 to 600 seconds. That is a setting of the environment, so a server deployment changes it for every app at its next sync. A signed-in player may still fetch compatible historical data by exact ID. Keep only public game parameters in catalog endpoints. Unknown build or rule family leaves the last local bundle intact. Use 409 with the required build or compatible catalog for unsupported submissions. Keep old decoders through upgrades and store pending input in its original format. A changed pricing formula requires a new rule family even if both use the same prices today.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Activation | Immutable versions and an atomic pointer | Mutable live tables | Old receipts stay explainable. |
| Switching | Explicit zero-time boundary | Change on every login | A backlog finishes under one price policy. |
| New rules without a connection | Existing saves move at a sync, new ones start on the bundled rules | Move saves on the device | One confirmed boundary keeps two devices of one player on the same history. |
| Names of upgrades | In the catalog | In the app | The list changes more often than the app. The catalog is in English like the app. Another language would need its own names. |
| Names of skills and branches | In the catalog, with the order of the tree | A tree drawn in the app | A new era adds a branch without a new kind of screen. |
| Release order | Activate, then release the prepared app | Release the app first | A new save on rules the server has not activated could not sync. |

## Open Questions & Future Decisions

The values of machines.1 to machines.4, networks.1, networks.2, awakening.1, expansion.1 and infinite.1 to infinite.3, tree.1, tree.2, perks.1 and perks.2 come from a model and need play data. Future incompatible migration transforms need their own review. A supported catalog cannot ship without a defined transform.

## Relies on

- [D1 read consistency](https://developers.cloudflare.com/d1/best-practices/read-replication/) — publication and admission require primary reads. Unpinned until staging, because local D1 has no replicas.
- [Operations · Staff controls and recovery](../operations/operations-design.md#staff-controls-and-recovery) (OPS-STAFF-004, OPS-STAFF-006) — Confirms each publication. Pinned by `worker/test/content.test.ts › a proposal made against an old revision is refused`.
- [Economy · Settlement and arithmetic](../economy/economy-design.md#settlement-and-arithmetic) (ECO-AWAY-004, ECO-AWAY-006) — Carries an open absence across a migration. Pinned by `worker/test/content.test.ts › keeps everything the player has and takes no time`.
- [Economy · Machines rules](../economy/economy-design.md#machines-rules) (ECO-VER-003, ECO-VER-005, ECO-ENTER-001, ECO-ENTER-004, ECO-ENTER-006) — Validates and migrates rule 2 catalogs and states. Pinned by `worker/test/machines.test.ts › keeps everything the player has and takes no time`.
- [Economy · Designs rules](../economy/economy-design.md#designs-rules) (ECO-VER-008, ECO-VER-010, ECO-MOVE-001, ECO-MOVE-002, ECO-MOVE-005, ECO-MOVE-008) — Validates and migrates rule 3 catalogs and states. Pinned by `worker/test/designs.test.ts › a save of machines.1 keeps everything it has and takes no time`.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-GOAL-002, ECO-MOVE-013 to ECO-MOVE-027) — Validates and migrates rule 4 catalogs and states. Pinned by `worker/test/skills-play.test.ts › a save of machines.2 keeps everything it has, moves with its goal and takes no time`.
- [Economy · Networks rules](../economy/economy-design.md#networks-rules) (ECO-VER-019 to ECO-VER-023, ECO-MOVE-028 to ECO-MOVE-036) — Validates and migrates rule 5 catalogs and states. Pinned by `worker/test/networks-play.test.ts › a save of rule 4 keeps everything it has, moves with its goal, and its plan goes on`.
- [Economy · Fixed prices](../economy/economy-design.md#fixed-prices) (ECO-VER-025 to ECO-VER-029, ECO-MOVE-037 to ECO-MOVE-042) — Validates and migrates rule 6 catalogs and states. Pinned by `worker/test/fixed.test.ts › a save of networks.1 moves to fixed prices, loses nothing and takes no time`.
- [Economy · Awakening rules](../economy/economy-design.md#awakening-rules) (ECO-VER-031 to ECO-VER-036, ECO-MOVE-044 to ECO-MOVE-046) — Validates and migrates rule 7 catalogs and states. Pinned by `worker/test/awakening.test.ts › a save of networks.2 moves to awakening.1, loses nothing and takes no time`.
- [Economy · Expansion rules](../economy/economy-design.md#expansion-rules) (ECO-VER-037 to ECO-VER-043, ECO-MOVE-047 to ECO-MOVE-049) — Validates and migrates rule 8 catalogs and states. Pinned by `worker/test/expansion.test.ts › a save of awakening.1 moves to expansion.1, loses nothing and takes no time`.
- [Economy · Infinite rules](../economy/economy-design.md#infinite-rules) (ECO-VER-045 to ECO-VER-055, ECO-MOVE-050 to ECO-MOVE-052) — Validates and migrates rule 9 catalogs and states. Pinned by `worker/test/infinite.test.ts › a save of expansion.1 moves to infinite.1, loses nothing and takes no time`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently.
