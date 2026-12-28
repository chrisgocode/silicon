# SILICON · Navigation and player profile · Phase 3

**Phase 3 approved on 28 December 2026.** Counts below describe the approved Phase 3 snapshot. The [Client requirements](intent/client/client-specs.md) translated the [approved design](navigation-phase-2-review.md) into 228 new requirements and 73 revisions under existing IDs. Eight requirements for the strip and separate picture viewer are retired. All new and revised lines are open pending implementation and verification.

## What to review first

- **A double tap on a design.** After buying Rack power, the same spot shows a check. Memory pool stays where it was. The balance stays visible. See [Build and purchase safety](intent/client/client-specs.md#build-and-purchase-safety), particularly `CLI-BUY-010` through `016`.
- **An interruption while editing.** Switching tabs cannot silently submit an order, spend a rebuild or lose an edit. Reviewing two saves and choosing Decide later returns to a still-valid draft. See [Editors and automatic orders](intent/client/client-specs.md#editors-and-automatic-orders).
- **One portrait, two views.** Profile shows personal statistics. The [private card](intent/client/client-specs.md#private-player-profile) excludes those statistics, including in VoiceOver. Stage starts hidden. Previewing it grants no sharing permission. Appearance stays on this device.
- **Choosing a save.** Each action identifies the version role and device, even if two phones have the same name. A failed archive page cannot produce an empty result. See [comparison and archive availability](intent/client/client-specs.md#save-comparison-and-archive-availability).

## The six Phase 2 decisions

| Scenario | Where to check the outcome |
| --- | --- |
| A delayed edit returns after erasure | [Local ownership](intent/client/client-specs.md#local-profile-ownership) · CLI-OWN-012, 022–029. Compare both commit orders, including restart during removal. |
| Different edits are later verified as belonging to one player | [Local ownership](intent/client/client-specs.md#local-profile-ownership) · CLI-OWN-013–023, 030–031. Check postponement, relaunch and another verified match without merging machines. |
| Order edits are awaiting review when the app backgrounds | [Editor lifecycle](intent/client/client-specs.md#editors-and-automatic-orders) · CLI-EDIT-013–023, CLI-UI-099, 109. Check the last committed settings used during the absence. |
| A new purchase races a cloud restore | [Restore](intent/client/client-specs.md#restoring-a-cloud-archive) · CLI-REV-012, CLI-ARCH-001–012. Distinguish a purchase before final confirmation from a decision after submission. |
| Deletion finishes after switching players | [Receipts](intent/client/client-specs.md#deletion-receipts) · CLI-ACCT-004–006, 014, 022, CLI-DEL-001–012. Check which player receives the result and whether another account can overwrite the receipt. |
| Skills opens under an earlier catalog | [Skills](intent/client/client-specs.md#skill-selection-and-availability) · CLI-TREE-001–006, 018, CLI-UI-081–085. Distinguish unsupported rules, no award yet and an earned balance spent down to zero. |

## Coverage of the design

All ranges below use the Client prefix. The counts cover new lines only. [Existing screen requirements](intent/client/client-specs.md#main-screen) retain their identifiers for the same responsibilities.

| Design area | New | Requirements |
| --- | ---: | --- |
| [Four destinations and return paths](intent/client/client-specs.md#navigation-and-task-state) | 29 | NAV-001–029 |
| [Layout and accessibility](intent/client/client-specs.md#layout-and-accessibility) | 14 | LAY-001–014 |
| [Build](intent/client/client-specs.md#build-and-purchase-safety) | 21 | BUY-001–021 |
| [Lab](intent/client/client-specs.md#lab-and-research-plans) | 12 | LAB-001–012 |
| [Skills](intent/client/client-specs.md#skill-selection-and-availability) | 18 | TREE-001–018 |
| [Editors](intent/client/client-specs.md#editors-and-automatic-orders) | 23 | EDIT-001–023 |
| [Pixel art and measurement](intent/client/client-specs.md#pixel-art-and-measurement) | 7 | PIC-055–061 |
| [Profile and card](intent/client/client-specs.md#private-player-profile) | 17 | PROF-001–017 |
| [Local ownership](intent/client/client-specs.md#local-profile-ownership) | 31 | OWN-001–031 |
| [Settings and guarded actions](intent/client/client-specs.md#settings-and-guarded-actions) | 15 | SET-001–015 |
| [Comparison and archive availability](intent/client/client-specs.md#save-comparison-and-archive-availability) | 16 | REV-018–033 |
| [Cloud restore](intent/client/client-specs.md#restoring-a-cloud-archive) | 12 | ARCH-001–012 |
| [Deletion and quarantine](intent/client/client-specs.md#deletion-receipts) | 13 | DEL-001–012 and ACCT-022 |

The 73 revised requirements cover screen behavior (38), picture and measurement (16), save review (7), accounts (7), sync (3), return reporting (1) and machine messages (1). The three earlier open device checks remain open under CLI-UI-008, CLI-PIC-042 and CLI-PIC-043.

## Consistency check

- **Coverage.** Traced the Client design through the areas above, including failed writes, unavailable archives, old catalogs, hidden scenes and each of the six approved decisions. The scope stays within Client. Identity proofs, simulation, catalog distribution and archive authority still belong to their existing owners.
- **Contradictions.** Removed the strip and picture-only viewer requirements. The stage and terminal are separate controls. Routine sync text belongs in Settings, with actionable exceptions in play. The ordinary session refresh rule excludes deletion receipt lookups.
- **Scope.** Checked same-machine adoption against switching owners, live updates against stale callbacks, local recovery against remote restoration, full versus partially occupied labs, and game state against cosmetic preferences.
- **Standalone reading.** Each changed line identifies its trigger or scope and an observable outcome. Checked for duplicate IDs, references to missing requirements and reuse of retired numbers. The existing implementation check below still reports expected downstream gaps.

## Verification boundary

The repository checker, `node scripts/trace.mjs`, exits unsuccessfully at this stage. Exactly the 228 additions lack test or evidence links. Existing links on revised IDs describe earlier behavior and need review. No app tests ran. No Swift, server, test or migration files changed.

The other 21 reported references point to retired numbers 027 through 033 and 041 in the CLI-PIC group. These eight IDs remain reserved. The following are the annotation locations at the Phase 3 boundary.

| Later phase | Files and lines |
| --- | --- |
| Phase 5 · Test changes | [PictureTests.swift](../ios/Tests/SiliconGameTests/PictureTests.swift) at 618 and 625, [MainScreenUITests.swift](../ios/UITests/MainScreenUITests.swift) at 245, 261 and 268 |
| Phase 6 · Implementation | [PictureMotion.swift](../ios/Sources/SiliconGame/PictureMotion.swift) at 127 and 130, [GameScreen.swift](../ios/Sources/SiliconGame/Screens/GameScreen.swift) at 108, [PictureView.swift](../ios/Sources/SiliconGame/Screens/PictureView.swift) at 107, 286 and 318 |

**Next review.** The [Phase 4 audit](navigation-phase-4-review.md) records the decisions across screens, accounts and saves, along with the updated requirements and coverage counts.
