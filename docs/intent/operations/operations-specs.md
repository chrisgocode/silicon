# Operations · Requirements

Requirements for the [operations design](operations-design.md). “The operator” means the authenticated person running SILICON. “The delivery service” means the queues, alarms and repair jobs that finish work across stores. “The recovery service” means the code that rebuilds a damaged player object. “The deployment” means all of SILICON's Cloudflare code and configuration in one environment.

## Environments and storage

- [ ] **OPS-ENV-001**: The deployment shall use separate secrets, databases, player objects, queues, buckets and operator access for development, staging and production.
- [ ] **OPS-ENV-002**: The deployment shall not copy production player data into development, staging or test fixtures.
- [ ] **OPS-ENV-003**: When changing a storage schema, the deployment shall keep the previous reader working until its data has been moved and checked.
- [ ] **OPS-ENV-004**: If a stored page's digest does not match its content, then the reading module shall reject the page.
- [ ] **OPS-ENV-005**: The deployment shall expose no public or staff route that writes an arbitrary machine field.

## Reliable delivery

- [ ] **OPS-DEL-001**: When a player object commits an effect that another store must receive, it shall store an outbox record in the same transaction.
- [ ] **OPS-DEL-002**: When a D1 change requires work elsewhere, the owning module shall store a work record in the same D1 batch.
- [ ] **OPS-DEL-003**: When the same delivery arrives more than once, the consumer shall apply its effect once.
- [ ] **OPS-DEL-004**: If a delivery carries an older version than the consumer has applied, then the consumer shall leave the newer version unchanged.
- [ ] **OPS-DEL-005**: When a delivery fails, the delivery service shall retry it with increasing random delays of no more than 15 minutes.
- [ ] **OPS-DEL-006**: When a delivery has failed 10 times, the delivery service shall move it to a dead-letter queue and alert the operator.
- [ ] **OPS-DEL-007**: When a dead-letter delivery is sent again, the delivery service shall keep its original ID.
- [ ] **OPS-DEL-008**: When a player object accepts pending local work, it shall ensure that a durable alarm exists for that work.
- [ ] **OPS-DEL-009**: When the scheduled repair scan finds overdue work without an active alarm, the delivery service shall schedule that work again.
- [ ] **OPS-DEL-010**: While a player has no pending work, the player object shall schedule no periodic wake-up for ordinary production.
- [ ] **OPS-DEL-011**: When a delivery has been in the dead-letter queue for 24 hours, the delivery service shall send it again.

## Backups and storage limits

- [ ] **OPS-BAK-001**: When a player object commits a solo checkpoint, the delivery service shall queue an encrypted recovery copy to R2.
- [ ] **OPS-BAK-002**: When preparing to remove a local copy of archived history, the player object shall first verify that its R2 manifest, digest and restore path work.
- [ ] **OPS-BAK-003**: While a player is active and R2 is available, the delivery service shall keep that player's recovery copy no more than 15 minutes behind the confirmed state.
- [ ] **OPS-BAK-004**: When a player object reaches 70% of its configured storage, it shall alert the operator and start compaction.
- [ ] **OPS-BAK-005**: While a player object is at or above 90% of its configured storage, it shall defer new uploads with retry instructions and preserve accepted work.
- [ ] **OPS-BAK-006**: The player object shall retain enough receipts and checkpoint references to explain any accepted decision for the lifetime of the account.

## Staff actions

- [ ] **OPS-STAFF-001**: When a staff route is requested, the Worker shall require a valid Cloudflare Access assertion with the staff audience, multifactor authentication and the action's role.
- [ ] **OPS-STAFF-002**: When the operator proposes a publication, season, restore or badge correction, the Worker shall create an immutable proposal and return its target, exact effect, digest and expiry without applying it.
- [ ] **OPS-STAFF-003**: Where an environment requires one approval, the Worker shall allow the operator who created a proposal to confirm it.
- [ ] **OPS-STAFF-004**: When the operator confirms a current proposal with its digest, typed target ID and written reason, the Worker shall apply it once.
- [ ] **OPS-STAFF-005**: If a confirmation has the wrong digest or target ID, lacks a reason, or names an expired proposal, then the Worker shall reject it and apply nothing.
- [ ] **OPS-STAFF-006**: If a proposal's expected revision or position has changed before confirmation, then the Worker shall reject the confirmation and apply nothing.
- [ ] **OPS-STAFF-007**: When a proposal is 24 hours old, the Worker shall expire it.
- [D] **OPS-STAFF-008**: Where an environment requires two approvals, the Worker shall accept confirmation only from an operator other than the proposal's creator.
- [ ] **OPS-STAFF-009**: When a staff action succeeds or fails, the Worker shall record the operator, role, target, reason, request ID, before and after references, time and result.
- [ ] **OPS-STAFF-010**: When the required number of approvals changes, the deployment shall record the old value, new value and time in the audit log.
- [ ] **OPS-STAFF-011**: When the operator investigates a player, the Worker shall return a redacted report without credentials, Apple data or raw history.
- [ ] **OPS-STAFF-012**: If a staff request asks to set a balance or level directly, then the Worker shall reject it.
- [ ] **OPS-STAFF-013**: When the operator corrects a player with a badge, the Worker shall grant that badge at most once for the support case.
- [ ] **OPS-STAFF-014**: If one operator makes more than 30 staff changes in a minute, then the Worker shall return 429.

## Damaged cloud saves

- [ ] **OPS-DR-001**: When the server detects that a player object is missing or unreadable, the recovery service shall hold its cloud writes and check for an account tombstone before restoring data.
- [ ] **OPS-DR-002**: While a player's cloud save is held for damage, the recovery service shall rebuild the latest verified backup in isolation and replay later surviving receipts.
- [ ] **OPS-DR-003**: When a valid signed checkpoint is at or above both the rebuilt position and the last position recorded in D1, the recovery service shall publish the highest such checkpoint without asking the player.
- [ ] **OPS-DR-004**: When a valid checkpoint is older than the D1 position but replaying that device's held upload reaches the exact D1 position and digest, the recovery service shall publish the replayed state.
- [ ] **OPS-DR-005**: When no newer state is proven, the recovery service shall offer the owner the verified backup or signed checkpoint with the highest position.
- [ ] **OPS-DR-006**: When the authenticated owner accepts the currently offered recovery candidate, the recovery service shall publish that candidate without staff approval.
- [ ] **OPS-DR-007**: If the owner accepts a recovery candidate that has been replaced, then the recovery service shall return 409 and publish nothing.
- [ ] **OPS-DR-008**: If no newer state is proven and the owner has not accepted a candidate, then the recovery service shall not publish an older state.
- [ ] **OPS-DR-009**: If a player requests recovery when the server has detected no damage, then the recovery service shall offer no backup.
- [ ] **OPS-DR-010**: When a recovered solo state is published, the recovery service shall apply current benefits, refunds and deletion status from their own records.
- [ ] **OPS-DR-011**: When a recovered solo state is published, the recovery service shall keep that state's time anchor.
- [ ] **OPS-DR-012**: When a recovered solo state is published, the player object shall confirm history from an earlier generation only under MCH-PROOF-006 or by the owner's choice.
- [ ] **OPS-DR-013**: When a valid checkpoint from an earlier generation and above the recovered save's original position arrives after recovery was published, the recovery service shall offer it as a restore candidate.
- [ ] **OPS-DR-014**: When receipts are missing between a backup and a recovered checkpoint, the recovery service shall report those decisions as unavailable.
- [ ] **OPS-DR-015**: When a recovery is published, the recovery service shall record its source, position and approving player choice or proof in the audit log.
- [ ] **OPS-DR-016**: When a recovery drill runs in staging, the recovery service shall restore one player within four hours.

## Privacy

- [ ] **OPS-PRIV-001**: The deployment shall exclude raw tokens, player histories, Apple payloads and request bodies from logs.
- [ ] **OPS-PRIV-002**: The deployment shall delete redacted operational logs after 14 days and staff audit records after 365 days.
- [ ] **OPS-PRIV-003**: When an account deletion is accepted, the deployment shall erase its live personal data and queued work within 30 days and its isolated backups within 35 days.
- [ ] **OPS-PRIV-004**: The deployment shall keep checkpoint signing keys outside player storage and player backups.
- [ ] **OPS-PRIV-005**: When a signing or encryption key rotates, the deployment shall write with the new key while accepting data protected by the previous key during its supported period.
- [ ] **OPS-PRIV-006**: When a backup is restored or a delayed delivery runs, the deployment shall check current deletion records before publishing an effect.
- [ ] **OPS-PRIV-007**: The deployment shall keep the verification key of every checkpoint signing key that was not compromised, for as long as the service runs.

## Monitoring and performance

- [ ] **OPS-MON-001**: When a parity error, duplicate grant or unverified recovery is detected, the deployment shall alert the operator immediately.
- [ ] **OPS-MON-002**: When server errors exceed 1% for five minutes or the oldest pending work is over five minutes old, the deployment shall alert the operator.
- [D] **OPS-MON-003**: When rankings or the store are disabled for an incident, the deployment shall keep solo sync available.
- [ ] **OPS-PERF-001**: When the staging load test in the operations design runs, one warm purchase shall be confirmed in under 500 milliseconds at the 95th percentile.
- [ ] **OPS-PERF-002**: When the staging load test submits 500 decisions in four requests, the full history shall be confirmed in under five seconds at the 95th percentile.
- [ ] **OPS-PERF-003**: When a staging load test finishes, the report shall state cold-start latency, CPU time, storage growth and estimated cost at 1,000, 10,000 and 100,000 daily returns.
