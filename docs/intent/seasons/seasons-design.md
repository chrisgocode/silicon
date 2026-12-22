---
parent: high-level-design
prefix: SEA
---

# Competitive runs and settlement

## Context and design philosophy

A ranked season compares decisions under one published rule set. Each player starts with an isolated foundation machine. No global wallet, purchase, ad, solo clock or restored save enters it. The first season measures total Operations earned. Only a linked account can enter. Unavailable service leaves solo play intact.

## Enrollment and timing

Publish the season ID, immutable catalog digest, opensAt, closesAt, eligibility, reward policy and score order before opening. Validate opensAt < closesAt and freeze definitions at opening. The state sequence is scheduled, open, closing, provisional, final. Exceptional cancellation is audited, visible and issues no competitive grant. No edits after opening. A separate replacement season has a new identity.

Enter during [opensAt, closesAt). A conditional D1 insert reserves exactly one enrollment per player and season while open. Persist a server admission timestamp. Initialize the matching object run idempotently at that timestamp, then mark enrollment ready. A stalled reservation remains in the settlement census. Repair at the original timestamp even if closure has begun. The player earns only from enrollment onward. Score and clock live in a separate object record, never in a solo checkpoint. GET returns a projection, current revision and server time. All time through cutoff earns at the published continuous rate without an away cap.

## Competitive actions

Take trusted time at serialized object admission. Accept one command at a time with expected run revision and an idempotency key. Persist the ordered intent and admission instant before yielding. Reject at or beyond cutoff with seasonClosed, even if the phone sent it earlier. A duplicate of an admitted request can recover its outcome later. Settle elapsed whole seconds from enrollment, retaining the fractional remainder, then apply the manual input. Use the same engine ordering for ties. Publish run revision, decision and score outbox together. On disconnect queue no competitive input. A stale revision requires a fresh read and deliberate resubmission. Expose pending status during catch-up.

## Finalization

Close admissions at cutoff and freeze the D1 enrollment census with a conditional state transition. A coordinator pages by stable player key, resolves pending reservations and asks each object to finish all durable admissions before settling to closesAt. Persist one terminal revision and score per enrollment. A completed run cannot accept a later mutation. Never finalize from the live queue alone. Track all included, excluded and withdrawn entries. A missing or disagreeing terminal record leaves standings provisional and triggers repair.

For live standings apply only increasing revisions per entry. Use decimal length descending then ASCII digits descending for score, then earliest enrollment and stable entrant ID ascending. Unique ordinal ranks start at one. Publish pseudonyms and a snapshot timestamp. Freeze a result generation only after counts, identities and terminal versions reconcile. Readers page one generation by rank. Older queued projections cannot replace it. Finalized ranks never change on retry.

For the first proposed reward schedule, issue a non-economic participant badge to every eligible finisher and an additional top-ten badge to ranks 1–10. Create a unique grant by season, player and badge in the delivery ledger. A repair scan derives missing rows from frozen results. The player object applies each grant once to the account overlay. The run endpoint returns rank and pending or delivered awards. No client claim is required.

## Deleted players

Deleting an account removes the player from every season. Apple requires deletion to remove [data associated with the account](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion) unless the law requires keeping it. Keep no anonymous score.

| Deletion accepted | Standings | Badges |
|---|---|---|
| Season open, closing or provisional | Withdraw the entry at once. Everyone below moves up. | Ranks are decided without it, so eleventh place becomes tenth and earns the top-ten badge. |
| Results final | Remove the row and its score. Leave that rank empty. | No other player's rank or badge changes. |

The D1 batch that accepts the deletion also withdraws the player's enrollments. Freezing results uses the same database and checks the census version, so either the withdrawal or the final results commit first. Until results freeze, keep only a random entrant ID marked withdrawn so finalization can account for the complete census. Then delete it. Never wait for a season to finish before erasing an account. Rebuild cached pages and snapshots that contain the entry.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Scoring | Separate server-timed machine | Compare solo saves | Offline uncertainty cannot improve a rank. |
| Finality | Per-entrant terminal evidence | Last cached leaderboard | Delayed updates cannot decide a prize. |
| Deleted players | Remove the score. Move others up until results are final, then leave the rank empty | Keep an anonymous score, or recalculate finished seasons | Players expect deletion to remove their ranking. Finished results and awarded badges stay stable for everyone else. |

## Open Questions & Future Decisions

Confirm event length, eligibility regions and badge art before announcing a live event. Scale beyond one standings database requires a measured partition design.

## Relies on

- [Machine · Replay protocol](../machine/machine-design.md#replay-protocol) (MCH-RUN-006) — Uses atomic publication and outbox patterns for separate runs. Unpinned.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-APPLE-006, ACC-DEL-012) — Receives accepted deletions and their fence. Unpinned.
- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-001, CAT-ACT-003) — Pins a compatible immutable release. Unpinned.
- [Economy · Settlement and arithmetic](../economy/economy-design.md#settlement-and-arithmetic) (ECO-TIME-002, ECO-AWAY-007) — Uses the same timer and purchase ordering. Unpinned.

## References

[High-level design](../../high-level-design.md) · The server verifies seasonal play independently.
