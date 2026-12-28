# SILICON · Screen review

[Play the revised study](ideas/pixel-navigation.html) · [Phase 1 review](navigation-phase-1-review.md) · [Profile and privacy proposal](high-level-design.md#player-profile-and-private-settings)

Three reviewers split the game into Machine and Build, Lab and Skills, and account, recovery and secondary screens. They exercised the earlier interactive study and inspected SwiftUI for flows outside the study. The findings below distinguish changes you can try now from recommendations for the native game. No production saves, accounts or network calls were involved.

This review describes the original single-screen app and the design study. See the [native implementation](navigation-phase-6-review.md) for later changes.

## Four issues to address first

1. **An extra purchase after a double tap.** Buy Rack power twice in quick succession. A reviewer reproduced the second tap landing on Memory pool after the first row disappeared. The sample spent 7 Sp for a 2 Sp intention. The revised study holds the row in place with a check until the player leaves that list. Apply the same rule to unlocks that would reorder a list under a finger.
2. **An unreachable cloud archive can look empty.** The native [Settings screen](../ios/Sources/SiliconGame/Screens/PlayerPage.swift) starts with an empty collection. A [failed cloud check](../ios/Sources/SiliconGame/Game.swift) can return only the local entries. “None” can appear before loading or when an offline player has no local archives. Distinguish checking, empty, offline and failed. Show local results independently and offer Retry. A failure after confirming a restore, sign-out, erase or deletion can also go unreported. Keep the result visible until the player knows what happened.
3. **A deletion retry can appear next to normal play.** The native [recovery offers](../ios/Sources/SiliconGame/Screens/Sheets.swift) include “Delete account” and “Erase this save”. The [handlers](../ios/Sources/SiliconGame/Game.swift) pass confirmation directly. Keep a neutral “Review account” route in play. Put a fresh, specific confirmation inside private Settings. Say which device, which machine and whether the cloud account survives. Preserve the ability to cancel.
4. **“Keep this save” can mean several things.** The native [comparison](../ios/Sources/SiliconGame/Screens/Sheets.swift) identifies versions in section headings, then repeats the same button label for each version. On a short screen or with VoiceOver the heading can be far away. Name the source in each action. The [refresh comparison](../ios/Sources/SiliconGame/Game.swift) omits Insights and skills from changed fields. Highlight those too. Use the differences that matter, such as the cooler gained or the research lost. Keep Decide later.

Only the first issue was reproduced in the interactive study. Items 2–4 come from reading the native paths and need device verification. The sample conflict illustrates review and postponement. It never chooses or deletes a save.

## What changed in the study

| Screen | What felt wrong | What to try now |
| --- | --- | --- |
| Header and navigation | A permanent cloud icon gave a routine event the same prominence as a problem. | Tap the robot portrait from any tab. Ordinary status lives under Settings. Simulate a conflict to see a text shortcut appear. |
| Machine, stage details and log | Tapping the art repeated the room. Stage context was missing in the log. | The room stays in place. Tap Server II for the next threshold and time away. Tap the terminal for a stage-labeled history. Back returns to the caller. |
| Overclock and research shortcut | The rate tripled while the gain quoted for a part stayed unchanged. Two labs showed 12 minutes even when one finished in five. | Inspect a production upgrade while boosted. The active multiplier is visible. Machine tracks the earliest completion. |
| Build · Compute, Memory and Power | Purchase feedback covered balances. Batch controls could repeat. A cooler's extra minutes lacked context. | Feedback stays on the row. Short screens use one quantity picker. Open Coolers to see the old and new away limits. |
| Designs · Open, Next and Built | Bought rows moved. Requirements led nowhere. Installed designs showed old requirements. | The bought row stays put. Inspect Next and tap a shortage to reach its part. Built explains the effect. |
| Lab and project details | Two targets opened the same dialog. “Plan” led to a tutorial. A job finishing left an open dialog saying all slots were busy. | One project row shows cost and duration. Help explains labs. Inspect a project while the first job finishes. Start becomes available. |
| Skills, help and fork confirmation | A node costing three said “Available” with two Insights. Help still showed eight. The rejected end of a fork pointed at a dead end. | The board gives the shortage, shows the chosen alternative and links unmet prerequisites. Help reads the current balance. The review covered all 24 nodes and both mutually exclusive outcomes. |
| Profile, editor and player card | No player identity or way to see what others could learn. | Edit the sample name, portrait and title. Try leaving with unsaved changes. Compare the owner's statistics with the card, then opt into showing the stage. |
| Settings and Saves & account | Changing motion closed Settings. The sample could override system Reduce Motion. | Change preferences in place. System Reduce Motion takes precedence. Simulate a conflict, return to play and reopen review from another tab. |
| Dialogs and wide layouts | Keyboard focus could jump to the other phone and Escape could close both dialogs. | Tab stays within the active dialog. Escape closes the focused dialog. Both panes share one machine. |

## Native screens and states still needing design

| Screen | Recommendation |
| --- | --- |
| [Arrival, notices and first unlocks](../ios/Sources/SiliconGame/Screens/GameScreen.swift) | A long return report can push urgent notices and Continue below the fold. Show gains and urgent exceptions first. Expand the report on demand. Route an unlock to its exact destination without changing tabs uninvited. |
| [Machine picture, strip and full-screen viewer](../ios/Sources/SiliconGame/Screens/PictureView.swift) | Retire the separate viewer and compact floating strip in this direction. Preserve visible hardware changes, a readable description, reduced motion and the first stage transition when Machine becomes visible. |
| [Messages](../ios/Sources/SiliconGame/Screens/Sheets.swift) | Show the [recorded stage](../ios/Sources/SiliconGame/Message.swift) beside the line. Keep machine dialogue distinct from sync and account warnings. |
| [Research plan and parallel jobs](../ios/Sources/SiliconGame/Screens/MachineRows.swift) | Give Plan a real editor, show the next queued job, and identify simultaneous levels of the same research. Keep Help separate. The sample demonstrates two different projects only. |
| [Skill rebuild and automatic orders](../ios/Sources/SiliconGame/Screens/SkillSheet.swift) | Preview lost skills, refunds and affected orders together. Use an explicit commit and a way to leave without changes. Make the board traversable as a list at large type. |
| [Sign-in, account linking, recovery and machine switching](../ios/Sources/SiliconGame/Screens/Sheets.swift) | Distinguish linking the current guest from loading an existing save. Keep offline play available. “Machine 2” can change when sorted IDs change. Use a stable private label with stage and last played time. Never use a display name as proof of ownership. |
| [Test build measurement](../ios/Sources/SiliconGame/Screens/MeasurePage.swift) | Explain an interrupted run and offer Restart. [The sample has 20 taps](../ios/Sources/SiliconGame/Measuring.swift). Label the result “95th percentile · 20 taps” instead of implying 100 measured taps. |

## Decisions for review

- **One player across saves.** Keep the portrait, display name and title with the player. Keep machine labels and stats with each save. A separate persona for each save would let someone role-play different identities but would make future friends harder to recognize.
- **Private first.** Keep the card a preview until multiplayer has its own design. Start with invitations when sharing arrives. A searchable directory would make discovery easier and would also need controls for abuse, impersonation and unwanted contact. Leave stage sharing off by default. Keep balances, device names, recovery and account details private in all cases.
- **Prioritize save safety.** Carry the three native recovery findings above into the next design pass before adding social features. Keep stable controls, visible costs and clear exit behavior across the rest of the game.

## Evidence and limits

The revised file was exercised in local Chromium at 320 × 627, 340 × 720, 375 × 627, 390 × 850 and 712 × 750 CSS pixels. Machine, the three parts lists, Open designs, Lab and Skills fit their initial sample states at the default text size. The profile flows were checked at 320, 375 and 712 pixels wide. Larger type, translations, the on-screen keyboard, VoiceOver, Switch Control, background transitions and native performance still need iOS checks. The sample uses a short Latin-character name field, preset titles and temporary state. Those choices do not define the eventual naming or title policy.
