---
parent: high-level-design
prefix: OPS
---

# Storage, delivery and recovery

## Context and design philosophy

Use separate Cloudflare environments for development, staging and production, with separate secrets, D1, object namespaces, queues, R2 buckets and operator access. Staging and production share one Apple app ID, because TestFlight and the App Store distribute the same app. A sign-in made for one cannot be used in the other, since each server accepts only a nonce it issued itself. No production data in fixtures. One TypeScript deployment can serve separate routes with different authorization policies. Use service bindings for internal capabilities. No public endpoint may write arbitrary machine fields.

## Storage map

Keys below are logical primary keys unless marked unique. Use constrained text for identifiers and statuses, integer UTC milliseconds for durable dates and canonical digit strings for amounts. Store bounded blobs in pages. Verify digests before decoding. Index foreign keys, repair deadlines and the stated query orders. Migrations are forward, expand then backfill then switch then contract after the old readers drain. Persist migration cursors. Enforce foreign keys within a database. Use durable work records across databases.

Cloudflare bills each index update as another written row. In player objects, keep a table without a hidden row number (`WITHOUT ROWID`) unless it uses an increasing number or is read in insertion order. That lowers an upload of one decision from about 33 rows to 25. Player objects made on staging before 22 December 2026 keep the earlier layout. The same statements read and write both, so nothing has to move.

| Store and owner | Relations and invariants | Hot lookup |
|---|---|---|
| D1 · Access | player(id, epoch, state, appAccountToken unique), identity(provider, subject unique with provider, player), registration(proofDigest, player), challenge(id, purpose, expiry, consumed), session(id, player, device, family, token digests unique, expiry, revoked), tombstone(player, epoch), deletion(id, secretDigest, keyDigest unique, bodyDigest, stage, completed) | Session digest, player/device, expiry |
| D1 · Content | catalog(id, digest unique, body, rule, build), policy(revision, active, state), transition(source, target, transform) | Immutable ID and latest revision |
| D1 · Seasons | season(id, catalog, opens, closes, state), enrollment(season, player, entrant unique, entered, state), standing(season, snapshot, entrant, revision, length, digits, rank), terminal(season, entrant, disposition, score, admitted, revision), award(season, player, badge) | Season plus player, unique frozen rank per snapshot, ordered decimal index |
| D1 · Commerce | purchase(environment, transaction, lineage, owner, product, evidenceRef), lineage(environment, original, owner, product, state, evidenceRef), notification(environment, uuid), benefit(player, product, version, desired, deliveredVersion) | Unique provider identities and due reconciliation |
| D1 · Operations | request(scope, key, digest, outcome, expiry), work(id, type, player, attempt, due, state), delivery(consumer, eventId), audit(id, operator, role, action, reason, subjectRef, requestId, before, after, result, incident, at), recovery(player, generation, revision, digest, manifest), recoveryCase(id, player, candidate, state, decided), recoveryEvidence(id, player, generation, revision, digest, received) | Due work, player, audit time |
| Player SQLite · Machine | singleton head, checkpoint(id, generation, revision, catalog, anchor, stateRef), stream(generation, device, next), upload(id, stream, base, cursor, status, continuation), chunk(upload, ordinal, digest, body), event(id, stream, sequence, upload, outcome), receipt(scope, key, digest, result), fence(subject, epoch) | Unique accepted generation/revision, committed stream/sequence and event ID, staged rows scoped by upload |
| Player SQLite · Recovery | conflict(id, candidate, currentComparison, status), comparison(id, conflict, head, trustedTime, inputDigest, resultRef, choices), archive(id, root, expiry), grant(id, version, desired), outbox(id, type, aggregateVersion, due, attempt, payloadRef), run(season, admission, revision, state), runAction(season, key, disposition) | Due, expiry, source version and season |
| R2 · Operations | Immutable encrypted checkpoint pages, event segments, versioned manifests and catalog copies by opaque player reference and content digest | Manifest index in D1, no bucket listing on the request path |

## Delivery and compaction

Commit a local outbox record in the same transaction as each effect. D1 domain changes use an atomic batch with a D1 work row. DO writes use [transactionSync](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/). Arm a durable alarm before admitting pending local work, coalesce the next wakeup, and recheck work on object entry. A scheduled sweep pages the player registry to repair missing alarms and overdue jobs, even for dormant accounts. No periodic income loop. Consumers of [Cloudflare Queues](https://developers.cloudflare.com/queues/reference/delivery-guarantees/) atomically apply a version check, dedup record and derived write. Acknowledge only after durable success. An outbox dispatch is complete on durable enqueue. Track downstream completion separately. Retry with jitter and backoff up to 15 minutes, dead-letter after ten failed deliveries and page the owner. Redrive with the same ID after 24 hours, so a fixed fault clears without operator work. Reconcile expected versions against actual projections.

Create a checkpoint at each published batch. Pack cold pages into immutable segments after 1,024 decisions or one day of writes. Verify the R2 manifest, digest and restore path before removing any local copy. Retain hot heads and compact stream fences. Keep authoritative chain references for the account lifetime, including the ability to prove an old decision. Retire losing branches after 90 days unless a live reference requires their base. Target pages ≤ 256 KiB. At 70% of configured storage alert and compact. At 90% apply admission backpressure, preserve accepted work and surface retry instructions. Never trim an unsynced phone to meet a server quota.

## Staff controls and recovery

Require a distinct Cloudflare Access application, verified assertion and audience, short sessions, MFA and scoped roles. Log actor, role, target, reason, request ID, case reference, expected position, before and after references, timestamp and result. Investigation exposes redacted metadata. SILICON launches with one operator, who may hold every role. Publication, season scheduling, staff-initiated restore and compensation each take two steps. The first creates an immutable proposal and shows its exact effect. The second confirms that proposal's digest with a written reason and the target's ID typed by hand. Each environment sets the number of approvals required. It starts at one, so the proposer confirms their own proposal. At two, the confirmation must come from a different operator. Only a deployment changes this setting, and each change is audited. Expire proposals after 24 hours. Reject stale preconditions and repeat IDs with changed content. Deny staff traffic on app hosts.

A correction is a deduplicated account badge or a reviewed restore, never an editable balance.

### Disaster recovery

A backup proves what the state was when it was copied. It cannot prove that nothing was confirmed afterward. Recovery is automatic where a device can prove a newer save. Otherwise it is the player's choice. Neither path needs staff.

1. **Hold.** The server detects a missing or unreadable player object. Fence writes and check tombstones first. Sync and submission return recoveryHold. Solo play continues on any device that still has the game.
2. **Rebuild in isolation.** Restore the latest verified R2 snapshot and replay any later surviving receipts. If the object is readable and only its contents are wrong, [Durable Object point-in-time recovery](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/) is also available. Record its current position first.
3. **Look for a newer save.** A valid [checkpoint proof](../machine/machine-design.md#checkpoint-proof) at or above both the rebuilt head and the D1 position is published automatically. Mark any decision receipts missing between them as unavailable and never invent them. If the proof is older than the D1 position, the last reply may have been lost. Replay the device's held upload from that proof in isolation and publish it if its position and digest equal the D1 record.
4. **Offer the best available save.** If no device proves a newer one, offer the signed-in owner the newest verified candidate. That is the rebuilt head or a device proof, whichever has the higher position. Show when it was saved, its Operations, Cycles and upgrades, and that later progress may be missing. Suggest opening SILICON on any other device first. The owner can restore it at once or wait. Never restore an older save without this choice.
5. **Reconcile and publish.** Apply grants, refunds and deletion epoch from their own records. A save contributes none of them, so paid items survive. Keep the candidate's time anchor, so time since that save is settled once as an ordinary absence. Publish under a new generation and invalidate caches and old writers. Record the outcome in the audit log.

This choice appears only after the server itself detects damage. A player cannot request it as an undo. If another device later presents a higher valid proof, offer that save as a restore candidate too. An owner who lost every device signs in with Apple first. A guest who never linked an account and lost every device has no way to prove ownership, so the app recommends linking early. Checkpoint proofs do not restore a seasonal run. An unproven run keeps its season provisional for the season owner to resolve.

Drill quarterly including unavailable D1, lost outbox delivery, archive corruption, mid-restore erasure and a lost object with no reachable device. Run these drills in staging because point-in-time recovery is unavailable in local development. Target backup lag under 15 minutes for active accounts and a four-hour single-player recovery drill. Asynchronous recovery copies can lag. A simultaneous loss of primary and unsaved evidence has no zero-loss guarantee.

## Privacy and service budgets

Keep raw tokens, player histories, Apple payloads and request bodies out of logs. Restrict credential encryption and checkpoint signing keys by environment. Keep signing keys and their retired verification keys outside player storage and its backups. Rotate with a read-old/write-new window and revoke old access. Keep checkpoint verification keys for as long as the service runs unless one is compromised, so a guest returning years later can still continue. Retain redacted operational logs 14 days and restricted incident audits 365 days. Purge live personal data and queued work within 30 days of deletion, expire isolated backups within 35 days and immediately suppress access. Check an independent deletion fence on every restore or delayed delivery. Retain only opaque suppression IDs and required payment records separately under an approved retention schedule. These windows are product proposals subject to launch review.

Track confirmation and replay latency, API errors by code, conflict and clock hold rates, mismatch count, queue age, alarm delay, grant reversals, duplicate effects, finalization lag, active storage, CPU, row reads/writes, queue deliveries and R2 bytes per returning player. Alert immediately on parity errors, duplicate grants or unverified recovery. Alert after five minutes of >1% server errors or oldest pending work over five minutes. Disable ranking or store admission independently before reducing solo availability. Flag stale views with asOf.

Use a staging client in the same US East test region as the load driver, 80 ms round trip and 10 Mbps each way. Measure 100 concurrent distinct returning players over 15 minutes plus two installations racing one player. Target p95 under 500 ms for one warm authenticated purchase and under five seconds for 500 decisions in four requests including storage. Report cold calls separately, CPU, tail latency, retries, per-player storage growth and cost at 1k, 10k and 100k daily returns using measured units and the actual deployment tariff. Bound CPU per slice, body sizes and pending manifests. A plan limit failure blocks rollout.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Atomicity | Local commit plus durable outbox | Distributed write assumption | Recovery tolerates partial availability. |
| Recovery | Publish a proven newer save automatically, otherwise let the owner accept the best backup | Staff approval, an indefinite hold, silent restore, or a synchronous second record for every confirmation | The save belongs to the player and affects nobody else. They see the possible gap before choosing. A second synchronous record would slow every purchase and stop confirmation whenever either store is down. |
| Staff approval | Two steps by one operator, with an optional second person | Always require two people, or publish in one step | One person runs the game. A separate confirmation still catches the wrong target or an outdated change. |

## Open Questions & Future Decisions

Confirm production quotas, region, payment retention policy and cost ceiling before launch. No production capacity claim follows from these targets.

## Relies on

- [Access · HTTP contract](../access/access-design.md#http-contract) (ACC-HTTP-013, ACC-IDEM-001) — Applies roles, cost and response conventions. Pinned by `worker/test/operations.test.ts › a forged sign-in or a player token is refused`.
- [Machine · Replay protocol](../machine/machine-design.md#replay-protocol) (MCH-RUN-006, MCH-RUN-009) — Protects head publication, evidence and repair. Pinned by `worker/test/operations.test.ts › repeated and out-of-order deliveries leave the newest result once`.
- [Machine · Checkpoint proof](../machine/machine-design.md#checkpoint-proof) (MCH-PROOF-001, MCH-PROOF-002) — Verifies the last confirmed position after a loss. Pinned by `worker/test/recovery.test.ts › is restored without a question when a device proves the newest save`.
- [Seasons · Deleted players](../seasons/seasons-design.md#deleted-players) (SEA-DEL-001, SEA-DEL-002, SEA-DEL-005) — Removes entries from live and stored standings. Unpinned.
- [Seasons · Finalization](../seasons/seasons-design.md#finalization) (SEA-CLOSE-004, SEA-CLOSE-006) — Restores frozen award identities. Unpinned.
- [Commerce · Grant lifecycle](../commerce/commerce-design.md#grant-lifecycle) (COM-GRANT-001, COM-GRANT-005) — Reconciles versioned benefit records. Unpinned.
- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-ACT-001, CAT-ACT-004) — Controls release and rollback. Pinned by `worker/test/operations.test.ts › a proposal is refused if its target moved`.

## References

[High-level design](../../high-level-design.md) · Operate and recover by player and Success metrics.
