---
parent: high-level-design
prefix: MCH
---

# Authoritative solo history and replay

## Context and design philosophy

One SQLite Durable Object per player owns the current solo head, isolated seasonal machines and account benefit ledger. Only this object commits a confirmed economic change. It takes trusted calls from the Worker. Metadata lookups and expensive simulation can happen outside a write transaction. Recheck all expected versions and fences inside each short synchronous transaction. No network call occurs inside it.

## Position and clock

A Position names generation, revision and checkpoint ID. Revision advances once per committed batch or migration. Generation advances and revision resets to zero on a branch choice or restore. A checkpoint contains Position, catalog, state, elapsed anchor and next expected stream sequence. A stream belongs to an authenticated installation within one generation. The server selects its next sequence when returning a view. A new stream begins at 1. Events carry a stable random ID, sequence, nonnegative elapsed delta, active or away classification **for the preceding interval**, and a single decision or wait marker. Paid actions include the exact quoted cost. Store canonical bytes or an immutable reference plus their fingerprint. The server computes every price and effect.

GET /v1/sync returns the durable head with its signed checkpoint proof, device stream cursor, account overlay, unresolved work and current server time. Reads do not advance the machine. Render a projected absence separately. Send a wait marker when there is elapsed time to commit. If no local edits exist and another phone advanced the head, adopt its checkpoint and project only the remaining gap as away. Never add the elapsed time of two branches.

For an anchored checkpoint let B be its UTC anchor, T the trusted time when the last upload chunk is durably accepted, and L the sum of deltas. Allow at most H = max(0, floor(T − B)) seconds. Use each event's cumulative tick offset clamped to H, preserving order, and advance the anchor only to B + min(L,H). A short claim leaves residual time available once, projected as away if there is no pending local suffix. Never reset B just because a phone connected. Processing time after T belongs to the next interval. Clock rollback on the server stalls new credit and raises an operational alert.

## Long histories and skew

**Recommendation.** Keep solo play available for any duration. Bound each request and each evaluation slice. Apply the away income cap, 7,200 seconds in foundation.1, only to one continuous absence. Use the allowance fixed when that absence opened. A wait, chunk boundary or migration cannot restart or change it. A positive active interval or a manual decision ends the absence. Elapsed timers still run during the capped tail. Solo activity labels are claims and cannot qualify for competitive or store rewards.

- **First upload.** Registration leaves a fresh genesis unanchored until the first committed replay. Derive the starting machine entirely from its pinned catalog. The history cannot begin before Apple first delivered the app to that customer. The first chunk therefore carries the signed [app transaction](https://developer.apple.com/documentation/storekit/apptransaction), and [Access](../access/access-design.md#app-download-evidence) returns its verified original download date. The upload also states when the machine started, in server time. Use the later of the two dates as B and apply the known-anchor rules below. A history of any honest length passes without a question. If the evidence is unavailable, return 409 downloadProofRequired with the registration time and store nothing. The device may then ask to be limited to that time. The server uses it in place of Apple's date, and the same rules apply: extra time that changes nothing is removed, and anything else is held for the player to compare. Registration always follows the download, so this limit is never more generous than Apple's date. After commit the anchor is B plus the confirmed seconds, as for any other upload. The stated start time keeps the unused time since the download from being paid as an absence, and a delayed or slow first upload creates no false clock difference. A phone joining a pending guest cannot establish an independent second genesis.
- **Known anchor.** Replay both the claimed and bounded histories when L exceeds H. If every manual and automated decision, price, unlock, completed job and boost outcome agrees, confirm the bounded result, whatever the size of the excess, and report the removed seconds. Never credit extra seconds as tolerance. For a changed outcome or a newly unaffordable purchase, hold the entire proposed branch. Show the discrepancy, first affected event and projected difference. A normal 365-day absence within the horizon needs no review.
- **Recovery.** Allow a fresh time check against the same immutable input and a later T, or explicit acceptance of a fully legal bounded replay with all choices preserved. When only time was missing, schedule a recheck for the moment enough has passed. If it finds the whole history legal with nothing to choose, commit it without asking. Offer the cloud branch with a recoverable archive of the submitted history. Never confirm an impossible branch. A player may continue locally while waiting. A malformed or intrinsically illegal event returns 422 with index and reason, even if sufficient time has elapsed. Correct the input from retained local evidence in a new upload. A compatibility hold waits for the importer. Support cannot certify client balances.
- **Example.** With B at noon and T at 12:05, a 3,900-second claim has a 300-second horizon. A purchase needing ten minutes cannot be confirmed at five. Retrying at 13:05 supports the claimed duration once. A duplicate of that confirmed request returns its receipt.

### What a clock change can gain

| Attempt | Result |
|---|---|
| Set the clock forward while the app runs or sleeps | Nothing. Time comes from the system's continuous clock. |
| Set the clock forward and restart the phone offline | The device shows one capped absence and advances timers. The cloud confirms only real time since the last sync. A larger claim is held for review. |
| Set it back and repeat | Nothing until real time passes the mark already settled. |
| Farm offline before the first sync | The cloud confirms no more time than has passed since Apple's download date. |
| Block the App Store check | Less. Time then counts only from registration, which is later. |
| Modify the app to mislabel time away as active | Still limited to real time. It can avoid the away cap. |
| Use any of these in a season | Nothing. Ranked runs use server time only. |

A device that never connects cannot be policed, and its solo progress affects nobody else. The remaining gain is limited to solo progress within real elapsed time. A player who downloaded the app long ago can reinstall it and claim up to the time since that first download.

## Replay protocol

1. Freeze a local prefix. POST /v1/replays with a device-generated uploadId, base, catalogId, zero-based chunkIndex, contiguous events and final flag. One tap is one final chunk. Limit to 128 events and 256 KiB per chunk. Resolve repeat keys and event IDs before stale-base handling. Identical duplicates get the existing job or decision. Changed content gets 409 keyReuse. A sequence gap, overlap with a different batch or out-of-order chunk gets 409 with the expected cursor. A known historical base enters comparison. An unknown base enters recovery lookup, never a silent reset.
2. Persist each chunk, fingerprint and cursor atomically. One open upload per stream. GET /v1/replays/{uploadId} returns nextChunk, status and any outcome. On timeout query first and resend identical missing bytes. Until final there is no publication. Idle staging can be reclaimed after seven days with a compact expired marker. Restart with a new upload ID and the same underlying event IDs after expiry or rejection. A sequence number is a position in one stream and is not part of an event's content. Preserve conflicted and accepted evidence separately. A replaced session for the verified installation can resume. Another installation can inspect the outcome but cannot append.
3. On final seal the manifest. Reconstruct the base from an immutable checkpoint and receipt chain. Persist the catalog, T, input cursor, staged state and effects. Evaluate at most 128 manual decisions or 512 scheduled boundaries per slice, yielding earlier to stay within resource budgets. A synchronous completed replay returns 200. Otherwise return 202 with Retry-After and resume through an alarm. Polling can also schedule stalled work. A failed slice restarts from its durable continuation. A fault never exposes an accepted prefix. Page older outcomes by upload. Limit response bodies to the head and a bounded disposition summary.
4. Compare against the current head. Atomically check head, session and policy fences, mark the staged root committed, move the pointer, store the receipt and stream fence, and insert outbox records. Staged effects become visible by this commit marker, avoiding a transaction proportional to total history. Race loss returns to comparison. A held upload no longer counts as open. The device can keep uploading later play, which joins the same proposed branch. Retrying a committed upload returns its original resulting position even after later purchases. GET /v1/decisions/{eventId} returns the originating verdict, price, catalog and position or a pending status. A rejected batch publishes no effect.
5. Accept migration only against a matching head and active destination. An offline installation can have outstanding edits unknown to the server. Preserve the prior state for later comparison. When both sides of a comparison use different rules, its answer names the catalog of each side, and choosing the older one moves it to the active catalog at the next sync.

## Checkpoint proof

Every confirmed checkpoint returned to a device carries a proof. It is a server signature over environment, profile, position, anchor, catalog digest and the SHA-256 digest of the canonical state. Device stream fields are outside the signature. Compute it after commit from stored bytes. It adds no storage call to the transaction. Sign with an environment key held outside player storage, include the key ID and keep retired verification keys while checkpoints signed by them may exist. The proof shows that this server confirmed that exact state for that profile. It does not show that no later state exists. It cannot authorize a purchase, benefit, seasonal score or edited balance. It has two uses, [disaster recovery](../operations/operations-design.md#disaster-recovery) and continuing from a signed save.

While a player is held for disaster recovery, sync and submission return 409 recoveryHold. The device sends its newest confirmed checkpoint to POST /v1/recovery/evidence and keeps playing locally. After a valid proof is recorded, that device may upload its pending history. Stage it as held. It confirms nothing until recovery publishes. GET /v1/recovery reports progress and any save awaiting the owner's choice. POST /v1/recovery/restore accepts exactly the displayed candidate. A replaced candidate gives 409 and changes nothing. When recovery publishes exactly the device's checkpoint, record it as the base of the new generation. An upload based on it then replays as ordinary offline play. Record a staged upload included in the published state as confirmed and mark any other as expired, so the device can resend it. Any other old-generation history stays an explicit restore candidate. Sync names the position the save was recovered from. A device with a higher signed checkpoint sends it before adopting. A valid signed checkpoint that the server lost becomes a known base again, so history built on it can be compared.

### Continuing from a signed save

A guest has no login to fall back on. When their credential is gone, POST /v1/saves/import lets a new profile start from the signed checkpoint still on the phone. The server accepts it only into a profile with no confirmed progress. It checks the signature, environment and state digest, and that the original profile is neither deleted nor linked to Apple.

Publish the exact signed state and catalog as the new profile's first checkpoint, at generation 1 and revision 1. Keep the signed time anchor, so the usual limit on elapsed time applies and no download evidence is needed. The app then uploads its later local history on that checkpoint. Copy solo state only. The original profile, its session and its records stay closed and unchanged.

If the original profile was linked to Apple, return 409 accountExists so the app can offer sign-in. If it was deleted, return 403 and import nothing. A player who saves copies of old signed checkpoints could start again from one. That affects only their own solo game.

## Divergence and archives

Replay each branch independently from the common checkpoint. Remove only a proven identical shared prefix. For same-generation and same-catalog branches, dry-run the chronological union by validated offset, then confirmed events before pending events on ties, retaining per-stream order. Count overlapping intervals once. Where one device was active and the other away, treat the time as active. Under rule 3 time away can earn more, so the union can hold less than one of the branches showed. If a decision is then no longer affordable, the owner chooses. Require identical decision preconditions, costs, targets, granted levels, unlock causes and timer effects at each original decision and no changed automatic spend, reward or dependent choice. A milestone reached at a different tick because the union recomputed production is not a difference by itself. Its cause must match. The same holds for the number of power supplies granted with a stage, which depends on the parts owned at that moment, and for the end and strength of an Overclock, or the end of a project, that a purchase on the other device changed. The same design bought on both devices is a difference, because it was paid for twice, and so is a price that a discount bought on the other device changed. Under rules where a stage changes prices, a union that reaches a stage at another tick can make a quoted price wrong. The engine then rejects the union and the owner chooses. Under rule 4 the same skill learned on both devices is a difference, as with a design. A rebuild on one device and any learning or rebuild on the other is one too, because the union could silently drop a skill. Two different skills combine if the Insights pay for both and their places allow it. An automatic order or automatic Overclock that the union places at another tick, with other contents or not at all is a changed automatic spend. This happens when one device was away while the other played, because the union counts that time as active. The owner then chooses. A device that was only away has made no decision, so it adopts the other history and no question arises. If neither device made one, the confirmed history stays. If both devices changed the settings for orders, the later change counts, as with a research plan. Nothing is lost by that, so it is no reason to ask. Rule 5 adds jobs, a Challenge and Breakthroughs, described [below](#jobs-never-split-a-save). Purchase counts in a comparison leave out automatic orders and jobs, because the player did not make them. Recompute accrual and verify each branch's retained benefits. Only a proven equivalent union can commit. Otherwise create a conflict. Never union a generation fence, a migration, uncertain evidence or disputed time. A late old generation becomes an explicit restore candidate only.

### Jobs never split a save

**Whatever costs nothing never decides whether two histories fit.** A job, an automatic start and the Challenge follow from the machine's work, and the union calculates them anew. Their size, work, pay and end may differ, and one history may hold an end that the other lacks. A project that lab time shortened may end at another tick. If something was bought with a pay that the union does not have, that purchase is unlawful there, and the ordinary rules apply. An earlier draft treated automatic jobs like automatic orders. With two devices nearly every start falls on another tick, so nearly every meeting of two saves would have set one aside.

- **A job that the player started** must still be on offer in the union, because the offers follow from the jobs finished before it. Two starts fit only with two free slots and different kinds. A start without a place is left out.
- **The same Breakthrough on both devices** counts once. Unlike a design it was not paid for twice. Two different ones for one open choice are a difference.
- **A setting whose skill the union lacks** is left out. If both devices changed one, the later change counts.

What is left out stays in the record with the combination, and its receipt says leftOut. The device that made it still builds on it until it adopts the union. When its branch is [rebuilt](#replay-protocol) for a later upload, these decisions go back to their places. Otherwise a second start that was lawful there would look illegal, and the server would refuse everything after it.

The same holds when a claim exceeds the available time: a job that has not ended yet in the bounded replay is not a changed outcome.

### Different rules on two devices

Histories under different catalogs are never combined. Two cases need no choice at all:

- **The confirmed save only moved.** It holds nothing but moves and time since the base. Then the uploaded history is confirmed from that base under its own rules, and the result moves. This happens to one phone alone, when the reply to a move gets lost and play goes on offline. Before this rule a day of play lost to a save that had done nothing but move.
- **The uploaded history holds only time.** Then the confirmed save stays.

If both sides hold decisions, the comparison moves the older one to the newer rules at zero time. The app picks the save that is further along, and that is only fair when both speak the same language: under machines.4 no machine is past Supercomputer, however much it has done.

**An app that cannot read the save.** State 5 writes the numbers of parts as text, which builds before Networks cannot decode. GET /v1/sync carries the build of the app. A build that is too old, or a request without one, gets 409 unsupportedVersion with the required build when the state has version 5. Installed apps know this answer: they stop, keep their play and ask for the update. Their pending decisions go up after it.

### Comparisons and choices

GET /v1/conflicts/{conflictId} shows common position, current and proposed summaries, source labels, purchase counts, research, clock consequences, eligibility and valid choices. Recommend current cloud for incompatible spends. POST the choice with exactly the displayed head. A changed head gives 409 and requires a refreshed comparison. Preserve unresolved history without requiring a choice to play. An explicit keep advances generation even if keeping cloud. Invalidate outstanding choices at the old position.

**Comparison identity.** A conflict is one unresolved proposal and keeps its conflictId until resolved. Each evaluation of it produces an immutable comparison with a fresh comparisonId. The comparison fixes the head, trusted time T, catalogs, input digest, both branch results, the bounded result and the eligible choices. A choice names the conflictId, the comparisonId and the displayed head. It commits the staged result of that comparison without evaluating again. Any other comparisonId gives 409 staleComparison with no economic effect, even when the head has not moved. The app then fetches the current comparison and asks again.

A recheck requested by the owner evaluates beside the current comparison, which stays selectable. Each recheck uses the time it started as T. One transaction publishes the replacement and supersedes the old one. If the owner chooses first, discard the unfinished recheck. If the replacement publishes first, the old choice is stale. Release the staged results of a superseded comparison and keep its ID until the conflict is resolved. A recheck cannot publish an illegal result. A moved head, longer local tail or catalog change withdraws the current comparison at once and starts a recheck. A further change during that recheck restarts it. A first upload held for a clock difference follows the same rule.

Archive the losing branch, base, event chain and rules for **90 days after resolution**. Display the expiry time and eligibility. A held archive needs revalidation before selection. GET /v1/archives lists recoverable choices. Restore with expected head, repeat validation, archive displaced head and advance generation. Freeze archived machines while stored. Resume a restored machine at resolution time without catch-up for archived time. For a live branch choice keep the chosen validated anchor to preserve remaining elapsed time. Overlay account benefits from the independent ledger and fence old grants and obsolete devices. Never roll back a season, session or store right. Expired archives return 410. Preserve receipts and referenced common bases independently.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Time trust | Server horizon, starting from Apple's download date for a first upload | Reject long logs, trust wall time, or accept a fixed number of unproven days | Disconnected play can continue. The cloud never confirms more time than has really passed since the last sync or first download. |
| Commit | Stage and atomically publish one manifest | Incrementally acknowledge partial spends | A dependent action can fail without stranding a paid prerequisite. |
| Conflict | Proof of safe union or owner choice | Last writer wins or device lease | No silent branch loss or offline lockout. |
| Confirming a choice | Immutable comparison with its own ID | Check the cloud head alone, or reevaluate when the choice arrives | A recheck can change the bounded result while the head stays put. The owner gets the result they saw or is asked again. |
| Returning guest | Start a new profile from the signed save | Sign-ins that never expire, or lose cloud progress | Progress survives a long break or a new phone. A copied save never becomes a key to the old profile. |
| Checkpoint evidence | Server signature carried by the device | Trust device state, or write a synchronous second record on every confirmation | A device can return the last state it saw confirmed without being able to invent one. Confirmation keeps a single storage dependency. |

## Open Questions & Future Decisions

Tune slice allowances only after staging measurements. Warnings before archive expiry need product review.

**Fewer bookkeeping writes per upload.** Each upload still writes its row, its chunk, a task, the replay pages, an outbox entry and an alarm, and then deletes several of them again, even when the whole replay finishes in the same call. Doing that work in memory and writing only the result could save about seven more rows per upload. That is an estimate from the [load test report](../../staging-load-test.md#cost). It is not tested. The risk is in recovery, because the stored steps are what lets a replay continue after the object restarts. Look at this again when the bill for rows written matters.

## Relies on

- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-SESS-006, ACC-SESS-009) — Uses verified stream ownership and revocation fences. Pinned by `worker/test/uploads.test.ts › a stream belongs to its session, so another player cannot see or extend the upload`.
- [Access · App download evidence](../access/access-design.md#app-download-evidence) (ACC-APP-002, ACC-APP-003) — Bounds the first upload. Pinned by `worker/test/time.test.ts › no history reaches back before Apple delivered the app`.
- [Client · Lifecycle](../client/client-design.md#lifecycle) (CLI-TIME-005, CLI-TIME-006) — Receives elapsed time already corrected for local clock changes. Pinned by `worker/test/time.test.ts › the anchor follows the stated start, so a late delivery loses and gains nothing`.
- [Content · Migration and rollback](../content/content-design.md#migration-and-rollback) (CAT-MIG-001, CAT-MIG-007) — Pins historical rules and switch boundaries. Pinned by `worker/test/content.test.ts › late history on the old rules is judged by the old rules, then compared`.
- [Economy · Engine contract](../economy/economy-design.md#engine-contract) (ECO-CON-006, ECO-CON-011, ECO-CON-017) — Consumes deterministic results and continuations. Pinned by `worker/test/uploads.test.ts › one illegal event refuses the whole upload and names it`.
- [Economy · Settlement and arithmetic](../economy/economy-design.md#settlement-and-arithmetic) (ECO-NUM-008, ECO-AWAY-004, ECO-MILE-006) — Preserves elapsed and residue semantics. Pinned by `worker/test/conflicts.test.ts › time counts as active when either device was active, so the away limit is not used up`.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-AUTO-018, ECO-AUTO-019, ECO-SKILL-002, ECO-REB-001) — Compares histories with skills, rebuilds and automatic orders. Pinned by `worker/test/skills-play.test.ts › the same skill learned on both devices is never combined, and either version can be kept`.
- [Economy · Networks rules](../economy/economy-design.md#networks-rules) (ECO-TASK-001, ECO-TASK-011 to ECO-TASK-013, ECO-NEXT-001 to ECO-NEXT-005, ECO-BREAK-001 to ECO-BREAK-003) — Compares histories with jobs, automatic jobs and Breakthroughs. Unpinned until its tests exist.
- [Economy · Machines rules](../economy/economy-design.md#machines-rules) (ECO-STAGE-002, ECO-STAGE-007, ECO-STAGE-008) — Compares histories in which a stage changes prices and grants power supplies. Pinned by `worker/test/machines.test.ts › a different number of granted supplies is not a conflict`.

## References

[High-level design](../../high-level-design.md) · One authoritative history, Solo play works without permission from a server, and Automatically reconcile safe changes and protect conflicting saves.
