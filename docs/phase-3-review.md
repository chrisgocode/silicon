# SILICON · Phase 3 review

**Status: approved on 22 December 2026.** Phases 1 and 2 are also approved. You also approved the guest fix and the deferral of seasons and the store. Phase 3 turns the design into 439 testable requirements. No tests, benchmarks or game code have been written for this architecture.

The counts on this page are from Phase 3. Later changes are in the [Phase 4 review](phase-4-review.md).

Each requirement has a permanent ID, such as `ECO-MILE-001`. Tests and code will use that ID so any behavior can be traced back to its reason. An empty box means active and not built. **D** means agreed but deferred.

## Requirements by module

| Module | Active | Deferred | Covers |
|---|---:|---:|---|
| [Economy](intent/economy/economy-specs.md) | 76 | 3 | Prices, production, timers, unlocks, away income, engine selection |
| [Machine](intent/machine/machine-specs.md) | 80 | 0 | Uploads, confirmation, elapsed time, conflicting saves, archives |
| [Client](intent/client/client-specs.md) | 72 | 2 | Offline play, saving, syncing, save review, main screen |
| [Access](intent/access/access-specs.md) | 60 | 1 | API rules, guests, Apple sign-in, sessions, account deletion |
| [Content](intent/content/content-specs.md) | 29 | 1 | Publishing rules, downloads, moving saves to new rules |
| [Operations](intent/operations/operations-specs.md) | 61 | 2 | Delivery, backups, staff actions, recovery, privacy, performance |
| [Commerce](intent/commerce/commerce-specs.md) | 1 | 21 | Purchases and refunds |
| [Seasons](intent/seasons/seasons-specs.md) | 0 | 30 | Ranked play |
| **Total** | **379** | **60** | |

## Your decisions

### 1. What should happen to a guest who stays away for more than 30 days?

**The approved design loses their cloud connection.** A guest's sign-in lasts 30 days and has no other login behind it. After that, the game still works on their phone, but their progress usually cannot sync again. A new cloud profile would need every step since the start, and the phone keeps only the latest confirmed save and later steps. The same happens when a guest restores the game onto a new phone, because the sign-in does not move with the backup. Coming back after a month is normal for an idle game.

**Recommendation:** let the phone's signed save start a new cloud profile. The server already signs each confirmed save, so it can check that the progress is genuine. The player keeps their progress and syncing resumes. This would copy solo progress only. It would not open the old profile, and it would refuse a save from a deleted account.

If you agree, I will add this to the Access and Machine designs and write its requirements before Phase 4. The current requirement is `ACC-SESS-001`.

### 2. Should seasons and the store wait?

I marked both as deferred. The approved delivery order starts with an offline purchase and recovery, then research and automation, then seasons and commerce. Tests in Phase 5 would cover the active requirements only. **I recommend keeping this order.**

## Changes to the approved design

These carry out your answers or settle wording that a test could not check.

| Change | Reason |
|---|---|
| You can confirm your own staff proposals | You run SILICON alone. Each change still takes two steps, a typed target ID, a written reason and an audit record. A second person can be required later. |
| An unresolved save conflict does not block a rules update | The design said the save must be “quiescent” without defining it. It now means that the requesting device has nothing waiting to upload. |
| A “manual decision” is any player action other than a wait marker | The design used an undefined “genuine foreground decision” to end an absence. |
| Every error code has one HTTP status | Two unused codes were removed. |
| The 20-per-hour limit names its actions | It covers sign-in links, session revocations, account deletions and restores. |

## Consistency report

| Check | Result |
|---|---|
| Format | All 439 requirements use the EARS form and have a unique ID under the correct module |
| References | Every cited ID exists. No active requirement depends on a deferred one |
| API coverage | All 43 operations list the requirements they carry out. Every error code has a defined status |
| Dependencies | All 35 declared links between modules now name the requirements they rely on |
| Coverage | A section-by-section reading added missing requirements for engine limits and selection, HTTPS, unknown response fields, Low Power Mode and catalog shutdown |
| Contradictions | One tension remains. The 30-day guest sign-in works against the project's rule to preserve player choices. See decision 1 |
| Scope | Solo, seasonal, guest, linked, development and foundation-only behavior is named inside each affected requirement |

I performed this review myself. No independent reader has checked the requirements. Phase 4 looks for lines that two people could reasonably build differently, and an independent reader is most useful there.

## Next

After you approve Phase 3, Phase 4 audits how the requirements work together and brings any ambiguous ones to you. Tests come in Phase 5 and implementation in Phase 6.
