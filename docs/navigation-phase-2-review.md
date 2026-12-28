# SILICON · Navigation and player profile · Phase 2

**Phase 2 approved on 28 December 2026 with all six resolutions.** [Phase 1](navigation-phase-1-review.md) approved Machine, Build, Lab, Skills, the 8-bit art, the portrait, private settings and the priorities in the [screen review](navigation-screen-review.md). Profile edits stay on this device per player across launches. Cross-device profile sync comes with multiplayer.

The [Client design](intent/client/client-design.md#the-machine-on-screen) owns this change. The [interactive study](ideas/pixel-navigation.html) is a visual reference with temporary sample data. The native design uses engine quotes and real saved state. No requirements, tests, app code, migrations, server routes or production data changed in this phase.

## Review by playing through a visit

1. **Return after a night away.** Machine shows a compact summary, any urgent exception and Continue. Open the full report or jump straight to a newly opened design. A stage reached while elsewhere waits for the picture to become visible. The room is scenery. The stage opens details and the terminal opens the log.
2. **Buy a design.** Read the effect, then tap its price. The purchased item holds its place with a check. A second tap cannot buy its neighbor. Inspect a missing requirement in Next to reach that part. Return to Power with the same quantity. An active boost affects the displayed gain.
3. **Check two labs.** Machine tracks the next completion. [Lab](intent/client/client-design.md#research-and-plans) distinguishes simultaneous levels, including two of the same project. An open detail reacts to a slot becoming free. Edit the plan separately.
4. **Learn or rearrange a skill.** The [board and list](intent/client/client-design.md#the-skill-tree) show the same prerequisites, choices and engine prices. Inspect freely. Learn separately. A fork names both outcomes. A rebuild previews lost skills, refunds and automatic orders. A tab tap alone cannot commit the draft.
5. **Change the player portrait.** The [owner's view](intent/client/client-design.md#player-profile-and-private-settings) shows the current machine. Player card preview includes only the display name, portrait, optional title and an optional stage, initially hidden. Saving the appearance survives relaunch and a machine rollback. A new phone starts with its own defaults. No display name serves as a login.
6. **Handle a save problem.** Routine status stays in Settings. A conflict has a direct review action. [Saves & account](intent/client/client-design.md#save-review-and-recovery) separates local results from unavailable or failed cloud checks. Save choices name the version. Local erase and account deletion require separate, explicit confirmations.

## Independent review

The six decisions below are incorporated in the Client design. Each scenario gives a concrete check for later native testing.

| Situation | Designed outcome |
| --- | --- |
| [An edit finishes after erasure](intent/client/client-design.md#local-profile-ownership) | The database checks the owner, machine binding and revision within the write. Erasure either removes the earlier edit or causes the later write to fail. A delayed Save cannot recreate a profile. |
| [Two edited profiles belong to one verified player](intent/client/client-design.md#local-profile-ownership) | Keep an edited appearance over an untouched default. When edits differ, keep both until the player chooses privately, even across relaunch. Machine histories stay separate. |
| [Orders change while the editor is open](intent/client/client-design.md#orders-before-time-away) | If the player backgrounds the app before reviewing the change, the committed settings govern the absence. A failed write has the same fallback. The return report explains what ran. |
| [A restore starts with pending decisions](intent/client/client-design.md#restoring-a-cloud-archive) | Confirm pending play, refresh the target and show what would be replaced. A failed sync or conflict pauses restore. A new purchase before confirmation invalidates the offer. Solo play remains available. |
| [A deletion receipt arrives after an account switch](intent/client/client-design.md#deletion-receipts) | Record the result under the initiating player and request key. Resume cleanup after a crash. The active player's account, drafts and notices stay unchanged. |
| [Skills opens with older rules](intent/client/client-design.md#the-skill-tree) | Explain the need for compatible rules and keep offline play available. No fictional goal or reward appears. The same tab updates when compatible rules are adopted. |

**Independent recheck.** The reviewer found no remaining ambiguity in these six scenarios. The hardest case combined a pending profile write, deletion accepted after switching players and a crash during cleanup. The original owner's receipt survives independently of their profile. The retired owner cannot be recreated by the write. Please check that ordering against the [privacy and offline commitments](high-level-design.md#player-profile-and-private-settings). The review checked design logic only.

## Who depends on the change

The search covered the design tree, existing requirements and their references in app, engine, server, tests, scripts and project documentation. The only other leaf citing the Client design directly is Machine, for its unchanged lifecycle clock. These are the boundaries checked.

| Design | Result |
| --- | --- |
| [Root](high-level-design.md#player-profile-and-private-settings) | Updated to make device-only persistence explicit and describe a block per lab. The client owns presentation. No new trusted player data. |
| [Access](intent/access/access-design.md#identity-lifecycle) | Checked. Verified sign-in, linking and deletion still own identity. The display name never enters [OpenAPI](intent/access/openapi.yaml). |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Checked. Confirmed positions, branch roles, comparison IDs and archive eligibility already exist. The elapsed-time dependency on CLI-TIME-005 and CLI-TIME-006 is unchanged. |
| [Economy](intent/economy/economy-design.md#skills-rules) | Checked. Supplies legal prices, benefits, capacity, order settings and skill choices. No new action or simulation formula. |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checked. Stable catalog IDs and ordered places already support both layouts. Bundled cosmetic choices need no catalog release. |
| [Operations](intent/operations/operations-design.md#disaster-recovery) | Checked. Recovery hold and owner choices retain their meaning. Appearance is outside server recovery. |
| [Seasons](intent/seasons/seasons-design.md#competitive-actions) | Checked. No player card field goes to competitive ranks or enrollment. |
| [Commerce](intent/commerce/commerce-design.md#grant-lifecycle) | Checked. Appearance confers no entitlement and restoration cannot restore revoked benefits. |

## Coverage to revisit after design approval

[Existing Client requirements](intent/client/client-specs.md) and tests at the Phase 2 boundary described the shipped screens. The identifiers below locate the expectations affected by this design. The Phase 3 review records revisions and retirements.

| Area | Existing references | Coverage to revisit |
| --- | --- | --- |
| Machine and Build | CLI-UI-001–008, 015–051, 052–080, 111–113 | [MainScreenUITests](../ios/UITests/MainScreenUITests.swift), [MachinesTests](../ios/Tests/SiliconGameTests/MachinesTests.swift) and [DesignsTests](../ios/Tests/SiliconGameTests/DesignsTests.swift) include single-page reachability, announcements and batch assumptions. Cover tab restoration, old catalogs, duplicate taps, short windows and rotation. |
| Machine visibility and log | CLI-PIC-019–034, 040–048, 049–054 and CLI-MSG-001–006 | [PictureTests](../ios/Tests/SiliconGameTests/PictureTests.swift) and UI tests reference the strip, full-screen viewer and card position. Keep drawing, accessibility and zoom guarantees. Replace obsolete routes and check the interruption message and percentile label. |
| Lab and Skills | CLI-UI-022–027, 081–110 | [SkillsTests](../ios/Tests/SiliconGameTests/SkillsTests.swift) covers running levels, stale prices and orders. Cover older rules, open details, board/list parity and lost capacity. Exercise CLI-UI-099 and CLI-UI-109 together when Done races background entry, a draft needs review or its write fails. |
| Private appearance and ownership | CLI-SAVE-006, CLI-ACCT-001–021, CLI-UI-111 | [AccountTests](../ios/Tests/SiliconGameTests/AccountTests.swift) covers separation of game histories. Cover stale writes in both commit orders, private selection after verified identity matches, relaunch, preview privacy and removal of the last local machine. |
| Save handling | CLI-SAVE-005, CLI-REV-001–017, CLI-REC-003–005 and CLI-ACCT-003–006, 014 | [ReviewTests](../ios/Tests/SiliconGameTests/ReviewTests.swift) covers pending decisions and comparison IDs. Exercise partial archive loads, a changed head or later decision after preparation, named choices and delayed receipts across switches and crashes. |

The [current deletion flow](../ios/Sources/SiliconGame/Courier.swift#L544) uses one Keychain entry. The [current restore flow](../ios/Sources/SiliconGame/Courier.swift#L432) syncs after the [confirmation prompt](../ios/Sources/SiliconGame/Game.swift#L358). The [current automation editor](../ios/Sources/SiliconGame/SkillTree.swift#L357) compares draft settings with the latest screen. These are implementation points for later phases. The current tests of normal delivery, restore and backgrounding do not establish the new guarantees.

**Verification boundary.** The existing trace checker verifies references. It cannot establish that a new screen works. Native layout, assistive technology, interruption behavior and performance on physical hardware remain later checks. The existing [physical measurement](living-machine-phase-6-review.md) remains open.

**Next review.** The [Phase 3 review](navigation-phase-3-review.md) maps the approved behaviors to Client requirements.
