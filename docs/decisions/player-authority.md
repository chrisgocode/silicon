---
node: high-level-design
---

# Where should SILICON commit progress?

## Context

SILICON has many independent machines. One player may use two devices, retry a purchase after losing a response, or return after a long absence. The server must settle income, check the intended price, spend once and remember the result even if the phone never receives the response. These are baseline requirements for all candidates. A second kind of operation links players through shared views or transfers. How much the game needs those operations changes the answer.

## Decision elements

- **Major · Independent progress.** Can one busy group of players slow unrelated machine updates? Can one player's state be inspected and restored in isolation?
- **Major · Shared operations.** How hard is it to enforce one indivisible transfer between two players, or publish a season cutoff everyone can trust?
- **Moderate · Rules parity.** How much work keeps the Swift projection, authoritative calculations and balance simulator aligned?
- **Moderate · Operational burden.** Consider day-to-day hosting, recovery, dependencies and service portability as well as the initial build.

## Options in the domain

### A · TypeScript Worker, SQLite-backed Durable Objects and D1

A Worker verifies the session. A stable player identifier selects one Durable Object for the machine on every device. Its private SQLite storage holds the player's state and the decisions that changed it. D1 holds identities and shared views. A durable record alongside each relevant change drives later updates to those views. A delayed ranking is visible as a delayed ranking. A machine never reloads its balance from it.

- **Independent progress · Strong.** Each machine has its own [transactional storage](https://developers.cloudflare.com/durable-objects/best-practices/access-durable-objects-storage/). No global machine lock or continuously running timer is required.
- **Shared operations · Partial.** A leaderboard can tolerate a delay. A trade needs escrow, recovery and a clear owner of the transfer. No transaction spans two objects and D1.
- **Rules parity · Partial.** The Swift and Worker hosts must agree on time, rounding and large numbers even with one shared engine. Published examples and shared balance data are necessary.
- **Operations · Partial.** Cloudflare handles placement and scheduling. The project must operate a reliable handoff to D1 and plan how to export an individual machine independently of its host.

### B · TypeScript Worker and D1 alone

A Worker calculates the next state from a D1 snapshot. It commits only if the stored version still matches. D1 holds accounts, machines, decisions and shared data in one relational model. A single database offers straightforward support queries and a small operating footprint. The crucial difficulty is making the receipt depend on a successful update. An update matching zero rows can be a successful SQL statement, so a batch needs an explicit guard against marking a losing request as paid.

- **Independent progress · Partial.** Small indexed operations are a good fit for a pilot. [Each D1 database processes queries sequentially](https://developers.cloudflare.com/d1/platform/limits/). Dividing players among databases later complicates shared views.
- **Shared operations · Strong within one database.** [Transactional batches](https://developers.cloudflare.com/d1/worker-api/d1-database/) can cover related records if all conditions are expressed inside the same operation.
- **Rules parity · Partial.** The same cross-language work as A applies.
- **Operations · Strong for a small deployment.** One store and one Worker are easy to reason about. Capacity, receipt retention and the impact of restoring the whole database require tracking.

### C · Native Swift server with PostgreSQL

A Swift service authenticates the player, opens a short database transaction and serializes changes to that player's row. One Swift package supplies calculations for iOS and the server. An administrator can inspect an account and its history using a single query model. A future shared marketplace can lock the affected records in a consistent order, check both balances and apply both sides of a transfer in a single commit.

- **Independent progress · Strong with adequate capacity.** [PostgreSQL row locks](https://www.postgresql.org/docs/17/explicit-locking.html) isolate competing writes to one player. Connections and database throughput remain shared. Individual recovery needs logical checkpoints.
- **Shared operations · Strong.** Several players and shared entities can participate in one transaction.
- **Rules parity · Strong.** The existing Swift package can supply common arithmetic. Older clients still need compatibility handling.
- **Operations · Partial.** Portable service and database interfaces simplify moving hosts. Deployments need a running Swift service, database capacity management, pooling, backups and restore rehearsals.

## Selection

Choose A for the main game and seasonal play. SILICON's principal transaction affects one player's machine. The tenet **Local play survives outages** makes preserving and reconciling a player's independent history the central storage problem. **Competitive results need independent evidence** favors a separate, server-timed season record. Both fit an object per player. Seasonal standings can tolerate bounded delay if closing a season accounts for outstanding results. Those needs carry more weight here than the simplicity of a single relational store.

The cost is real. Swift and TypeScript require shared reference histories and exact numeric conventions. The team must rehearse restoring a single object without duplicating a global grant, and monitor delayed events. D1 and an object cannot participate in one atomic commit. Each cross-store operation must have an owner, a durable handoff and a repair path. Identity and purchase verification can delay online confirmation even while local play continues.

Reopen this choice if simultaneous transfers between players become core gameplay, a representative replay cannot finish within measured platform budgets even with incremental processing, or the cost of keeping simulation behavior aligned across hosts outweighs the hosting advantage. Re-evaluate C first for those cases. Re-evaluate B if the product remains a small pilot and the handoff between stores dominates maintenance.
