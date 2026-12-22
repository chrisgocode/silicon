# SILICON · Phase 2 review

**Status: approved on 22 December 2026.** Phase 1 is also approved. Continue with the [Phase 3 review](phase-3-review.md). Phase 2 covers the detailed design of all eight modules and the server API. No tests, benchmarks or game code have been written for this architecture.

## What Phase 2 decides

| Module | Main decision |
|---|---|
| [Machine](intent/machine/machine-design.md) | One Durable Object per player confirms solo progress. Long offline histories upload in resumable pieces and commit all at once. |
| [Client](intent/client/client-design.md) | Every tap is saved on the device before the app reports it saved. The whole solo loop works without a connection, including on first launch. |
| [Economy](intent/economy/economy-design.md) | Whole-number arithmetic with carried remainders. Time advances from one event to the next. |
| [Engine choice](intent/economy/decisions/portable-engine.md) | TypeScript for the Worker and Swift for the app. A shared Rust engine is the first candidate, subject to a benchmark. Shared Swift and separate implementations remain alternatives. |
| [Content](intent/content/content-design.md) | Published prices and rules never change in place. A save switches versions only at a confirmed boundary. |
| [Access](intent/access/access-design.md) | Guests play first and may link Apple later. The [OpenAPI contract](intent/access/openapi.yaml) defines every request and response. |
| [Seasons](intent/seasons/seasons-design.md) | Ranked play uses a separate machine timed by the server. Solo progress and purchases never affect it. |
| [Commerce](intent/commerce/commerce-design.md) | Disabled for the first proof. The first proposed product is a restorable cosmetic. |
| [Operations](intent/operations/operations-design.md) | Storage tables, delivery retries, staff approval, recovery, privacy windows and performance targets. |

## The eight review gaps

| Gap | Resolution | Owner |
|---|---|---|
| An old confirmation could select a clock result the player never saw | Each comparison has its own ID. A choice commits exactly the displayed result or changes nothing. | [Machine](intent/machine/machine-design.md#divergence-and-archives) |
| A lost deletion receipt could not be recovered after sign-out | The phone creates the status secret. Only an identical retry can recover the receipt. | [Access](intent/access/access-design.md#identity-lifecycle) |
| Correcting a backward clock could pay the same time twice | The phone keeps a mark of the time it has already settled. A backward clock cannot lower it. | [Client](intent/client/client-design.md#lifecycle) |
| An unlock time could depend on when the app checked | The engine calculates the first qualifying second and records that. | [Economy](intent/economy/economy-design.md#settlement-and-arithmetic) |
| A balance update could change the away cap during an absence | The cap is fixed when the absence starts. A new cap applies to the next one. | [Economy](intent/economy/economy-design.md#settlement-and-arithmetic) |
| Deleting an account during season closing left its rank undefined | The ranking is removed. Others move up until results are final. After that the rank stays empty. | [Seasons](intent/seasons/seasons-design.md#deleted-players) |
| A late refund could revoke a newer purchase | A refund affects only its own purchase lineage. Ownership remains while another valid purchase exists. | [Commerce](intent/commerce/commerce-design.md#grant-lifecycle) |
| A backup alone could be mistaken for the latest save | Confirmed checkpoints are signed. A device with a newer one restores it automatically. Otherwise the player chooses whether to accept the best backup. | [Operations](intent/operations/operations-design.md#disaster-recovery) |

## Decisions from your review

1. **Damaged cloud save.** The player decides, with no staff approval. The app offers the best verified save, shows its date and says later progress may be missing. The offer appears only when the server detects damage, so it cannot be used as an undo. Paid items are kept separately and survive.
2. **Deleted players.** Their ranking and score are removed. Until results are final, everyone below moves up and badges follow the new ranks. After that, the rank stays empty and nobody else's result changes.
3. **Clock changes.** The forward-clock rule stays. The review also found and closed an exploit. A phone that had never synced could claim 30 days without proof. The first upload is now limited by the date Apple records for the first download.
4. **One operator.** SILICON is run by one person. The operator can confirm their own proposal in a separate step with a typed target ID, written reason and audit record. A second approval can be required later.

[What a clock change can gain](intent/machine/machine-design.md#what-a-clock-change-can-gain) lists each attempt and its result.

### What the research showed

| Topic | Common practice |
|---|---|
| Save choice | Google says the user [usually decides](https://developer.android.com/games/pgs/savedgames) between conflicting saves. No source was found for an idle game that requires staff approval in this case. |
| Deleted rankings | Apple says deletion should remove [data associated with the account](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion). PlayFab [removes the player from all leaderboards](https://learn.microsoft.com/en-us/rest/api/playfab/admin/account-management/delete-master-player-account?view=playfab-rest). |
| Clock changes | Common advice is to use [server time, detect clock jumps and cap offline income](https://bugnet.io/blog/how-to-fix-idle-game-offline-progress-wrong). No published standard was found for the exact forward-clock rule used here. |

These can wait until launch planning: season length and badge art, store products, hosting region and cost ceiling.

## How the fixes affect other modules

| Module | Adjustment |
|---|---|
| Client | Sends the displayed comparison ID, keeps signed checkpoints, saves the deletion secret before sending, shows the recovery choice and supplies Apple's download evidence |
| Machine | Uses the fixed away cap, signs checkpoints and accepts milestone times recalculated by a safe merge |
| Content | Carries an open absence through a rules update without restarting it |
| Access | Withdraws seasonal entries when deletion is accepted and verifies Apple's download date |
| Operations | Stores comparison, lineage, entrant, deletion lookup and recovery records |
| Engine choice | Compares milestone times and away caps in its planned benchmark |
| High-level design and authority decision | Checked. No change needed |

The search covered the README and all design documents, excluding the vendored LID workflow. The older local prototype was not changed and does not follow this design.

## Verification

- The OpenAPI 3.1.1 document has 43 operations. It and its 12 examples pass schema validation.
- Every local link and heading reference resolves.
- A disposable calculation checked 20,000 random histories. Calculated milestone times matched a second-by-second calculation, including when intervals were split.
- Another 20,000 histories with backward clocks never settled more time than had really passed.
- An independent reader found the original eight gaps. The author of the fixes rechecked them. No new independent reader has reviewed the fixes.

These checks cover the written rules. Cloudflare behavior, performance, iOS boot detection and verification of Apple's signed data inside a Worker remain untested until the approved test phase.
