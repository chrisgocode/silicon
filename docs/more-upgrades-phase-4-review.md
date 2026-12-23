# More upgrades · Phase 4 review

**Status: approved on 23 December 2026, with all three recommendations.** Phase 4 looked for requirements that could be built in two ways, and for rules that clash when combined. No game, server or app code has changed.

There are **15 new requirements** and 24 reworded ones. The update now has 106 new requirements in total, and 2 existing ones are open again.

## Your decisions

### 1. Discounts that come in levels cannot get weaker later

A save keeps what it bought. If Lithography got weaker in a later list, old strong levels and new levels could together push a price to zero.

**Recommended:** a later list can make its levels dearer or end them earlier, but not weaken them. This affects only Lithography today. Every other upgrade and every design can still be made stronger or weaker freely.

### 2. The "While away" line leaves out Overclock

With Overclock running, the present rate is high for a short time. The line could include that, but the number would be wrong a minute after you close the app.

**Recommended:** leave Overclock out, so the line shows what you can count on.

### 3. Two devices offline at the same time

Say your iPad is open while your phone is away, both without a connection. When they sync, that time counts as open, as it does today. With the new upgrades, being away can earn more, so the joined save can hold less than one device showed.

**Recommended: keep it.** It is the same result as with one device. If a purchase would no longer be affordable, nothing is dropped: the app asks which save to keep. It cannot happen while the devices are online.

## Mistakes the audit prevented

These could have harmed a save or the game:

| Found | Now |
|---|---|
| A later list could turn "seconds" of an upgrade into "percent". The save would then hold a wrong number | An upgrade can never change what it does. It needs a new name and place in the list instead |
| New rules were compared only with the ones that are live. After a rollback, some saves are on others | They are compared with every list whose saves can move to them |
| Refined process strengthens all upgrades. A discount upgrade could have reached 100% | It never strengthens discounts |
| A list could have set a doubling at a number that nobody can reach | Such a list is refused |

## Gaps found and closed

### Game rules

| Question the requirements left open | Answer now |
|---|---|
| A later list asks for more parts for a design | It is locked again until you have them, but never if you already own it |
| A later list has fewer levels than you own | You keep them, and the app shows the last level |
| An update makes Overclock stronger while it runs | From the next start or the next purchase that improves it |
| Automatic research after the move | Off, as after every move. The card says so |
| Which discount counts when one purchase buys many parts? | The one from before the purchase |
| What is a "day", and does the wait for Supercomputer count as a wait? | 24 hours from the start, and yes |

### On screen

| Question the requirements left open | Answer now |
|---|---|
| **Next** costs more than you have | It shows how many levels are missing and their price, and buys nothing |
| A design opens while the app is closed | It is marked **New** until you have seen it |
| A stage brings designs | Its card says that there are new designs, without giving them away |
| Every design is built | The section says so |
| What share of production does the Designs section show? | None. It shows how many designs are open |
| The first card after the update | It also says in one sentence that parts now double and that there are designs |
| The summary advises more coolers, but you have the last one | It no longer does. This also corrects the present game |
| Does the app calculate effects of designs itself? | No, the engine gives every number, also how long a project will take |

## Checked and unaffected

Uploads, time rules, accounts, recovery and the store. Designs are ordinary purchases for all of them. Seasons never use income while away.

## Checks

- Draft 17 of the API contract has one change: a growing design no longer needs a highest value, because Shared knowledge has none. All three lists, a new save and the new purchases fit it.
- All 681 server and engine tests and all 176 app tests pass with it.
- I measured variety again with the exact definition. A regular player buys at least 11 different things each day. The longest wait is 43 hours, the one for Supercomputer. The limit is 48.
- 106 requirements have no test yet, which is expected until phase 5.
- I did this audit myself. No independent reader took part.

**Not proven yet:** the pace and the 10% rule for the new list. They come from the estimate until the real engine plays it in phase 6.

## Next

After approval, phase 5 writes the tests, which must fail at first. Phase 6 then builds the update.
