# Machine · Requirements

Requirements for the [machine design](machine-design.md). “The player object” means the Durable Object that owns one player's records. “Solo” excludes seasonal runs, which have their own requirements under SEA. An upload is open until it is confirmed, held, rejected or expired.

## Position and sync

- [x] **MCH-POS-001**: The player object shall be the only component that commits a change to its player's confirmed solo state.
- [x] **MCH-POS-002**: When a solo batch or catalog migration commits, the player object shall advance the revision by one and create a checkpoint.
- [x] **MCH-POS-003**: When a branch choice, archive restore or disaster recovery publishes a solo state, the player object shall advance the generation by one and set the revision to zero.
- [x] **MCH-POS-004**: When an authenticated device calls GET /v1/sync, the player object shall return the confirmed checkpoint, that device's next sequence, benefits, unresolved conflicts, open uploads and server time.
- [x] **MCH-POS-005**: When any read request is served, the player object shall leave the confirmed solo state, tick and anchor unchanged.
- [x] **MCH-POS-006**: When a device begins a stream in a new generation, the player object shall set that stream's next sequence to 1.
- [x] **MCH-POS-007**: When committing a solo change, the player object shall recheck the expected position, session fence, account epoch and release policy inside the same transaction.
- [x] **MCH-POS-008**: The player object shall make no network request inside a storage transaction.
- [x] **MCH-POS-009**: When a request to GET /v1/sync names a build that cannot read the version of the confirmed state, or names none while that state has version 5 or later, the player object shall return 409 unsupportedVersion with the required build and no state.

## Uploading history

- [x] **MCH-UP-001**: When a device sends the next contiguous chunk to POST /v1/replays, the player object shall store the chunk, its fingerprint and the new cursor in one transaction.
- [x] **MCH-UP-002**: If a chunk contains more than 128 events, then the player object shall reject it without changing the upload cursor.
- [x] **MCH-UP-003**: When a device repeats an identical chunk, the player object shall return the existing upload status or outcome.
- [x] **MCH-UP-004**: If a device reuses an upload, chunk or event identity with different content, then the player object shall return 409 keyReuse and make no change.
- [x] **MCH-UP-005**: If a chunk skips or overlaps the expected sequence, then the player object shall return 409 gap with the expected chunk and sequence.
- [x] **MCH-UP-006**: While an upload has no final chunk, the player object shall confirm none of its events.
- [x] **MCH-UP-007**: If a device starts a second upload on a stream that already has one open, then the player object shall return 409 busy with the open upload ID.
- [x] **MCH-UP-008**: When a device calls GET /v1/replays/{uploadId}, the player object shall return the next chunk index, status and any outcome.
- [x] **MCH-UP-009**: When an unfinished upload has been idle for seven days, the player object shall release its chunks and retain an expired marker.
- [x] **MCH-UP-010**: When a device resends events from an expired or rejected upload under a new upload ID, the player object shall accept their original event IDs.
- [x] **MCH-UP-011**: If a device other than the uploading installation appends to an upload, then the player object shall reject the chunk.
- [x] **MCH-UP-012**: When an upload names an older confirmed base, the player object shall compare the uploaded branch with the current head.
- [x] **MCH-UP-013**: If an upload names a base the player object cannot find, then the player object shall hold the upload and leave the confirmed state unchanged.
- [x] **MCH-UP-014**: When a device calls GET /v1/replays/{uploadId}/receipts, the player object shall page event outcomes in sequence order.
- [x] **MCH-UP-015**: When an upload names a confirmed base, the player object shall take the device's branch to be that base, then that device's later confirmed or held events that the upload does not repeat, then the uploaded events.
- [x] **MCH-UP-016**: When an upload is held, the player object shall advance that stream's next sequence past the upload's events.
- [x] **MCH-UP-017**: When an upload is held as a conflict, the player object shall return the review status with the conflict ID.
- [x] **MCH-UP-018**: When comparing a resent event with a stored one, the player object shall ignore a changed sequence number.
- [x] **MCH-UP-019**: When a device uploads later history from the base of its own unresolved conflict, the player object shall add that history to the conflict's uploaded branch.
- [x] **MCH-UP-020**: When rebuilding the branch of a device under MCH-UP-015 (base, own events, upload), the player object shall put back every decision of that device that a combination left out, at its place in that device's order.
- [x] **MCH-UP-021**: When a device repeats a decision that was sent under rules before version 5, the player object shall compare it in the form in which it was sent, with the number of levels as an integer.

## Replay and commit

- [x] **MCH-RUN-001**: When the final chunk is accepted, the player object shall record the trusted acceptance time and use it for every evaluation of that attempt until a conflict recheck.
- [x] **MCH-RUN-002**: When replaying an upload, the player object shall calculate every price, eligibility check and effect with the engine and the upload's pinned catalog.
- [x] **MCH-RUN-003**: While replaying an upload, the player object shall evaluate at most 128 manual decisions or 512 scheduled boundaries per slice.
- [x] **MCH-RUN-004**: When a replay needs more than one slice, the player object shall store a continuation, return 202 and resume through an alarm.
- [x] **MCH-RUN-005**: If a replay slice fails, then the player object shall resume from its last stored continuation without publishing partial effects.
- [x] **MCH-RUN-006**: When a valid upload commits, the player object shall publish its state, receipts, stream cursor and outbox records in one transaction.
- [x] **MCH-RUN-007**: If any event in an upload is illegal under its pinned rules, then the player object shall reject the whole upload with the first failing event's index and reason.
- [x] **MCH-RUN-008**: If the confirmed head changes before a replay commits, then the player object shall compare the branches instead of overwriting the head.
- [x] **MCH-RUN-009**: When a device repeats a committed upload after later purchases, the player object shall return the upload's original resulting position.
- [x] **MCH-RUN-010**: When a device calls GET /v1/decisions/{eventId}, the player object shall return that event's status, charged price, catalog and position, including after later purchases.
- [x] **MCH-RUN-011**: When one purchase is submitted any number of times with the same event ID and content, the player object shall charge for it once.
- [x] **MCH-RUN-012**: When a device requests an outcome for an unfinished replay, the player object shall ensure that replay work is scheduled.

## Elapsed time

- [x] **MCH-TIME-001**: When confirming a solo upload from an anchored base, the player object shall credit no more elapsed seconds than have passed on the server between the anchor and the upload's acceptance time.
- [x] **MCH-TIME-002**: When a solo upload claims fewer seconds than are available, the player object shall advance the anchor only by the claimed seconds.
- [x] **MCH-TIME-003**: When a device connects without submitting events, the player object shall leave the solo anchor unchanged.
- [x] **MCH-TIME-004**: When a claim exceeds the available time and the bounded replay has the same decisions, prices, unlocks, completed jobs and boost outcomes, the player object shall commit the bounded result and report the removed seconds.
- [x] **MCH-TIME-005**: If a claim exceeds the available time and the bounded replay changes an outcome listed in MCH-TIME-004, then the player object shall hold the whole upload as a clock conflict.
- [x] **MCH-TIME-006**: When a solo upload's claim fits within the available time, the player object shall accept its duration without review regardless of length.
- [x] **MCH-TIME-007**: When a cloud profile without a confirmed checkpoint receives its first upload, the player object shall use as the anchor the later of the date stored under ACC-APP-003 (the first-upload limit) and the start time stated in the upload.
- [x] **MCH-TIME-008**: If the first upload of a cloud profile without a confirmed checkpoint has no valid download evidence and does not ask to be limited to the registration time, then the player object shall return 409 downloadProofRequired with that time and store none of the history.
- [x] **MCH-TIME-009**: When the first upload of a cloud profile commits, the player object shall apply MCH-TIME-002 from the anchor chosen under MCH-TIME-007.
- [x] **MCH-TIME-010**: If the server clock is earlier than a time already committed, then the player object shall credit no additional time and raise an operational alert.
- [x] **MCH-TIME-011**: When confirming one solo history from several devices, the player object shall count each overlapping interval once.
- [x] **MCH-TIME-012**: If a first upload states a start time later than its acceptance time, then the player object shall use the acceptance time as the start time.
- [x] **MCH-TIME-013**: If the first chunk of a first upload states no start time, then the player object shall return 400 and store none of the history.
- [x] **MCH-TIME-014**: When a first upload without valid download evidence asks to be limited to the registration time, the player object shall use that time as the first-upload limit.
- [x] **MCH-TIME-015**: When comparing a claimed with a bounded replay under MCH-TIME-004 (removed seconds), the player object shall treat a missing or different step, automatic order or automatic start of Overclock as a changed outcome.
- [x] **MCH-TIME-016**: When comparing a claimed with a bounded replay under MCH-TIME-004 (removed seconds), the player object shall treat jobs and Challenges as MCH-MERGE-019 (what is no difference) and MCH-MERGE-021 (automatic starts) state.

## Two versions of a save

- [x] **MCH-MERGE-001**: When two solo branches share a base, generation and catalog, the player object shall test whether every decision from both remains lawful in one history ordered by validated time.
- [x] **MCH-MERGE-002**: When a combined history preserves every decision's preconditions, cost, target, granted level, unlock cause and dependent choices, the player object shall commit it without asking the player.
- [x] **MCH-MERGE-003**: When only a milestone's tick, the number of power supplies granted with it or a later end of an Overclock that the other branch's purchase made longer differs in a combined history and its source matches, the player object shall treat the branches as compatible.
- [x] **MCH-MERGE-004**: If two solo branches cannot be combined under MCH-MERGE-002 or one of its exceptions (MCH-MERGE-019 to MCH-MERGE-046), then the player object shall retain both complete histories and create a conflict.
- [x] **MCH-MERGE-005**: If branches differ in generation or catalog, or their elapsed time is disputed, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-006**: The player object shall never add two solo branches' balances together.
- [x] **MCH-MERGE-007**: When confirmed and pending decisions fall on the same validated tick in a combined history, the player object shall apply the confirmed decisions first and keep each stream's order.
- [x] **MCH-MERGE-008**: When an interval is active in one branch and away in the other, the player object shall treat it as active in the combined history.
- [x] **MCH-MERGE-009**: When only the end or strength of an Overclock, or the end of a running project, differs in a combined history because of a purchase in the other branch and its source matches, the player object shall treat the branches as compatible.
- [x] **MCH-MERGE-010**: If both branches bought the same design, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-011**: If both branches learned the same skill, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-012**: If one branch rebuilt the tree and the other learned a skill or rebuilt it too, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-013**: When the branches learned different skills, the player object shall combine them if every decision is lawful in one history, and shall otherwise create a conflict.
- [x] **MCH-MERGE-014**: If an automatic order or an automatic start of Overclock of one branch is missing, falls on another tick, buys something else or costs another amount in the combined history, or the combined history holds one that neither branch had, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-015**: When only one branch holds a decision and the other holds nothing but time, the player object shall keep the history with the decision without asking the player, also when automatic orders differ. When neither branch holds a decision and they cannot be combined, it shall keep the confirmed one.
- [x] **MCH-MERGE-016**: When both branches changed the settings for orders, the player object shall let the later change count and shall not take the difference by itself as a reason to ask the player.
- [x] **MCH-MERGE-017**: When only the tick of a step or the Insights paid on a tick differ in a combined history and the step is the same, the player object shall treat the branches as compatible.
- [x] **MCH-MERGE-018**: When stating how many purchases a version of a save holds, the player object shall count only purchases that the player made and leave out automatic orders.
- [x] **MCH-MERGE-019**: When comparing two histories under MCH-MERGE-002 (every decision kept), MCH-MERGE-004 (else a conflict) or MCH-TIME-004 (removed seconds), the player object shall not count as a difference whether or when a job ends or a Challenge starts or ends, what a job is sized, has done or paid in Cycles, lab time and Insights, or the end of a project that lab time from a job shortens, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-020**: If a job that the player started is not on offer or finds no free slot in the combined history, then the player object shall leave out that start as an exception to MCH-MERGE-002 and MCH-MERGE-004, and shall combine the branches if every other decision stays lawful without it.
- [x] **MCH-MERGE-021**: When a job that the machine started by itself is missing, starts on another tick or is of another kind in the combined history, or the combined history holds one that neither branch had, the player object shall treat the branches as compatible, because such a start costs nothing.
- [x] **MCH-MERGE-022**: If both branches chose different Breakthroughs and the combined history has fewer open choices than that, then the player object shall not combine them automatically.
- [x] **MCH-MERGE-023**: When both branches turned automatic jobs on or off, the player object shall let the later change count and shall not take the difference by itself as a reason to ask the player.
- [x] **MCH-MERGE-024**: When only the number of links granted with a stage differs in a combined history and its source matches, the player object shall treat the branches as compatible.
- [x] **MCH-MERGE-025**: When stating how many purchases a version of a save holds, the player object shall also leave out jobs that the machine started by itself.
- [x] **MCH-MERGE-026**: When a decision is left out under MCH-MERGE-020 (no place for a job), MCH-MERGE-027 (same Breakthrough) or MCH-MERGE-028 (a setting without its skill), the player object shall store it with the combination, return its receipt as leftOut with the reason, and the app shall show the combined save without a message.
- [x] **MCH-MERGE-027**: When both branches chose the same Breakthrough, the player object shall count it once at the earlier tick, leave out the later choice and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-028**: If a setting for orders or for automatic jobs is locked in the combined history because its skill is not learned there, then the player object shall leave out that setting and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-029**: When the confirmed save holds nothing but moves to other catalogs and time since the base of an upload, the player object shall confirm the uploaded history from that base under its own catalog and then move the result to the catalog of the confirmed save, as an exception to MCH-MERGE-005 (different catalogs), without asking the player.
- [x] **MCH-MERGE-030**: When the uploaded history holds nothing but time and the confirmed save has moved to another catalog since its base, the player object shall keep the confirmed save without asking the player.
- [x] **MCH-MERGE-031**: When comparing two histories, the player object shall not count as a difference which companions arrived, when, with how many lessons, whom a job trained, what level a companion has, what a purchase of the same price gave back, or the end of a project that lab time from Overclock shortens, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-032**: When both branches chose the next job, the player object shall let the later choice count, and if the kind of a chosen next job is not on offer in the combined history, it shall leave out that choice and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-033**: If a result of a pair was chosen in both branches, then the player object shall keep the earlier choice, leave out one of the other branch that is not lawful after it, without its Insights, and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-034**: When comparing two histories, the player object shall not count as a difference when an outpost climbs, how many climbs it has made or which outpost a job pushed, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-035**: If a place is already open in the combined history, or its leader leads another one there, then the player object shall leave out the later opening, without its Insights, and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-036**: If a change of a leader finds no free change, no such outpost or this leader already there in the combined history, then the player object shall leave it out and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-037**: When comparing two histories, the player object shall not count as a difference which universes began or ended, when they did, which lines they lit or which stars became full, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-038**: When both branches chose the pair for the next universe, the player object shall let the later choice count, and if a choice names a universe that has begun in the combined history, a line that is taken or a law that is closed there, then the player object shall leave it out and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-039**: If a choice of a heart finds no full star without a heart in the combined history, then the player object shall leave it out and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-040**: When comparing two histories, the player object shall not count as a difference a gift, the lessons of a second companion, an Overclock that started on the return of the player, or the Insights that universes and stars paid, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-041**: When a branch holds an order placed by hand, the player object shall place it again at its tick in the combined history, shall not count as a difference what it buys there, and shall leave it out if it is not lawful there.
- [x] **MCH-MERGE-042**: If both branches learned the same skill or a level of the same skill with levels, then the player object shall not combine them automatically, as for any purchase that both made.
- [x] **MCH-MERGE-043**: When comparing two histories, the player object shall not count as a difference which goals were finished, when they were, what they paid, which prizes they brought or what these paid, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-044**: If a start of Daily, a swap of a goal or the opening of a prize is not lawful in the combined history, then the player object shall leave it out and combine the branches if every other decision stays lawful.
- [x] **MCH-MERGE-045**: When comparing two histories, the player object shall not count as a difference which levels of a season were reached, when they were, what their rewards paid or when a season ended, as long as every other decision of the player stays lawful.
- [x] **MCH-MERGE-046**: If collecting the rewards of a season is not lawful in the combined history, then the player object shall leave it out and combine the branches if every other decision stays lawful.

## Choosing a version

- [x] **MCH-CONF-001**: When a device calls GET /v1/conflicts/{conflictId}, the player object shall return the common position, both branch summaries, device names, reason, time difference, first affected event and eligible choices.
- [x] **MCH-CONF-002**: When an evaluation of a conflict finishes, the player object shall publish an immutable comparison with a new comparison ID.
- [x] **MCH-CONF-003**: When the owner submits an eligible choice with the current comparison ID and confirmed position, the player object shall commit the result stored in that comparison without evaluating it again.
- [x] **MCH-CONF-004**: If a choice names a comparison ID that is withdrawn or not current, then the player object shall return 409 staleComparison and make no economic change, even when the confirmed position matches.
- [x] **MCH-CONF-005**: If a choice names the current comparison ID with a confirmed position that is not current, then the player object shall return 409 stalePosition and make no economic change.
- [x] **MCH-CONF-006**: While a recheck requested by the owner is running, the player object shall keep the current comparison selectable.
- [x] **MCH-CONF-007**: When a recheck finishes on an unresolved conflict, the player object shall replace the current comparison in one transaction.
- [x] **MCH-CONF-008**: When a choice commits before a running recheck, the player object shall discard the recheck's result.
- [x] **MCH-CONF-009**: The player object shall offer only choices whose stored results are lawful under their pinned rules.
- [x] **MCH-CONF-010**: When the head, uploaded branch or catalog of an unresolved conflict changes, the player object shall withdraw the current comparison and offer no choices from it.
- [x] **MCH-CONF-011**: While a conflict is unresolved, the player object shall retain both histories without a time limit.
- [x] **MCH-CONF-012**: When a branch choice commits, the player object shall keep the chosen branch's validated anchor.
- [x] **MCH-CONF-013**: When a comparison is withdrawn or a head, uploaded branch or catalog changes during a recheck, the player object shall start a new recheck in place of any running one.
- [x] **MCH-CONF-014**: When a recheck starts, the player object shall use the time it started as its trusted time.
- [x] **MCH-CONF-015**: When a recheck finds that the held history now fits the available time and needs no choice, the player object shall commit it and close the conflict.
- [x] **MCH-CONF-016**: While a conflict exists only because its claim exceeds the available time, the player object shall schedule a recheck for the moment enough time has passed.
- [x] **MCH-CONF-017**: When the branches of a conflict use different catalogs, the player object shall name the catalog of each branch in the comparison.
- [x] **MCH-CONF-018**: When the branches of a conflict use different catalogs, the player object shall move the branch with the earlier catalog to the later one at zero elapsed time, give both summaries in that form, and commit the moved state if that branch is chosen, keeping the unmoved history in the archive.

## Archives

- [x] **MCH-ARCH-001**: When a branch choice or restore commits, the player object shall archive the displaced branch, base, event chain and catalog reference for 90 days.
- [x] **MCH-ARCH-002**: When a device calls GET /v1/archives, the player object shall list each archive's device name, summary, eligibility and expiry time.
- [x] **MCH-ARCH-003**: When the owner restores an archive at the current confirmed position, the player object shall validate it again and archive the state it replaces.
- [x] **MCH-ARCH-004**: When a restored archive commits, the player object shall resume its machine from the restore time without crediting the time it was archived.
- [x] **MCH-ARCH-005**: If the owner requests an expired archive, then the player object shall return 410.
- [x] **MCH-ARCH-006**: When any solo state is chosen or restored, the player object shall keep current benefits, seasonal runs and session revocations unchanged.

## Changing rules

- [x] **MCH-MIG-001**: When a device requests a migration at the current confirmed position to the active catalog, the player object shall commit the transition required by CAT-MIG-001 (what a migration preserves) with no elapsed time.
- [x] **MCH-MIG-002**: If a migration names a position that is not current, then the player object shall return 409 stalePosition and make no change.
- [x] **MCH-MIG-003**: If a migration names a catalog that is not active, then the player object shall return 409 and make no change.
- [x] **MCH-MIG-004**: When a migration commits, the player object shall retain the previous checkpoint for comparison with later uploads from other devices.

## Signed checkpoints and damage

- [x] **MCH-PROOF-001**: When returning a confirmed checkpoint, the player object shall include a signature over its environment, profile, position, anchor, catalog digest and state digest.
- [x] **MCH-PROOF-002**: When a device submits a checkpoint to POST /v1/recovery/evidence, the player object shall accept it only if the signature, profile and state digest are valid.
- [x] **MCH-PROOF-003**: The player object shall not use a checkpoint signature to authorize a purchase, a benefit, a seasonal score or any solo state other than the exact state that was signed.
- [x] **MCH-PROOF-004**: While a player is held under OPS-DR-001 (detected damage), the player object shall return 409 recoveryHold for sync and for uploads from a device without accepted evidence.
- [x] **MCH-PROOF-005**: While a player is held under OPS-DR-001 (detected damage), the player object shall stage uploads from a device with accepted evidence without confirming them.
- [x] **MCH-PROOF-006**: When disaster recovery publishes a device's checkpoint, the player object shall accept later uploads based on that checkpoint as ordinary history in the new generation.
- [x] **MCH-PROOF-007**: When disaster recovery publishes a state that includes a staged upload, the player object shall record that upload as confirmed.
- [x] **MCH-PROOF-008**: When disaster recovery publishes a state that does not include a staged upload, the player object shall mark that upload as expired.
- [x] **MCH-PROOF-009**: While the current generation began with a disaster recovery, the player object shall return the recovered save's original position in sync.
- [x] **MCH-PROOF-010**: When a device submits a valid signed checkpoint that the player object no longer holds, the player object shall accept that checkpoint as a known base for comparison.

## Continuing from a signed save

- [x] **MCH-SEED-001**: When a profile with no confirmed solo progress submits a valid signed checkpoint from an unlinked, undeleted guest profile, the player object shall publish that exact state, catalog and time anchor as the new profile's first checkpoint.
- [x] **MCH-SEED-002**: If a profile that already has confirmed solo progress submits a signed checkpoint for import, then the player object shall return 409 conflict and make no change.
- [x] **MCH-SEED-003**: When a signed checkpoint is imported into a new profile, the player object shall grant no access to the original profile and leave its records unchanged.
- [x] **MCH-SEED-004**: If a signed checkpoint submitted for import belongs to an undeleted profile linked to Apple, then the player object shall return 409 accountExists and import nothing.
- [x] **MCH-SEED-005**: If a signed checkpoint submitted for import belongs to a deleted profile, then the player object shall return 403 and import nothing.
- [x] **MCH-SEED-006**: If a signed checkpoint submitted for import has an invalid signature, environment or state digest, then the player object shall return 422 and import nothing.
- [x] **MCH-SEED-007**: When a profile that began from an imported checkpoint uploads later history, the player object shall apply MCH-TIME-001 (the elapsed-time limit) from the imported anchor without requiring app download evidence.
- [x] **MCH-SEED-008**: When a signed checkpoint is imported, the player object shall give the new profile's first checkpoint generation 1 and revision 1.
