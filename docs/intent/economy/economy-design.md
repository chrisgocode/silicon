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
| quote | Same state and catalog, one proposed action at the current state time | Price, changed effective rate, limiting resource and rejection reason. The proposal carries no price. No elapsed time or side effects |

Each input is a UTF-8 JSON value with the public contract's SimulationState, Catalog and LocalEvent shapes. The host removes transport metadata, supplies only validated timing, and attaches a versioned execution context. Execution context includes mode (solo, season or benchmark), rule ID, initial tick, target tick, event allowance, prior continuation and trusted grant references. A continuation binds input digest, state, next event index, elapsed position, residual cap, scheduler phase and effect ordinal. Accept only host-stored continuations. No portable pointer, wall clock, database, filesystem, network, locale, random source or asynchronous callback enters the engine.

Return a discriminated result. **complete** includes state and ordered effects. Each effect has source ID, kind, stable target ID, tick, ordinal and exact delta or granted level. **yield** includes a continuation and effects already staged. **reject** carries input index and one of insufficientCycles, maxLevel, cooling, slotBusy, locked or priceChanged. When several apply, return the first of locked, maxLevel, slotBusy, cooling, priceChanged and insufficientCycles. **fault** covers versionMismatch, malformed, numericLimit, invalidState or exhaustedMemory. Discard partial publication on rejection or fault. A host may resume staged work on yield. An evaluation without a state creates a new machine from the catalog. An automatic research start uses the ID repeat, the research item and the level, joined by periods. A trap is a host failure. Never publish its partial output.

Use canonical JSON per [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) for cross-target comparison and request fingerprints. No floats, duplicate keys, exponent notation or ambiguous integer conversions. Amounts are canonical unsigned base-10 strings of up to 256 digits. All numeric JSON fields are integers within the interoperable range. IDs in the simulation use ASCII. A SHA-256 digest from a standard library covers the canonical payload excluding its digest. A digest identifies bytes and does not authorize a grant.

## Settlement and arithmetic

Ticks count whole seconds from the machine's creation. The host carries subsecond elapsed fractions across callbacks. Time never moves backward. Accumulate exact **milli-units** internally. State exposes whole Operations and Cycles plus separate residues from 0 through 999. Prices always consume whole Cycles. For a constant interval, add rate in milli-units times credited seconds to the prior residue. Divide by 1,000 with floor and persist the remainder. Use arbitrary precision intermediates, check the persisted bound before commit and fail closed on overflow. Sum bonus points within a category. Multiply the resulting rational factors across categories and floor once to a milli-unit rate. Display abbreviations never enter prices, replays or comparisons.

At tick t first integrate the preceding half-open interval. Expire boosts, finish due jobs ordered by slot then start ID, evaluate milestones, run eligible automation in stable priority order, then process manual decisions in journal order. A due milestone is granted once by feature and threshold. Re-evaluate unlocks after each decision.

**Milestone boundaries.** A threshold crossing is a scheduled boundary like a job completion. Let M be the threshold, A the settled total including its residue and R the positive rate per second, all in milli-units. The crossing is ceil((M − A) / R) seconds ahead unless an earlier boundary changes the rate. Compute it again after every rate change. Record the unlock at that tick. A threshold already met on entry to the interval is due at the current tick. At a zero rate there is no crossing. Thresholds reached on the same tick apply in catalog order. A research unlock comes before a stage unlock. An unlock from a threshold uses the unlocked feature's stable ID as its source. It never uses the event, upload or evaluation that revealed it. Splitting an interval, resuming a chunk or returning later cannot change the tick or source.

Automatic research that lacks funds sleeps until the earliest whole funded tick or another rate change. A manual change to automation schedules its first check next tick. Search for the next boundary analytically. Skip constant spans in one step. Never run an automation loop without advancing time or decreasing a finite budget.

The away cap limits income, not passage of time. A project or cooldown can finish after a cap. Already authorized automation can spend existing funds while capped. An absence opens at its first positive away interval. At that tick, copy the allowance from the catalog in force into the state beside the seconds used. Those two values govern income until the absence ends. A split, chunk, wait or catalog migration preserves both. A new catalog's allowance, higher or lower, starts with the next absence. Remove the record when a positive active interval or a manual decision ends the absence. A manual decision is any journal event other than a wait marker. A migration is not one. Each timed effect has a unique source. Arriving at an already-settled tick cannot fire it again.

## Initial rules

Catalog foundation.1 starts at tick zero with one core, one memory bank, 100 Cycles, zero Operations, zero residues and empty research. Base throughput in ops/s is the lesser of cores × 8 and banks × 12. The first binding limit is shown, or both if equal. Base Cycle rate equals base throughput. A core costs 40 × current level squared. Memory costs 30 × current level squared. Buy one level per action, up to 1,000 of each. Overclock is initially ready and free. It triples Operations and doubles Cycles for ten seconds with the next activation allowed 120 seconds after the start.

The foundation catalog introduces one research slot. Parallelism unlocks at 1,000 Operations. Level n, counting from 1, costs 200 × n Cycles and takes 180 × n seconds, up to level 10. Completion adds 500 basis points per level to both production rates. An occupied slot rejects another start. Auto-repeat is explicitly enabled by the player, authorizes the published next-level costs up to a price ceiling, and stops at the cap or a catalog migration. Disable prevents new starts and leaves the current job intact. Entry to Logic Gate at 1,000 Operations and Register at 10,000 gives an unlock record with source, time and catalog. These prices and thresholds are proposed balance data.

**Worked history.** After five active seconds the starting machine has 40 Operations and 140 Cycles. Buy a core and engage Overclock at tick 5. At tick 20 the machine holds 460 Operations and 400 Cycles. The ten boosted seconds contribute 360 and 240 respectively. The other five contribute 60 of each. At tick 15 the effect has expired. It is ready at 125. With two cores and one memory bank, production is now 12 Operations per second. The remaining 540 Operations take 45 seconds, so Logic Gate unlocks at tick 65. It does so whether the app checks at tick 65, every second or an hour later.

## Extension boundaries

Future power, heat, recursive simulations and stochastic drops require a new rule version and catalog validation. For nested worlds, reserve integral shares up to 10,000 basis points of parent capacity, evaluate child summaries from prior-interval state and apply returns on the next boundary. Bound depth, fan-out and event count before activating a catalog. No recursively allocated full player machines. A stochastic rule must declare a portable versioned sequence and draw order before it can enter replay. The seed for a ranked run is server-owned. The foundation has no random rewards.

[Engine selection and feasibility protocol](decisions/portable-engine.md) owns the candidate comparison, ABI and adoption gate.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Calculation ownership | One portable operation contract | Host-specific game services | The storage and HTTP layer survive an engine change. |
| Precision | Integer arithmetic with carried residues | Binary floating point or rounding on every update | Interval partitioning stays exact across devices. |
| Time | Event boundaries | Frame stepping | Offline cost follows real decisions. |
| Milestone time | Computed crossing tick | Record when the interval is next evaluated | Provenance must not depend on when somebody opened the app. |
| Away allowance | Fixed when the absence opens | Apply the newest catalog at once, or the larger of the two | The player left under one rule. A balance change cannot remove or extend income partway through. |

## Open Questions & Future Decisions

Rust is the selected engine. Its use in production still depends on the measurements that need an iPhone and a staging Worker, see [the engine decision](decisions/portable-engine.md). Deeper eras require new data and approval before their mechanics become active.

## Relies on

- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-PUB-004) — Consumes approved prices, caps and effect definitions. Pinned by `engine/test/contract.test.ts › the engine is tested with the published foundation rules`.

## References

[High-level design](../../high-level-design.md) · Rules and data can evolve independently, Time as input, and the visible bottleneck in the first machine.
