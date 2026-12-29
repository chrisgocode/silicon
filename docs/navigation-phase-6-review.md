# SILICON · Navigation and player profile · Phase 6

**Phase 6 approved on 28 December 2026.** The native implementation follows the [approved Phase 5 tests](navigation-phase-5-review.md). On 28 December 2026 all 61 simulator tests passed in one run with zero skips. Internal TestFlight distribution is approved. Physical device checks remain open.

## What to try

1. Launch offline. Machine shows a live pixel-art room. Tap the stage for goals and time away or the terminal for the machine log. Tapping the room leaves you on Machine.
2. Follow Build starting parts. The name opens details and the price buys. Designs has Open, Next and Built filters. A missing part in Next links to its purchase row.
3. Inspect a Lab project before starting it. In Skills, inspect nodes, follow a prerequisite, then learn explicitly. A green plus on Skills means you can learn something. New clears when you open the tree. At accessibility text sizes use the branch list.
4. Tap the portrait on any tab. Edit a local name, portrait or title and relaunch. The private card initially hides the stage. Settings contains game preferences and Saves & account. No profile fields were added to the network protocol.

## Changes and evidence

- [GameScreen](../ios/Sources/SiliconGame/Screens/GameScreen.swift), [Workbench](../ios/Sources/SiliconGame/Screens/Workbench.swift), [Lab and Skills](../ios/Sources/SiliconGame/Screens/Research.swift) and [PlayerPage](../ios/Sources/SiliconGame/Screens/PlayerPage.swift) use one Game. The native views use local artwork from the approved [study](ideas/pixel-navigation.html) and [Jersey 10 under the OFL](../ios/Sources/SiliconGame/Resources/Arcade/OFL.txt).
- [Profiles](../ios/Sources/SiliconGame/Profiles.swift) stores appearances and machine bindings separately. [Owner tests](../ios/Tests/SiliconGameTests/LocalOwnerTests.swift) cover two writers, pending choices across restart, deduplication, removal of one and all machines, Unicode and a stale reset of unreadable data.
- [Store](../ios/Sources/SiliconGame/Store.swift) checks offers and the base for automated orders inside the serialized write. [Skills tests](../ios/Tests/SiliconGameTests/SkillsTests.swift) exercise overlapping Done and background entry, replacement settings and busy research slots.
- [Game](../ios/Sources/SiliconGame/Game.swift), [Courier](../ios/Sources/SiliconGame/Courier.swift) and [Vault](../ios/Sources/SiliconGame/Vault.swift) coordinate restore preparation, branch preservation and account-specific deletion records. See the [recovery](../ios/Tests/SiliconGameTests/NavigationRecoveryTests.swift) and [account](../ios/Tests/SiliconGameTests/NavigationAccountTests.swift) tests. A partial list cannot authorize cloud restore. Undecodable deletion records now fail closed.

## Return modal follow-up · 29 December

After a minute away, return to Machine. The [return modal](../ios/Sources/SiliconGame/Screens/ReturnDialog.swift) presents net Cycles, Operations, time away, any limit and work completed while the game was closed. Use the book for full details or Continue to resume play. The clock beside the stage reopens the report. Income is already settled when the modal opens.

The [return journeys](../ios/UITests/NavigationUITests.swift) cover CLI-NAV-023, CLI-NAV-024 and CLI-NAV-031. The initial test exposed accessible controls behind the inline summary. The updated tests verify modal presentation, disabled background controls, the full accessibility audit, 59 seconds away, two consecutive 60-second returns, maximum text size, pending save review, and links to both surviving and removed designs. All four return journeys and 357 Linux app tests passed. The checks below record the original navigation rollout.

## Automated checks

The local 61-test Xcode run used the Silicon scheme, the entire SiliconUITests target and an iPhone 17 Pro simulator running iOS 26.0.1. Debug built for testing and Release compiled for the simulator. That run passed all four Apple accessibility audit tests, including the previously failing Build, Designs and Skills checks. No audit categories were excluded from those four tests. The separate largest-text checks target clipping and Dynamic Type. The repository check passed in 265.6 seconds.

- The repository check (`npm run check`) passed requirement tracing, TypeScript checks, server and engine tests, and Swift app logic. After the last shared logic changes the [Linux runner](../scripts/test-app.sh) passed 357 tests in 41 suites. On macOS the Swift package runner reported 377 tests in 45 suites, with 358 executed including the Keychain coverage and 19 live-server tests skipped.
- [Navigation and buying](../ios/UITests/NavigationUITests.swift) exercise rotation, return links, changing catalogs, a held purchase and a second tap during a slow write. The double-tap test now checks the row's top edge and the purchase control's center against their respective starting positions. Comparing those two different coordinates had reported movement even when both were stationary.
- [Research and Skills](../ios/UITests/ResearchUITests.swift) cover a tied finish, a replaced offer, sibling and rebuild changes during confirmation, and a second change during order review. The plan editor checks the committed plan again inside the write. [Machine tests](../ios/Tests/SiliconGameTests/MachinesTests.swift) exercise this race in `aReplacementPlanMustBeReviewedBeforeSaving`.
- [Profile journeys](../ios/UITests/ProfileUITests.swift) exercise local persistence, damage, private cards, stale writes, verified matches and interrupted profile choices. [Settings and recovery journeys](../ios/UITests/SettingsUITests.swift) cover a replaced comparison, a partial archive list, recovery hold, delayed restore and a late deletion for a different player. Device copies are readable while a cloud check is pending. A retained closed machine keeps a local number until erasure without retaining its profile binding.
- The [accessibility and large-text tests](../ios/UITests/MainScreenUITests.swift) run against native controls. Decorative rail icons and their text share a single spoken heading. The Skills tab distinguishes an unread award from a skill the player can afford. A screen reader gets the balance and both states. The plus is drawn as a shape and the New label uses Dynamic Type. Branch captions display learned counts in words above and below the grid. The captions can grow independently of the node positions. Test selectors target the actionable control. The simulator suite uses real local writes and simulation, scripted network replies and controlled timing. Two purchase cases substitute a changed quote during a press to exercise the release check.

## Cloud follow-up

Check build 30000015 passed 60 of 61 tests. The full-machine audit on an iPhone 18 Pro simulator flagged low contrast in the status line. Its screenshot showed that the tab bar covered the bottom of the text. A new frame assertion in [the full-machine audit](../ios/UITests/MainScreenUITests.swift) reproduced the overlap locally. [Machine](../ios/Sources/SiliconGame/Screens/GameScreen.swift) now measures the card, progress, terminal, buttons, report and status before sizing the artwork. Short windows and larger text can still scroll. The local full-machine audit, largest-text machine test, first-session test and return-report journey all passed after the fix.

## Verification environment

The initial simulator invocation lacked the app target's Debug compilation condition. It could use the dedicated simulator's ordinary storage and configured staging service. Whether it sent any requests is unknown. Its results are excluded. Subsequent UI tests used an empty server build setting, temporary saves, ephemeral credentials, offline transport and the debug [journey setup](../ios/Sources/SiliconGame/Journey.swift). Relaunch tests reuse the temporary save only when explicitly requested. The staging service was not deployed or modified as part of the redesign.

## Coherence review

The [Phase 4 dependency audit](navigation-phase-4-review.md) still applies. There is no new dependency on a server field or a change to a shared data format. The client is the only implementation module changed. Requirement tracing finds 1,209 active requirements with 1,190 linked to tests and 19 assigned other evidence. All active IDs cited by the client design have linked tests. The four cited exceptions for ranked play and purchase fulfillment are explicitly deferred. These counts describe coverage links, not test outcomes.

| Path | Assessment |
| --- | --- |
| [Four places to play](high-level-design.md#four-places-to-play) → [The machine on screen](intent/client/client-design.md#the-machine-on-screen) → CLI-NAV, CLI-LAY | Consistent on destinations, ownership and progressive unlocks. Verify position and focus restoration on compact windows, split view and tablet before claiming full coverage. |
| [Pixel art and the skill board](high-level-design.md#pixel-art-and-the-skill-board) → [The skill tree](intent/client/client-design.md#the-skill-tree) → CLI-TREE, CLI-EDIT | Consistent on explicit learning, reading order and retaining a changed order draft. Simulator journeys exercise prerequisite links, a changed sibling, a changed rebuild and repeated order review. Check actual focus movement with assistive technology. |
| [Player profile and private settings](high-level-design.md#player-profile-and-private-settings) → [local profile design](intent/client/client-design.md#player-profile-and-private-settings) → CLI-PROF, CLI-OWN | Consistent on local-only fields and merging by verified identity. Exercise conflicting profiles on separate real machines and interrupted cleanup before release. |
| [One authoritative history](high-level-design.md#one-authoritative-history) → [Save review and recovery](intent/client/client-design.md#save-review-and-recovery) → CLI-REV, CLI-ARCH, CLI-DEL | Consistent on server authority, restore-before-confirmation checks and separate receipts. Scripted replies exercise delayed restore, replacement comparison and late deletion. Live integration is still open. |

## Limits and follow-up

The affected implementation is confined to the native client, its local storage, test fixtures and Xcode configuration. The server contract, progression rules, Rust engine and shared save format are unchanged. Build restores a row anchor on iOS 17. Fractional offset restoration and the scroll offset helpers for other tasks use iOS 18 or newer. Exact restoration across all supported versions remains open. Also check a small phone, iPad resizing and split view, interrupted device recovery, and cross-device behavior with the live service.

[Client requirements](intent/client/client-specs.md) retain open boxes wherever evidence is incomplete. A linked test or implementation annotation alone does not establish a pass. The [physical device checklist](evidence.md) remains open, including VoiceOver, Switch Control, keyboard and focus behavior, heat and input latency.
