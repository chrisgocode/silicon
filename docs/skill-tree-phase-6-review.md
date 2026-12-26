# Skill tree · Phase 6 review

**Status: built, tested and live on staging since 26 December 2026. The app is TestFlight build 30000011. Approved on 26 December 2026.**

## What was checked

| Check | Result |
|---|---|
| Engine, server and pace | 1,905 of 1,905 passed |
| App, logic | 261 of 261 passed, three times in a row |
| Screens on a simulator, with Apple's accessibility audit | 14 of 14 passed on an iPhone 18 Pro with iOS 27.3 (Xcode Cloud build 30000010, 5:55) |
| Real app against the real server code, with skills | All passed, with 12 random games on two phones over a bad network |
| The same with the three older sets of rules | All passed, with 13 random games. One set of rules hit the limit for staff changes when five games ran at once, and passed with three |
| Looked at by eye | The tree in light and dark, rearranging, the settings for orders, and the largest text |
| Requirements | 887 active: 879 built and tested or shown, 8 still to measure or do before release ([Evidence](evidence.md)) |

## The one number that changed

| Number | Approved | Now | Reason |
|---|---|---|---|
| Power planes | Power makes 3 times as much | **3.25 times** | Leaving it out delayed Supercomputer by only 9.96%. Now it is 10.9% |

No price, no stage, no step and no number of Insights changed.

## The pace with the real engine

| Player | Supercomputer after |
|---|---:|
| Light | 7.8 days |
| Regular | 6.6 days |
| Keen | 6.0 days |

- **The 10% rule holds for everything.** The weakest upgrades are Grid (12.4%) and Cluster (12.5%). The weakest skills are Better masks (10.8%), Power planes (10.9%) and Faster rhythm (10.9%).
- Whichever branch you finish first, the difference to the fastest is at most 23.8%. The limit is 25%.
- The longest wait for something new is 24 hours. It was 46.5 hours before the skill tree.

## Requirements and design texts that changed

| Where | Change | Reason |
|---|---|---|
| `ECO-PACE-010` | Leaving out a skill also leaves out a later skill that only makes it faster | Without Automatic Overclock, Faster rhythm has nothing to speed up |
| Client design | The settings for orders stand directly below Automatic orders, not at the end of the branch | They were below four other skills |
| The list itself | The app needs build 30000007 or newer | Xcode Cloud now numbers the builds. The number approved before would have let older apps in |

## Tests that changed after approval

| Test | Change | Reason |
|---|---|---|
| Speed of a full absence | At most 1,000 levels of an upgrade instead of 10,000 | The published rules allow no more than 1,000 |
| "with an allowance of 5 no order is divided" | Expects more than one piece instead of more than two | Two pieces are correct there |
| Pinned examples for the app | The number of work steps in 13 of 31, and the strength of Power planes | They came from the trial calculator |
| Pace of the tree | Two tests also skip the skills described under `ECO-PACE-010` | See above |
| `guards.test.ts`, a level that repeated on one device | The second device now also makes a decision | It contradicted `MCH-MERGE-015`, which you approved in phase 5 |
| Three app tests for the tree | Their test machines had fewer Insights than their steps pay, or could not tell three parts apart | Such machines cannot exist |
| Two older app tests about running time | They play offline | Their clock jumped ten seconds during one reply, which failed now and then on a busy computer |
| What a skill changes | A time is compared by its number | The screen now says "17 sec" and VoiceOver "17 seconds" |
| "Without an answer the decision is carried out after a second" | Waits until that second is being counted | On a busy computer the simulated clock could move too early, and the test then waited forever |
| Two phones learning a skill (live) | Plays until there are enough Insights | It looked at a tree that was never opened |

## What looking at it changed

- What a skill changes is now one short line for each value, such as "Operations a second 3.75T → 6.25T". It was a paragraph.
- "3.25 times as much" instead of "225% more".
- Rearranging starts at the top, where the comparison stands, and counts the chosen skills instead of the learned ones.
- At large text sizes the sheet jumps to the branch you open.
- The sheet has its own title and Done button, because Apple's did not grow with the text.
- Times are short ("10 sec → 17 sec"), so each change fits on one line.
- The old values are darker. On the newest iPhone their grey nearly failed Apple's contrast check.

## Staging

- The new list is active as policy revision 4. The app and the server hold the same bytes. Saves from all three older lists can move to it.
- Apps older than build 30000007 keep playing the old rules and ask for the update.
- Your save was at revision 110 with the old list when this was written. It moves when the new app opens it. A copy from before the change is in `/root/silicon-backups/2026-12-26-before-skills`.

## The cloud check needed three runs

| Run | Finding | Outcome |
|---|---|---|
| 30000008 | The grey old values nearly failed the contrast check | They are darker now |
| 30000008 | One audit never got an answer from Apple's audit service, while the simulator's speech service kept crashing | Nothing changed for it, and it passed in both later runs |
| 30000009 | The audit could not follow a text in the branch buttons through the text sizes | The buttons stand in a plain grid now, and the audit passes |

Audits now report every finding of a screen in one run, so this takes fewer runs next time.

## Not shown yet

- **Your own save moving to the skill tree**, because that needs your phone.
- **Speed on an iPhone** and the other open rows in [Evidence](evidence.md).
- The check takes 5:55 in the cloud. The goal is under 5 minutes.
