# SILICON · Navigation and player profile · Phase 5

**Phase 5 approved.** The tests exercise the [approved navigation and profile decisions](navigation-phase-4-review.md) against the existing game. No production Swift, engine, server, API, schema or deployed build changed. The tests use temporary saves and simulated accounts.

## What failed and why it matters

- **Double submission.** Done and background entry together recorded two order changes. A second device's changed settings can also be overwritten by an old draft when this app backgrounds. Ordinary production ticks and an unrelated revision still allow the draft to commit.
- **Restoring a save.** The app offered confirmation before uploading the last purchase. It also submitted a restore after the selected archive disappeared or the player spent more Cycles. A purchase made during a delayed restore landed on the restored branch and lacked a separate recovery copy.
- **Two accounts on one device.** The second account's deletion receipt displaced the first in the test Keychain. An expired lookup lost the saved status. An upload reply could also advance the local checkpoint while deletion was unresolved.
- **Changing screens and machines.** The batch carried over to a new machine. A design lost its New marker without a visit to Build. Losing a Lab slot while two jobs were running hid a busy block. The tests also found stale comparison actions, missing announcements and interrupted zooms.

## Results

| Check | Result |
| --- | --- |
| Original Linux app tests | 321 passed before edits |
| Updated Linux app tests, run twice | 323 passed and 26 failed in each run |
| macOS Swift tests | 324 passed including the Keychain check, the same 26 failed, 19 live-server tests skipped |
| Xcode 27.2 | All 60 UI tests compiled. Simulator results below. |
| Repository trace | 1,190 active requirements have test links and 19 have other evidence. None lack a link. Eleven obsolete implementation annotations still make the checker exit unsuccessfully. |

The 26 failures are test functions. Multiple assertions and parameter combinations produced 40 issues. The failure names matched across both Linux runs and macOS. Three tests stop at the absent private profile database. The other 23 reach existing behavior. An early failure leaves later assertions in that test unverified.

| Area | Failing tests | Where to inspect |
| --- | ---: | --- |
| Registration, account handoff and deletion | 6 | [NavigationAccountTests](../ios/Tests/SiliconGameTests/NavigationAccountTests.swift) |
| Save choices, archives and restores | 7 | [NavigationRecoveryTests](../ios/Tests/SiliconGameTests/NavigationRecoveryTests.swift) and [ReviewTests](../ios/Tests/SiliconGameTests/ReviewTests.swift) |
| Local profile storage | 3 | [LocalOwnerTests](../ios/Tests/SiliconGameTests/LocalOwnerTests.swift) |
| Orders, research and rebuilds | 5 | [SkillsTests](../ios/Tests/SiliconGameTests/SkillsTests.swift) |
| Design discovery | 1 | [DesignsTests](../ios/Tests/SiliconGameTests/DesignsTests.swift) |
| Motion, purchase announcements and tap measurement | 4 | [PictureTests](../ios/Tests/SiliconGameTests/PictureTests.swift) |

Some safeguards already work. A repeated quoted purchase cannot authorize the next price. The cost and gain of a ten-level batch match the engine during Overclock. A refused restore job returns later decisions to their original base. An eligible local restore can be undone offline. These are regression checks to keep during implementation.

## Simulator and device checks

On an iPhone 17 Pro simulator running iOS 26.0.1, 22 tests ran against the existing app. The main screen passed Apple's accessibility audit. The other 21 tests stopped at missing tabs, the portrait or stage control, the stage notice label, or the expectation that the machine artwork is a noninteractive image. These early failures leave later steps unverified, including the accessibility audits for the full Machine, Designs and Skills screens.

The [UI test helpers](../ios/UITests/JourneySupport.swift) use the existing offline launch route. Thirty-eight tests request additional starting conditions through `-uiTestScenario`. Those tests compiled but have no corresponding launch fixtures in the current app. A normal fresh save cannot establish a lost receipt, a failed write or two verified profile candidates. Their expected outcomes remain unverified.

| Suite | Cases | First checks for the native build |
| --- | ---: | --- |
| [Existing screen tests](../ios/UITests/MainScreenUITests.swift) | 17 | Follow the new tabs to purchases, plan controls and Skills. Replace the removed strip and duplicate picture viewer with tests for the stage and terminal. |
| [Navigation and Build](../ios/UITests/NavigationUITests.swift) | 12 | Keep position, selection, quantity and warnings. Change the quote while a finger is down and keep purchased designs in place. |
| [Lab, Skills and orders](../ios/UITests/ResearchUITests.swift) | 11 | Separate timer display from completion, compare skill choices without spending and interrupt a dirty order editor. |
| [Profile and ownership](../ios/UITests/ProfileUITests.swift) | 11 | Exercise Unicode boundaries, player card privacy, stale writes, consolidation, cancellation and erasure across launches. |
| [Settings and saves](../ios/UITests/SettingsUITests.swift) | 9 | Switch players, check duplicate device names, fail the second archive page and wait for a pending restore. |

### Test setup for implementation

1. Keep the test directory and test secrets isolated. Honor `-uiTestResume` only for a relaunch of the same test. The existing [debug launcher](../ios/App/Sources/SiliconApp.swift#L26) creates a new directory every time. A restart test must first demonstrate that an identifiable save actually reopened.
2. Supply each scenario through the existing game environment, real engine and local stores. Fixtures govern starting data, time, connectivity, delayed responses and storage failure. The same app code as ordinary play must produce displayed values, eligibility, navigation, storage writes and errors. Exercise failure injection at the command or transport boundary. Feed `-uiTestDraft64` into the real draft binding so Unicode input reaches validation unchanged.
3. Keep the SQLite names in [the test reader](../ios/Tests/SiliconGameTests/LocalOwnerTests.swift) provisional. Its queries assume a separate profiles database with binding and appearance records. Adjust the reader to the final schema while keeping every owner, revision and retirement assertion. Accessibility identifiers are also test assumptions. Verify labels, outcomes and accessibility order on the native screens.
4. Before implementing each missing behavior, run its test on the correct starting state and confirm the failure. After implementation, run all suites again. Inspect the [device checklist](evidence.md) on a phone and tablet, including VoiceOver, Switch Control, narrow windows, artwork, heat and input latency. A passing automated audit cannot establish those results.

## Traceability

Of 268 new Client requirements, 60 have Swift logic tests alone, 185 have UI tests alone, 15 have both and eight have observation procedures. All 75 revised requirements have test links. A link records intended coverage. It does not establish that the behavior passed.

The [Client dependency list](intent/client/client-design.md#relies-on) now names 36 test references. Added checks exercise account isolation, verified ownership, session expiry, conflicting automation settings, active quotes, Lab capacity, rebuilds, old rules, choice withdrawal, recovery hold and restoration. Seasons and Commerce retain their previously unpinned entries. No new server obligations were introduced.

All ten retired test references have been removed. The [trace checker](../scripts/trace.mjs) reports only the eleven retired picture references at the six [production locations](navigation-phase-3-review.md#verification-boundary) reserved for Phase 6. Keep the retired numbers unavailable for reuse.

**Implementation underway.** See the [Phase 6 verification report](navigation-phase-6-review.md).
