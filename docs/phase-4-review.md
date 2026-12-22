# SILICON · Phase 4 review

**Status: approved on 22 December 2026, with all three recommendations below.** They are now in the requirements, which adds 5 to the counts on this page. Phase 4 looked for requirements that two people could reasonably build differently, and for rules that clash when combined. An independent AI reviewer read only the documents. I checked each of its findings and did my own pass. No tests or game code have been written for this architecture.

**504 requirements: 444 active and 60 deferred.** Phase 3 ended with 439. The approved guest fix added 11, and this audit added 54 and reworded 33.

## Your decisions

You accepted all three recommendations.

### 1. When you use two devices in turn, should their play combine automatically?

**Today's design would ask far too often.** You buy memory on your phone while your iPad is closed. Later you buy a core on the iPad. Both purchases are affordable. The current rule still calls it a conflict, because one device was open while the other was closed.

**Recommendation: combine them, and count time as active if either device was active.** Overlapping time still counts once. Purchases that truly cannot coexist would still ask you to choose. Affected rules: `MCH-MERGE-002`, `CLI-SYNC-010`.

### 2. If a phone's clock was fast but nothing you did depended on it, should sync simply correct it?

Today, extra time over 120 seconds always opens a “Review two saves” screen, even when every purchase, unlock and finished job stays the same.

**Recommendation: correct it and tell the player how much time was removed.** The cloud still never credits more than real time, so this opens no exploit. If a purchase or unlock did depend on the extra time, the player still chooses. Affected rules: `MCH-TIME-004`, `MCH-TIME-005`.

### 3. When you change prices or balance, should saves move to the new rules automatically?

The design says how a save moves but not whether the player is asked first.

**Recommendation: move automatically once everything is synced, with a short notice of what changed.** Levels, currency, unlocks and running research are kept, and research repeat stays off until the player accepts the new prices. Asking each player would let some stay on old rules forever, and you would have to support those rules indefinitely. A rollback would not move saves backward. Affected rules: `CAT-MIG-002`, `CAT-ACT-004`.

## Problems found and repaired

Your approved goals already settled these, so I made the repairs.

### Saves and syncing

| Problem | Repair |
|---|---|
| Once a save was held for review, the player's later play had no way to reach the server | Later play joins the held version, and the comparison refreshes |
| If another device synced while you compared saves, the choice could overwrite it or never go through | The old comparison is withdrawn at once and a new one is prepared |
| A save held only because time was missing stayed held | The server checks again when enough time has passed and confirms it without asking |
| A slow or delayed first sync looked like a fast clock | The first upload states when the machine started. A quick model of 20,000 random histories showed no false differences, and no gain from a dishonest start time |
| A phone clock set a few minutes wrong could cause a review after every restart | The app learns its clock's error at each sync and corrects for it. A second model of 20,000 random runs never counted time twice |
| Time since another device's last sync might never be paid | It is paid once, as time away |
| Nothing said what happens after the server rejects an upload | The save stays playable, the cloud save is offered, and the app tries again after an update |
| “Synced” and “Saved on this device” could both apply | One status shows at a time. A fully confirmed save says “Synced” even offline |

### Accounts and recovery

| Problem | Repair |
|---|---|
| Signing in with Apple after playing offline could show an empty machine | The app links the current machine first |
| Reinstalling could start over although a cloud save exists | The app offers the cloud save and separate new play |
| A stolen short-lived sign-in could attach a second Apple ID to an account | A linked profile cannot link another Apple ID |
| After recovery, a device with a newer save could silently replace it with the older one | That device sends its signed save first, and the player chooses |
| An interrupted guest import could leave the new profile stuck | The import is saved first and finishes on the next launch |
| Repeat rules disagreed about sign-in replies and temporary errors | Sign-in replies repeat for 10 minutes. Failed requests that changed nothing simply run again |
| Deleting an account did not close other open sessions in the requirements | It does, and an old save is never uploaded to a different account |
| Apple reviews apps with test download records, which the live server would refuse | Those records are accepted with a one-day limit |
| A guest returning years later could hold a signature the server no longer recognizes | Uncompromised verification keys are kept |

### Game rules and releases

| Problem | Repair |
|---|---|
| Several refusal reasons could apply to one tap | They now have a fixed order. An unused reason was removed |
| The two-hour away limit appeared in the design but not in a requirement | Added for the first catalog |
| A machine closed right after it was created had no defined away limit | The limit now applies from the first absence |
| Turning off the active rules could leave none active | Another version must become active in the same step |
| Play made on switched-off rules had no defined response | It is stored and held, never discarded |

The API contract now lists the “under review”, “expired” and “archived” upload results, the missing sign-in errors and the new first-upload field. Every response now carries the server time.

## How this was checked

| Check | Result |
|---|---|
| Independent review | 27 findings. 24 were accepted, some with a different repair. 3 are your decisions above |
| Second look at the changes | The same reviewer reread my repairs and found 16 problems in them, one serious: time could be counted twice after a sync. I repaired all 16. Those last repairs have had only my own checks |
| Format and references | Every requirement has a unique ID and one behavior. Every cited ID exists |
| API | Valid, with 14 valid examples. All 44 operations name their requirements |

**Where the reviewer looked hardest and found nothing wrong:** the worked example's arithmetic, interval splitting and milestone timing, clock abuse beyond the cases above, access through signed saves, and lost deletion receipts. If you want to spot-check one thing, read the time rules, `MCH-TIME-001` to `MCH-TIME-012`.

**Not checked:** anything running on Cloudflare or an iPhone. That includes whether iOS keeps sign-in details after a reinstall, how iOS identifies a restart, speed targets, and which download record Apple's reviewers actually send. Developer reports say it is a test record, and I found no official Apple statement for this exact case.

## Next

After you approve, Phase 5 writes tests from the active requirements before any game code.
