# Client · Requirements

Requirements for the [client design](client-design.md). “The app” means the native SwiftUI app on iPhone and iPad. “The corrected wall clock” is the device's clock adjusted under CLI-TIME-013.

## Playing offline

- [x] **CLI-PLAY-001**: When the app is opened for the first time without a connection, the app shall create a playable machine from the newest catalog bundled in it.
- [x] **CLI-PLAY-002**: When the app is opened, the app shall show the selected local machine before contacting a server.
- [x] **CLI-PLAY-003**: While the device has no connection, the app shall allow solo production, purchases, Overclock, research and automation without a time limit.
- [x] **CLI-PLAY-004**: The app shall not require sign-in, cloud registration or a network response to continue solo play.
- [x] **CLI-PLAY-005**: When a session expires or is revoked, the app shall keep its local solo machine playable.
- [x] **CLI-PLAY-006**: The app shall calculate every displayed spendable balance, price and rate through the engine.
- [x] **CLI-PLAY-007**: When animation frames are dropped or animation is disabled, the app shall leave production unchanged.

## Saving

- [x] **CLI-SAVE-001**: When a player makes a solo decision, the app shall store the event, resulting state and time marker in one local transaction before showing it as saved.
- [x] **CLI-SAVE-002**: If the price changes between quote and tap, then the app shall reject the tap and show the new price before charging it.
- [x] **CLI-SAVE-003**: If local storage is full, then the app shall keep the last saved state, state that the new action was not saved and offer a retry.
- [x] **CLI-SAVE-004**: When the app restarts after a crash, the app shall restore every decision it had shown as saved.
- [x] **CLI-SAVE-005**: If the local database is damaged, then the app shall isolate the damaged data and ask before replacing a save.
- [x] **CLI-SAVE-006**: The app shall keep each cloud profile and each unlinked guest in a separate local store.
- [x] **CLI-SAVE-007**: The app shall store credentials and secrets only in the device-only Keychain and exclude them from game data backups.
- [x] **CLI-SAVE-008**: When changing the local database format, the app shall keep a recoverable copy until it has rebuilt the save successfully.
- [x] **CLI-SAVE-009**: When a checkpoint is confirmed, the app shall store it and its signature byte for byte until a newer confirmed checkpoint replaces it.
- [x] **CLI-SAVE-010**: The app shall store its installation ID only in the device-only Keychain.
- [x] **CLI-SAVE-011**: When the app holds a cloud credential but no local save for that profile, the app shall offer both the cloud save and separate new play.

## Time on the device

- [x] **CLI-TIME-001**: While the device remains in one verified boot session, the app shall measure elapsed solo time with the system's continuous clock, including sleep and app termination.
- [x] **CLI-TIME-002**: While the app is active, the app shall save a time marker at least every 30 seconds.
- [x] **CLI-TIME-003**: When the app moves to the background, the app shall end the active interval and save a time marker.
- [x] **CLI-TIME-004**: When the app restarts after unexpected termination, the app shall treat time since the last saved marker as away.
- [x] **CLI-TIME-005**: When the app settles elapsed solo time, the app shall advance the credited-time mark by the same amount in the same local transaction.
- [x] **CLI-TIME-006**: When the app starts after a reboot or without a verified boot session, the app shall settle only the time by which the corrected wall clock is later than the credited-time mark.
- [x] **CLI-TIME-007**: If the corrected wall clock is earlier than the credited-time mark after a reboot, then the app shall settle zero elapsed time and leave the mark unchanged.
- [x] **CLI-TIME-008**: While the app is running, the app shall leave the credited-time mark unchanged when the wall clock is changed.
- [x] **CLI-TIME-009**: When a confirmed checkpoint is adopted, the app shall set the credited-time mark to its server anchor plus the elapsed time of the remaining local history.
- [x] **CLI-TIME-010**: While the credited-time mark is ahead of the corrected wall clock after a reboot, the app shall keep active play available and explain that a sync restores time away.
- [x] **CLI-TIME-011**: When showing a return summary, the app shall distinguish net Cycles, away Operations, elapsed time, any cap and relevant completed work without an expanded report.
- [x] **CLI-TIME-012**: When adopting a checkpoint, the app shall settle its measured time first and then settle as away any time by which the credited-time mark is still earlier than that response's server time.
- [x] **CLI-TIME-013**: When a response contains the server time, the app shall save the difference between it and the device's clock.
- [x] **CLI-TIME-014**: When a machine without a confirmed checkpoint first receives the server time, the app shall settle its measured time and then set its credited-time mark to that server time.
- [x] **CLI-TIME-015**: When the app has settled time under CLI-TIME-012 or CLI-TIME-014, the app shall measure later elapsed time from that moment.
- [x] **CLI-TIME-016**: If a local tail claims over 120 seconds more than the time between an adopted checkpoint's anchor and that response's server time, then the app shall limit the tail to that available time.
- [x] **CLI-TIME-017**: When a confirmation reports more than 120 removed seconds, the app shall tell the player how much time was removed.
- [x] **CLI-TIME-018**: When a return summary includes capped time and the machine has reached the stage that opens coolers and can still buy one, the app shall say that the machine became too hot, how long it ran, and that coolers make it run longer.
- [x] **CLI-TIME-019**: When a return summary includes capped time and the machine has not reached the stage that opens coolers, the app shall say that time away has a limit, without naming coolers.
- [x] **CLI-TIME-020**: When a return summary includes capped time and the machine has its last cooler, the app shall say that the machine became too hot and how long it ran, without advising more coolers.
- [x] **CLI-TIME-021**: When a return summary covers an absence in which the machine placed orders, the app shall list what they bought in at most six lines: the designs by name, up to three and then the number of others, one line for each part with its number, and one line with the number of upgrade levels.
- [x] **CLI-TIME-022**: When a return summary covers an absence in which the machine started Overclock by itself, the app shall say how often.
- [x] **CLI-TIME-023**: When a return summary covers an absence in which steps were reached or jobs were done for the first time, the app shall show in one line the highest step, if any, and all Insights that were paid.
- [x] **CLI-TIME-024**: When a return summary covers an absence in which jobs finished, the app shall say in one line of its own how many, and the Cycles and lab time that they paid together, and shall count their Insights in the line of CLI-TIME-023.
- [x] **CLI-TIME-025**: When a return summary covers an absence in which a Challenge finished, the app shall name it and say that a Breakthrough can be chosen.

## Syncing

- [x] **CLI-SYNC-001**: When the app launches, returns to the foreground or regains a permitted connection, the app shall immediately attempt to sync eligible pending solo history subject to CLI-ACCT-023 and CLI-ACCT-006.
- [x] **CLI-SYNC-002**: When the player makes a decision while the app stays open, the app shall send it in one upload with every other decision made within the decision wait.
- [x] **CLI-SYNC-003**: Where the player has chosen Wi-Fi only, the app shall not sync over mobile data.
- [x] **CLI-SYNC-004**: When sending a mutation, the app shall first save its exact request bytes and idempotency key.
- [x] **CLI-SYNC-005**: When the result of a sent mutation is unknown, the app shall query or repeat that same request before sending a replacement.
- [x] **CLI-SYNC-006**: While an upload is in progress, the app shall save new decisions in a separate local tail.
- [x] **CLI-SYNC-007**: When an uploaded prefix is confirmed, the app shall apply the local tail to the confirmed state and replace the stored checkpoint, tail and working state in one local transaction.
- [x] **CLI-SYNC-008**: If a tail decision is no longer allowed on the confirmed state, then the app shall keep both versions and mark the save for review.
- [x] **CLI-SYNC-009**: If a server response belongs to an older upload, generation or profile, then the app shall not apply it to the current save.
- [x] **CLI-SYNC-010**: When another device has newer confirmed progress and this device has no unconfirmed decisions or active time, the app shall adopt the newer progress without asking.
- [x] **CLI-SYNC-011**: When a request receives 429, 500, 503 or an uncertain network failure, the app shall retry after the greater of Retry-After and a random exponential delay of 1 to 60 seconds.
- [x] **CLI-SYNC-012**: When one or more ordinary requests receive 401 for the same current player credential outside ACC-DEL-005 through ACC-DEL-008, the app shall share one serialized refresh under ACC-SESS-003 through ACC-SESS-005.
- [x] **CLI-SYNC-013**: When preparing the first upload of a profile without a confirmed checkpoint, the app shall obtain the signed app transaction and device verification ID from StoreKit.
- [x] **CLI-SYNC-014**: If the signed app transaction is unavailable and the machine started more than 120 seconds before the profile was registered, then the app shall keep the history on the device and offer both another App Store check and syncing without one.
- [x] **CLI-SYNC-015**: When a response contains a field the app does not recognize, the app shall ignore that field and process the rest.
- [x] **CLI-SYNC-016**: When preparing the first upload of a profile without a confirmed checkpoint, the app shall state a start time equal to the current server time minus all time settled on that machine.
- [x] **CLI-SYNC-017**: When unconfirmed history moves to a new generation or profile, the app shall number its events from the new stream's next sequence and keep their event IDs.
- [x] **CLI-SYNC-018**: If an upload is rejected as illegal, then the app shall keep the local save playable and send no history containing the rejected event until CLI-SYNC-019 applies.
- [x] **CLI-SYNC-019**: When a new app version runs after an upload was rejected as illegal, the app shall submit the retained history under a new upload ID.
- [x] **CLI-SYNC-020**: When a save is marked for review under CLI-SYNC-008, the app shall upload the tail from the base that its decisions were made on.
- [x] **CLI-SYNC-021**: When the cloud save has moved to a new generation or to another catalog and this device has unconfirmed active time but no unconfirmed decisions, the app shall adopt the cloud save without asking and count the time since its anchor as away.
- [x] **CLI-SYNC-022**: If the signed app transaction is unavailable, then the app shall not ask StoreKit for it again within one hour unless the player taps the retry, and shall say when a tapped retry fails.
- [x] **CLI-SYNC-023**: If StoreKit has not answered within two seconds, or within one minute after a tapped retry, then the app shall treat the signed app transaction as unavailable and shall use it if it arrives before the first upload.
- [x] **CLI-SYNC-024**: The app shall use the decision wait that the last bootstrap response stated, and 30 seconds until a response has stated one.
- [x] **CLI-SYNC-025**: When leaving the app, signing out, erasing the open save or opening a different save, the app shall immediately attempt to send eligible unsent decisions subject to CLI-SYNC-003, CLI-ACCT-023 and CLI-ACCT-006, and taking the background snapshot after closing the active interval under CLI-EDIT-019.
- [x] **CLI-SYNC-026**: While sending decisions before a sign-out, an erasure or a change of save, the app shall wait no longer than three seconds.
- [x] **CLI-SYNC-027**: If the signed app transaction is unavailable and the machine started no more than 120 seconds before the profile was registered, then the app shall send the first upload limited to the registration time without asking.
- [x] **CLI-SYNC-028**: When the player chooses to sync without the App Store check, the app shall state the play time, Operations and Cycles that would be removed, or that purchases or unlocks need the missing time, and shall send nothing until the player confirms.
- [x] **CLI-SYNC-029**: When the player taps to sync, the app shall sync at once and shall say when the server cannot be reached.
- [x] **CLI-SYNC-030**: When a save that was confirmed by another device before is opened with a connection, the app shall hold a decision made before the first answer about a newer save for at most one second, show at once that it was tapped, and then carry it out on the save that is current.
- [x] **CLI-SYNC-031**: If a held decision is no longer possible or costs another amount on the newer save, then the app shall charge nothing and show the present price.
- [x] **CLI-SYNC-032**: If a refresh returns 401, then the app shall expire only the originating credential if still current.
- [x] **CLI-SYNC-033**: When the originating session refresh succeeds, the app shall retry any still-current refused request once with its original request identity.
- [x] **CLI-SYNC-034**: When the app calls GET /v1/sync, it shall name its build.
- [x] **CLI-SYNC-035**: When GET /v1/sync answers that the save needs a newer build, the app shall keep its play and its pending decisions, stop sending until it is updated, and show the update required.
- [x] **CLI-SYNC-036**: When a save moves to rule 5 while decisions made meanwhile are not sent yet, the app shall write them in the form of the new rules and apply them, and if one no longer fits, shall upload them from the base on which they were made in their first form.
- [x] **CLI-SYNC-037**: When a decision made under rules before version 5 is sent again, the app shall send the same bytes as the first time.

## Save status and two saves

- [x] **CLI-REV-001**: While a solo save has unconfirmed decisions or has never been confirmed, with neither recovery hold nor conflict, Saves & account shall show “Saved on this device”.
- [x] **CLI-REV-002**: While a solo save has been confirmed with no pending decisions, conflict or recovery hold, Saves & account shall show “Synced” even offline.
- [x] **CLI-REV-003**: While two saves of one machine cannot both continue, the app shall keep every play tab usable without asking the player to choose.
- [x] **CLI-REV-004**: When the server offers a choice between two saves, the app shall choose the offered one of the later stage, then of the newer rule version, then with more Operations, and otherwise the cloud save.
- [x] **CLI-REV-005**: While a save is refused only because at most one day of its time has not passed for the server, the app shall leave the decision to the server's own recheck.
- [x] **CLI-REV-006**: When choosing a save, the app shall submit the conflict ID, comparison ID, expected position and selected role of the comparison it decided on as one bound choice under MCH-CONF-003.
- [x] **CLI-REV-007**: If a choice returns staleComparison or stalePosition with the conflict still open, then the app shall decide again on the replacement comparison under MCH-CONF-004 and MCH-CONF-005.
- [x] **CLI-REV-008**: While the server offers no choice between two saves, the app shall keep the local version playable.
- [x] **CLI-REV-009**: If the player made a decision after a comparison was created, then the app shall upload the added history and fetch the comparison again before replacing the local version.
- [x] **CLI-REV-010**: When listing recoverable saves, the app shall distinguish on-device copies from remote copies with the eligibility and expiry supplied under MCH-ARCH-002.
- [x] **CLI-REV-011**: While cloud recovery is in progress, the app shall show its status in place of any other save status.
- [x] **CLI-REV-012**: When preparing to restore a cloud archive, the app shall obtain server confirmation of pending play for the affected machine before asking the player to approve replacement.
- [x] **CLI-REV-013**: While an upload is rejected as illegal, the app shall offer to load the cloud save and keep the local one recoverable.
- [x] **CLI-REV-014**: When adopting a different version selected on another device, the app shall keep each local decision recoverable on this device unless a confirmed receipt for its exact upload and prefix or an identified recoverable server copy proves its inclusion.
- [x] **CLI-REV-015**: If a choice returns staleComparison and the conflict is already resolved, then the app shall adopt the current save.

## Cloud recovery

- [x] **CLI-REC-001**: When a request returns recoveryHold, the app shall submit its newest signed checkpoint, then upload its pending history.
- [x] **CLI-REC-002**: While cloud recovery is in progress, the app shall show “Cloud recovery in progress” and keep local play available.
- [x] **CLI-REC-003**: When cloud recovery offers a save, the app shall show its date, Operations, Cycles and upgrades, state that later progress may be missing and suggest opening the game on another device first.
- [x] **CLI-REC-004**: When cloud recovery offers a save, the app shall restore it only after the player chooses “Restore this save”.
- [x] **CLI-REC-005**: When a player signs in on a device without a local save while cloud recovery awaits a choice, the app shall offer both the recovered save and separate new play.
- [x] **CLI-REC-006**: When sync shows a recovery and the app's signed checkpoint is from an earlier generation but above the recovered save's original position, the app shall submit that checkpoint before adopting the recovered save.
- [x] **CLI-REC-007**: If an upload is held because its base is unknown, then the app shall submit the signed checkpoint for that base.

## Accounts

- [x] **CLI-ACCT-001**: While a player is an unlinked guest with cloud progress, the app shall offer Apple linking from account settings and before sign-out.
- [x] **CLI-ACCT-002**: When a player switches accounts, the app shall keep each account's unsynced local history.
- [x] **CLI-ACCT-003**: When preparing to erase a local machine, the app shall require a named confirmation describing the unsynced progress, private data and access that would be lost.
- [x] **CLI-ACCT-004**: When preparing to submit account deletion, the app shall persist a separate device-only Keychain record with the originating environment, player, local owner, save, request key, exact request bytes and status secret.
- [x] **CLI-ACCT-005**: If the deletion reply is lost, then the app shall recover the receipt only under ACC-DEL-005 and ACC-DEL-006 using the original operation from CLI-ACCT-004.
- [x] **CLI-ACCT-006**: When deletion is accepted under ACC-DEL-003, the app shall quarantine the affected player's local machines from further uploads even after a restart.
- [x] **CLI-ACCT-007**: When an unlinked guest with a signed checkpoint loses its credential outside the restrictions of CLI-ACCT-023 and CLI-ACCT-006, the app shall continue that guest through the signed import of MCH-SEED-001 without interrupting play.
- [x] **CLI-ACCT-008**: When an import of a guest's signed checkpoint succeeds, the app shall upload the later local history on the imported checkpoint.
- [x] **CLI-ACCT-009**: If an import returns accountExists, then the app shall keep the local save and offer Sign in with Apple.
- [x] **CLI-ACCT-010**: When an unlinked guest without a signed checkpoint loses its credential outside the restrictions of CLI-ACCT-023 and CLI-ACCT-006, the app shall register a fresh guest for first upload of the full local history.
- [x] **CLI-ACCT-011**: When an unlinked guest with local progress chooses Sign in with Apple, the app shall request linking before it offers a separate sign-in.
- [x] **CLI-ACCT-012**: When the app signs in to a different profile from the one a local save belongs to, the app shall keep that save separate and shall not upload it.
- [x] **CLI-ACCT-013**: When registering a guest in order to import a checkpoint, the app shall save the pending import first and finish it before any upload to that profile.
- [x] **CLI-ACCT-014**: If a deletion retry confirms that a fresh approval is needed, then the app shall require the originating player to reauthenticate and confirm again in private account settings.
- [x] **CLI-ACCT-015**: When the credential of a profile linked to Apple has expired, been revoked or is missing, the app shall offer Sign in with Apple.
- [x] **CLI-ACCT-016**: If an import returns 403 or 422, then the app shall keep the local save playable, stop retrying that import and state that this save cannot sync.
- [x] **CLI-ACCT-017**: While the app is loading the cloud save of a new sign-in, the app shall not count the time that passes as play.
- [x] **CLI-ACCT-018**: When a player signs out or erases a signed-in save, the app shall revoke that session on the server, and shall repeat the request on later syncs until the server confirms it or no longer accepts the sign-in.
- [x] **CLI-ACCT-019**: When a new machine first reaches the server, the app shall register a guest profile even if the player has not made a decision.
- [x] **CLI-ACCT-020**: If Apple's sheet cannot be shown within 10 seconds of a tap on Sign in with Apple because the server has not answered, then the app shall end the attempt and state that the server cannot be reached.
- [x] **CLI-ACCT-021**: If the only sign-ins left after a reinstall belong to saves in which no decision was ever sent, then the app shall not offer to load a cloud save.
- [x] **CLI-ACCT-022**: While a local machine is quarantined under CLI-ACCT-006, the app shall exclude that machine from registration, credential replacement, import and automated upload retries under ACC-DEL-011.
- [x] **CLI-ACCT-023**: When the confirmed deletion request is persisted under CLI-ACCT-004, the app shall suspend the originating player’s ordinary uploads, guest re-registration and imports until nonacceptance is established or CLI-ACCT-006 takes over.
- [x] **CLI-ACCT-024**: While deletion remains uncertain, the app shall keep affected local play available without impairing other players’ sessions or sync.

## Navigation and task state

- [x] **CLI-NAV-001**: When the app starts a new process, the app shall open Machine with a fresh navigation session for the selected local save.
- [x] **CLI-NAV-002**: While playing, the app shall keep one labeled tab bar with Build, Designs, Hub, Lab and Skills in this order, for every save and whatever its rules, including destinations awaiting unlock.
- [x] **CLI-NAV-003**: While playing, the app shall keep one header with Cycles, Operations per second and the player portrait visible during scrolling.
- [x] **CLI-NAV-004**: While a tab other than the Hub is locked by progression, the app shall offer a direct link naming the next reachable prerequisite without exposing unrevealed entries, balances or rewards.
- [x] **CLI-NAV-005**: When a new player first opens Machine, the app shall offer a direct route to the starting parts in Build.
- [x] **CLI-NAV-006**: When a tab is left, the app shall retain Build section, batch, the list chosen in Designs, inspected project and selected branch and node for this session, and shall retain no open page of the Hub.
- [x] **CLI-NAV-007**: When a player reopens a task, the app shall restore its selection and list position unless a direct link supplies a different target.
- [x] **CLI-NAV-008**: The app shall track each task list's reading position by first visible item ID and offset independently for each Build section and Designs list.
- [x] **CLI-NAV-009**: When a player follows a current in-game link, the app shall open and focus the named destination and item without performing its purchase or command.
- [x] **CLI-NAV-010**: If a linked target no longer exists at activation, then the app shall explain the change at the caller without activating a replacement row.
- [x] **CLI-NAV-011**: When leaving a report, detail or Profile through Back, the app shall restore the caller's place and focus subject to CLI-EDIT-002.
- [x] **CLI-NAV-012**: When the app returns from the background in the same session, the app shall preserve the active task.
- [x] **CLI-NAV-013**: When an unlock, completion or rules notice arrives outside a player-initiated navigation action, the app shall preserve the selected tab and any still-valid focus.
- [x] **CLI-NAV-014**: When a newer revision, generation or restored branch replaces state for the same player and local machine, the app shall preserve surviving selections by stable ID subject to CLI-NAV-017.
- [x] **CLI-NAV-015**: If a selected row disappears on adoption, then the app shall focus the closest surviving row in that list by catalog distance, preferring the following row on a tie and the heading for an empty list.
- [x] **CLI-NAV-016**: If the selected Build section closes on adoption, then the app shall show its prerequisite or the starting parts when sections are unavailable.
- [x] **CLI-NAV-017**: When machine state is replaced, the app shall invalidate offers, links and confirmations belonging to the replaced state.
- [x] **CLI-NAV-018**: When the player or local machine identity changes, the app shall start a fresh Machine session with batch one and no preceding presentations, drafts, anchors or pending view requests.
- [x] **CLI-NAV-019**: While loading a different player, the app shall exclude the preceding player's data from all visible and accessible views.
- [x] **CLI-NAV-020**: If a player or machine switch fails, then the app shall resume the original session at its last valid task without restoring explicitly discarded edits.
- [x] **CLI-NAV-021**: When presenting live values across a window, the app shall derive both columns and all active offers from the same numbered machine snapshot independently of labeled historical comparisons.
- [x] **CLI-NAV-022**: When a view appears, disappears or changes column, the app shall issue no gameplay decision solely because of that view event.
- [x] **CLI-NAV-023**: When the game is in front after at least 60 seconds away, it shall present a compact window once per absence over any tab with signed net Cycles, Operations gained, time away, any capped time and Continue.
- [x] **CLI-NAV-024**: When Continue, accessibility Escape or a valid work link is selected, the app shall dismiss the window without changing earnings or dismissing urgent warnings.
- [x] **CLI-NAV-025**: When a return summary names overheating, a finished project, a finished job, a finished Challenge, new Insights or built designs, the app shall make that line a key to Coolers, Lab, Jobs, Breakthroughs, Skills or the design under CLI-NAV-009.
- [x] **CLI-NAV-026**: When the stage label is activated, Machine shall open goal and time-away details.
- [x] **CLI-NAV-027**: When the terminal line is activated, Machine shall open the log under CLI-MSG-005.
- [x] **CLI-NAV-028**: When an unresolved save warning exists, the app shall keep it visible independently of the return summary.
- [x] **CLI-NAV-029**: While Machine is the home view or a full tablet column, the app shall present the living picture, terminal line and progress with Overclock and the Lab shortcut when unlocked.
- [x] **CLI-NAV-030**: If a saved scroll anchor is gone, then the app shall use the fallback order of CLI-NAV-015 for the viewport, giving an explicit link or restored interaction focus precedence.
- [x] **CLI-NAV-031**: When the clock on the picture is tapped, the app shall reopen the same compact summary with no secondary report route.

- [x] **CLI-NAV-032**: While playing, tapping the selected tab shall request home through the normal departure checks, also from a page inside the Hub.

## Layout and accessibility

- [x] **CLI-LAY-001**: While on a phone or when the available width cannot fit both columns at the current text size, the app shall show one task at a time.
- [x] **CLI-LAY-002**: While a tablet can fit both columns at the current text size without clipping labels, shrinking targets or duplicating controls, the app shall show Machine beside the selected Build, Designs, Hub, Lab or Skills destination unless a full-width presentation is open.
- [x] **CLI-LAY-003**: While showing Machine by itself, the app shall center its single drawing.
- [x] **CLI-LAY-004**: While showing Profile, a stage, the machine log or a save comparison, the app shall use the whole task area for that presentation.
- [ ] **CLI-LAY-005**: When a window collapses to one column, the app shall keep the selected tab, its active editor and any surviving focus in that task regardless of the last interaction with the Machine column.
- [x] **CLI-LAY-006**: When content needs additional height, the app shall scroll only the active task content within its destination under CLI-NAV-002 and CLI-NAV-003.
- [x] **CLI-LAY-007**: While space is short, the app shall reduce the picture height on Machine before requiring the player to scroll.
- [x] **CLI-LAY-008**: The app shall provide at least 44 by 44 points for each interactive target.
- [x] **CLI-LAY-009**: While an accessibility text size is selected, the app shall use scalable native text with stacked controls where necessary to prevent clipping.
- [x] **CLI-LAY-010**: While the keyboard is visible, the app shall keep the focused input and a way to finish editing reachable above it.
- [ ] **CLI-LAY-011**: When traversing controls with VoiceOver or Switch Control, the app shall follow visual reading order with each control's name, state, relevant amount and consequence grouped together.
- [ ] **CLI-LAY-012**: While a dialog or window is open, the app shall confine interaction focus to it.
- [ ] **CLI-LAY-013**: When a dialog closes, the app shall return focus to its trigger in the current layout or, if it disappeared, to the surviving heading in preference to the adjacent row of CLI-NAV-015.
- [x] **CLI-LAY-014**: While a Build list scrolls, the app shall keep the active section selector reachable without scrolling back through purchase rows.
- [x] **CLI-LAY-015**: When a window expands or changes size without collapsing, the app shall retain the selected task, editor and surviving focus across the layout change.
- [x] **CLI-LAY-016**: When Lab is already beside Machine, the Lab shortcut shall focus that column without reopening Lab or changing its selection.
- [x] **CLI-LAY-017**: While a full-width private presentation replaces play, the app shall keep the game header out of the presentation and its accessibility tree.
- [x] **CLI-LAY-018**: While Build or Designs is open on a standard portrait phone, the app shall keep the live picture above a half-height panel whose entries scroll in two equal columns independently of the section controls.
- [x] **CLI-LAY-019**: When validation, a temporary failure, a countdown or a finished job changes what a screen says, the app shall preserve the positions of unrelated controls and keep corrective actions reachable.
- [x] **CLI-LAY-020**: While displaying its own text, including dialogs, page bars and signs, the app shall use the scalable pixel typeface with a fallback only for characters that a player typed.
- [x] **CLI-LAY-021**: While Overclock is running or cooling down, the app shall display its remaining time and prevent repeat activation without adding a message row.
- [x] **CLI-LAY-022**: When showing an effect, a state, a consequence or a notice, the app shall write it in the shortest wording that names the value and its unit, with the full sentence for VoiceOver.
- [x] **CLI-LAY-023**: The app shall give every part, upgrade, project and skill on a page its own symbol, draw symbols in whole pixels and break text only between words at every text size.
- [x] **CLI-LAY-024**: Except for Sign in with Apple, the app shall draw its own keys, switches, choices, fields, loaders, lists and page bars with one page margin, no scroll bars, a pressed state that moves without fading and a flat look when unavailable.
- [x] **CLI-LAY-025**: When a page, window or dialog opens or closes, the app shall show its finished contents at once in place of or above the game without a slide, an empty frame or a change in the size of the picture behind it.

## Build and purchase safety

- [x] **CLI-BUY-001**: When the player activates the name of a Build entry, the app shall open exact figures, contribution, milestones and effect details as applicable without spending Cycles.
- [x] **CLI-BUY-002**: The app shall accept a Build purchase only through the entry's price control.
- [x] **CLI-BUY-003**: While a Build purchase is offered, its row shall present the exact selected count, price and net effect of the whole batch under CLI-UI-002, CLI-UI-049 and CLI-UI-062.
- [x] **CLI-BUY-004**: While Overclock is active, Build shall show the active multiplier alongside the production gain derived from current before and after quotes under CLI-PLAY-006.
- [x] **CLI-BUY-005**: When batch selection is unlocked for ordinary purchases, Build shall offer one shared batch control collapsed to a labeled picker in short windows.
- [x] **CLI-BUY-006**: While Designs is open, the app shall show To build and Built in place of the batch control without changing the quantity kept for Build.
- [x] **CLI-BUY-007**: When a player enters To build, Designs shall list available designs in catalog order with their one-time prices, followed by the closed ones of CLI-UI-054.
- [x] **CLI-BUY-008**: When displaying a closed design in To build, the app shall show its effect and the required, owned and missing quantities for each prerequisite.
- [x] **CLI-BUY-009**: When a Designs list has no entries, the app shall say so in one line.
- [x] **CLI-BUY-010**: When a purchase press begins, the app shall bind it to the displayed machine, item, count and quote.
- [x] **CLI-BUY-011**: If the bound target, level count, price, eligibility or promised effect differs at release or execution for any reason other than the player's own purchases, then the app shall reject that press without spending and display the revised offer or reason.
- [x] **CLI-BUY-012**: When processing repeated purchase taps, the app shall revalidate each offer in execution order without buying a different number of levels than it showed.
- [x] **CLI-BUY-013**: While a design purchase is pending, the app shall disable further submissions of that purchase.
- [x] **CLI-BUY-014**: When an entry in the current To build list is built manually or automatically, the app shall retain it as an inert Built row until leaving that list, even if scrolled offscreen or inspecting its details.
- [x] **CLI-BUY-015**: When designs become eligible while To build is visible, the app shall leave every listed design at its place and append only those that were not listed before, until the player reenters the list.
- [x] **CLI-BUY-016**: While a purchase is being pressed, the app shall keep notices, unlocks and purchase feedback from moving another price under the touch.
- [x] **CLI-BUY-017**: When a purchase commits under CLI-SAVE-001, the app shall update the visible row and header without covering the balance.
- [x] **CLI-BUY-018**: When a player-initiated Build purchase commits, the app shall announce its item, quantity and resulting effect once to VoiceOver without announcing production ticks.
- [x] **CLI-BUY-019**: If a manual purchase fails, then the app shall show its reason at the original row with retry available only for a still-purchasable item.
- [x] **CLI-BUY-020**: When the player follows a shortage in To build, the app shall focus the corresponding Build part under CLI-NAV-009.
- [x] **CLI-BUY-021**: While Power is locked, Build shall offer ordinary purchases only in single levels.
- [x] **CLI-BUY-022**: When comparing purchase offers, the app shall compare the full quoted gain or resulting benefit independently of elapsed time, balance growth and display rounding, subject to CLI-BUY-011.
- [x] **CLI-BUY-023**: If the last entry of To build becomes Built during the visit, then Designs shall show the empty line without displacing retained rows.
- [x] **CLI-BUY-024**: If an unseen design is built automatically, then the app shall move its New marker to Built under CLI-UI-057.
- [x] **CLI-BUY-025**: When the player follows a design link from a return summary, the app shall resolve its ID to Built if installed or To build if still available.
- [x] **CLI-BUY-026**: When a tap on a repeatable purchase shows an offer that only the player's own later purchases changed, the app shall buy the same number of levels at their present price, or nothing without a warning if they cannot be paid any more.
- [x] **CLI-BUY-027**: When a purchase commits, the app shall work out only the purchased entry's offer before saving and draw the screen once after the last waiting purchase.

## Lab and research plans

- [x] **CLI-LAB-001**: While research is open, Machine shall link to Lab with available capacity and, if running, the earliest completion by project, level and remaining time, breaking ties in start order.
- [x] **CLI-LAB-002**: While Lab is visible, the app shall show one tile for each slot with its running level or as free, the plan summary and eligible projects under CLI-UI-022 and CLI-UI-026.
- [x] **CLI-LAB-003**: When Lab lists a project, its card shall hold the whole offer with the Start action, so that one tap on the price starts the displayed level.
- [x] **CLI-LAB-004**: When Start is activated, the app shall submit only the displayed project, next level and price once subject to current eligibility under ECO-SLOT-001 through ECO-SLOT-003 for rule 4.
- [x] **CLI-LAB-005**: When a completion, automatic start, capacity change or adoption alters an offer, the app shall refresh Lab and any open project detail from the same snapshot.
- [x] **CLI-LAB-006**: While Start is unavailable, its button shall read “Busy” exactly while no slot is free, “Max” at the last level and otherwise show the unaffordable price as inactive.
- [x] **CLI-LAB-007**: If the target, level, price, duration, benefit or eligibility changes between pressing Start and execution, then Lab shall require a fresh activation on the current project offer.
- [x] **CLI-LAB-008**: When a displayed research timer reaches zero, the app shall show completion only upon the corresponding simulation update.
- [x] **CLI-LAB-009**: When capacity falls under ECO-REB-011, Lab shall show all running levels with free slots equal to max(0, capacity − running levels) and a capacity block on Start exactly while no slot is free, subject to the other eligibility checks in CLI-LAB-004.
- [x] **CLI-LAB-010**: When a player selects Plan, Lab shall open the applicable editor under CLI-UI-023 or CLI-UI-044.
- [x] **CLI-LAB-011**: When editing a multi-project plan, the app shall offer keys to move a project earlier, move it later or remove it.
- [x] **CLI-LAB-012**: When a new eligible project opens, the app shall leave the saved plan unchanged until explicitly edited.
- [x] **CLI-LAB-013**: While a plan can hold only one project, the plan editor shall start with the cheapest open project unless a plan is set, show every open project as a choice of one, and put the touched project in place of the chosen one.
- [x] **CLI-LAB-014**: When the player saves a research plan or lets a project repeat, the app shall set a highest price above every price of that machine's rules and shall offer no price limit.
- [x] **CLI-LAB-015**: While a plan starts nothing only because of a highest price that was set before, the app shall say that an old price limit stops it and that saving the plan again helps.
- [x] **CLI-LAB-016**: When the first stage opens plans with several projects, the card of CLI-UI-028 (stages reached) shall not name them.

## Skill selection and availability

- [x] **CLI-TREE-001**: While the selected save uses rules without Skills, the Skills tab shall explain the need for compatible rules and the availability of offline play.
- [x] **CLI-TREE-002**: While the open save's rules lack Skills, the app shall hide the tree, reward goals, marks, skill counts and any prior node selection.
- [x] **CLI-TREE-003**: While the selected rules lack Skills, the app shall offer sync or a required app update in Skills only when applicable under CAT-DIST-001 and CAT-DIST-006.
- [x] **CLI-TREE-004**: When the player opens Skills, the app shall use the open save's rules without initiating migration.
- [x] **CLI-TREE-005**: When compatible rules are adopted, the app shall reevaluate the Skills tab in place from the adopted save.
- [x] **CLI-TREE-006**: While the skill tree is locked, the app shall reveal no branch contents.
- [x] **CLI-TREE-007**: While the open save uses rules 5 to 9 and the whole tree fits with places at least 44 points apart, and the card of any skill fits below it with its name, key, changed values and what it opens without scrolling, at the current text size outside accessibility sizes, Skills shall show the tree as one board without zoom or scrolling, with every branch growing out of a processor in the direction that the client design gives to its place in the catalog, and shall make the board lower before it uses the list of CLI-UI-086.
- [ ] **CLI-TREE-008**: While displaying the board, Skills shall draw a line bright if its skill is learned, dashed if its skill could be learned regardless of price, dim if it comes later and gray if the other choice closed it, shall mark with a plus each skill that the Insights in hand pay for now and the selected one with an outline, and shall say each state in words on the card and to VoiceOver.
- [x] **CLI-TREE-009**: While an unlocked tree is viewed at accessibility text sizes, Skills shall use the branch list of CLI-UI-086.
- [x] **CLI-TREE-010**: When a player inspects a skill in either layout, Skills shall update the selection and detail without spending Insights.
- [x] **CLI-TREE-011**: While comparing nodes on the board, Skills shall keep the detail area in place.
- [x] **CLI-TREE-012**: When the player follows a missing skill or project prerequisite, Skills shall focus the first missing skill on the way or the relevant Lab project under CLI-NAV-009.
- [x] **CLI-TREE-013**: When spendable Insights change under ECO-STEP-008, Skills shall recompute node affordability and exact shortfalls from the current balance.
- [x] **CLI-TREE-014**: When a player taps Learn for a single option or confirms a fork, the app shall submit the selected skill once at its quoted cost subject to CLI-UI-108.
- [x] **CLI-TREE-017**: While Skills is open, the header shall display the current spendable Insights under ECO-STEP-008.
- [x] **CLI-TREE-018**: If no paying step remains under the selected rules, then Skills shall omit the next award goal.
- [x] **CLI-TREE-019**: If the skills, values or availability of a swap change after its confirmation gesture begins, then Skills shall reject the original gesture without changing any skill.
- [x] **CLI-TREE-020**: If a skill or fork confirmation changes its skill IDs, cost, eligibility or forfeited alternative during activation, then Skills shall reject the original gesture without spending Insights.
- [x] **CLI-TREE-021**: When several skill states apply, Skills shall show the first applicable state in this order — learned, excluded by the chosen sibling, missing predecessor, unmet machine requirement, Insights shortfall, learnable.
- [x] **CLI-TREE-022**: The board shall draw exactly one line for each skill, from the skill or processor that opens it, and shall let no line pass behind another skill.
- [x] **CLI-TREE-023**: While a choice between two skills is shown, the board shall draw both larger, in a gold frame and with “or” between them, and shall write nothing between two paths that can both be learned.
- [x] **CLI-TREE-024**: When a player selects a skill that needs others first, the board shall light the lines and skills on the way to it, and the card shall state how many are missing, with it, and how many Insights they cost together.
- [x] **CLI-TREE-025**: When the key of such a card is tapped, Skills shall select the first missing skill on the way and learn nothing.
- [x] **CLI-TREE-026**: When a skill is selected, its card shall name what it opens, both skills of a choice, or that the path ends here.
- [x] **CLI-TREE-027**: While the step that opens a branch is not reached, the board shall show a lock and that step in place of the branch's name, and the card of each of its skills shall name the step.
- [x] **CLI-TREE-028**: When a new branch or step arrives with a catalog, the board shall leave every other branch in its place.
- [x] **CLI-TREE-029**: While the catalog in force has fewer than six branches, the board shall leave the free directions without a name.
- [x] **CLI-TREE-030**: While the open save uses rules in which no branch splits, Skills shall show the board of those rules with the places in a row.
- [x] **CLI-TREE-031**: When a card shows values before and after under CLI-UI-089, it shall write them in one line where they fit, shall leave out a value that reads the same before and after, and shall give the effect in words only if no value is left.
- [x] **CLI-TREE-032**: While a phone of 375 by 667 points is held upright at the default text size, Skills shall show the board of networks.1 with the whole card of every one of its skills below it.

### The tree of 90 skills

- [x] **CLI-TREE-033**: While the open save uses rules with more than one need for a place, Skills shall show the board with every skill at the point that the app's plan gives to its branch and place, whole when the page opens, with middles at least 37 points apart at full size on a page 377 points wide.
- [x] **CLI-TREE-034**: If the catalog has a branch or a place that the plan does not know, then Skills shall show the branch list of CLI-UI-086.
- [x] **CLI-TREE-035**: The board shall draw an ordinary skill as a square, a big one as a circle, the two sides of a choice on one plate and a skill with levels as a crown, and shall draw a picture for each of the 90 skills of tree.1 that no other skill has.
- [x] **CLI-TREE-036**: The board shall tell the states learned, payable now, open but too expensive, later, not open yet, closed by the other side and selected apart by shape, plus and line as well as by color, as the client design lists them.
- [x] **CLI-TREE-037**: The board shall draw one line from each needed place to the one that needs it, straight or at 45 degrees, and no line shall cross another or pass behind a skill.
- [x] **CLI-TREE-038**: When two fingers move apart or together on the board, Skills shall change its size between the whole tree and 2.2 times that, around the point between them.
- [x] **CLI-TREE-039**: While the tree is larger than the page, one finger shall move it, no further than to its edge, and a touch that moves less than 8 points shall count as a tap.
- [x] **CLI-TREE-040**: When the key at the end of the top row or a double tap on the board is used, Skills shall go to twice the size around the selected skill or the touched point, and from any larger size back to the whole tree.
- [x] **CLI-TREE-041**: When the board is tapped, Skills shall select the nearest skill within 24 points at every size, and shall not move the board.
- [x] **CLI-TREE-042**: While the board is at least 1.6 times its whole size, it shall show the names of the skills below them, and otherwise those of the branches.
- [x] **CLI-TREE-043**: The card shall keep one height in every state and show the name, what the skill does or changes for this machine, one line for its state, and one key. Beside it, a learned skill that brings a setting shall keep the key that leads there.
- [x] **CLI-TREE-044**: While a skill is selected that needs others or Insights that are missing, the card shall state how many skills and how many Insights are missing, or the step that opens it, and its key shall select the first missing skill on the way without learning it.
- [x] **CLI-TREE-045**: When a skill needs two places, the way to it shall hold every missing skill of both, and of an undecided choice the cheaper side, the first on equal prices.
- [x] **CLI-TREE-046**: When a skill was learned and another one can be paid, the key of the card shall become Next after a quarter of a second in which it takes no tap, and shall select the nearest skill that can be paid.
- [x] **CLI-TREE-047**: While a skill with levels is selected, the card shall show its level, what all levels give together and the price of the next one.
- [x] **CLI-TREE-048**: The app shall keep the selected skill for each save on this device.
- [ ] **CLI-TREE-049**: While Reduce Motion is on, the board shall change its size and place at once, and learning shall change only colors.
- [x] **CLI-TREE-050**: At accessibility text sizes Skills shall show the branch list, and VoiceOver shall read the skills of the board branch by branch in the order in which they open, each with name, effect, state, price and way.
- [x] **CLI-TREE-051**: The header of Skills shall state the number of learned skills without a total.
- [x] **CLI-TREE-052**: While a phone of 375 by 667 points is held upright at the default text size, Skills shall show the whole board of tree.1 with the whole card of every one of its skills below it.
### Perks

- [x] **CLI-PERK-001**: While the open save's rules have perks, Skills shall show the two keys Tree and Perks above the page, before the step that opens the first perk with the key Perks gray and the stage of that step below its name, and otherwise only the tree.
- [x] **CLI-PERK-002**: While the tree is shown beside perks, the key Perks shall show how many perks can be paid now, and nothing if none can.
- [x] **CLI-PERK-003**: The page Perks shall show every perk of the catalog in its order, two in a row, each with its picture, name, level, highest level if it has one, and its effect now and with the next level.
- [x] **CLI-PERK-004**: The card of a perk shall show the first of these that holds: the stage that opens the perk, that it has its last level, the stage that opens its next level, or the price of the next level, dim while it cannot be paid.
- [x] **CLI-PERK-005**: When a player taps the price of a perk, the app shall submit learn once at the shown price without a further question, and shall refuse the tap if that price has changed since it was shown.
- [x] **CLI-PERK-006**: The card of a perk shall keep its height in every state.
- [x] **CLI-PERK-007**: While a phone of 375 by 667 points or larger is held upright at the default text size, the page Perks shall show all ten perks of perks.1 without scrolling.
- [x] **CLI-PERK-008**: At accessibility text sizes the page Perks shall show the perks in one column that scrolls.
- [x] **CLI-PERK-009**: VoiceOver shall read each perk as one element with its name, level, effect now and next, and price or what is missing, and shall buy a level as its action.
- [x] **CLI-PERK-010**: The number of learned skills in the header and the board of Skills shall leave perks out.
- [x] **CLI-PERK-011**: While the open save is the same, Skills shall return to the page, Tree or Perks, that was shown last.
- [x] **CLI-PERK-012**: If the catalog has a perk that the app has no picture for, then the page shall show it with a plain picture.
- [x] **CLI-PERK-013**: When a stage opens perks or a new one, what the app says about that stage shall name them.
- [x] **CLI-PERK-014**: When the gray key Perks is tapped, Skills shall show the page of perks with the stage that opens each, and shall buy none.
### Daily

- [x] **CLI-DAILY-001**: While the open save uses rules of version 11 and has reached the step that opens Daily without having started it, the app shall submit startDaily once by itself, with the seconds from now to the next Monday, midnight, in the calendar day and time zone of the device.
- [x] **CLI-DAILY-002**: The page of tiles shall show in the row of Daily its name, one square for each goal of today, bright if it is finished, and how many are finished, such as 2 of 5 today.
- [x] **CLI-DAILY-003**: While Daily is closed, its row shall be gray and name the stage that opens it.
- [x] **CLI-DAILY-004**: The page Daily shall show every goal of today in the order of the save, with its picture, what to do in words, how much is done of how much, and what a goal pays now.
- [x] **CLI-DAILY-005**: While a goal is finished, its row shall show a check mark in place of the key, and VoiceOver shall say Done.
- [x] **CLI-DAILY-006**: When a player taps the key to swap a goal, the app shall submit swapGoal once without a question, and the new goal shall stand at the same place.
- [x] **CLI-DAILY-007**: While no other kind is on offer, the keys to swap shall be gone without moving anything.
- [x] **CLI-DAILY-008**: The page shall show the week as six rows of five squares, one filled for each goal finished this week, with each prize at the square that brings it.
- [x] **CLI-DAILY-009**: A prize shall show what it pays, before it is earned at its present worth and afterwards the fixed amount, and shall stand out while it waits.
- [x] **CLI-DAILY-010**: When a player taps a waiting prize, the app shall submit openPrize once, show what it paid and then show the prize as taken.
- [x] **CLI-DAILY-011**: The page shall say how long it is until new goals and until a new week.
- [x] **CLI-DAILY-012**: While a phone of 375 by 667 points or larger is held upright at the default text size, the page Daily shall show all goals and the whole week without scrolling, and at accessibility sizes it shall scroll.
- [x] **CLI-DAILY-013**: When a goal, a prize or the day changes, every row and square of the page shall keep its size and place.
- [x] **CLI-DAILY-014**: When a goal is finished while the app is open, the app shall say so once in the line for messages with what it paid, and likewise when a new week pays the prizes that were not opened.
- [x] **CLI-DAILY-015**: When a return summary covers an absence in which goals were finished or a week paid prizes, the app shall say in one line how many goals and what they paid, and in one line what the prizes of the week paid.
- [x] **CLI-DAILY-016**: VoiceOver shall read each goal as one element with what to do, how far it is and what it pays, and swap it as its action, and shall read the week as one element with the number of goals and one element for each prize.
- [x] **CLI-DAILY-017**: If the catalog has a kind of goal that the app has no words for, then the page shall show it with the name that the catalog gives it and a plain picture.
- [x] **CLI-DAILY-018**: The app shall send no notification about Daily.

### Season

- [x] **CLI-PASS-001**: The page of tiles shall show in the row of Season its name, the name of the season, the level, the days left and a bar with the share of the levels that were reached.
- [x] **CLI-PASS-002**: While no season runs, the row of Season shall be gray and name the stage that opens the season.
- [x] **CLI-PASS-003**: While a season runs and Daily is open, the pages Daily and Season shall both show the two keys Daily and Season at their top, and a tap on one shall show its page.
- [x] **CLI-PASS-004**: While a prize of Daily or a reward of the season waits, the key of its page shall carry a mark in shape and text while the other page is shown.
- [x] **CLI-PASS-005**: The head of the page Season shall show the name of the season in its color, the level, how far the present level or reward is, and the days until the season ends, where rule 12 takes one square for each goal and the number of goals that are left, and shall stay in place while the list scrolls.
- [x] **CLI-PASS-006**: The page shall show one row for each level in one direction from top to bottom, with its number, its reward and a line that is filled up to the present level.
- [x] **CLI-PASS-007**: A reward that is not reached shall show what it would pay now, one that waits its fixed amount and the word Collect, and a taken one a check mark and its kind.
- [x] **CLI-PASS-008**: When a player taps a waiting reward, the app shall submit collectPass once, say in one line what all rewards paid together and show them as taken.
- [x] **CLI-PASS-009**: After the last level the page shall show below it a row for each further reward that waits and one for the next.
- [x] **CLI-PASS-010**: When the page opens, its list shall show the first reward that waits, or else the present level, and when something is collected or a goal is finished, the list shall keep its place.
- [x] **CLI-PASS-011**: When a goal that is finished while the app is open completes a level, the line of CLI-DAILY-014 (goal done) shall also name the level, and when a new week pays rewards of the season or ends it while the app is open, the app shall say each once in the same place.
- [x] **CLI-PASS-012**: When a return summary covers an absence in which levels were reached, a week paid rewards or a season ended, the app shall say in one line which level was reached, in one line what the rewards paid, and in one line which season ended.
- [x] **CLI-PASS-013**: While the save has medals, Profile shall show one for each in the color of its season, with its name for VoiceOver, and otherwise no place for them.
- [x] **CLI-PASS-014**: VoiceOver shall read the head as one element, and each row as one element with its level, its reward and whether it waits, was taken or comes later.
- [x] **CLI-PASS-015**: The app shall take the name, the colors, the length, the levels and the rewards of a season only from the catalog, so that a season which the app has never seen looks and works like every other without a new app, and shall draw it in the colors of Insights if the catalog's cannot be read.
- [x] **CLI-PASS-016**: The app shall send no notification about a season, and the page shall offer nothing to buy while the rules have no paid lane.
- [x] **CLI-PASS-017**: When a new list brings seasons to a save that has reached the step that opens them, the explanation of the new rules shall say that the Hub has a season now.

### XP

- [ ] **CLI-XP-001**: While a season runs that fills with XP, the app shall show a bar 4 points high at the lower edge of the counters on every tab, in the color of the season, with the share of the present level that is done.
- [ ] **CLI-XP-002**: When XP comes while the app is open, the app shall show it as “+40 XP” over the portrait, and shall not do so for time away.
- [ ] **CLI-XP-003**: While such a tag is shown, the app shall add further XP to its number, and shall remove the tag 1.2 seconds after the last of it came.
- [ ] **CLI-XP-004**: When a return summary covers an absence that brought XP to an open season, the app shall say in one line how much, with the level if one was reached.
- [ ] **CLI-XP-005**: The bar and the tag shall move nothing, take no taps and be silent for VoiceOver, which announces only a new level.
- [ ] **CLI-XP-006**: The head of the page Season shall show a bar with the XP of the present level and the number that it takes, such as “120 / 200 XP”, with words that can be read on both parts of the bar.
- [ ] **CLI-XP-007**: The page shall have below its head the key “Playing earns XP”. Its list shall be closed each time the page opens, open with a tap, and close with a second tap, a tap beside it or by leaving the page.
- [ ] **CLI-XP-008**: The list shall name each deed that the catalog lists and that the player can do now, in the catalog's order, with its XP and the number of deeds it takes, and leave out those whose step is not reached, those that cannot happen any more, and Challenges once all are done.
- [ ] **CLI-XP-009**: The open list shall lie over the levels, so that the head, the key and the levels keep their places, and shall scroll where it does not fit.
- [ ] **CLI-XP-010**: While the save has not reached the step that opens the season, the app shall show neither the bar nor a tag, and the row and the page of Season shall name that step.
- [ ] **CLI-XP-011**: While a season runs and Daily is not open, the page shall show the whole length of the season as the time that is left, and no keys to Daily.
- [ ] **CLI-XP-012**: When a new list makes XP fill the seasons of a save that has one, the explanation of the new rules shall say that everything fills the season now and that the level and the rewards stayed the same.

### What the new skills show elsewhere

- [x] **CLI-NEW-001**: While a purchase brings free parts, its button shall state the parts that it brings in all at the price of those that are paid, and Next shall buy as many as bring the part to its next doubling with the free ones.
- [x] **CLI-NEW-002**: While a machine has free levels, each open upgrade shall show their number beside its level.
- [x] **CLI-NEW-003**: When gifts of skills arrive while the app is open, it shall tell them in one message with what caused them and the Cycles, and the return summary shall give all gifts of an absence in one line.
- [x] **CLI-NEW-004**: While a machine has a skill that raises burn and Overclock runs, the Overclock key shall show three marks, of which as many are lit as steps are reached.
- [x] **CLI-NEW-005**: While a machine has a skill that raises orderNow, Machine shall offer one key that places an order, off while the order would buy nothing, and shall say in one message afterwards how many things it bought.
- [x] **CLI-NEW-006**: While a machine has three slots for projects or jobs, Lab and Jobs shall show all three without scrolling at the default text size on every supported phone.
- [x] **CLI-NEW-007**: While a machine has a skill that raises stampPay, Jobs shall show as many marks as jobs belong to one round, those of finished ones filled, and shall say when the next one pays double.
- [x] **CLI-NEW-008**: While a machine has a skill that raises anyFace, touching the face of an offer shall open a choice of every companion, and the job shall start with the chosen one.
- [x] **CLI-NEW-009**: While a machine has a skill that raises alsoTrains, an offer and a running job shall name the second companion.
- [x] **CLI-NEW-010**: While a machine has a skill that raises ownTasks, Jobs shall show every running job that belongs to a companion.
- [x] **CLI-NEW-011**: While a machine has a skill that raises bothResults, the result of a pair that was not chosen shall show the value that it gives.
- [x] **CLI-NEW-012**: While a machine has a skill that raises homeLeaders, Outposts shall name in one line the companions at home and their share.
- [x] **CLI-NEW-013**: While three places for universes are open, the card of Universes shall show three running ones and the next pair without scrolling on every supported phone.
- [x] **CLI-NEW-014**: The app shall show nothing of this section before the skill that brings it is learned, except that the card of the skill says it.
- [x] **CLI-NEW-015**: When universes or stars pay Insights, their message and the return summary shall state them.

## Editors and automatic orders

- [x] **CLI-EDIT-001**: When a plan or profile editor opens, the app shall hold only one draft bound to its owner and starting values, including the machine for gameplay edits.
- [x] **CLI-EDIT-002**: If a request to leave an editor, including opening a second editor, would discard unsubmitted changes, then the app shall require a choice to keep editing or discard before proceeding.
- [x] **CLI-EDIT-003**: When the player chooses to discard edits, the app shall continue to the requested destination without submitting the draft.
- [x] **CLI-EDIT-004**: When the player chooses to keep editing, the app shall retain the draft and its focus.
- [x] **CLI-EDIT-005**: The app shall commit a plan or profile draft only on its explicit Save or Confirm action.
- [x] **CLI-EDIT-006**: While a local editor submission is pending, the app shall prevent repeated confirmation or discard of the submitted draft as if still unsubmitted.
- [x] **CLI-EDIT-007**: If a recoverable editor write fails while its owner and binding remain valid, then the app shall retain the draft for explicit retry with a visible error and the previous committed state intact.
- [x] **CLI-EDIT-009**: When the app enters the background without terminating, the app shall retain unfinished drafts in memory.
- [x] **CLI-EDIT-010**: When relaunching after termination, the app shall restore only committed editor values.
- [x] **CLI-EDIT-011**: When adopted state changes plan eligibility, the app shall refresh the plan editor against the current machine.
- [x] **CLI-EDIT-012**: If an adoption invalidates an editor, then the app shall close it with an explanation without submitting its draft.
- [x] **CLI-EDIT-013**: If adopted plan values change while edits still differ from committed values, then the editor shall show the current and proposed values for a new explicit choice.
- [x] **CLI-EDIT-019**: When the app enters the background, the app shall close active time under CLI-TIME-003 whatever is being edited or saved, subject to CLI-TIME-004 if the marker cannot be persisted.
- [x] **CLI-EDIT-024**: When a player explicitly retries a failed editor write still valid under CLI-EDIT-007, the app shall treat the retry as a new attempt after the prior failure is known.
- [x] **CLI-EDIT-027**: While a local editor write is outstanding, the app shall defer requested navigation out of that editor until success or return control to the editable draft on failure.
- [x] **CLI-EDIT-028**: If adopted state makes a project in an otherwise valid plan draft unavailable, then the app shall flag that entry and block Save until the player removes it or reloads the current plan.

## The Hub

- [x] **CLI-HUB-001**: When the Hub tab is opened, the app shall show the page of tiles, also if a page of a system was open when the Hub was left.
- [x] **CLI-HUB-002**: The page of tiles shall show one tile each for Jobs, Challenge, Breakthroughs, Automation, Companions and Outposts, in this order and two in a row, and Universes and the key of CLI-RANK-001 in a lower row below them, and Daily and then Season over the full width in rows of their own below that, and shall leave each at its place whatever its state.
- [x] **CLI-HUB-003**: While a system is closed, its tile shall be gray and name the stage, step, Challenge or tab that opens it.
- [x] **CLI-HUB-004**: While the open save uses rules before rule 5, the tiles for Jobs, Challenge and Breakthroughs, while it uses rules before rule 7 the tile for Companions, while it uses rules before rule 8 the tile for Outposts, while it uses rules before rule 9 the tile for Universes, while it uses rules before rule 11 the one for Daily, and while it uses rules before rule 12 the one for Season, shall say that they come with the next sync, or with an app update if the app cannot use the active rules.
- [x] **CLI-HUB-005**: While jobs run, the Jobs tile shall show the time left of the one that ends first and a bar with its share done.
- [x] **CLI-HUB-006**: While a Challenge runs, its tile shall show the time left and a bar with its share done, and shall say Done once no Challenge is left.
- [x] **CLI-HUB-007**: The Breakthroughs tile shall show how many are chosen of how many there are, the Companions tile the faces of those who are here with the outline of the next one and the steps until it comes, the Outposts tile the five places with the one that reaches its next stage first and the longest time until then, the Universes tile the age that is reached first with its time, and the Automation tile On while an order switch is on, automatic jobs are on with their skill learned, or a learned skill starts Overclock by itself, and otherwise Off.
- [x] **CLI-HUB-008**: While a job slot is free and jobs are open, a Breakthrough can be chosen, a companion has not been met under CLI-MATE-004 (card opened), a result of a pair can be chosen and paid, a place for an outpost can be opened and paid, the first universe can be started, a full star waits for a choice, a prize of Daily waits, or a reward of the season waits, the tile of that system shall carry the word READY and no other tile shall.
- [x] **CLI-HUB-009**: When the state, line or mark of a tile changes, the page shall keep the size and place of every tile.
- [x] **CLI-HUB-010**: When a tile is tapped, the app shall open the page of that system with a key back to the tiles, and shall say on the page of a closed system in one sentence what it does and what opens it.
- [x] **CLI-HUB-011**: The card at the top of the page of tiles shall name the next stage, or an earlier step if one opens a branch, and show what it brings: the system, section or branch that it opens, otherwise the companion that comes with it, or otherwise its production factor. It shall show one mark for each stage, lead to the list of stages, and once none is left show the running star with its fifteen lines as marks and the next age of its universe, or under rules without universes say that every stage is reached.
- [x] **CLI-HUB-012**: While the default text size is used, the page of tiles shall show everything above the row of Season without scrolling on a phone of 375 by 667 points or larger, and at accessibility sizes it shall use one column.
- [x] **CLI-HUB-013**: While the installed rules have a system that the app does not know, the Hub shall leave it out without an empty tile.
- [x] **CLI-HUB-014**: While jobs are open, Machine shall split the row of the Lab shortcut into two equal keys and show in the second one Breakthrough while one can be chosen that the player has not seen on its page yet, otherwise Meet with the name of the first companion that has not been met, otherwise Open with the name of the first place whose outpost can be opened and paid, otherwise Start a universe while the first one can be started, otherwise Choose a job while a slot is free, otherwise Breakthrough while one can be chosen, otherwise the names of a pair whose result can be chosen and paid, and otherwise the time left of the job that ends first.
- [x] **CLI-HUB-015**: While a phone of 375 by 667 points is held upright at the default text size, Machine shall show its name, progress, picture, message line, Overclock with its time, the Lab shortcut and the key of CLI-HUB-014 without scrolling and without cutting a word.

## Jobs, Challenge and Breakthroughs on screen

- [x] **CLI-JOB-001**: While Jobs is open, the app shall show one tile for each slot with the name, time left and pay of its job, or as free, and one more tile for the job of a companion that has one.
- [x] **CLI-JOB-002**: While Jobs is open, the app shall show the three jobs on offer in the order short, medium, long, under rule 7 by the kinds whose stage is reached, each with its name, the longest time it takes, what it pays with every bonus, lab time in words as lab time, and, before its kind is done, its Insights, all from the engine's quote, also while no slot is free.
- [x] **CLI-JOB-003**: When Start is tapped, the app shall start exactly the job shown, as one decision, without asking.
- [x] **CLI-JOB-004**: While no slot is free and no companion is there, every Start key shall read Busy and start nothing.
- [x] **CLI-JOB-005**: If the kind is no longer on offer, no slot is free or its pay has fallen between touch and execution, then the app shall start nothing and show the present offer, and it shall start the job if only its pay has risen.
- [x] **CLI-JOB-006**: The app shall work out the time left of a job from its remaining work and the work that a second adds at present without Overclock (ECO-TASK-005), rounded up.
- [x] **CLI-JOB-007**: While Jobs is open, the app shall show every kind as a symbol, with a check and for VoiceOver the count on each that was done.
- [x] **CLI-JOB-008**: When a job finishes while the app is open, the app shall name it and what it paid in one message outside the layout, and announce it once to VoiceOver.
- [x] **CLI-JOB-009**: When a further slot opens or the skill for automatic jobs is learned, the app shall show it on this page without moving the offers under a touch.
- [x] **CLI-JOB-010**: While a Challenge is known to the rules, its page shall show its name, its share done, the time left at present normal production, that jobs and Overclock speed it up, and the Breakthroughs that it leads to.
- [x] **CLI-JOB-011**: When a Challenge has finished, its page shall show it as done.
- [x] **CLI-JOB-012**: While a Breakthrough can be chosen, its page shall show one card for each on offer with its effect and every value that it changes now before and after, from the engine's quote.
- [x] **CLI-JOB-013**: When Choose is tapped, the app shall ask once, naming the Breakthrough and, while the rules know a further Challenge, that the others come back with it, or otherwise that a later update brings the next choice, before it records the choice.
- [x] **CLI-JOB-014**: If the Breakthroughs on offer change between touch and confirmation, then the app shall choose nothing and show the present offer.
- [x] **CLI-JOB-015**: While no Breakthrough can be chosen, its page shall show the chosen ones with their effect and the others with the Challenge that brings the next choice, or that a later update brings it while the rules know no further Challenge.
- [x] **CLI-JOB-016**: When a Challenge finishes while the app is open, the app shall name it and say that a Breakthrough can be chosen in one message outside the layout, and announce it once to VoiceOver.
- [x] **CLI-JOB-017**: When a job or Challenge finishes during a zoom, a card or another short message, the app shall show its message after that one, and shall join the messages of several jobs into one with their number and total pay.
- [x] **CLI-JOB-018**: When a job has been started, the Start keys shall accept no touch that began before the new offers were shown or within half a second after.
- [x] **CLI-JOB-020**: While a companion is there, the app shall show with each job, running or on offer, the face and name of the companion that it trains, and with each offer the level that it reaches if this job brings one, with a bar of its lessons before and after.
- [x] **CLI-JOB-021**: While a companion is there and no slot is free, the key of an offer shall read Do next and record it as the next job with the companion shown, replacing an earlier choice without asking, and the offer chosen shall read Up next.
- [x] **CLI-JOB-022**: When a job is started or chosen as the next one while a companion is there, the decision shall name the companion that the app showed at the touch.
- [x] **CLI-JOB-023**: When a finished job brings a companion to a new level, its message shall say so.
- [x] **CLI-JOB-024**: While there is an outpost that a job on offer would push according to the engine's quote, the offer shall show the symbol of its place and name it to VoiceOver, without changing the height of the row.
- [x] **CLI-JOB-025**: If jobs that finished together paid more lab time than the engine keeps (ECO-NUM-010), then the app shall count it as that much and shall go on.
- [x] **CLI-JOB-019**: While lab time is left over, Lab shall show how much there is and that the next project uses it, and the message of a job that paid lab time while no project ran shall say that it is kept.

## Companions on screen

- [x] **CLI-MATE-001**: While Companions is open, the app shall show the nine companions in five columns whose places never change, the two of a pair above each other, with face, name and level for each that is here and a sign while a job trains it.
- [x] **CLI-MATE-002**: While companions are still to come, the page shall show the next one as an outline with the number of steps until it comes, and later ones as fainter outlines that carry no word and that VoiceOver leaves out.
- [x] **CLI-MATE-003**: When a face is tapped, the card shall show the name, level, the one effect with its present number from the engine's quote and the share of the way to the next level of that companion, without changing the save.
- [x] **CLI-MATE-004**: When the card of a companion is shown for the first time on this device, the app shall remember for this save that it has been met.
- [x] **CLI-MATE-005**: When Companions is opened, the app shall choose the first companion that has not been met, otherwise the first of a pair whose result can be chosen, otherwise the one chosen last in this session, and otherwise the first that is here.
- [x] **CLI-MATE-006**: While a pair is complete and has no result, the card of either companion shall show both results, each with its effect, its value and a key with its price in Insights, and shall leave the key off while the Insights do not suffice.
- [x] **CLI-MATE-007**: When a result is to be chosen or exchanged, the app shall ask once, naming the result and saying that each new stage allows one exchange, before it records the choice.
- [x] **CLI-MATE-008**: While a pair has a result, the card shall show it with its value, and while an exchange is free it shall offer the other one without a price.
- [x] **CLI-MATE-009**: If the results on offer, their price or the free exchange change between touch and confirmation, then the app shall choose nothing and show the present offer.
- [x] **CLI-MATE-010**: While a companion is here, its card shall show the line that the design gives to its level and its pair, decided from the save alone.
- [x] **CLI-MATE-011**: When a companion arrives while the app is open, the app shall open no window, change no tab and disable no control.
- [x] **CLI-MATE-012**: When companions arrived during an absence, the return summary shall name them in one line that leads to Companions, and those that reached a level in another.
- [x] **CLI-MATE-013**: When a stage card belongs to a stage whose first step brings a companion, the card shall name that companion.
- [x] **CLI-MATE-014**: While the default text size is used, the page Companions shall fit without scrolling on every supported phone, and at accessibility sizes it shall show one column with the two of a pair together.
- [x] **CLI-MATE-015**: The app shall tell the nine faces apart by shape alone, at 24 and at 12 pixels, and draw them on a tile with a contrast of at least 7 to 1.

## Outposts on screen

- [x] **CLI-POST-001**: While Outposts is open, the app shall show the five places of the active rules on a route whose places never change, each with its name and with one mark for each stage of a layer, reached marks, the next one and later ones told apart by brightness.
- [x] **CLI-POST-002**: While an outpost grows in a later layer, its place shall show the marks of the first layer as reached and those of the present layer in a ring of their own.
- [x] **CLI-POST-003**: When a place is tapped, the card below the map shall show that place without changing the save, the height of the card or the place of anything on the map.
- [x] **CLI-POST-004**: While the chosen place is not open yet, its card shall name the stage that opens it, and while it can be opened its card shall say what an outpost is and offer the key to choose its leader.
- [x] **CLI-POST-005**: While the chosen place has an outpost, its card shall show the picture of the stage reached, its name, the leader, the next stage with the longest time until then, the factor for production and what the leader adds, the last three from the engine's quote.
- [x] **CLI-POST-006**: When the card of an outpost comes into view and this device last showed an earlier stage of it, the picture shall pass once from that stage through all later ones to the present one, 0.4 seconds for each but at least two and at most five seconds, and a touch on it shall end the passage.
- [x] **CLI-POST-007**: When an outpost climbs while its card is visible, the picture shall pass to the new stage, its mark shall light up and the shown factor shall change, all without a touch.
- [x] **CLI-POST-008**: While Reduce Motion is on, the picture of an outpost shall change without a zoom.
- [x] **CLI-POST-009**: While an outpost is finished and no later layer is open, its card shall say that it is complete and show no time.
- [x] **CLI-POST-010**: While a leader is chosen, the app shall show all nine companions with those that lead marked by the symbol of their place, and for the chosen one what it would add now and with a finished outpost, and that it still helps at home.
- [x] **CLI-POST-011**: When the key to send a companion is tapped, the app shall open the outpost with that companion at the price shown, return to the map and show the new outpost, and while the Insights do not suffice it shall leave the key off.
- [x] **CLI-POST-012**: While a change of leader is free, the card of an outpost shall offer it without a price, and a companion that leads another place shall be offered as a swap that names both places.
- [x] **CLI-POST-013**: If the place, the price, the leaders or the free change differ between touch and decision, then the app shall open and change nothing and show the present offer.
- [x] **CLI-POST-014**: The card of an outpost shall show the leader's first line at its first stage, the leader's last line once the outpost has finished its first layer, and in between the first message that the machine has for the stage reached.
- [x] **CLI-POST-015**: When outposts climbed during an absence, the return summary shall say in one line how many new stages they reached, name those that finished, and lead to Outposts.
- [x] **CLI-POST-016**: When a stage card belongs to a stage whose first step opens a place for an outpost, the card shall name that place.
- [x] **CLI-POST-017**: While the default text size is used, the page Outposts and the choice of a leader shall fit without scrolling on every supported phone, and at accessibility sizes the map shall be a list in the order of the route.
- [x] **CLI-POST-018**: VoiceOver shall read the places in the order of the route, each with its name, stage, leader and time, or with what opens it.
- [x] **CLI-POST-019**: The app shall remember for each save and outpost on this device which stage it has shown last.

## Universes on screen

- [x] **CLI-UNI-001**: While Universes is open, the app shall show the laws of the active rules as points of a star at places that never change, each with its symbol, its name and what it raises, and a closed one with the stage that opens it instead.
- [x] **CLI-UNI-002**: The star shall show the line of every pair of open laws and tell a complete one, one of a running universe with its share done, the next one and one that is still open apart by thickness and pattern as well as by color.
- [x] **CLI-UNI-003**: While all five lines of a law are complete in this star, its point shall be filled and say that its gift counts twice.
- [x] **CLI-UNI-004**: While full stars have been given to a law, its point shall show a small star with their number.
- [x] **CLI-UNI-005**: The card below the star shall have the same height in every state and show each running universe with its two laws, the next age, the time until then and a bar for the present age, a place that is still closed with the stage that opens it, and the pair that comes next with the factor that it will bring.
- [x] **CLI-UNI-006**: The app shall take the age of a universe from the share of its amount alone, with the ages Life, Fire, Cities, Electricity, Computers and Complete at 10^-12, 10^-9, 10^-6, 10^-4, 10^-2 and 1, and shall fill the bar of an age by the logarithm of the share, from 10^-15 on for the first one.
- [x] **CLI-UNI-007**: The app shall work out the time to an age from normal production without Overclock and leave it out if it is longer than a day, except for the last age.
- [x] **CLI-UNI-008**: When an open point is touched, the app shall make it and the point touched before it the next pair, or it and its first free partner in catalog order if that line is taken, and shall save the choice with the number of the next universe without asking.
- [x] **CLI-UNI-009**: When a point is touched, the line below the rows shall name the law with what it raises, the stage that opens it, or that all five are done, and touching a closed point or one without a free line shall change nothing in the save.
- [x] **CLI-UNI-010**: While no universe has begun, the page shall show the engine's proposal as the pair, say in one sentence what a universe is and what makes it grow, and offer one key that starts it.
- [x] **CLI-UNI-011**: When a running universe is touched in the card, the middle of the star shall show its world and the line below the rows its words, and the page shall open with the universe that reaches its next age first.
- [x] **CLI-UNI-012**: The app shall draw a world from its two laws, its age and the law chosen last alone, so that the same universe looks the same on every device and each of the six ages and each law changes at least 1% of its pixels.
- [x] **CLI-UNI-013**: The words of a world shall come from its first law up to the age Cities and from its second one after that, shall be System started. Awaiting instructions. from the age Computers on, and shall fit in one line at the default text size.
- [x] **CLI-UNI-014**: While a machine has more full stars than chosen laws, the page shall show the full star, its factor and a universe that runs, and offer every law of the rules with what the choice would change from the engine's quote, with none chosen in advance.
- [x] **CLI-UNI-015**: When the key of a full star is tapped, the app shall ask once and name the law and that it stays, and shall choose it only after that.
- [x] **CLI-UNI-016**: If the number of the next universe, the free lines or the laws to choose from differ between touch and decision, then the app shall choose nothing and show the present state.
- [x] **CLI-UNI-017**: When the page opens and lines were lit since this device last showed the star, the page shall light them one after the other in the order of their numbers within at most five seconds, and a touch shall end that.
- [x] **CLI-UNI-018**: When a universe ends while the page is visible, its line shall close, its row shall show the factor for three seconds and the next universe shall follow in the same place, all without a touch.
- [x] **CLI-UNI-019**: While Reduce Motion is on, the world shall stand still and nothing on the page shall play again.
- [x] **CLI-UNI-020**: While the default text size is used, the page Universes shall fit without scrolling on every supported phone with points of at least 44 points, and at accessibility sizes the star shall be a list of the laws in catalog order.
- [x] **CLI-UNI-021**: VoiceOver shall read each law with what it raises, how many of its five lines are complete, what opens it, and whether it runs or comes next, and each universe with its two laws, its next age and the time.
- [x] **CLI-UNI-022**: The title of the page shall say how many of the fifteen lines are complete, and from the second star on which star it is.
- [x] **CLI-UNI-023**: When universes ended during an absence, the return summary shall say in one line how many, or that a star is full, and lead to Universes.
- [x] **CLI-UNI-024**: When universes end while the app is open, the app shall tell it in one message with the laws and the factor, or with their number if there are several, in the place of other short messages.
- [x] **CLI-UNI-025**: When a stage card belongs to a stage that opens the first universe, a law or a second place, the card shall say so.
- [x] **CLI-UNI-026**: While a universe runs and the scene of an Infinite stage is shown, the scene shall show the world that reaches its next age first at its fixed place with a ring for the present age, without covering the machine's picture or reacting to touch, and VoiceOver shall name it with the picture.
- [x] **CLI-UNI-027**: When this device reaches the last step of the last stage of rules with universes, Machine shall play the ending once as soon as it is in sight, from the last screen to the last message, in at most eight seconds. A touch shall go to its end, and the next one shall lead back.
- [x] **CLI-UNI-028**: When a save has reached that step on another device or before this app was installed, the app shall not play the ending by itself, and Machine log shall offer it on every device from that step on.
- [x] **CLI-UNI-029**: The app shall remember for each save on this device how many universes it has shown and whether the ending has played.
- [x] **CLI-UNI-030**: While the last step is reached, the scene shall be the first room, and the line below the picture the words of the world that the scene shows.
- [x] **CLI-UNI-031**: No text on the screen shall call anything a law, a line, an age or a heart.

## Automation on one page

- [x] **CLI-AUTO-001**: The app shall offer the settings for what the machine does by itself only on the Automation page of the Hub, and the card of a skill that brings one of them shall lead there once it is learned.
- [x] **CLI-AUTO-002**: While the player has Automatic orders, the page shall offer a switch each for parts, upgrades and designs, and a reserve of 0, 10, 25, 50 or 75%.
- [x] **CLI-AUTO-003**: While the player has the skill for automatic jobs, the page shall offer a switch for the next job.
- [x] **CLI-AUTO-004**: While the player has a skill that starts Overclock by itself, the page shall state its interval.
- [x] **CLI-AUTO-005**: While no learned skill brings a setting, its row shall be closed, name the skill that does and lead to it in Skills.
- [x] **CLI-AUTO-006**: When a setting is tapped, the app shall record it at once as one decision with every other setting unchanged, without a draft or a key to finish.
- [x] **CLI-AUTO-007**: The page shall show each setting as it is saved. If a tap cannot be saved, then it shall show the saved value again with a message outside the layout.
- [x] **CLI-AUTO-008**: When settings are tapped in quick succession, the app shall record them in the order of the taps, each on top of the one before.
- [x] **CLI-AUTO-009**: When the app settles an absence, it shall use the settings last saved before it.
- [x] **CLI-AUTO-010**: When the open save changes under the page, the page shall show the settings of the new state without asking.
- [x] **CLI-AUTO-011**: While the Automation tile would show Off under CLI-HUB-007, the page shall say that the machine does nothing by itself.

## Ranking on screen

- [x] **CLI-RANK-001**: The page of tiles shall show a key for the ranking beside Universes, or alone over the full width without it, with the player's place such as #1204 once it is known, for VoiceOver together with the number of players, and shall keep its size and place whatever it says.
- [x] **CLI-RANK-002**: When the Hub is opened and the last answer about the ranking is older than five minutes, the app shall ask for a new one without showing a failure.
- [x] **CLI-RANK-003**: When the ranking is opened and the last answer is older than ten seconds, the app shall ask for a new one and leave the rows as they are until it arrives.
- [x] **CLI-RANK-004**: The ranking shall show the returned rows in their order, each with its place, portrait, name, stage, step and Operations, shall mark the player's own with a word, and shall show a gap where places are left out.
- [x] **CLI-RANK-005**: While the player has a place, the card at the top shall show it with the number of players, the share of players behind from 1% on, and the name directly ahead.
- [x] **CLI-RANK-006**: While the player has no place, the card shall say that it comes with the next sync, on which date it comes, or that the player is hidden.
- [x] **CLI-RANK-007**: If the ranking cannot be loaded, then the app shall keep the last rows with a message outside the layout, or without any show what is wrong with a key to try again.
- [x] **CLI-RANK-008**: If a request about the ranking fails, then the app shall sync at the same times as without it.
- [x] **CLI-RANK-009**: When the player opens Top 100, the app shall show the first hundred entries in the same form.
- [x] **CLI-RANK-010**: When the player asks for another name, the app shall send the name shown and then show the one that the server returns.
- [x] **CLI-RANK-011**: When the player changes the switch Show me in the ranking, the app shall send it at once and show the state that the server returns, or the former one with a message if it was not taken.
- [x] **CLI-RANK-012**: When the ranking is opened and the player's entry has another portrait than Profile, the app shall send the number of the present one.
- [x] **CLI-RANK-013**: The page Your name shall say everything that others see of the player, and shall offer no field for a name.
- [x] **CLI-RANK-014**: When another save is opened, the app shall drop what it knows of the ranking and ignore answers that arrive for the former one.
- [x] **CLI-RANK-015**: While the default text size is used, the ranking shall fit without scrolling on every supported phone, and at accessibility sizes no word shall be cut.
- [x] **CLI-RANK-016**: While Wi-Fi only is chosen, the app shall not ask for the ranking over mobile data and shall say why when the ranking is opened.

## Main screen

- [x] **CLI-UI-001**: While the main machine is visible, the app shall show its production rate and next milestone, and under rule 1 its limiting resource.
- [x] **CLI-UI-002**: When showing a part or an upgrade that raises production, the app shall show the exact price of the levels a tap would buy and the resulting change in production.
- [x] **CLI-UI-003**: When showing an abbreviated amount, the app shall give the exact amount to VoiceOver, with the exact level of a part on its detail window.
- [x] **CLI-UI-004**: When showing the limiting resource of a rule 1 machine, the app shall identify it by text or shape as well as color.
- [x] **CLI-UI-005**: The app shall support Dynamic Type, VoiceOver and Switch Control on every destination, editor, status and dialog.
- [x] **CLI-UI-006**: Where Reduce Motion is enabled, the picture of the machine shall move nothing and shall keep all status information.
- [x] **CLI-UI-007**: When showing a retained unlock, the app shall show its source, including when the current threshold is higher.
- [ ] **CLI-UI-008**: When a player taps an available action on the oldest supported test device, the app shall show feedback within 100 milliseconds at the 95th percentile.
- [D] **CLI-UI-009**: While the device has no connection, the app shall disable ranked actions and show when their data was last updated.
- [D] **CLI-UI-010**: While a store benefit is pending, the app shall not show it as owned.
- [x] **CLI-UI-011**: While Low Power Mode is on or the phone reports a serious thermal state, the app shall draw the picture of the machine at most 30 times a second and without the slow brightening of its places.
- [x] **CLI-UI-012**: While Sign in with Apple is in progress, the app shall state that it is connecting and shall not start a second attempt.
- [x] **CLI-UI-013**: While Machine shows a remaining goal under rules 1–3, the app shall show its name, threshold and total Operations divided by that threshold capped at 100% as a bar, with the percentage for VoiceOver.
- [x] **CLI-UI-014**: When both parts of a rule 1 machine limit production equally, the app shall name each of them as limiting.
- [x] **CLI-UI-015**: While a rule 2 machine has not reached the stage that opens a part, cooler, upgrade or project, the app shall not show it for purchase.
- [x] **CLI-UI-016**: When showing the cooler upgrade, the app shall show the exact price of the levels a tap would buy, the paid time away they add and the total that would result.
- [x] **CLI-UI-017**: While a rule 2 machine has reached the stage that opens power, the app shall let the player choose to buy 1, 10, 100 or the largest affordable number of levels with one tap.
- [x] **CLI-UI-018**: While the largest affordable number is chosen, the app shall show for each part, cooler and upgrade how many levels a tap would buy, or the price of one level if none is affordable.
- [x] **CLI-UI-019**: If a part, cooler or upgrade has fewer levels left than the chosen number, then the app shall offer the levels that are left.
- [x] **CLI-UI-020**: When the app is launched, the app shall choose one level for each tap.
- [x] **CLI-UI-021**: While a machine has reached the stage that opens power, the picture shall show power as a third line beside core and memory.
- [x] **CLI-UI-022**: When Lab lists an unlocked project with a further level, the app shall show its current level with the price, duration and effect of the next one on a card regardless of available funds or slots.
- [x] **CLI-UI-023**: When the player of a rule 2 machine that has reached the stage for plans with several projects opens the research plan, the app shall let them add, remove and reorder projects.
- [x] **CLI-UI-024**: The app shall offer a way to reorder the research plan without dragging.
- [x] **CLI-UI-025**: When the player saves a research plan, the app shall record it as one decision.
- [x] **CLI-UI-026**: While research is open, the app shall say which project automatic research starts next or why it starts none.
- [x] **CLI-UI-027**: While a research plan is set and an open project is not in it, the app shall offer to add that project.
- [x] **CLI-UI-028**: When a rule 2 machine reaches one or more stages through local play, including time away, the app shall make one card available from any tab naming each stage, its production multiplier, what it opens and the joint rise in prices and saved Cycles.
- [x] **CLI-UI-029**: While a stage or rules notice remains on Machine, the app shall keep play controls usable without requiring dismissal.
- [x] **CLI-UI-030**: When a stage or rules notice first appears on Machine, the app shall announce it once to VoiceOver without moving focus.
- [x] **CLI-UI-031**: When the save on a device moves to another rule version, by its own request or by adopting a save that another device moved, the app shall show one card with the stages whose factor the move adds to production, the production before and after, and that nothing was taken away.
- [x] **CLI-UI-032**: If automatic research was on before the save moved to another rule version, then the card of CLI-UI-031 (new rule version) shall say that it has to be set again.
- [x] **CLI-UI-033**: While Build shows a machine under rule 2 or later that has unlocked its first upgrade, the app shall group ordinary purchases into Compute, Memory, Power and Network as available under CLI-UI-035 and CLI-UI-127, one section at a time.
- [x] **CLI-UI-034**: While the first upgrade remains locked under rule 2, Build shall show both starting parts together without a section switch between them.
- [x] **CLI-UI-035**: While a rule 2 machine has not reached the stage that opens power, the app shall not show the Power section.
- [x] **CLI-UI-036**: While sections are shown, the app shall show for each section, as text, the share of production that its parts contribute.
- [x] **CLI-UI-037**: While sections are shown, the app shall mark every section in which one level of something is affordable.
- [x] **CLI-UI-038**: When first entering Build with sections available in a session without an explicit target, the app shall choose the first section with the single-level affordability mark of CLI-UI-037 in displayed order, defaulting to Compute.
- [x] **CLI-UI-039**: While the selected Build section remains available in the same session, the app shall change it only through a player selection or an explicit link.
- [x] **CLI-UI-040**: When a purchase under rule 1 would not change production because the other part is the limit, the app shall name that limit beside it.
- [x] **CLI-UI-041**: When showing capacitors, the app shall show the exact price of the levels a tap would buy, the seconds they add to Overclock and the total that would result.
- [x] **CLI-UI-042**: When a part, cooler or upgrade is at its last level, the app shall say so and show no price.
- [x] **CLI-UI-043**: While Overclock runs on a rule 2 machine after its cooldown has passed, the app shall show the time left and offer to start it again.
- [x] **CLI-UI-044**: While a rule 2 machine has opened research but has not reached the stage for plans with several projects, the app shall offer automatic research for one project.
- [x] **CLI-UI-045**: When a machine reaches a further stage while a card of CLI-UI-028 (stages reached) is open, the app shall add that stage to the open card.
- [x] **CLI-UI-046**: When the app adopts a save whose stages were reached on another device under the same rule version, the app shall show no card for those stages.
- [x] **CLI-UI-047**: While Machine has no stage or step left, the app shall replace the progress bar with confirmation that every stage is reached.
- [x] **CLI-UI-048**: While a machine under rule 2 or later is visible, the picture shall draw the main line of each part as wide as its share of production and the output as wide as all of them together, and shall describe the shares to VoiceOver.
- [x] **CLI-UI-049**: When a purchase raises the Operations or Cycle rate, the app shall show the increase as an amount greater than zero, however small it is beside the total.
- [x] **CLI-UI-050**: While a rule 2 machine is visible, the app shall name no part as a limit on production.
- [x] **CLI-UI-051**: While playing a rule 3 save, the app shall apply CLI-UI-015 through CLI-UI-030 and CLI-UI-033 through CLI-UI-050 as for rule 2 except CLI-UI-040 and the Designs exceptions in CLI-UI-052 through CLI-UI-057.
- [x] **CLI-UI-052**: While the first upgrade is open under rule 3, the Designs tab shall offer the lists of CLI-UI-054 and CLI-UI-056, and a mark in text and shape while a design can be bought.
- [x] **CLI-UI-053**: While the first upgrade remains locked under rule 3, the Designs tab shall show at most one closed design.
- [x] **CLI-UI-054**: When showing To build, Designs shall list the next three or fewer closed designs from reached stages in catalog order subject to the earlier limit in CLI-UI-053.
- [x] **CLI-UI-055**: While further closed designs exist beyond those of CLI-UI-053 and CLI-UI-054 (the next closed ones), the app shall neither show nor count them.
- [x] **CLI-UI-056**: When showing Built, Designs shall list every installed design with its current benefit.
- [x] **CLI-UI-057**: When a design opens, the app shall retain New on the design and section until leaving the section or app after the marked entry was displayed on this device in To build or Built.
- [x] **CLI-UI-058**: While a part of a rule 3 machine has a further milestone, its tile shall show the way to it as a bar ending in ×2, its details shall show at which number it doubles and how many are missing, and both shall drop this after the last milestone.
- [x] **CLI-UI-059**: While a rule 3 machine has reached the stage that opens power, the app shall also let the player choose Next, which buys the levels missing until the part's next milestone.
- [x] **CLI-UI-060**: While Next is chosen, a tap shall buy one level of anything without milestones and as many as Max of a part that has passed its last milestone.
- [x] **CLI-UI-061**: When a player buys a design, the app shall buy exactly one level, whatever amount is chosen.
- [x] **CLI-UI-062**: When showing an entry that changes income while away, the length or strength of Overclock, part prices or research time, the app shall show the value before and after the purchase, with every factor included, as the engine's quote gives it.
- [x] **CLI-UI-063**: When showing a design that grows, the app shall show its effect now, its highest effect if it has one, and what it grows with.
- [x] **CLI-UI-064**: When the levels that a tap would buy raise the bonus of an owned design that grows, the row shall name what that design strengthens.
- [x] **CLI-UI-065**: While a rule 3 machine owns an away-income improvement, Machine shall show the paid away rate excluding Overclock and the away allowance below the rate.
- [x] **CLI-UI-066**: The app shall take the name of every rule 3 upgrade, design and project from the catalog and describe its effect from what it raises.
- [x] **CLI-UI-067**: The app shall show an upgrade that raises core or operations in Compute, one that raises memory or cycles in Memory, one that raises link or production in Network once that section is open, and any other in Power.
- [x] **CLI-UI-068**: When showing an abbreviated amount of at least 10^33 and below 10^66, the app shall use a unit of its own for every step of 1,000.
- [x] **CLI-UI-069**: If the next stage of a save needs more Operations after it moves to rule 3 than before, then the card of CLI-UI-031 (new rule version) shall name the stage and its new threshold.
- [x] **CLI-UI-070**: When a save moves from rule 1 or rule 2 to rule 3, the card of CLI-UI-031 (new rule version) shall say in one sentence that parts now double at certain numbers and that there are designs to build.
- [x] **CLI-UI-071**: While a stage that is not reached yet brings designs, the Designs section shall name the next stage that does.
- [x] **CLI-UI-072**: While no design is left to build and no further stage brings one, the Designs section shall say that every design is built.
- [x] **CLI-UI-073**: When a stage brings designs, the card of CLI-UI-028 (stages reached) shall say that there are new designs, without naming or counting them.
- [x] **CLI-UI-074**: While Next is chosen and the balance does not pay for all levels up to the next milestone, the row shall show their number and total price and shall buy nothing.
- [x] **CLI-UI-075**: If a player owns more levels of something than a later catalog allows, then the app shall show it as being at its last level.
- [x] **CLI-UI-076**: While playing a rule 4 save, the app shall apply CLI-UI-051 through CLI-UI-075 as for rule 3 except where a rule 4 requirement overrides them.
- [x] **CLI-UI-077**: While Machine has a step or stage remaining under rule 4, the app shall apply the fraction in CLI-UI-013 to the next catalog goal under ECO-GOAL-001 and ECO-STEP-001 to ECO-STEP-004, including the Insights award with the stage when its first step coincides.
- [x] **CLI-UI-078**: While the next step of a rule 4 machine belongs to the stage it has reached, the app shall also name the next stage and its threshold in a second line, or leave the line out if no stage remains.
- [x] **CLI-UI-079**: While a rule 4 machine is in a stage with further steps, the app shall show the number of its step behind the name of the stage as a Roman numeral, and shall read it to VoiceOver as a number.
- [x] **CLI-UI-080**: While a rule 4 machine has reached every stage and every step, the app shall meet CLI-UI-047 (every stage is reached).
- [x] **CLI-UI-081**: While Skills is unlocked under rule 4, the app shall show spendable Insights on the Skills tab even when the balance is zero.
- [x] **CLI-UI-082**: While a rule 4 machine has earned no Insights, Skills shall offer a route to Machine progress naming the next paying step if one remains.
- [x] **CLI-UI-083**: While at least one skill is learnable now, the Skills tab shall carry an affordability mark in text and shape.
- [x] **CLI-UI-084**: When a step awards Insights, the Skills tab shall show New until the player views Skills for this save on this device after the award.
- [x] **CLI-UI-085**: While the skill tree is open, the app shall show the next paying step with its threshold if one remains, checks on learned skills and learned counts by branch in the branch list and to VoiceOver.
- [x] **CLI-UI-086**: When the full board cannot accommodate the catalog topology, labels or touch targets, Skills shall present a branch selector with the selected branch in catalog order.
- [x] **CLI-UI-087**: When two skills share a place, the Skills board and branch list shall present them together as a single fork, with the choice named when one of them is inspected.
- [x] **CLI-UI-088**: When inspecting a skill, the app shall show its name, effect and exactly one of a check when learned, its cost on the Learn action, the exact Insights shortfall, the missing predecessor, the chosen sibling with a swap under CLI-UI-092 or CLI-UI-096, or another unmet prerequisite.
- [x] **CLI-UI-089**: When a skill can be learned, the app shall show each value that it changes for this machine before and after, as the engine's quote gives it, and nothing that stays the same.
- [x] **CLI-UI-090**: When showing a skill that raises orders, autoOverclock or labs, the app shall say when the machine will act or how many projects will run at once.
- [x] **CLI-UI-091**: When Learn is tapped at a fork, the app shall request confirmation naming the selected skill, its cost and the alternative forfeited before spending any Insights.
- [x] **CLI-UI-092**: While a rebuild is available and a choice between skills is made, Skills shall offer Swap on each skill of that choice that was not chosen and that the machine can use.
- [x] **CLI-UI-093**: When showing a skill that can be swapped in, the app shall name the skill that it replaces and show each value that the swap changes for this machine before and after, from the engine's quote under ECO-CON-027 (rebuild), and nothing that stays the same.
- [x] **CLI-UI-094**: When Swap is tapped, the app shall request confirmation naming both skills and the stage that brings the next swap, or that this is the last one for now, before changing any skill.
- [x] **CLI-UI-096**: While a choice is made and no rebuild is available, Skills shall keep Swap off and name the stage that brings the next one under ECO-REB-002, or show only the skill that locks the other when no stage remains.
- [x] **CLI-UI-100**: When a rule 4 machine reaches one or more steps while the app is open, the app shall name the highest and the Insights paid in one line and announce it to VoiceOver, and shall add the Insights to the card of CLI-UI-028 (stages reached) if a stage was reached with them.
- [x] **CLI-UI-101**: When the app adopts a save whose steps were reached on another device under the same rule version, the app shall show no message for those steps.
- [x] **CLI-UI-102**: While research is running, Lab shall list each running level separately in start order with its project and time left, including parallel levels of one project.
- [x] **CLI-UI-103**: While a rule 4 machine has capacity under ECO-SLOT-001 through ECO-SLOT-003, Lab shall offer the next eligible level of every open project including running projects.
- [x] **CLI-UI-104**: When a save moves to rule 4, the card of CLI-UI-031 (new rule version) shall say how many times larger its numbers became, if they did, that its progress to the next stage stayed the same if it came from rule 3, how many Insights it received, and that there is a skill tree.
- [x] **CLI-UI-105**: If a save moves from rule 3 to rule 4 and moved with its goal, then the card of CLI-UI-031 (new rule version) shall not show the higher threshold under CLI-UI-069 (a further goal) as a longer way.
- [x] **CLI-UI-106**: The app shall take the names of branches and skills and the shape of the tree from the catalog, so that a new branch or skill appears without a new version of the app.
- [x] **CLI-UI-107**: While the skill tree is shown, the app shall keep every part of it usable at the largest text size and with VoiceOver, read the places from top to bottom with their state, and give no meaning by line or color alone.
- [x] **CLI-UI-108**: If the cost of a skill changes or the machine can no longer learn it between showing it and the tap or the confirmation, then the app shall learn nothing and show the skill as it is now.
- [x] **CLI-UI-111**: When updating any view, the app shall reject results from another session or machine, a superseded view request or a snapshot older than the one already shown.
- [x] **CLI-UI-112**: The app shall show every screen, system sheet, keyboard and its launch screen in dark colors, whatever appearance the device is set to.
- [x] **CLI-UI-113**: The app shall give its own text and symbols a contrast of at least 7 to 1 on the background they stand on and at least 4.5 to 1 on filled controls.
- [x] **CLI-UI-114**: While something can be done there, the app shall mark a tab in text and shape: Designs while one can be bought, Lab while a slot is free with an affordable level, and the Hub with the number of its tiles that CLI-HUB-008 marks.
- [x] **CLI-UI-115**: While a price exceeds the saved Cycles, its button shall show the time until income without Overclock covers it, rounded up to one unit, and shall drop that time beyond 99 days.
- [ ] **CLI-UI-116**: When a purchase, project start or learned skill is saved, the app shall answer with a light knock and a burst of pixels on that tile, replaced by a short light under reduced motion.
- [x] **CLI-UI-117**: While Build or Designs shows the picture, the app shall offer Overclock on it with the same state and effect as on Machine.
- [x] **CLI-UI-118**: When showing an upgrade that compounds, the app shall show what the selected levels give together from the first one on and what is owned, both in whole percents from 10% on, as a factor with two digits after the point from twice as much on, and as a whole factor from a hundred times on.
- [x] **CLI-UI-119**: While research plans need a skill that the player has not learned and no plan is set, Lab shall name that skill where the plan stands and offer a key that opens it in Skills.
- [x] **CLI-UI-120**: When showing the skill that opens research plans, the app shall say that it brings automatic research.
- [x] **CLI-UI-122**: When a swap is confirmed, the app shall submit one rebuild that names the learned skills with only that pair exchanged, at the cost shown.
- [x] **CLI-UI-123**: When a value shown before and after gets worse for the player, the app shall show it in another color than an improvement.
- [x] **CLI-UI-124**: While playing a rule 5 save, the app shall apply the requirements that name a rule 3 or rule 4 save, except where one that names rule 5 or the Hub says otherwise.
- [x] **CLI-UI-125**: When a save moves to rule 5, the card of CLI-UI-031 (new rule version) shall name every stage reached by the move with the Insights received, or that Data Center comes next if there is none, and shall say nothing about the research plan while it stays set.
- [x] **CLI-UI-126**: When the app shows a number of parts, the price of any number of levels or a requirement of a design, it shall take it from the exact amount without passing through a rounded number.
- [x] **CLI-UI-127**: While a machine has reached the stage that opens links, Build shall offer Network as the fourth section with links, and shall otherwise neither show nor name it there.
- [x] **CLI-UI-128**: While four sections are shown, the app shall keep them in one row with symbol, name and share on every supported phone at the default text size.
- [x] **CLI-UI-129**: When showing a design with two effects, the app shall name both in one line and show one change in production.
- [x] **CLI-UI-130**: When showing a skill or Breakthrough that raises taskSlots, taskPay, taskWork or autoTasks, the app shall say in words how many jobs run at once, how much more they pay, how much faster they are done, or that the next one starts by itself.
- [x] **CLI-UI-131**: When a stage raises the time away, the card of CLI-UI-028 (stages reached) or CLI-UI-031 (new rule version) that names the stage shall state the new longest time.
- [x] **CLI-UI-132**: When a stage opens links, jobs or a Challenge, or a step passed with it opens a branch, the card of CLI-UI-028 (stages reached) or CLI-UI-031 (new rule version) that names it shall name what opened, and for jobs, a Challenge and a branch lead to its page.
- [x] **CLI-UI-133**: While rules without designs are in force, the Designs tab shall say what is missing under the terms of CLI-TREE-001 to CLI-TREE-003 (rules without Skills).
- [x] **CLI-UI-134**: When a rule 6 machine reaches one or more stages, the card of CLI-UI-028 (stages reached) shall say that prices stay the same, in place of the joint rise in prices and saved Cycles.
- [x] **CLI-UI-135**: When a save moves to rule 6, the card of CLI-UI-031 (new rule version) shall say that a stage no longer raises prices and that the machine received more parts, and shall list no prices.
- [x] **CLI-UI-136**: While playing a rule 6 save, the app shall apply the requirements that name a rule 5 save, except where one that names rule 6 says otherwise.
- [x] **CLI-UI-137**: While Build shows a machine under rule 6, the app shall offer every purchase quantity, the largest affordable one included, from the first purchase on.
- [x] **CLI-UI-138**: When showing an abbreviated amount of at least 10^66 and below 10^303, the app shall use a unit of its own of at most three letters for every step of 1,000.
- [x] **CLI-UI-139**: When an amount has more digits than a number of the phone can hold, up to 4,096, the app shall show and compare it, and work out shares and bars from it, as exactly as smaller ones.

## The living machine

“The picture” means the drawing in the Machine destination. The places, the numbers that fill them and the messages stand in the tables of [The living machine](client-design.md#the-living-machine).

### What it shows

- [x] **CLI-PIC-001**: While the main machine is visible, the app shall draw the picture of the highest stage it has reached, with the places that the design gives for that stage.
- [x] **CLI-PIC-002**: While a stage has an earlier one, the first place of Compute shall show the whole picture of that earlier stage.
- [x] **CLI-PIC-003**: The picture shall fill as many places of each part as the formula and the table of the design give for the number owned.
- [x] **CLI-PIC-004**: While a place is empty, the picture shall outline it with dashes, and shall close the outline of the next one in proportion to the way from the last filled place, or leave it open below the first number of the design's table.
- [x] **CLI-PIC-005**: While the stage and the rules stay the same and the number of a part does not fall, the picture shall not empty a place of that part.
- [x] **CLI-PIC-006**: While a rule 1 machine is visible, the picture shall hatch the width of a line that production does not use.
- [x] **CLI-PIC-007**: While a stage or step is left to reach, the pulses shall stand closer together the more of the way to the next stage, or to the last step in the last stage, is done on a logarithmic scale between the thresholds of the progress line, starting at that of the present stage, or at 1 Operation in Transistor, and shall stand farthest apart below it.
- [x] **CLI-PIC-008**: While no stage and no step is left to reach, the pulses shall stand as close together as they can.
- [x] **CLI-PIC-009**: While coolers are open, the picture shall show their channels, outlined while the player owns none and otherwise wider with each level up to the highest one.
- [x] **CLI-PIC-010**: When research is open, the picture shall show one block per slot plus one active block for each running level beyond current capacity under ECO-REB-011.
- [x] **CLI-PIC-011**: Before Data Center the picture shall show one mark for each owned design, and from Data Center on the last six owned designs in catalog order as lamps in the lower edge of the screen, each in the color of the section that its first effect in the catalog strengthens: Compute for core or operations, Memory for memory or cycles, Power for supply, away or Overclock, Network for link, and that of the output for anything else.
- [x] **CLI-PIC-012**: While Overclock runs, the picture shall let every line, filled place and block glow.
- [x] **CLI-PIC-013**: The app shall not brighten any area of the picture larger than one place more than twice within a second.
- [x] **CLI-PIC-014**: If the machine has reached a stage that the app has no picture for, then the app shall draw the last stage it knows.
- [x] **CLI-PIC-063**: The app shall have a picture and at least one message of its own for every stage of networks.1, awakening.1, expansion.1 and infinite.1, with places for links as well as for the other parts.
- [x] **CLI-PIC-064**: While a machine has links, the picture shall draw their main line as a fourth one and describe their number and share to VoiceOver.
- [x] **CLI-PIC-065**: While the open save has reached Data Center, Machine, Build and Designs shall show the scene that the client design gives to its highest known stage, with the machine's picture on the screen inside it, and before that the lab room.
- [x] **CLI-PIC-066**: When a zoom leads to a stage with another scene, the app shall change the scene within the zoom in whole pixels, moving the screen to its new place and size once, at half of the zoom while the blocks cover it, and with Reduce Motion by one fade of at most half a second.
- [x] **CLI-PIC-067**: While Machine, Build or Designs is open on a supported phone in portrait, the whole screen with the machine's picture shall lie inside the visible part of the scene, and no key or card, the Overclock key of Build and Designs included, shall cover it at the default text size except the card of a new stage.
- [x] **CLI-PIC-068**: The app shall draw every scene in whole pixels with a loop of eight frames whose last leads into the first with no larger change than between the others, and with a second version for Overclock in which the small face is glad and at least 2% of the pixels differ, in the whole scene and in the part that Build shows, and shall let it stand still whenever the picture does.
- [x] **CLI-PIC-069**: The picture shall draw every place of Compute, Memory, Power and Network in the color that Build gives its section, in every stage, and in a shape of its own that can be told from the others at four points: a box, a cell half full, two bars and a ring.
- [x] **CLI-PIC-070**: The scenes of the Networks era shall add at most one megabyte to the app, and those of the Awakening, the Expansion and the Infinite era as well.
- [x] **CLI-PIC-071**: When a save opens, changes or moves to other rules, the app shall show the scene of its stage at once without passing through others.
- [x] **CLI-PIC-072**: The picture of every stage of networks.1, awakening.1, expansion.1 and infinite.1 shall give each main line a length of at least 60 of its 390 units.
- [x] **CLI-PIC-073**: The picture shall draw research in the color of text, which no section and no output uses.
- [x] **CLI-PIC-074**: While companions are here, the scene shall show up to three of them on the upper edge of the screen, first those not met yet and then those that a running job trains, without covering the machine's picture and without reacting to touch, and VoiceOver shall name them with the picture.
- [x] **CLI-PIC-075**: When a regular player under tree.2 up to Data Center, or infinite.3 from there on, reaches a stage from Computer on, its picture shall have at most a quarter of the places of every part filled, and when that player reaches the next stage at least three quarters.
- [x] **CLI-PIC-076**: While an outpost exists and the scene of an Expansion or Infinite stage is shown, the scene shall show for each outpost at its fixed place a small screen with the picture of the stage reached and the small face of its leader, without covering the machine's picture or reacting to touch, and VoiceOver shall name the outposts with the picture.
- [x] **CLI-PIC-077**: When an outpost reaches a stage while its small screen is visible, the frame of that screen shall light up once for at most two seconds.

### Purchases

- [x] **CLI-PIC-015**: When a purchase, manual project start or skill change commits locally with the picture visible and motion enabled, the picture shall close a bright frame at least two points thick on the affected hardware within one second.
- [x] **CLI-PIC-016**: When a single tap buys several levels with the picture visible, the picture shall show one arrival.
- [x] **CLI-PIC-017**: While more than six arrivals overlap, the picture shall draw the newest six.
- [x] **CLI-PIC-018**: If a tap is refused or not saved, then the picture shall show no arrival.
- [x] **CLI-PIC-019**: If the picture is hidden at local commit, then the app shall omit that arrival on later visits to Machine.

### Zooming out

- [x] **CLI-PIC-020**: When a local stage transition becomes visible with motion enabled under CLI-PIC-023, the picture shall zoom from the earlier stage to the new stage within two seconds unless interrupted under CLI-PIC-025 or CLI-PIC-059.
- [x] **CLI-PIC-021**: When multiple stages await a single zoom, the picture shall pass through the intermediate stages within two seconds subject to CLI-PIC-025, CLI-PIC-036 and CLI-PIC-059.
- [x] **CLI-PIC-022**: While the picture zooms, the app shall keep every control usable.
- [x] **CLI-PIC-023**: While motion is enabled, the app shall retain an unseen local stage transition across tabs and launches for a single zoom when at least half of the picture is visible, subject to CLI-PIC-025 and CLI-PIC-050.
- [x] **CLI-PIC-024**: When a stage is reached during a zoom, the app shall sequence its transition after the current one subject to CLI-PIC-023, CLI-PIC-025 and CLI-PIC-059.
- [x] **CLI-PIC-025**: When a stage changes by adopting a save of another device, by a move to another rule version or by choosing another save, the app shall change the picture without a zoom and end one that waits or runs.

### Picture size

- [x] **CLI-PIC-026**: The app shall fit the hardware drawing at its native aspect ratio inside the available Machine column with a maximum height of 480 points.

### For everyone

- [x] **CLI-PIC-034**: The app shall expose the picture as one noninteractive VoiceOver image describing stage, count of each part, production shares, coolers, running projects, built design count and Overclock state.
- [x] **CLI-PIC-035**: The app shall omit separate VoiceOver announcements for decorative arrivals and machine dialogue.
- [x] **CLI-PIC-036**: While Reduce Motion is enabled, the picture shall use motionless feedback consisting of immediate stage changes with a fade of at most half a second, static arrival highlights and steady Overclock light.
- [x] **CLI-PIC-037**: Where Increase Contrast is enabled, the picture shall draw outlines and lines in their full color.
- [x] **CLI-PIC-038**: Where Smart Invert is enabled, the app shall leave the colors of the picture as they are.

### Battery and speed

- [x] **CLI-PIC-039**: While the phone reports a critical thermal state, the app shall draw the picture still.
- [x] **CLI-PIC-040**: While Machine or Lab is hidden, covered by a sheet or in the background, the app shall stop drawing the hidden scene.
- [ ] **CLI-PIC-042**: While the busiest picture, that of the stage with the most steps drawn anew for each frame, with every place filled, every design, two projects and Overclock running, is drawn for ten minutes on a supported iPhone without Low Power Mode, at least 99 of 100 frames shall appear on time at 60 a second and the phone shall report no more than a fair thermal state.
- [ ] **CLI-PIC-043**: While the picture of CLI-PIC-042 (the busiest one) is drawn on a supported iPhone, the app shall show feedback to 95 of 100 taps within 100 milliseconds.
- [x] **CLI-PIC-044**: Where the app was installed through TestFlight or Xcode, the settings shall offer a page that measures CLI-PIC-042 (frames and heat) and CLI-PIC-043 (taps), and shall not offer it otherwise or while the app cannot tell.
- [x] **CLI-PIC-045**: While the measurement runs, the app shall keep the screen on.
- [x] **CLI-PIC-046**: When measurement completes, the app shall show late frame share, initial and peak thermal state, battery use if available, the 19th fastest of 20 tap responses labeled “95th percentile · 20 taps”, phone model, build and whether Low Power Mode was used at any time.
- [x] **CLI-PIC-047**: If the player leaves the page or the app during the measurement, then the app shall end it without a result.
- [x] **CLI-PIC-048**: The measurement shall change no save and send nothing.

### Stage memory and notices

- [x] **CLI-PIC-049**: The app shall remember on the device, for each save, the stage whose picture was last shown, and shall start the zoom of CLI-PIC-020 (a new stage) there.
- [x] **CLI-PIC-050**: If the app remembers no stage for a save, then it shall show the picture of the present stage without a zoom.
- [x] **CLI-PIC-051**: When a stage or rules card is pending, the app shall retain a compact notice linking to the full card until dismissal, on the picture in Machine, Build and Designs and as a key of fixed size in the header elsewhere, independently of any pending zoom.
- [x] **CLI-PIC-052**: When the picture comes into sight, it shall show the machine and Overclock as they are at that moment, without repeating what happened out of sight, except for a waiting zoom.
- [x] **CLI-PIC-053**: The picture shall draw the line of every part that the player owns at least 3 points wide.
- [x] **CLI-PIC-054**: When the window changes size during a zoom and Machine stays visible, the picture shall continue the zoom at the new size.

### Messages

- [x] **CLI-MSG-001**: While the main machine is visible, the app shall show below the picture the last message in the order of the design whose condition the save meets, except under CLI-UNI-030 (after the last step).
- [x] **CLI-MSG-002**: The app shall decide which messages are reached from the save alone, so that the same save has the same messages on every device.
- [x] **CLI-MSG-003**: While a zoom to a new stage waits or runs, the app shall keep the earlier message, and shall show the new one when the zoom ends.
- [x] **CLI-MSG-004**: The app shall show a message without covering a control and without asking for a tap.
- [x] **CLI-MSG-005**: When opening Machine log from the terminal, Profile or Settings, the app shall list each reached message once in reverse design order with the stage assigned to that line in [The living machine](client-design.md#the-living-machine).
- [x] **CLI-MSG-006**: While no stage of the machine belongs to artificial intelligence, no message shall contain the word I, and every message of its later stages shall fit the terminal in one line at the default text size.

## Pixel art and measurement

- [ ] **CLI-PIC-055**: The app shall use original pixel sprites for resources, parts, lab equipment, tab icons and the machine with sharp aligned edges and independently scalable text.
- [ ] **CLI-PIC-056**: While showing Server, the app shall place the workstation bays of [The living machine](client-design.md#the-living-machine) in a room with fans and a diagnostic terminal.
- [ ] **CLI-PIC-057**: The app shall represent production, heat limits and lab activity independently of the decorative sky and fans.
- [x] **CLI-PIC-058**: When a player taps the machine picture, the app shall perform no activation while allowing scroll gestures to begin on the image.
- [x] **CLI-PIC-059**: If a running zoom becomes completely hidden under CLI-PIC-040, then the app shall settle only that zoom at its planned endpoint without consuming a later unseen transition under CLI-PIC-024.
- [x] **CLI-PIC-060**: If an in-progress measurement is interrupted under CLI-PIC-047, then the measurement page shall explain the interruption with a Restart action on return.
- [x] **CLI-PIC-061**: While Reduce Motion is active, the app shall render the Lab scene without motion.
- [x] **CLI-PIC-062**: When Reduce Motion takes effect, the app shall settle pending and running stage transitions immediately at the current stage without replay when motion resumes.

## Private player profile

- [x] **CLI-PROF-001**: When the player activates the header portrait on any tab, the app shall open Profile without requiring sign-in or connectivity.
- [x] **CLI-PROF-002**: The app shall label the portrait control “Player profile and settings” for assistive technology.
- [x] **CLI-PROF-003**: While Profile is open, the app shall show the saved appearance, the earned counts, the switches of CLI-SET-002 and CLI-PROF-014, and routes to Edit profile, Machine log and Saves & account on a single page.
- [x] **CLI-PROF-004**: When the active machine changes or rolls back, Profile shall derive the visible stage and earned counts from that machine's current save and compatible catalog without revealing locked totals.
- [x] **CLI-PROF-005**: When a local player has no saved appearance, the app shall initialize a neutral guest name, bundled default portrait, no title and a hidden stage.
- [x] **CLI-PROF-006**: When the player edits a profile, the app shall preview the draft name and selection of bundled portraits and optional cosmetic titles only inside the editor.
- [x] **CLI-PROF-007**: The app shall grant no achievement, entitlement or gameplay effect for an appearance choice.
- [x] **CLI-PROF-008**: When validating the single-line display name, the app shall count 1–14 extended grapheme clusters after trimming outer Unicode space separators, allowing duplicates and joined emoji.
- [x] **CLI-PROF-009**: If a display name is invalid, then the editor shall explain the problem inline without silently removing input or enabling Save.
- [x] **CLI-PROF-010**: The app shall render display names as plain text.
- [x] **CLI-PROF-011**: When a profile save succeeds, the app shall refresh the owner's visible appearance from the single committed revision.
- [x] **CLI-PROF-012**: When a profile edit is saved, the app shall explain that the saved appearance applies only on this device.
- [x] **CLI-PROF-013**: When rendering the private profile, the app shall limit player data in both its visible and accessible contents to the saved name, portrait, optional title, earned counts and the stage allowed by CLI-PROF-014.
- [x] **CLI-PROF-014**: While showing the profile, the app shall include the current stage only with the owner's saved Show stage switch enabled.
- [x] **CLI-PROF-015**: When the player changes the Show stage switch, the app shall store that choice for this local owner without authorizing publication.
- [x] **CLI-PROF-016**: While no profile is published, the app shall show no rank, public link or other sign that another player can see it.
- [x] **CLI-PROF-017**: The app shall expose no search, contact, invitation, upload or sharing action from the private profile.
- [x] **CLI-PROF-018**: If a name contains a line or paragraph break, a Unicode control character or a bidirectional formatting control, or has no visible content, then the app shall reject it under CLI-PROF-009.

## Local profile ownership

- [x] **CLI-OWN-001**: When initializing an offline guest, the app shall bind its machine to a fresh opaque local owner key that is never reused.
- [x] **CLI-OWN-002**: The app shall create a local appearance record only during explicit owner initialization, including the first opening of an existing save without local appearance data.
- [x] **CLI-OWN-003**: The app shall store one versioned appearance per owner in protected device-only storage separate from machine history, checkpoints and archives.
- [x] **CLI-OWN-004**: The app shall exclude local appearance data and private machine labels from transfer, backups, sync payloads, logs, analytics and rankings, except the number of the portrait under CLI-RANK-012.
- [x] **CLI-OWN-005**: When a fresh installation recovers a cloud machine without local appearance data, the app shall use the defaults of CLI-PROF-005.
- [x] **CLI-OWN-006**: When a guest registers, links under ACC-APPLE-006, renews credentials, continues from a signed checkpoint or restores a branch, the app shall retain the owner's local appearance subject to CLI-OWN-013.
- [x] **CLI-OWN-007**: When another player signs in, the app shall select only the record mapped to that verified player in this environment or initialize a fresh owner.
- [x] **CLI-OWN-008**: The app shall never infer shared appearance ownership from a display name, portrait, device label, failed link or matching Apple details under ACC-APPLE-007 and ACC-APPLE-008.
- [x] **CLI-OWN-009**: The app shall keep internal lookup keys out of displayed and spoken player information.
- [x] **CLI-OWN-010**: If a saved portrait asset is missing, then the app shall display the bundled fallback without modifying the saved asset ID.
- [x] **CLI-OWN-011**: If a local appearance record cannot be read, then the app shall offer Retry or explicit local reset without blocking play or rewriting progress.
- [x] **CLI-OWN-012**: When saving, resetting or changing a local appearance or its preview preferences, the app shall update only an existing live record and advance its revision in the same protected SQLite transaction that verifies the expected owner, machine binding and revision.
- [x] **CLI-OWN-013**: When two local owners are verified as the same server player in the same environment, the app shall atomically rebind the verified machines to the mapped owner, retire the other key and advance the retained revision.
- [x] **CLI-OWN-014**: When consolidating verified appearance ownership, the app shall keep machine histories, private labels, sessions and recovery material separate.
- [x] **CLI-OWN-015**: When consolidating appearances with equal saved name, portrait ID, title ID and stage-preview preference, the app shall retain one copy preserving explicit edit status.
- [x] **CLI-OWN-016**: When choosing between untouched defaults and an explicitly edited appearance, the app shall retain the edited appearance, including an intentional reset.
- [x] **CLI-OWN-017**: If verified appearances contain different edits, then Profile shall offer each private candidate by machine label with its name, portrait, title and stage-preview preference.
- [x] **CLI-OWN-018**: While an appearance choice is unresolved, the app shall retain the mapped appearance with further appearance edits paused and solo play available.
- [x] **CLI-OWN-019**: While an appearance choice is unresolved, the app shall preserve all distinct pending candidates across postponement, relaunch and further verified matches.
- [x] **CLI-OWN-020**: When the player confirms a profile choice with unchanged candidates, the app shall commit the chosen appearance and removal of its alternatives as one transaction under CLI-OWN-012.
- [x] **CLI-OWN-021**: If a profile choice fails to commit, then the app shall preserve any still-pending choice for its live owner.
- [x] **CLI-OWN-022**: If a profile write has a stale revision, changed candidate set or invalid owner binding, then the app shall reject it without creating or modifying records.
- [x] **CLI-OWN-023**: If a profile write encounters a newer revision for the same live owner, then the app shall require a reload and a new explicit save before applying edits.
- [x] **CLI-OWN-024**: When a player signs out with a retained machine, the app shall keep its private appearance on this device.
- [x] **CLI-OWN-025**: When erasing one of several local machines of an owner, the app shall atomically remove its label and binding, advance the owner revision and substitute a generic label for its retained candidates.
- [x] **CLI-OWN-026**: When the last local machine is erased or account deletion is accepted, the app shall retire the owner and remove the mapping, appearance and pending candidates in one transaction that invalidates outstanding writes.
- [x] **CLI-OWN-027**: When an owner is retired, the app shall discard that owner's drafts without permitting retry under a replacement owner.
- [x] **CLI-OWN-028**: While a closed machine remains after accepted account deletion, the app shall present a generic portrait with profile editing disabled.
- [x] **CLI-OWN-029**: When restarting after an interrupted local removal, the app shall finish pending cleanup before showing the affected profile.
- [x] **CLI-OWN-030**: While an appearance choice is pending, Profile shall offer Decide later without requiring a candidate selection.
- [x] **CLI-OWN-031**: While a verified profile is known locally, the app shall enforce a single mapped owner for that profile within its app environment.
- [x] **CLI-OWN-032**: When the player changes only the stage-preview preference, the app shall count the change as an explicit edit for consolidation under CLI-OWN-015 through CLI-OWN-019.
- [x] **CLI-OWN-033**: If a reset cannot verify the local owner, binding or expected revision, then Profile shall decline the reset with a retry explanation without affecting solo play.
- [x] **CLI-OWN-034**: If verified matches arrive while a profile choice is pending, then the app shall keep the mapped appearance in use and add only distinct edited candidates to that choice.
- [x] **CLI-OWN-035**: While any machine on a candidate owner lacks verified membership of the matching player, the app shall defer consolidation of that owner without revealing its candidates to the other player.

## Settings and guarded actions

- [x] **CLI-SET-001**: When the player opens Saves & account from Profile, the app shall provide separate routes to local machines, old saves and erasing, with measurement on Profile where allowed by CLI-PIC-044.
- [x] **CLI-SET-002**: When a device preference changes, Profile shall remain open with the current Reduce Motion and Wi-Fi-only choices.
- [x] **CLI-SET-003**: While either the system or app requests reduced motion, the app shall enforce CLI-UI-006 and CLI-PIC-036 without altering the stored device preference.
- [x] **CLI-SET-004**: When opening Saves & account, the app shall identify the open machine with its sync state, manual sync, applicable account access actions and routes to local machines and old saves, keeping each action at the same place across sign-in states.
- [x] **CLI-SET-005**: When listing local machines, the app shall show each machine's stable private number assigned at first discovery, stage and last played time independently of display names and list order.
- [x] **CLI-SET-006**: When preparing to leave a machine with unsent work, the app shall explain which progress remains on this device.
- [x] **CLI-SET-007**: While a local save failure remains unresolved, the app shall keep its warning visible independently of cloud status and beside the affected action when displayed.
- [x] **CLI-SET-008**: When an account issue needs attention during play, the app shall offer Review account without exposing a destructive action on a play screen.
- [x] **CLI-SET-009**: When the player selects restore, sign-out, local erase or account deletion, the app shall present the specific operation, target and consequences for local data, cloud data, unsent work and access.
- [x] **CLI-SET-010**: When preparing a restore, local erase or account deletion, the app shall require a separate confirmation named for that operation and target.
- [x] **CLI-SET-011**: If the operation, owner, machine, displayed position or loss summary changes before a guarded account or restore action executes, then the app shall withdraw the approval with an explanation.
- [x] **CLI-SET-012**: When the player cancels a guarded account or restore action, the app shall leave that operation unapplied.
- [x] **CLI-SET-013**: While a guarded account or restore action is pending or its outcome is unknown, the app shall prevent duplicate submissions without blocking reconciliation under CLI-SYNC-005.
- [x] **CLI-SET-014**: When a guarded account or restore action succeeds, the app shall present the refreshed result only in the originating account context subject to CLI-DEL-012.
- [x] **CLI-SET-015**: If a guarded account or restore action fails, then the app shall present a readable error with a safe way to retry or leave in the originating account context.
- [x] **CLI-SET-016**: When the system forces Reduce Motion, Profile shall identify the system override alongside the saved app preference.
- [x] **CLI-SET-017**: When preparing a sign-out, machine switch or local erase, the app shall apply CLI-SYNC-025 and CLI-SYNC-026 before presenting the final consequences, counting unconfirmed work as at risk.

## Save comparison and archive availability

- [x] **CLI-REV-018**: While no save problem requires attention, the app shall keep routine sync status in Saves & account without a persistent cloud icon on play tabs.
- [x] **CLI-REV-019**: While recovery hold is active, the app shall suspend ordinary conflict selection and cloud archive restoration without blocking the recovery actions of CLI-REC-001 through CLI-REC-007.
- [x] **CLI-REV-021**: When choosing a save, the app shall consider only the current server choices under MCH-CONF-006 through MCH-CONF-010.
- [x] **CLI-REV-025**: When the machine on this device gives way to a save that was further along, the app shall say so once on the terminal line and name Old saves as the place of the other one.
- [x] **CLI-REV-027**: When loading recoverable saves, the app shall present local and remote results independently with distinct checking, populated, confirmed empty, unavailable and failed states per source.
- [x] **CLI-REV-028**: If an archive source is unavailable, then the app shall explain the applicable connection, preference or sign-in restriction.
- [x] **CLI-REV-029**: If fetching an archive page fails, then the app shall mark the affected list incomplete with a Retry action.
- [x] **CLI-REV-030**: The app shall report no recoverable saves only after every applicable source has returned no entries through its final page, treating a blocked, failed or signed-out cloud check as unverified.
- [x] **CLI-REV-031**: While a remote archive list is incomplete or awaiting refresh, the app shall disable all remote restores and identify cached entries as last checked.
- [x] **CLI-REV-032**: When permitted connectivity returns with the archive list open, the app shall refresh remote entries under CLI-UI-111.
- [x] **CLI-REV-033**: While remote archives are unavailable, the app shall allow confirmed restoration of eligible local copies offline.
- [x] **CLI-REV-034**: When restoring an eligible on-device copy, the app shall preserve displaced unconfirmed decisions as a local recovery copy in the same transaction as the replacement.
- [x] **CLI-REV-035**: When restoring a local copy, the app shall reopen its history on the same machine for normal reconciliation from its own base when permitted connectivity returns.
- [x] **CLI-REV-036**: While the affected machine has a recovery hold, unresolved conflict, uncertain mutation or pending deletion, the app shall keep its local copies inspectable without allowing a competing local replacement.

## Restoring a cloud archive

- [x] **CLI-ARCH-001**: When a cloud archive is selected, the app shall prepare a preview bound to the originating owner, machine and archive ID without submitting a restore.
- [x] **CLI-ARCH-002**: While an upload is accepted but unfinished, the app shall withhold cloud restore confirmation under CLI-REV-012.
- [x] **CLI-ARCH-003**: If restore preparation encounters blocked sync, failure, recovery hold or conflict, then the app shall explain the next step without scheduling an automatic restore or preventing local play.
- [x] **CLI-ARCH-004**: When pending play is confirmed for a cloud restore, the app shall refresh the confirmed position and selected archive by ID before preparing the loss summary.
- [x] **CLI-ARCH-005**: When requesting cloud restore confirmation, the app shall compare the refreshed archive with the machine it would displace and explain the retention policy under MCH-ARCH-001.
- [x] **CLI-ARCH-006**: If the selected archive is missing, expired or no longer eligible, then the app shall return to a refreshed list with an explanation and no substitute selection.
- [x] **CLI-ARCH-007**: When a cloud restore is confirmed, the app shall serialize final validation of CLI-SET-011, archive identity, eligibility and absence of new unconfirmed decisions with durable request creation as a single submission boundary.
- [x] **CLI-ARCH-008**: If validation fails or the server rejects a stale restore position, then the app shall require fresh preparation and confirmation before a new restore request.
- [x] **CLI-ARCH-009**: When submitting a validated restore, the app shall bind its durable request under CLI-SYNC-004 to the confirmed archive and expected position under MCH-ARCH-003.
- [x] **CLI-ARCH-010**: While a restore has been accepted without a final outcome, the app shall show it as pending under CLI-SYNC-005.
- [x] **CLI-ARCH-011**: When a cloud restore succeeds, the app shall atomically replace the working state and retain every local decision committed between durable submission and that swap as a separate recoverable local history without automatic replay on the restored branch.
- [x] **CLI-ARCH-012**: When a cloud restore completes, the app shall replace only machine progress subject to CLI-OWN-006 and MCH-ARCH-006.
- [x] **CLI-ARCH-013**: While a cloud restore outcome remains unknown, the app shall keep decisions made after durable request creation in a separate local tail without uploading them against the prior position.
- [x] **CLI-ARCH-014**: When a pending cloud restore is confirmed unsuccessful, the app shall resume ordinary reconciliation of retained play from its original base.

## Deletion receipts

- [x] **CLI-DEL-001**: While a deletion request for a player is unresolved, the app shall prevent another deletion request for that player.
- [x] **CLI-DEL-002**: When switching accounts, signing out or erasing local progress, the app shall preserve each pending deletion record independently of the affected session and appearance.
- [x] **CLI-DEL-003**: When migrating a legacy deletion receipt, the app shall keep it separate and bound only to its recorded save until the originating player is established.
- [x] **CLI-DEL-004**: When a deletion response arrives or a pending operation resumes after restart, the app shall reconcile it exclusively against the originating record under CLI-ACCT-004 even if another player is active.
- [x] **CLI-DEL-005**: When reconciling a deletion request, the app shall exclude credentials of any other player.
- [x] **CLI-DEL-006**: If a deletion lookup is inconclusive or expired under ACC-DEL-008, then the app shall report unavailable status to the original player without inferring success or issuing a new deletion.
- [x] **CLI-DEL-007**: When deletion is accepted, the app shall durably store the deletion ID in the originating operation record before clearing its credentials.
- [x] **CLI-DEL-008**: When deletion is accepted, the app shall offer the original player a separate local erase under CLI-SET-010.
- [x] **CLI-DEL-009**: When checking an accepted deletion's status, the app shall use only the deletion ID and originating status secret under ACC-DEL-007.
- [x] **CLI-DEL-010**: The app shall retain the originating deletion record until confirmed completion or explicit abandonment of a request established never to have been accepted.
- [x] **CLI-DEL-011**: If a duplicate or older deletion response arrives, then the app shall preserve any recorded acceptance and retirement without recreating the owner.
- [x] **CLI-DEL-012**: When a deletion result belongs to an inactive player, the app shall reserve the outcome for that player's private view without changing the active player's session, notices, drafts, saves or pending requests.
- [x] **CLI-DEL-013**: When resuming a player with a pending deletion record, the app shall apply CLI-ACCT-023 or resume accepted cleanup before ordinary sync, registration or guest recovery.
- [x] **CLI-DEL-014**: When the recorded owner key has been consolidated, the app shall apply accepted deletion cleanup only to the verified originating player in that environment, including its current mapped owner.
- [x] **CLI-DEL-015**: If deletion is canceled before durable submission, then the app shall leave no resumable deletion request.
- [x] **CLI-DEL-016**: When the original player reopens a retained closed machine, the app shall offer only its own deletion status and separate local erase in the account area without revealing any receipt secret.
- [x] **CLI-DEL-017**: While the original machine and player context are both absent, the app shall reconcile the deletion receipt privately without exposing its status to another player.
- [x] **CLI-DEL-018**: When an earlier upload returns a receipt during the suspension of CLI-ACCT-023, the app shall hold that receipt durably with its original player and request for reconciliation under CLI-SYNC-007 only upon definitive refusal of deletion and before any upload retry.
