# SILICON · Navigation and player profile · Phase 4

**Phase 4 approved on 28 December 2026.** The audit covers the [four-tab design](navigation-phase-1-review.md), [six Phase 2 resolutions](navigation-phase-2-review.md) and [approved requirements](navigation-phase-3-review.md). The decisions below are reflected in the [Client design](intent/client/client-design.md) and [Client requirements](intent/client/client-specs.md). The API, game rules and account model stay unchanged.

## Four decisions delegated during review

| What happens during play | Decision and reason |
| --- | --- |
| A boost expires while your finger is down on Buy. | If the actual gain changes, show the revised offer and spend nothing until a fresh tap. Compare the full gain even if the rounded labels match. A balance tick alone leaves an otherwise identical offer valid. The same principle protects project starts, skill choices and rebuilds. [Build](intent/client/client-specs.md#build-and-purchase-safety) · CLI-BUY-010, 011, 022, CLI-LAB-007, CLI-TREE-019–020 |
| The app backgrounds with a discard prompt or save comparison over changed orders. | Run the absence with committed settings. Keep editing leaves review pending. Apply saves the entire reviewed configuration once against the current base. An eligible edit with no pending review still commits before the background sync snapshot. This keeps a late tap from changing an absence retroactively. [Orders](intent/client/client-specs.md#editors-and-automatic-orders) · CLI-EDIT-015–027, CLI-UI-099, CLI-SYNC-025 |
| Automation builds a design before you see it. | Keep **New** on the entry in Built. The return report follows the design there. Clear the marker after the player has seen the entry and leaves Designs or the app. This preserves the discovery without sending the player to an empty list. [Designs](intent/client/client-specs.md#build-and-purchase-safety) · CLI-BUY-023–025, CLI-UI-057 |
| Delete account was submitted and the reply never arrived. | Pause that player's normal uploads, guest registration and imports from the moment the request is saved. Keep solo play, receipt recovery and other accounts available. Hold earlier upload receipts for their owner. Reconcile them before retrying if deletion is definitively refused. Acceptance keeps the affected machines quarantined. An inconclusive or expired lookup can leave this pause in place indefinitely. This prevents guest recovery from silently recreating a deleted account. [Receipts](intent/client/client-specs.md#deletion-receipts) · CLI-ACCT-023–024, CLI-DEL-006–018 |

## Other cases worth trying

- **Switch from Build to Lab and back.** Preserve the selection and scroll position. A direct link takes priority. A missing target leaves the player at the caller. When a list changes, select the nearest surviving row, preferring the following one on a tie. On dialog dismissal, a missing trigger instead returns focus to its heading. Switching player or local machine clears the old session. A newer version of the same machine keeps surviving selections and invalidates stale offers. [Navigation](intent/client/client-specs.md#navigation-and-task-state) · CLI-NAV-007–021, 030–031, CLI-LAY-013–017
- **Return after several stages.** Continue collapses the summary while the report stays available and urgent warnings stay visible. Count a stage and its first step once. A local zoom waits until half the picture is visible. Hiding a running zoom settles only that transition. Reduce Motion settles all of them. The image accepts scrolling and opens nothing. [Machine](intent/client/client-specs.md#the-living-machine) · CLI-UI-013, 077, CLI-PIC-023–025, 058–059, 062
- **Lose a Lab slot with two levels running.** Keep both visible, show zero free slots and recheck Start when occupancy drops below capacity. A timer reaching zero alone cannot finish a job. An older save explains Skills without starting a migration. [Lab](intent/client/client-specs.md#lab-and-research-plans) · CLI-LAB-004–009, CLI-TREE-002–006
- **Two local player cards match after sign-in.** Verify membership before showing candidates. A change to stage visibility alone counts as an edit. Keep the mapped card while the player decides. A stale edit or reset cannot recreate an erased profile. The card remains private on this device. [Ownership](intent/client/client-specs.md#local-profile-ownership) · CLI-OWN-012–035
- **Two devices share a name.** Label each save by role and device. Use the current server choice list even during a time recheck. A withdrawn comparison offers no choices. Omit an unavailable sync time. Preserve local decisions unless an exact receipt or recoverable server copy proves coverage. Matching totals or device names prove nothing. [Comparison](intent/client/client-specs.md#save-comparison-and-archive-availability) · CLI-REV-004, 006, 014, 020–026
- **Keep playing during a restore.** A failed page cannot establish an empty archive. Local recovery remains available offline when eligible. For cloud restores, confirm pending play before showing the loss summary and recheck the archive and position at submission. Keep later decisions separate. On success, save them as a recoverable history in the same transaction that installs the replacement, without replaying them on it. On refusal, reconcile them from the original base. [Restore](intent/client/client-specs.md#restoring-a-cloud-archive) · CLI-REV-027–036, CLI-ARCH-001–014

## Ownership and dependencies

Rechecked the affected areas from [Phase 2](navigation-phase-2-review.md). Only Client needed changes in this phase.

| Owner | Finding |
| --- | --- |
| [High-level design](high-level-design.md#player-profile-and-private-settings) | The four destinations, portrait entry, offline play and device-only profile still fit the approved scope. |
| [Access](intent/access/access-design.md#identity-lifecycle) | Ordinary credential refresh is serialized per current credential. Deletion recovery uses only the original operation and its permitted proof. |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | The [comparison schema](intent/access/openapi.yaml#L5625) and [Worker response](../worker/src/replay.ts#L445) distinguish a recheck from withdrawal. [Choice validation](../worker/src/replay.ts#L448) binds the displayed choice to its comparison. The existing [local recovery path](../ios/Sources/SiliconGame/Store.swift#L526) preserves the machine identity. |
| [Economy](intent/economy/economy-design.md#skills-rules) | Quotes, capacity, skill eligibility, step awards and automation stay with the simulation. Client checks that the displayed offer still applies. |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Catalog order and stable IDs support both layouts. Rules availability governs the older-save explanation. |
| [Operations](intent/operations/operations-design.md#disaster-recovery) | A recovery hold takes precedence over ordinary conflict and restore actions. Recovery choices remain reachable. |
| [Seasons](intent/seasons/seasons-design.md#competitive-actions) | No private card data enters enrollment or standings. |
| [Commerce](intent/commerce/commerce-design.md#grant-lifecycle) | Local appearance and archive replacement convey no purchase rights. |

The [Client dependency list](intent/client/client-design.md#relies-on) now covers 103 distinct external requirement IDs, up from 86. The 17 added links cover ACC-SESS-005, CAT-DIST-001, ECO-GOAL-001, ECO-REB-002, 008–010, ECO-STEP-001–004, 008, MCH-ARCH-006 and MCH-CONF-006–009. All 19 named test references resolve. Those tests cover earlier behavior. Phase 5 must exercise the new interactions against the owning contracts.

## Audit and verification

Three independent readers received only the changed requirement text, split into groups of 73, 107 and 121. They considered competing readings of all 301 Phase 3 additions and revisions. Follow-up readers checked the first 94 audit edits and a final set of 11 lines. The last pass settled background upload ordering, the restore transaction boundary and receipt handling before retries.

Relative to Phase 3, this audit adds 40 requirements and revises 61. It reopens CLI-REV-004 and CLI-REV-006 for verification. The following rows identify every addition in this phase.

| Area | New requirements |
| --- | --- |
| Navigation and presentation | CLI-NAV-030–031, CLI-LAY-015–017, CLI-PIC-062 |
| Purchases, Skills and editors | CLI-BUY-022–025, CLI-TREE-019–021, CLI-EDIT-024–028 |
| Profile and settings | CLI-PROF-018, CLI-OWN-032–035, CLI-SET-016–017 |
| Sync, comparison and recovery | CLI-SYNC-032–033, CLI-REV-034–036, CLI-ARCH-013–014 |
| Account deletion | CLI-ACCT-023–024, CLI-DEL-013–018 |

Across the redesign, 268 requirements are new, 75 existing requirements changed and eight retired IDs remain reserved. At the Phase 4 boundary the [trace checker](../scripts/trace.mjs) failed. Exactly the 268 additions lacked test or evidence links. All 21 stale references at 11 locations pointed to the eight retired picture requirements. The [Phase 3 inventory](navigation-phase-3-review.md#verification-boundary) identifies the five test locations for Phase 5 and six implementation locations for Phase 6. Revisit older tests attached to changed IDs even when their references resolve.

No app, server, migration or test changes were made. No native tests ran. Layout, accessibility, performance and behavior under interruption remain unverified on hardware.

**Next review.** [Phase 5](navigation-phase-5-review.md) records the tests, observed failures and checks requiring Apple devices.
