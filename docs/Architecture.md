# SILICON · Technical architecture

**Decision record 01 · Native Swift and a server-owned economy**

The player should see electrons moving immediately, earn progress with the app closed and find the same machine on a second device. The server is the only writer of game progress. Every long-lived item, reward and unlock must be explainable from an accepted action, elapsed server time or a recorded grant.

The working example covers one machine, two hardware upgrades and Overclock. The sections on accounts, content, advanced simulation, deployment and live operations describe the next design decisions.

## What we learned from Orbivore

In the inspected Android 1.1.3 client, the bundled game runs its own simulation and serializes a full save. It synchronizes a clock, calculates away rewards, uploads a snapshot on a schedule and offers cloud restore. The private server implementation is unavailable. Client behavior alone cannot establish which values it checks.

| Evidence in the extracted index.html | Design consequence for SILICON |
|---|---|
| 10907 and 15111, local settlement and game steps | Keep visual motion smooth and independent of round trips |
| 21269–21285 and 22923–22969, local save and cloud restore | Keep one authoritative account per player. Never ask players to choose between two inventories |
| 21294–21307 and 22335–22370, time and away rewards | Settle from a durable server checkpoint. Phone clock changes have no effect on the wallet |
| 3588–3636 and 3656–3668, retained milestone access | Record why an unlock exists and show that reason alongside its normal requirement |

These are observations about the reference game. The Swift implementation uses original rules and contains no copied game assets or logic.

## 1. One machine, three responsibilities

```mermaid
flowchart TB
    UI[SwiftUI console and future chip renderer] --> S[GameSession]
    S -->|Intent with UUID and revision| H[Swift HTTP server]
    H -->|Outcome and confirmed machine| S
    S -->|Display projection| R[SiliconCore]
    H -->|Settle and apply| R
    H -->|Atomic write| P[(PostgreSQL)]
    P -->|State, receipts and database time| H
```

**Client.** SwiftUI, Observation and URLSession. GameSession permits one outstanding command. It estimates visible production using ContinuousClock since receipt. Every response replaces the estimate. The app remembers an unresolved command across relaunch. Only its ID, expected revision and action go into local preferences. There are no credentials in that record. The demo requires a successful first connection.

**Shared rules.** SiliconCore is a dependency-free Swift package. Given a machine and a timestamp, it calculates accrual. Given the settled machine and an action, it decides whether the action is valid. It contains no I/O, timers, UI or global player state. Sharing the math reduces divergence and makes the simulator useful for automated balance testing. A modified client can change its display. The server still loads its own copy of the machine.

**Server.** One Swift executable uses [Hummingbird](https://github.com/hummingbird-project/hummingbird) and [PostgresNIO](https://github.com/vapor/postgres-nio). PostgreSQL holds current state, deduplication receipts and the source clock. Each request completes a short transaction. There is no dedicated process for each player, persistent socket or per-frame network stream. Start with a single deployment and split work only when measurements identify contention.

## 2. How an upgrade feels

A player has one core, one memory bank and 100 Cycles. Compute supplies 8 ops/s. Memory can serve 12 ops/s. The useful rate is 8. Buying a core costs 40 Cycles, increasing compute to 16. Memory now caps the machine at 12. Another core would add zero useful throughput. Buying a memory bank for 30 increases useful throughput to 16.

This is the first teachable moment. Show the limiting subsystem, draw a queue at the memory bus and preview the actual gain on an upgrade. Keep zero-gain purchases possible for players planning ahead. The current console displays both capacities and the limiter. The visual queue and per-upgrade preview are planned.

On tap, the interface gives immediate selection feedback. The server credits time up to the purchase at the **old** rate, validates revision, checks funds and price, then applies the change. Only a confirmed result changes ownership. The next second earns at the new rate.

## 3. Time and offline progress

The prototype uses whole seconds, integer resources and a two-hour earnings cap per gap between settlements. A successful sync gives another full window. All credited seconds earn the same base rate whether or not the app is visible. These are tunable prototype defaults. Timers keep running through capped time.

For a gap of `d` credited seconds with `b` overlapping boosted seconds, ordinary throughput is `r = min(8 × cores, 12 × memory)`.

- Operations increase by `r × (d + 2b)`. These measure total productive work and never get spent.
- Cycles increase by `r × (d + b)`. These pay for upgrades.
- Overclock triples Operations and doubles Cycles for 10 seconds. It becomes available 120 seconds after activation.

Example. Activate Overclock at 8 ops/s and return 15 seconds later. Earn 280 Operations and 200 Cycles. Returning a day later credits at most the first 7,200 seconds. The checkpoint moves all the way to the server’s present time. A second sync cannot recover discarded time.

**Recommended product policy.** Allow passive earnings and already scheduled research to continue while disconnected. Require contact to spend, activate a boost, start research or claim a scarce item. The estimated display can continue on a warm disconnect. A cold offline launch should eventually show the last confirmed snapshot in read-only mode. A pending purchase with uncertain delivery is retried under the same ID. No offline purchase receives a backdated timestamp. This trades fully disconnected play for predictable cross-device behavior.

The cap is a design choice with a practical consequence. Frequent syncs extend earnings. Even a simple automated client can keep an account active. Avoid rewards based on heartbeats or claims of human presence. If a strict daily limit is required, track a server-side budget per player and reset period.

## 4. Growing the simulation

Advance between changes in production rate. A phone rendering 120 frames per second and a server returning from an eight-hour sleep must arrive at the same result for the same confirmed history.

1. Determine the earliest of the target time, earnings cutoff, boost expiry, research completion, thermal threshold, next affordable automated purchase or stage threshold.
2. Integrate the current rates through that half-open interval. Carry integer remainders for fractional income.
3. At one timestamp, expire effects, complete scheduled projects, evaluate progression and grants, then run automation in stable priority order. Apply the incoming player action last. Order equal-priority events by stable ID.
4. Schedule the next boundary. Bound automatic work per transaction. If the budget is exhausted, store a continuation with the **original** target and earnings cutoff. Catch up before accepting additional spends. Do not award a fresh offline window for each continuation.

This general scheduler is planned. The current two-rate rule uses a closed-form overlap and needs no event loop.

**Thermal model.** Start with integer heat per second from workload minus cooling. Crossing a threshold changes the throughput multiplier. Use a lower recovery threshold so the machine does not repeatedly switch modes. Recompute whenever clock, load or cooling changes.

**Research and autonomous jobs.** Persist a start time, finish time, price paid and ruleset. A job completing during absence improves subsequent production from its actual finish time. Give each grant a unique source ID. Resolve random finds on the server once and record the result. Schedule notifications as hints. A notification never pays a reward.

**Simulated universes.** Allocate a finite share of parent capacity in basis points. Require shares to sum to at most 10,000. Aggregate children into production curves with a bounded number of active branches. Delayed feedback and diminishing returns keep an exponential family of simulations from requiring exponentially many live objects.

## 5. Numbers, balance and progression

The prototype bounds hardware at level 1,000 and uses Int64 for the initial economy. It would be a mistake to ship a 30-stage idle game on this numeric range.

- Before expanding beyond the first era, implement a nonnegative arbitrary-precision integer amount in the shared package. Serialize as canonical base-10 strings. Carry remainders separately for percentage and time calculations. Run exact arithmetic on the server and format three significant digits on screen.
- Keep real-money entitlements, premium tokens and item counts in their own bounded integer ledgers. Never coerce a display abbreviation into a price.
- Publish immutable, versioned balance catalogs with stable IDs, units, unlock predicates, prices, duration and caps. Keep executable rules in reviewed code. Validate dependency cycles, affordability and monotonic stage thresholds in CI.
- Pin each machine to an economy version. Settle old time under old rules before upgrading at a recorded boundary. Retain old definitions for outstanding jobs and historic receipts. Keep wire, storage and balance versions independent.
- Record an unlock as feature ID, source, requirement, awarded time and ruleset. The UI should say “Available from an earlier version” for retained grants. Show **available**, **next** and **locked** consistently in the progression screen and the feature itself.

A future command-line balance runner should import SiliconCore directly. Test CPU-first, memory-first, cheapest-first, marginal throughput per Cycle and mixed policies under short sessions, overnight absences and heavy automation. Collect time to each stage, idle time lost, blocked purchases and boost utilization. Use distribution percentiles across seeds for randomized scenarios. The existing timing tests establish arithmetic consistency only.

## 6. Native rendering

The prototype uses [SwiftUI Observation](https://developer.apple.com/documentation/SwiftUI/Managing-model-data-in-your-app) for state changes and a [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview) for the visible counters. Keep the later circuit rendering independent. A display snapshot contains topology, utilization, heat, boost phase and visual event IDs. Draw a few representative lanes and vary pulse density by utilization. Never create a particle for every Operation.

Start the visual prototype with SwiftUI Canvas, profile on the oldest supported hardware and move dense particle work to Metal only if justified. Cache static paths. Respect reduced motion and pause rendering on background entry. When the app becomes active, sync before relying on old balances. Background execution is unnecessary for settlement.

## 7. Identity and production safety

The local demo has one hardcoded player and one fixed marker. It cannot safely serve public traffic.

- Start new players with a server-issued guest identity. Store renewable credentials in Keychain. Explain recovery before purchases. Link [Sign in with Apple](https://developer.apple.com/documentation/signinwithapple/verifying-a-user) through server verification. Use the verified subject for identity. If both guest and linked accounts have progress, present both and require a deliberate choice. Never add wallets together.
- Derive the player ID from an authenticated session in every route. Scope retries and local caches to that account. Require HTTPS, authenticated database transport, least-privilege roles, secret management, revocation and account deletion. Limit request size and rates by account and network. Consider [App Attest](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity) for additional abuse signals.
- Verify [StoreKit transactions](https://developer.apple.com/documentation/storekit/transaction) on the backend before granting items. Bind them to the player. Enforce one grant per store environment and transaction ID. Process refunds and revocations as compensating entries. Keep financial audit history separate from short-lived command receipts.
- Persist a currency journal, administrative grants and an outbox in the same transaction as economic changes. Process analytics and notifications after commit. Produce leaderboard scores from verified state. Keep consumer processing idempotent.
- Redact credentials and purchase payloads. Record request ID, pseudonymous player ID, outcome, elapsed time, transaction duration, row-lock wait, accrual duration and ruleset.

## 8. Hosting and scale

Start with a Linux Swift container behind managed HTTPS and a managed PostgreSQL database in one region. Keep the pool small and set query, lock and request deadlines. Use the primary for authoritative reads. Add point-in-time recovery, a separate staging environment, restore drills and backward-compatible migrations before storing real progress. A server restart must require no in-memory game state.

The example refreshes every 30 seconds while active. At 10,000 concurrent players that alone would generate about 333 requests per second, plus commands. This estimates demand. Measure actual capacity under load. The prototype checkpoints each later sync. At scale, measure write load first. Reduce redundant refreshes, add jitter and consider read-only projections between durable check-ins. Preserve the defined earnings cutoff if changing checkpoint frequency.

Track p50/p95/p99 command latency, transaction retries, lock waits, pool saturation, rejection rates, capped earnings, restore mismatches and grant duplication. Test database unavailability and a response lost immediately after commit. Initial targets are p95 under 250 ms on a same-region test network and zero duplicate grants. Revisit after profiling.

## 9. Build order

1. **Foundation demonstrated.** Native target, shared deterministic rules, a Swift HTTP process, transactional PostgreSQL saves and retry tests.
2. **First playable circuit.** Render the chip, show marginal gain, add power and thermal pressure, three substages, one research slot and an offline return report. Prove that a single long interval matches short intervals through every event boundary.
3. **Private alpha.** Guest recovery and Apple linking, production transport, account isolation, migration fixtures, crash-safe pending actions, balance catalogs, cloud staging and a tested restore path. Validate on real devices.
4. **Progression.** Introduce Insights, scheduled automation, AI companions and workload challenges. Expand the number range and simulate progression before publishing each era.
5. **Public readiness.** Load and fault tests, support tooling, purchase verification if monetized, server monitoring, restore drills and rollout controls. Expand to simulated realities only after measuring the first economy.
