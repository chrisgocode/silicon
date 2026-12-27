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
- [x] **CLI-TIME-011**: When the player returns from an absence, the app shall show active income, away income, any capped time and completed work separately.
- [x] **CLI-TIME-012**: When adopting a checkpoint, the app shall settle its measured time first and then settle as away any time by which the credited-time mark is still earlier than that response's server time.
- [x] **CLI-TIME-013**: When a response contains the server time, the app shall save the difference between it and the device's clock.
- [x] **CLI-TIME-014**: When a machine without a confirmed checkpoint first receives the server time, the app shall settle its measured time and then set its credited-time mark to that server time.
- [x] **CLI-TIME-015**: When the app has settled time under CLI-TIME-012 or CLI-TIME-014, the app shall measure later elapsed time from that moment.
- [x] **CLI-TIME-016**: If a local tail claims over 120 seconds more than the time between an adopted checkpoint's anchor and that response's server time, then the app shall limit the tail to that available time.
- [x] **CLI-TIME-017**: When a confirmation reports more than 120 removed seconds, the app shall tell the player how much time was removed.
- [x] **CLI-TIME-018**: When a return summary includes capped time and the machine has reached the stage that opens coolers and can still buy one, the app shall say that the machine became too hot, how long it ran, and that coolers make it run longer.
- [x] **CLI-TIME-019**: When a return summary includes capped time and the machine has not reached the stage that opens coolers, the app shall say that time away has a limit, without naming coolers.
- [x] **CLI-TIME-020**: When a return summary includes capped time and the machine has its last cooler, the app shall say that the machine became too hot and how long it ran, without advising more coolers.
- [x] **CLI-TIME-021**: When a return summary covers an absence in which the machine placed orders, the app shall list what they bought in at most five lines: the designs by name, up to three and then the number of others, one line for each part with its number, and one line with the number of upgrade levels.
- [x] **CLI-TIME-022**: When a return summary covers an absence in which the machine started Overclock by itself, the app shall say how often.
- [x] **CLI-TIME-023**: When a return summary covers an absence in which steps were reached, the app shall name the highest one and the Insights that all of them paid.

## Syncing

- [x] **CLI-SYNC-001**: When the app launches, returns to the foreground or regains a permitted connection, the app shall attempt to sync pending solo history at once.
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
- [x] **CLI-SYNC-012**: When a request receives 401, the app shall refresh the session once and treat its credential as expired only if that refresh also returns 401.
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
- [x] **CLI-SYNC-025**: When the player leaves the app, signs out, erases the open save or opens another one while decisions are unsent, the app shall send them at once.
- [x] **CLI-SYNC-026**: While sending decisions before a sign-out, an erasure or a change of save, the app shall wait no longer than three seconds.
- [x] **CLI-SYNC-027**: If the signed app transaction is unavailable and the machine started no more than 120 seconds before the profile was registered, then the app shall send the first upload limited to the registration time without asking.
- [x] **CLI-SYNC-028**: When the player chooses to sync without the App Store check, the app shall state the play time, Operations and Cycles that would be removed, or that purchases or unlocks need the missing time, and shall send nothing until the player confirms.
- [x] **CLI-SYNC-029**: When the player taps to sync, the app shall sync at once and shall say when the server cannot be reached.
- [x] **CLI-SYNC-030**: When a save that was confirmed by another device before is opened with a connection, the app shall hold a decision made before the first answer about a newer save for at most one second, show at once that it was tapped, and then carry it out on the save that is current.
- [x] **CLI-SYNC-031**: If a held decision is no longer possible or costs another amount on the newer save, then the app shall charge nothing and show the present price.

## Save status and review

- [x] **CLI-REV-001**: While a solo save has unconfirmed decisions or has never been confirmed, and has no unresolved conflict, the app shall show “Saved on this device”.
- [x] **CLI-REV-002**: While a solo save has been confirmed and has no unconfirmed decisions and no unresolved conflict, the app shall show “Synced”, including while offline.
- [x] **CLI-REV-003**: While a solo save has an unresolved conflict, the app shall show “Review two saves” without blocking play.
- [x] **CLI-REV-004**: When the player opens a save comparison, the app shall show each version's device name, Operations, Cycles, purchases, jobs, last shared sync and time adjustment.
- [x] **CLI-REV-005**: When showing two versions with incompatible purchases, the app shall recommend the current cloud version and state why.
- [x] **CLI-REV-006**: When the player chooses a version, the app shall submit the comparison ID shown on screen.
- [x] **CLI-REV-007**: If a choice returns staleComparison or stalePosition, then the app shall show the new comparison, mark what changed and require a new choice.
- [x] **CLI-REV-008**: When the player postpones a save comparison, the app shall keep the local version playable.
- [x] **CLI-REV-009**: If the player made a decision after a comparison was created, then the app shall upload the added history and refresh the comparison before replacing the local version.
- [x] **CLI-REV-010**: When the player opens recoverable saves, the app shall show each expiry time and require confirmation before restoring one.
- [x] **CLI-REV-011**: While cloud recovery is in progress, the app shall show its status in place of any other save status.
- [x] **CLI-REV-012**: While the app has unconfirmed decisions, the app shall upload them before requesting an archive restore.
- [x] **CLI-REV-013**: While an upload is rejected as illegal, the app shall offer to load the cloud save and keep the local one recoverable.
- [x] **CLI-REV-014**: When a conflict was resolved on another device in favor of a version other than this device's, the app shall adopt the chosen save and keep any local play that was not uploaded as a recoverable save.
- [x] **CLI-REV-015**: If a choice returns staleComparison and the conflict is already resolved, then the app shall close the comparison and show the current save.
- [x] **CLI-REV-016**: When two versions in a comparison use different rule versions, the app shall say which one is on the older rules and that its production and Cycles will be raised when it moves.
- [x] **CLI-REV-017**: When a comparison shows a rule 4 save, the app shall also show the Insights earned, the number of learned skills and every running project.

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
- [x] **CLI-ACCT-003**: If an action would erase an unsynced local save, then the app shall state what will be lost and require confirmation.
- [x] **CLI-ACCT-004**: When a player requests account deletion, the app shall save the status secret, request key and exact request in Keychain before sending it.
- [x] **CLI-ACCT-005**: When the reply to a deletion request is lost, the app shall repeat the identical request.
- [x] **CLI-ACCT-006**: When account deletion is accepted, the app shall offer to erase the local save and shall not upload it again.
- [x] **CLI-ACCT-007**: When an unlinked guest with a signed checkpoint has an expired, revoked or missing credential, the app shall register a new guest and import that checkpoint without interrupting play.
- [x] **CLI-ACCT-008**: When an import of a guest's signed checkpoint succeeds, the app shall upload the later local history on the imported checkpoint.
- [x] **CLI-ACCT-009**: If an import returns accountExists, then the app shall keep the local save and offer Sign in with Apple.
- [x] **CLI-ACCT-010**: When an unlinked guest without a signed checkpoint loses its credential, the app shall register a new guest and upload the complete local history as a first upload.
- [x] **CLI-ACCT-011**: When an unlinked guest with local progress chooses Sign in with Apple, the app shall request linking before it offers a separate sign-in.
- [x] **CLI-ACCT-012**: When the app signs in to a different profile from the one a local save belongs to, the app shall keep that save separate and shall not upload it.
- [x] **CLI-ACCT-013**: When registering a guest in order to import a checkpoint, the app shall save the pending import first and finish it before any upload to that profile.
- [x] **CLI-ACCT-014**: If a repeated deletion request returns 403, then the app shall ask the player to confirm the deletion again.
- [x] **CLI-ACCT-015**: When the credential of a profile linked to Apple has expired, been revoked or is missing, the app shall offer Sign in with Apple.
- [x] **CLI-ACCT-016**: If an import returns 403 or 422, then the app shall keep the local save playable, stop retrying that import and state that this save cannot sync.
- [x] **CLI-ACCT-017**: While the app is loading the cloud save of a new sign-in, the app shall not count the time that passes as play.
- [x] **CLI-ACCT-018**: When a player signs out or erases a signed-in save, the app shall revoke that session on the server, and shall repeat the request on later syncs until the server confirms it or no longer accepts the sign-in.
- [x] **CLI-ACCT-019**: When a new machine first reaches the server, the app shall register a guest profile even if the player has not made a decision.
- [x] **CLI-ACCT-020**: If Apple's sheet cannot be shown within 10 seconds of a tap on Sign in with Apple because the server has not answered, then the app shall end the attempt and state that the server cannot be reached.
- [x] **CLI-ACCT-021**: If the only sign-ins left after a reinstall belong to saves in which no decision was ever sent, then the app shall not offer to load a cloud save.

## Main screen

- [x] **CLI-UI-001**: While the main machine is visible, the app shall show its production rate and next milestone, and under rule 1 its limiting resource.
- [x] **CLI-UI-002**: When showing a part or an upgrade that raises production, the app shall show the exact price of the levels a tap would buy and the resulting change in production.
- [x] **CLI-UI-003**: When showing an abbreviated amount, the app shall provide access to the exact amount.
- [x] **CLI-UI-004**: When showing the limiting resource of a rule 1 machine, the app shall identify it by text or shape as well as color.
- [x] **CLI-UI-005**: The app shall support Dynamic Type and VoiceOver for every control and status on the main screen.
- [ ] **CLI-UI-006**: Where Reduce Motion is enabled, the picture of the machine shall move nothing and shall keep all status information.
- [x] **CLI-UI-007**: When showing a retained unlock, the app shall show its source, including when the current threshold is higher.
- [ ] **CLI-UI-008**: When a player taps an available action on the oldest supported test device, the app shall show feedback within 100 milliseconds at the 95th percentile.
- [D] **CLI-UI-009**: While the device has no connection, the app shall disable ranked actions and show when their data was last updated.
- [D] **CLI-UI-010**: While a store benefit is pending, the app shall not show it as owned.
- [ ] **CLI-UI-011**: While Low Power Mode is on or the phone reports a serious thermal state, the app shall draw the picture of the machine at most 30 times a second and without the slow brightening of its places.
- [x] **CLI-UI-012**: While Sign in with Apple is in progress, the app shall state that it is connecting and shall not start a second attempt.
- [x] **CLI-UI-013**: While a stage remains, the app shall show the next stage, its threshold and the share of it already reached as text and as a bar.
- [x] **CLI-UI-014**: When both parts of a rule 1 machine limit production equally, the app shall name each of them as limiting.
- [x] **CLI-UI-015**: While a rule 2 machine has not reached the stage that opens a part, cooler, upgrade or project, the app shall not show it for purchase.
- [x] **CLI-UI-016**: When showing the cooler upgrade, the app shall show the exact price of the levels a tap would buy, the paid time away they add and the total that would result.
- [x] **CLI-UI-017**: While a rule 2 machine has reached the stage that opens power, the app shall let the player choose to buy 1, 10, 100 or the largest affordable number of levels with one tap.
- [x] **CLI-UI-018**: While the largest affordable number is chosen, the app shall show for each part, cooler and upgrade how many levels a tap would buy, or the price of one level if none is affordable.
- [x] **CLI-UI-019**: If a part, cooler or upgrade has fewer levels left than the chosen number, then the app shall offer the levels that are left.
- [x] **CLI-UI-020**: When the app is launched, the app shall choose one level for each tap.
- [ ] **CLI-UI-021**: While a machine has reached the stage that opens power, the picture shall show power as a third line beside core and memory.
- [x] **CLI-UI-022**: When showing an open project, the app shall show its level, price, duration and effect, the time left while it runs, and that research is busy while another project runs.
- [x] **CLI-UI-023**: When the player of a rule 2 machine that has reached the stage for plans with several projects opens the research plan, the app shall let them add, remove and reorder projects and set the highest price for one level.
- [x] **CLI-UI-024**: The app shall offer a way to reorder the research plan without dragging.
- [x] **CLI-UI-025**: When the player saves a research plan, the app shall record it as one decision.
- [x] **CLI-UI-026**: While research is open, the app shall say which project automatic research starts next or why it starts none.
- [x] **CLI-UI-027**: While a research plan is set and an open project is not in it, the app shall offer to add that project.
- [x] **CLI-UI-028**: When a rule 2 machine reaches one or more stages, other than by a migration to another rule version, the app shall show one card that names each stage, its production multiplier and what it opens, and says that prices and saved Cycles grew together.
- [x] **CLI-UI-029**: While a card of CLI-UI-028 (stages reached) or CLI-UI-031 (new rule version) is open, the app shall keep every control of the main screen usable until the player closes the card.
- [x] **CLI-UI-030**: When a card of CLI-UI-028 (stages reached) or CLI-UI-031 (new rule version) appears, the app shall announce it to VoiceOver.
- [x] **CLI-UI-031**: When the save on a device moves to another rule version, by its own request or by adopting a save that another device moved, the app shall show one card with the stages whose factor the move adds to production, the production before and after, and that nothing was taken away.
- [x] **CLI-UI-032**: If automatic research was on before the save moved to another rule version, then the card of CLI-UI-031 (new rule version) shall say that it has to be set again.
- [x] **CLI-UI-033**: While a rule 2 machine has reached the stage that opens the first upgrade, the app shall group parts, coolers and upgrades in the sections Compute, Memory and Power given in the economy design and show one section at a time.
- [x] **CLI-UI-034**: While a rule 2 machine has not reached the stage that opens the first upgrade, the app shall show cores and memory side by side without sections.
- [x] **CLI-UI-035**: While a rule 2 machine has not reached the stage that opens power, the app shall not show the Power section.
- [x] **CLI-UI-036**: While sections are shown, the app shall show for each section, as text, the share of production that its parts contribute.
- [x] **CLI-UI-037**: While sections are shown, the app shall mark every section in which one level of something is affordable.
- [x] **CLI-UI-038**: When the app is launched with sections shown, the app shall open the first section in which one level of something is affordable, or Compute if there is none.
- [x] **CLI-UI-039**: While the app is open, the app shall change the open section only when the player chooses one.
- [x] **CLI-UI-040**: When a purchase under rule 1 would not change production because the other part is the limit, the app shall name that limit beside it.
- [x] **CLI-UI-041**: When showing capacitors, the app shall show the exact price of the levels a tap would buy, the seconds they add to Overclock and the total that would result.
- [x] **CLI-UI-042**: When a part, cooler or upgrade is at its last level, the app shall say so and show no price.
- [x] **CLI-UI-043**: While Overclock runs on a rule 2 machine after its cooldown has passed, the app shall show the time left and offer to start it again.
- [x] **CLI-UI-044**: While a rule 2 machine has opened research but has not reached the stage for plans with several projects, the app shall offer automatic research for one project with a highest price for one level.
- [x] **CLI-UI-045**: When a machine reaches a further stage while a card of CLI-UI-028 (stages reached) is open, the app shall add that stage to the open card.
- [x] **CLI-UI-046**: When the app adopts a save whose stages were reached on another device under the same rule version, the app shall show no card for those stages.
- [x] **CLI-UI-047**: While no stage remains, the app shall say that every stage is reached and show no progress bar.
- [ ] **CLI-UI-048**: While a machine under rule 2 or later is visible, the picture shall draw the main line of each part as wide as its share of production and the output as wide as all of them together, and shall describe the shares to VoiceOver.
- [x] **CLI-UI-049**: When a purchase raises the Operations or Cycle rate, the app shall show the increase as an amount greater than zero, however small it is beside the total.
- [x] **CLI-UI-050**: While a rule 2 machine is visible, the app shall name no part as a limit on production.
- [x] **CLI-UI-051**: While a rule 3 machine is visible, the app shall meet CLI-UI-015 to CLI-UI-030 and CLI-UI-033 to CLI-UI-050 (the main screen under rule 2), apart from CLI-UI-040 (limits under rule 1), as for a rule 2 machine, with designs shown under CLI-UI-052 to CLI-UI-057 (designs) and the number of open designs in place of a share of production for their section.
- [x] **CLI-UI-052**: While a rule 3 machine has reached the stage that opens the first upgrade, the app shall show Designs as a further section after Compute, Memory and Power, to which CLI-UI-037 (affordable mark), CLI-UI-038 (first section shown) and CLI-UI-039 (no change by itself) apply.
- [x] **CLI-UI-053**: While a rule 3 machine has not reached the stage that opens the first upgrade, the app shall show its open designs and the next closed one below core and memory.
- [x] **CLI-UI-054**: When showing the Designs section, the app shall list the open designs first and then the next three closed ones of the stages already reached, in catalog order, each closed one with its effect, what it needs and how much of that is owned.
- [x] **CLI-UI-055**: While further closed designs exist beyond those of CLI-UI-053 and CLI-UI-054 (the next closed ones), the app shall neither show nor count them.
- [x] **CLI-UI-056**: While the player owns a design, the Designs section shall offer a list of all owned designs with their effects.
- [x] **CLI-UI-057**: When a design opens, the app shall mark it and the Designs section with the word New until the player leaves the section or the app after seeing it on this device.
- [x] **CLI-UI-058**: While a part of a rule 3 machine has a further milestone, its row shall show at which number it doubles and how many are missing, as text and as a bar, and shall show neither after the last milestone.
- [x] **CLI-UI-059**: While a rule 3 machine has reached the stage that opens power, the app shall also let the player choose Next, which buys the levels missing until the part's next milestone.
- [x] **CLI-UI-060**: While Next is chosen, a tap shall buy one level of anything without milestones and as many as Max of a part that has passed its last milestone.
- [x] **CLI-UI-061**: When a player buys a design, the app shall buy exactly one level, whatever amount is chosen.
- [x] **CLI-UI-062**: When showing an entry that changes income while away, the length or strength of Overclock, part prices or research time, the app shall show the value before and after the purchase, with every factor included, as the engine's quote gives it.
- [x] **CLI-UI-063**: When showing a design that grows, the app shall show its effect now, its highest effect if it has one, and what it grows with.
- [x] **CLI-UI-064**: When the levels that a tap would buy raise the bonus of an owned design that grows, the row shall name what that design strengthens.
- [x] **CLI-UI-065**: While a rule 3 machine owns anything that raises away, the app shall show its income during paid time away without Overclock, and the away allowance, in a second line below the rate.
- [x] **CLI-UI-066**: The app shall take the name of every rule 3 upgrade, design and project from the catalog and describe its effect from what it raises.
- [x] **CLI-UI-067**: The app shall show an upgrade that raises core or operations in Compute, one that raises memory or cycles in Memory, and any other in Power.
- [x] **CLI-UI-068**: When showing an abbreviated amount of at least 10^33 and below 10^66, the app shall use a unit of its own for every step of 1,000.
- [x] **CLI-UI-069**: If the next stage of a save needs more Operations after it moves to rule 3 than before, then the card of CLI-UI-031 (new rule version) shall name the stage and its new threshold.
- [x] **CLI-UI-070**: When a save moves from rule 1 or rule 2 to rule 3, the card of CLI-UI-031 (new rule version) shall say in one sentence that parts now double at certain numbers and that there are designs to build.
- [x] **CLI-UI-071**: While a stage that is not reached yet brings designs, the Designs section shall name the next stage that does.
- [x] **CLI-UI-072**: While no design is left to build and no further stage brings one, the Designs section shall say that every design is built.
- [x] **CLI-UI-073**: When a stage brings designs, the card of CLI-UI-028 (stages reached) shall say that there are new designs, without naming or counting them.
- [x] **CLI-UI-074**: While Next is chosen and the balance does not pay for all levels up to the next milestone, the row shall show their number and total price and shall buy nothing.
- [x] **CLI-UI-075**: If a player owns more levels of something than a later catalog allows, then the app shall show it as being at its last level.
- [x] **CLI-UI-076**: While a rule 4 machine is visible, the app shall meet CLI-UI-051 to CLI-UI-075 (the main screen under rule 3) as for a rule 3 machine, except where a requirement that names rule 4 says otherwise.
- [x] **CLI-UI-077**: While a rule 4 machine has a step or stage left, the app shall show, in place of CLI-UI-013 (next stage), whichever comes first, its threshold, the share of it already reached and the Insights it pays, if any, as text and as a bar.
- [x] **CLI-UI-078**: While the next step of a rule 4 machine belongs to the stage it has reached, the app shall also name the next stage and its threshold in a second line, or leave the line out if no stage remains.
- [x] **CLI-UI-079**: While a rule 4 machine is in a stage with further steps, the app shall show the number of its step behind the name of the stage as a Roman numeral, and shall read it to VoiceOver as a number.
- [x] **CLI-UI-080**: While a rule 4 machine has reached every stage and every step, the app shall meet CLI-UI-047 (every stage is reached).
- [x] **CLI-UI-081**: While a rule 4 machine has earned Insights, the app shall show one row below Designs that opens the skill tree and says how many Insights can be spent.
- [x] **CLI-UI-082**: While a rule 4 machine has earned no Insights, the app shall show nothing about skills or Insights except what the progress line says under CLI-UI-077 (next step).
- [x] **CLI-UI-083**: While a skill can be learned now, the row of the skill tree shall carry the mark of CLI-UI-037 (affordable), as text as well as a sign.
- [x] **CLI-UI-084**: When a step has paid Insights, the row of the skill tree shall show the word New until the player opens the tree on this device.
- [x] **CLI-UI-085**: When the skill tree is open, the app shall show the Insights to spend, the next step that pays with its threshold, and a list of all branches with the number of skills learned in each.
- [x] **CLI-UI-086**: When the skill tree is open, the app shall show the places of one branch at a time from top to bottom and let the player choose another branch.
- [x] **CLI-UI-087**: When a place holds two skills, the app shall show them together under the heading Choose one.
- [x] **CLI-UI-088**: When showing a skill, the app shall show its name, its effect, its cost and exactly one state in words: learned, can be learned, the number of Insights missing, needs the skill above, not chosen, or what the machine needs first.
- [x] **CLI-UI-089**: When a skill can be learned, the app shall show each value that it changes for this machine before and after, as the engine's quote gives it, and nothing that stays the same.
- [x] **CLI-UI-090**: When showing a skill that raises orders, autoOverclock or labs, the app shall say when the machine will act or how many projects will run at once.
- [x] **CLI-UI-091**: When a player taps Learn on a skill that can be learned, the app shall record it as one decision, and shall ask for confirmation first only if the place holds two skills, naming both.
- [x] **CLI-UI-092**: While a rebuild is available and a skill is learned, the skill tree shall offer Rearrange skills.
- [x] **CLI-UI-093**: While the player rearranges skills, the app shall show the Insights left and the production, income while away, away allowance and Overclock before and after the whole change.
- [x] **CLI-UI-094**: While the marked skills equal the learned ones, cannot stand together or cost too much, the app shall keep the button that confirms the rebuild disabled and say why.
- [x] **CLI-UI-095**: When the player leaves the rebuild without confirming, the app shall change nothing.
- [x] **CLI-UI-096**: When a rebuild was confirmed, the app shall say that the next stage brings the next one, or that none remains in this era if no stage is left.
- [x] **CLI-UI-097**: If the machine changes while the player rearranges skills, then the app shall calculate the values again and shall keep the marks that are still possible.
- [x] **CLI-UI-098**: While a skill that raises orders is learned, its branch shall offer a switch each for parts, upgrades and designs and a reserve of 0, 10, 25, 50 or 75%, and say in one sentence what the machine will do with these settings.
- [x] **CLI-UI-099**: When the player leaves the skill tree or the app with changed settings for orders, the app shall record them as one decision before any time away begins, and shall record none if nothing changed.
- [x] **CLI-UI-100**: When a rule 4 machine reaches one or more steps while the app is open, the app shall name the highest and the Insights paid in one line and announce it to VoiceOver, and shall add the Insights to the card of CLI-UI-028 (stages reached) if a stage was reached with them.
- [x] **CLI-UI-101**: When the app adopts a save whose steps were reached on another device under the same rule version, the app shall show no message for those steps.
- [x] **CLI-UI-102**: While several projects run, the app shall show each with its level and the time left.
- [x] **CLI-UI-103**: While a rule 4 machine has a free research slot, the app shall offer every open project and shall say that research is busy only while every slot works.
- [x] **CLI-UI-104**: When a save moves to rule 4, the card of CLI-UI-031 (new rule version) shall say how many times larger its numbers became, if they did, that its progress to the next stage stayed the same if it came from rule 3, how many Insights it received, and that there is a skill tree.
- [x] **CLI-UI-105**: If a save moves from rule 3 to rule 4 and moved with its goal, then the card of CLI-UI-031 (new rule version) shall not show the higher threshold under CLI-UI-069 (a further goal) as a longer way.
- [x] **CLI-UI-106**: The app shall take the names of branches and skills and the shape of the tree from the catalog, so that a new branch or skill appears without a new version of the app.
- [x] **CLI-UI-107**: While the skill tree is shown, the app shall keep every part of it usable at the largest text size and with VoiceOver, read the places from top to bottom with their state, and give no meaning by line or color alone.
- [x] **CLI-UI-108**: If the cost of a skill changes or the machine can no longer learn it between showing it and the tap or the confirmation, then the app shall learn nothing and show the skill as it is now.
- [x] **CLI-UI-109**: If another save is adopted while the settings for orders are open with unsaved changes, then the app shall keep the changes on screen if that save has a skill that raises orders, and shall otherwise drop them.
- [x] **CLI-UI-110**: If all three switches for orders are off, then the app shall say that nothing will be ordered.
- [x] **CLI-UI-111**: When several updates of the screen overlap, the app shall never replace a newer state of the open save by an older one, or by a state of another save.
- [ ] **CLI-UI-112**: The app shall show every screen, system sheet, keyboard and its launch screen in dark colors, whatever appearance the device is set to.
- [ ] **CLI-UI-113**: The app shall give its own text and symbols a contrast of at least 7 to 1 on the background they stand on and at least 4.5 to 1 on filled controls.

## The living machine

“The picture” means the drawing of the machine on the main screen. “The strip” means the small one of CLI-PIC-027. The places, the numbers that fill them and the messages stand in the tables of [The living machine](client-design.md#the-living-machine).

### What it shows

- [ ] **CLI-PIC-001**: While the main machine is visible, the app shall draw the picture of the highest stage it has reached, with the places that the design gives for that stage.
- [ ] **CLI-PIC-002**: While a stage has an earlier one, the first place of Compute shall show the whole picture of that earlier stage.
- [ ] **CLI-PIC-003**: The picture shall fill as many places of each part as the formula and the table of the design give for the number owned.
- [ ] **CLI-PIC-004**: While a place is empty, the picture shall outline it with dashes, and shall close the outline of the next one in proportion to the way from the last filled place, or leave it open below the first number of the design's table.
- [ ] **CLI-PIC-005**: While the stage and the rules stay the same and the number of a part does not fall, the picture shall not empty a place of that part.
- [ ] **CLI-PIC-006**: While a rule 1 machine is visible, the picture shall hatch the width of a line that production does not use.
- [ ] **CLI-PIC-007**: While a stage or step is left to reach, the pulses shall stand closer together the more of the way to the next stage, or to the last step in the last stage, is done on a logarithmic scale between the thresholds of the progress line, starting at that of the present stage, or at 1 Operation in Transistor, and shall stand farthest apart below it.
- [ ] **CLI-PIC-008**: While no stage and no step is left to reach, the pulses shall stand as close together as they can.
- [ ] **CLI-PIC-009**: While coolers are open, the picture shall show their channels, outlined while the player owns none and otherwise wider with each level up to the highest one.
- [ ] **CLI-PIC-010**: While a project is open, the picture shall show one block for each research slot, at work while a project runs in it and outlined otherwise.
- [ ] **CLI-PIC-011**: The picture shall show one mark for each owned design, in the color and hatching of Compute if it raises core or operations, of Memory if it raises memory or cycles, of Power if it raises supply, away or Overclock, and of the output if it raises anything else.
- [ ] **CLI-PIC-012**: While Overclock runs, the picture shall let every line, filled place and block glow.
- [ ] **CLI-PIC-013**: The app shall not brighten any area of the picture larger than one place more than twice within a second.
- [ ] **CLI-PIC-014**: If the machine has reached a stage that the app has no picture for, then the app shall draw the last stage it knows.

### Purchases

- [ ] **CLI-PIC-015**: When a purchase, a project started by a tap or a change of skills is saved on the device, the picture shall close a bright frame, at least 2 points thick, on what the design names for it within one second.
- [ ] **CLI-PIC-016**: When one tap buys several levels, the picture shall show one arrival.
- [ ] **CLI-PIC-017**: While more than six arrivals overlap, the picture shall draw the newest six.
- [ ] **CLI-PIC-018**: If a tap is refused or not saved, then the picture shall show no arrival.
- [ ] **CLI-PIC-019**: If neither the picture nor the strip can be seen when a purchase is saved, then the app shall not show its arrival later.

### Zooming out

- [ ] **CLI-PIC-020**: When a machine reaches a stage in any other way than those of CLI-PIC-025 (no zoom), the picture shall zoom out from the earlier stage to the new one within two seconds.
- [ ] **CLI-PIC-021**: When several stages were reached together, the picture shall make one zoom through the pictures between them within two seconds.
- [ ] **CLI-PIC-022**: While the picture zooms, the app shall keep every control usable.
- [ ] **CLI-PIC-023**: If less than half of the picture can be seen when a stage is reached, then the picture shall zoom once when half of it is seen, also if the app was closed in between.
- [ ] **CLI-PIC-024**: When a stage is reached during a zoom, the picture shall finish it and then zoom on to the newest stage.
- [ ] **CLI-PIC-025**: When a stage changes by adopting a save of another device, by a move to another rule version or by choosing another save, the app shall change the picture without a zoom and end one that waits or runs.

### Size, strip and the machine alone

- [ ] **CLI-PIC-026**: The picture shall take the full width of the page in its fixed shape, but at most 480 points of height and at most the height below the top row.
- [ ] **CLI-PIC-027**: While no more than 120 points of the picture's height are left below the top row, the app shall show a strip below the top row that covers the rest of it, with the machine, its production rate and the Cycles to spend.
- [ ] **CLI-PIC-028**: While the strip is shown, it shall show arrivals, Overclock and zooms as they happen.
- [ ] **CLI-PIC-029**: When the player taps the strip, the app shall go back to the top of the page.
- [ ] **CLI-PIC-030**: When the strip appears or disappears, the app shall not move the page below it.
- [ ] **CLI-PIC-031**: While an accessibility text size is set, the window is lower than 600 points, or VoiceOver or Switch Control runs, the app shall not show the strip.
- [ ] **CLI-PIC-032**: When the player taps the picture, the app shall show only the machine and its message on the whole screen, until the player taps again, swipes down or uses Close.
- [ ] **CLI-PIC-033**: When a stage is reached while only the machine is shown, the app shall zoom there and shall show the card on the page afterwards.

### For everyone

- [ ] **CLI-PIC-034**: The app shall describe the picture to VoiceOver as one element with the stage, the number of each part, the coolers, the running projects, the number of built designs and whether Overclock runs, and with the action to show only the machine.
- [ ] **CLI-PIC-035**: When an arrival or a new message is shown, the app shall not announce it to VoiceOver.
- [ ] **CLI-PIC-036**: Where Reduce Motion is enabled, the picture shall change to a new stage without waiting, with a fade of at most half a second, brighten the place of an arrival without moving it, and glow steadily during Overclock.
- [ ] **CLI-PIC-037**: Where Increase Contrast is enabled, the picture shall draw outlines and lines in their full color.
- [ ] **CLI-PIC-038**: Where Smart Invert is enabled, the app shall leave the colors of the picture as they are.

### Battery and speed

- [ ] **CLI-PIC-039**: While the phone reports a critical thermal state, the app shall draw the picture still.
- [ ] **CLI-PIC-040**: While the picture is scrolled away, covered by a sheet or in the background, the app shall not draw it.
- [ ] **CLI-PIC-041**: The app shall never draw the picture and the strip of one window for the same moment.
- [ ] **CLI-PIC-042**: While the busiest picture, a Supercomputer with every place filled, every design, two projects and Overclock running, is drawn for ten minutes on a supported iPhone without Low Power Mode, at least 99 of 100 frames shall appear on time at 60 a second and the phone shall report no more than a fair thermal state.
- [ ] **CLI-PIC-043**: While the picture of CLI-PIC-042 (the busiest one) is drawn on a supported iPhone, the app shall show feedback to 95 of 100 taps within 100 milliseconds.
- [ ] **CLI-PIC-044**: Where the app was installed through TestFlight or Xcode, the settings shall offer a page that measures CLI-PIC-042 (frames and heat) and CLI-PIC-043 (taps), and shall not offer it otherwise or while the app cannot tell.
- [ ] **CLI-PIC-045**: While the measurement runs, the app shall keep the screen on.
- [ ] **CLI-PIC-046**: When the measurement is complete, the page shall show the share of late frames, the thermal state at the start and at its highest, the battery used, the time within which 95 of 100 taps were answered, the model of the iPhone, the build of the app and whether Low Power Mode was on.
- [ ] **CLI-PIC-047**: If the player leaves the page or the app during the measurement, then the app shall end it without a result.
- [ ] **CLI-PIC-048**: The measurement shall change no save and send nothing.

### Found in the audit

- [ ] **CLI-PIC-049**: The app shall remember on the device, for each save, the stage whose picture was last shown, and shall start the zoom of CLI-PIC-020 (a new stage) there.
- [ ] **CLI-PIC-050**: If the app remembers no stage for a save, then it shall show the picture of the present stage without a zoom.
- [ ] **CLI-PIC-051**: The app shall show the cards of CLI-UI-028 (stages reached) and CLI-UI-031 (new rule version) directly below the picture and its message.
- [ ] **CLI-PIC-052**: When the picture comes into sight, it shall show the machine and Overclock as they are at that moment, without repeating what happened out of sight, except for a waiting zoom.
- [ ] **CLI-PIC-053**: The picture shall draw the line of every part that the player owns at least 3 points wide.
- [ ] **CLI-PIC-054**: When the size of the window changes during a zoom, the picture shall go on with it at the new size.

### Messages

- [ ] **CLI-MSG-001**: While the main machine is visible, the app shall show below the picture the last message in the order of the design whose condition the save meets.
- [ ] **CLI-MSG-002**: The app shall decide which messages are reached from the save alone, so that the same save has the same messages on every device.
- [ ] **CLI-MSG-003**: While a zoom to a new stage waits or runs, the app shall keep the earlier message, and shall show the new one when the zoom ends.
- [ ] **CLI-MSG-004**: The app shall show a message without covering a control and without asking for a tap.
- [ ] **CLI-MSG-005**: When the player opens Messages in the settings, the app shall list every message reached, the last one in the order of the design first, and shall neither count nor hint at others.
- [ ] **CLI-MSG-006**: While no stage of the machine belongs to artificial intelligence, no message shall contain the word I.
