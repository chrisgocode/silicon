# Skill tree · Phase 4 review

**Status: approved on 25 December 2026, with both recommendations.** Phase 4 looked for requirements that could be built in two ways, and for rules that clash when combined. No game, server or app code has changed.

There are **10 new requirements** and 11 reworded ones. The update now has 177 new requirements in total, and 2 existing ones are open again.

## Your decisions

### 1. The machine leaves you something to spend

The design let automatic orders spend everything. I had the trial play that, with a player who learns Automation first:

| Kept back at first | Visits with nothing to buy | Days to Supercomputer |
|---|---:|---:|
| **Nothing (the design so far)** | **11 of 48** | 7.8 |
| 25% | 4 of 48 | 7.8 |
| **50%** | **1 of 48** | 7.8 |
| 75% | 1 of 48 | 7.8 |

**Recommended: start with 50%.** It costs no time, and you nearly always come back to something you can buy. You can still choose 0, 10, 25, 50 or 75%. Automatic orders stays worth its Insights: without it, this player needs 18% longer.

### 2. A short wait when you switch between devices

Say you play on your iPhone, then open your iPad and tap at once, before it has heard about your iPhone. That makes two versions of one save. Today they can often be joined. With automatic orders they rarely can, so the app would have to ask you which save to keep.

**Recommended:** in that moment a tap waits up to one second for the server's answer. The button reacts at once. It only happens with a connection, and only if you have used the save on another device. Offline nothing ever waits.

## Mistakes the audit prevented

| Found | Now |
|---|---|
| The card after the update would have said "your progress stayed the same" to very old saves too. For them it is not true | It says so only when it is. Very old saves are told their new goal, as in the last update |
| When you choose between two saves, automatic orders would have counted as your purchases. A save you hardly played could have looked like the busier one | Only your own purchases count. Insights, skills and every running project are shown as well |
| The list of what the machine bought was sorted by number. Millions of parts would have pushed a new design off the list | New designs come first, by name, then parts, then upgrades |
| Changing the order settings on two offline devices would have forced you to choose a save | The later change simply counts |

## Gaps found and closed

| Question the requirements left open | Answer now |
|---|---|
| A very old save has a stage but fewer Operations than the stage needs today | It keeps the stage and gets the Insights up to it |
| The cost of a skill changes just before you tap | Nothing is learned, and the app shows the new cost |
| You leave the app with changed settings for orders | They are saved before your time away begins, so they already apply |
| Another save arrives while you change these settings | Your changes stay on screen if that save has Automatic orders |
| A device's clock runs a little fast, and an order falls into the extra seconds | Treated like a finished project today: the server waits until that time has really passed |
| Do things ordered by the machine count for "ten different things a day"? | Yes, but a new requirement checks that you still find something to buy yourself on nine of ten visits |

## The four situations from phase 3

| Situation | Result |
|---|---|
| The update arrives while you are away | The absence goes on with its paid time. Automation starts once you have learned it |
| A very old save meets all changes at once | It moves step by step in one go. Two gaps, both closed above |
| A stage is reached between two orders | Prices and Cycles rise together, so the next order buys as before |
| The list changes while you rearrange skills | The values are calculated again, and marks that are still possible stay |

## For later

**The next era needs a careful entrance.** If you wait at Supercomputer for months, your Operations will be far beyond the first goals of Networks, and you could jump through several stages at once. This does not affect the skill tree. I noted it for the design of that era.

## Checked and unaffected

Accounts, recovery, uploads, the store and older app versions. Seasons stay deferred.

## Checks

- The API contract got one clearer description and no other change.
- All 1,161 server and engine tests pass. I did not run the app tests again, because no app code changed.
- 177 requirements have no test yet, which is expected until phase 5.
- I did this audit myself. No independent reader took part.

**Not proven yet:** the pace and the 10% rule. The new trial covers the reserve only, and still approximates automation. The finished engine decides in phase 6.

## Next

After approval, phase 5 writes the tests, which must fail at first. Phase 6 then builds the update.
