---
parent: high-level-design
prefix: CLI
---

# Native play, persistence and recovery

## Context and design philosophy

A native SwiftUI app targets iOS 17 and later on iPhone and iPad. Its first interactive view is the machine. A bundled catalog, local database and simulation adapter are sufficient to play. Connectivity and Apple sign-in are separate capabilities. The app never needs a web view or a server frame loop.

## Ownership and local durability

Use one account-scoped Swift actor to serialize local commands, engine invocations and adoption of responses. A sync actor owns transport and requests immutable prefixes. A main-actor observable view model receives snapshots, quotes and summaries. A read-only circuit renderer interpolates from rates. The display may animate between ticks. Only the engine computes spendable values. Route quotes and commands through the same adapter as the simulator. Keep buffer ownership inside that adapter.

Use SQLite WAL with full synchronous commits and protected files per local profile. Persist profile ID and optional cloud mapping, the confirmed checkpoint byte for byte with its proof, its stream, current working state, versioned catalog bytes, elapsed anchor, credited-time mark and residue, ordered event journal, pending request bytes and keys, receipts, local branches and a schema version. Uniqueness covers profile, generation, stream and sequence, plus event ID and upload/chunk. Store bearer and registration secrets in device-only Keychain. No credentials in game backups. Separate profile databases prevent cross-account adoption. Keep a recoverable pre-migration copy until journal reconstruction succeeds.

At input, capture elapsed time, evaluate against the current local head, then persist event, resulting state and new clock marker in a single transaction before displaying a saved purchase. A quote may become stale. Reject and re-quote before any different price. A full disk leaves the last durable state intact, gives an explicit unsaved warning and offers retry after freeing space. Never claim a new purchase was saved. On a crash replay from the last verified checkpoint. Isolate corrupted bytes for recovery and ask before replacing a branch.

## Lifecycle

On first launch build genesis from bundled rules. On cold launch load the selected profile before contacting any service. Use the system's continuous clock for elapsed time, including sleep, carrying fractional seconds. It also measures the gap when the app restarts within the same verified boot session. Persist foreground markers at decisions, background transition and at least every 30 seconds while active. Close active time with a wait marker when backgrounding. Treat time since the last surviving marker as away on unexpected termination. After a reboot, or when the boot session cannot be verified, use the credited-time mark below. Save the updated marker with each elapsed span so a second resume cannot pay it again. Ordinary advice about stale time never blocks the local screen.

Sync at once at launch, foreground, reconnection and when the player asks for it. While the app is open, a decision waits so that those after it travel in the same upload, because each upload costs the server about ten times as much as one more decision in it. The wait is 30 seconds and the server can name another one, so it changes without an app update. The save is already safe on the device during the wait. Send waiting decisions at once when the player leaves the app, signs out, or erases or leaves the open save. Before those last three, wait at most three seconds for the server. Respect Wi-Fi-only preference and system background limits. Never rely on a scheduled wake-up. Stop work on sign-out or account change, retain unsynced local data and warn before local deletion or switching away from a guest. Signing out or erasing a save takes effect on the device at once, even offline. The app keeps the old sign-in in Keychain, apart from every save, only to end that session on the server. It tries on every sync until the server confirms or no longer accepts the sign-in. A newly signed-in account has its own working set. Before a first upload, work out the machine's start as current server time minus all settled time, and obtain the signed app transaction from StoreKit, which may need a connection. Refreshing it can ask the player to sign in to the App Store, so do that only after they tap to retry. When StoreKit has no transaction, wait an hour before asking again without a tap, because each request can bring up a prompt. StoreKit may also never answer. Give it two seconds, or a minute after a tap, then carry on without it. Sign-in and other sync work never wait behind it.

Without the transaction the server counts time from the moment the player registered. A new machine therefore registers the first time it reaches the server, before any decision. Such a save is not offered after a reinstall until something was played in it. If the machine started no more than 120 seconds before that, sync without a question, as for any other small time difference. If the player used it longer before it was ever online, say so and offer two choices: ask the App Store again, or sync without it. Before the second, work out on the device what the shorter time leaves and show the play time, Operations and Cycles that would go. Send nothing until the player confirms. If a purchase, an unlock or finished research needs the missing time, say that the server will compare both saves and that nothing is lost yet. Judge that as the server does, by what happened in the history and not by the balance. A slow connection can also hold up Sign in with Apple before Apple's own sheet appears, so the app says that it is connecting from the first tap, and ignores further taps until that attempt ends. A sync that is already running gets five more seconds and is then stopped, which is safe because every request is saved first. If Apple's sheet cannot be shown within ten seconds, end the attempt and say that the server cannot be reached. The request after the sheet gets 15 seconds. Link a guest in place only after a verified response. When a guest's credential has expired, been revoked or is missing after a move to a new phone, register a new guest and import the signed checkpoint automatically. Keep play and local history unchanged throughout. Save the pending import before registering, so an interrupted import can finish. If the original profile was linked, offer Sign in with Apple instead. When a guest with local progress taps Sign in with Apple, try to link that guest first, so the machine keeps its progress. If the app finds a sign-in but no local save, as after a reinstall, offer the cloud save and separate new play.

### Credited-time mark

Keep one UTC high-water mark H per profile. H is the instant through which this device has already settled time, whether or not the away cap paid income for all of it. Save it in the same transaction as the event, state and elapsed marker.

- **Start.** On first launch, set H to the wall clock.
- **Running.** Add every settled second to H. Changing the wall clock while the app runs does not move H.
- **After a reboot.** Correct the wall clock by its difference from the server at the last sync. Settle max(0, corrected clock − H) as away and add that amount to H. An earlier wall clock settles zero, leaves H unchanged and flags uncertainty.
- **After confirmation.** Replace H with the adopted server anchor plus the elapsed time in the remaining local tail. Only this step may lower H. Settle all measured time before this step and measure onward from it, so no second counts twice. If H is then earlier than the server time in that response, settle the difference as away. If the tail claims over 120 seconds more than the server has seen pass, limit it to the time available.

For example, H is 12:00 when the phone reboots with its clock set back to 10:00. Resume credits nothing. One hour of play earns one hour and moves H to 13:00. If the clock is corrected to 13:00 before another reboot, there is no gap to settle. A reboot that ends at 14:30 settles 90 minutes.

A reboot with the clock set far ahead can move H into the future. Active play still earns normally, but time closed across a reboot earns nothing until the wall clock passes H or a confirmation resets it. Explain this beside the return summary and suggest connecting. Never block play.

## Reconciliation and presentation

Freeze one prefix and retain every later tap in a tail. Persist the request key and exact bytes before transmitting. Query interrupted uploads on restart. Match responses to profile, generation, stream, upload ID and prefix end. Ignore stale results for adoption while retaining their receipts. On successful confirmation rebuild the tail from the acknowledged state using its original deltas and quotes. Atomically swap checkpoint, receipt, working state and remaining journal. If even one action changes eligibility, preserve both versions, upload the tail from the base its decisions were made on and enter review. If the server rejects an upload as illegal, keep the save playable, stop resending it, offer the cloud save and send that history again only after an app update. No network response truncates unsubmitted input.

A phone with no unconfirmed decisions or active time adopts newer cloud progress. After a choice on another device, a phone with only active time also adopts the chosen save, because there is nothing to choose between. Loading a cloud save after signing in is not play, however long it takes. When a confirmation removed more than 120 seconds, say how much. For a pending branch compare from its original base. Show **Saved on this device** while decisions are unconfirmed, **Synced** when everything is confirmed, even offline, and **Review two saves** while a conflict is unresolved. Recovery status replaces all three. Keep a persistent but nonmodal review entry. Show device name, last shared sync, time adjustments, Operations, Cycles, purchases, jobs, affected decisions and archive expiry. Offer only eligible choices, explain the cloud recommendation and permit postponement. If the player continued locally after comparison, preserve the full updated branch and refresh the comparison before discarding or replacing anything. A superseded local tail remains recoverable. Require explicit confirmation for restore and deletion. Submit the comparisonId that is on screen. If the choice was made on another device, adopt it and keep any play that was not uploaded as a recoverable save. After staleComparison, load the replacement, mark what changed and ask again. Never resend the choice automatically against a new comparison.

Before requesting account deletion, generate the 256-bit status secret and save it in Keychain with the exact request bytes and key. Remove them only after the status reads complete or the player abandons a request the server never accepted. On recoveryHold, send the saved confirmed checkpoint, then upload pending history to be held with it. Show **Cloud recovery in progress**. Local play and new history continue. If an older save is the best available, show its date, contents and possible gap with **Restore this save** and **Not now**. On a new device with no local save, this is the first screen after sign-in, with an option to start playing separately.

### The machine on screen

The main screen keeps one order from top to bottom: messages, rate, circuit, limit and progress, balances, upgrades, Overclock, research. A part, project or control appears once its stage opens it, so a new player sees no more than today's screen.

- **Limit and progress.** Name the part or parts holding the machine back. Below it show the next stage, its threshold and the share of it already reached, as text and as a bar.
- **Upgrades.** Core, Memory, Power supply and Cooler use the same button. It shows the level, the price and what the purchase adds. A cooler shows the time away it adds and the total that would result. Its button has no production figure.
- **Amount.** One control sets how many levels a tap buys: 1, 10, 100 or Max. Max asks the engine how many the balance pays for, and names that number on the button before the tap. If a part has fewer levels left than the amount, offer the rest. The choice stays for the session and starts at 1. It appears with Adder.
- **Circuit.** Draw power as a third line into the gate once it is a limit. The widest used part of each line stays equal, so the narrowest line still shows the limit. Coolers do not appear in the circuit.
- **Research.** One row for each open project with its level, price, time and effect. The running one shows the time left, and the others say that research is busy.
- **Research plan.** A sheet lists the projects in order, lets the player add, remove and reorder them, and sets the highest price for one level. Reordering also works without dragging. Save the plan as one decision. The research section always shows the plan in one line: what starts next, or why nothing will. When a stage opens a project that is not in the plan, say so there and offer to add it.
- **Reaching a stage.** Show a card with the stage, the new production multiplier, that prices and saved Cycles grew together, and what it opens. If several stages were reached while away or by a rules update, show one card with all of them. The card never covers the controls and stays until closed. Announce it to VoiceOver. A short pulse in the circuit accompanies it, except with Reduce Motion.

After a move to rules with a different version, replace the list of changed prices with one card: the stages reached, production before and after, and that nothing was taken away. If automatic research was on, say that it has to be set again. When two saves in a review use different rules, say which one is on the older rules, and that its production and Cycles will be raised when it moves. Without that sentence the older save looks much weaker than it is.

The return summary explains the limit on time away as heat: when the machine stopped, and that coolers make it run longer once they are available. Before Processor it says only that time away has a limit.

### What every screen offers

The main panel exposes rate, limiting capacity, cost, exact benefit and the next milestone. Offer exact numbers alongside compact labels, Dynamic Type, VoiceOver descriptions, non-color bottleneck cues, reduced motion and a low-power frame budget. A return summary separates active and away income, capped time, completed work and pending status. Ranked views show server freshness and disable input offline. Store UI offers restore only with connectivity and never marks pending benefits owned.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Persistence | Journal plus materialized local state | Snapshot overwrite | A lost reply or crash cannot erase later input. |
| Time after a reboot | High-water mark of credited time | Save the latest wall clock even when it moves backward, or refuse credit until online | Correcting a backward clock cannot pay the same interval twice. Offline play continues. |
| Sending decisions | Together after 30 seconds, at once when leaving | Each one within 250 ms, or only when leaving | One upload writes about 23 rows whatever it holds, and 2 more for each decision. Sending five together costs about a fifth. A crash loses nothing, and another device is at most 30 seconds behind. |
| No App Store proof | Count from registration, and ask first when that would remove play | Keep the save on the device until Apple answers, or accept the player's word | Nobody is locked out of syncing. Registration is always later than the download, so it cannot be used to gain time. |
| Buying several levels | One control for all parts, with Max as a named number | A separate stepper on every button, or holding the button | One place to change it, and the price is known before the tap. |
| Upgrades that are not open yet | Hidden until their stage | Shown as locked | The first session stays small. The next stage is named in the progress line. |
| Rendering | Read-only interpolation | Frame-driven income | Thermal load and frame drops cannot change production. |

## Where the code lives

The Swift package in `ios` holds the game: rules through the engine, saving, sync and screens. `ios/App` is the thin app around it, and the Xcode project there is the only one for this architecture. Everything outside the package comes in through `Ports.swift`, so tests replace each part. `scripts/live-server.mjs` runs the real Worker on a computer, and `LiveServerTests.swift` plays the real app against it over a bad network.

## Open Questions & Future Decisions

Choose the rendering backend after profiling a real device. The app identifies the boot by `kern.bootsessionuuid`, which works on a simulator and still has to be confirmed on an iPhone. Where it cannot be read, the credited-time mark applies after every termination.

## Relies on

- [Machine · Replay protocol](../machine/machine-design.md#replay-protocol) (MCH-UP-003, MCH-RUN-009, MCH-RUN-010) — Adopts only confirmed prefixes and stable request identities. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aLostReplyIsResolvedWithTheSameRequest`.
- [Machine · Long histories and skew](../machine/machine-design.md#long-histories-and-skew) (MCH-TIME-004, MCH-TIME-005, MCH-TIME-008, MCH-TIME-014) — Surfaces time adjustments and review choices. Pinned by `ios/Tests/SiliconGameTests/TimeTests.swift › removedTimeIsReported`.
- [Machine · Divergence and archives](../machine/machine-design.md#divergence-and-archives) (MCH-CONF-003, MCH-CONF-004, MCH-ARCH-002) — Submits a choice against the displayed comparison. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › aChoiceNamesTheComparisonOnScreen`.
- [Machine · Continuing from a signed save](../machine/machine-design.md#continuing-from-a-signed-save) (MCH-SEED-001, MCH-SEED-004, MCH-SEED-005) — Restores syncing for a returning guest. Pinned by `ios/Tests/SiliconGameTests/AccountTests.swift › aGuestWhoseCredentialIsGoneContinuesOnANewProfile`.
- [Machine · Checkpoint proof](../machine/machine-design.md#checkpoint-proof) (MCH-PROOF-001, MCH-PROOF-004) — Retains and returns the signed checkpoint. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › theSignedCheckpointIsKeptByteForByte`.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-SESS-003, ACC-SESS-004, ACC-SESS-006, ACC-DEL-005, ACC-HTTP-016) — Reads the server time, manages account isolation and rotation, and ends the session after sign-out. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aRefusedRequestRefreshesTheSessionOnce`.
- [Access · App download evidence](../access/access-design.md#app-download-evidence) (ACC-APP-001) — Supplies evidence for the first upload. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › theFirstUploadCarriesEvidenceAndTheStartTime`.
- [Content · Distribution](../content/content-design.md#distribution) (CAT-DIST-005, CAT-DIST-007, CAT-DIST-008) — Boots from bundled rules, installs compatible data and learns how long to collect decisions. Pinned by `ios/Tests/SiliconGameTests/ScreenTests.swift › aDamagedDownloadIsThrownAway`.
- [Economy · Engine contract](../economy/economy-design.md#engine-contract) (ECO-CON-002, ECO-CON-013) — Calls a native simulation adapter. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › numbersOnScreenComeFromTheEngine`.
- [Economy · Machines rules](../economy/economy-design.md#machines-rules) (ECO-PART-004, ECO-PART-012, ECO-PART-013, ECO-STAGE-011, ECO-PLAN-001) — Shows stages, four parts, several levels at once and the research plan. Unpinned until its tests exist.
- [Seasons · Competitive actions](../seasons/seasons-design.md#competitive-actions) (SEA-PLAY-001, SEA-PLAY-006) — Gates online actions. Unpinned.
- [Operations · Disaster recovery](../operations/operations-design.md#disaster-recovery) (OPS-DR-005, OPS-DR-006, OPS-DR-007) — Presents the owner's recovery choice. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › anOfferedSaveIsExplainedAndRestoredOnlyWhenChosen`.
- [Commerce · Grant lifecycle](../commerce/commerce-design.md#grant-lifecycle) (COM-GRANT-006, COM-GRANT-007) — Finishes StoreKit after durable acknowledgment. Unpinned.

## References

[High-level design](../../high-level-design.md) · A normal game session and Solo play works without permission from a server.
