# Skill tree · Phase 3 review

**Status: approved on 24 December 2026.** This phase turns the approved design into numbered requirements. No game, server or app code has changed, and there are no new tests yet.

## What changed

There are **167 new requirements**. **2 existing ones** now ask for more than today's code does, so they are open again.

| Module | New | Open again | Covers |
|---|---:|---:|---|
| [Economy](intent/economy/economy-specs.md) | 106 | 0 | Steps and Insights, skills, rebuilding, two labs, automation, goals that move, moving a save, pace |
| [Client](intent/client/client-specs.md) | 35 | 0 | The tree, rearranging, settings for orders, what happened while away, the card after the update |
| [Content](intent/content/content-specs.md) | 19 | 2 | Checks on a new list before it goes live, and what a later list may change |
| [Machine](intent/machine/machine-specs.md) | 7 | 0 | Two phones that learn or rearrange skills while offline |
| **Total** | **167** | **2** | |

The present rules keep their requirements and tests. `ECO-VER-013` says that the new engine must give exactly the same results for them.

## The requirements that matter most

| Promise | Requirement |
|---|---|
| Learning a skill always adds something | `ECO-SKILL-003`, `ECO-SKILL-015` |
| Every single skill matters by at least 10%, and so does each side of "choose one" | `ECO-PACE-010` |
| Every upgrade, design and project still matters by at least 10% | `ECO-PACE-009` |
| Never more than 36 hours without something new | `ECO-PACE-008` |
| No branch is a bad start | `ECO-PACE-011` |
| Your save moves with its goal, and the update never slows it down | `ECO-GOAL-002`, `ECO-GOAL-005`, `ECO-PACE-012` |
| Automation works only while you are away, within the paid time | `ECO-AUTO-001` |
| Rearranging can never lose Insights or shorten something that already runs in your favor | `ECO-REB-008` to `ECO-REB-010` |
| The app shows what the machine did by itself | `CLI-TIME-021`, `CLI-TIME-022` |
| A new branch or skill can appear without an app update | `CLI-UI-106` |

## Gaps I found and closed

None of these changes a decision you made.

| Found | Now |
|---|---|
| Two skills could have done nothing at the moment you learned them. One example is Thorough studies before any project has finished | Such a skill stays locked, and the app says what the machine needs first |
| Rearranging without giving up a skill would have used up your one chance | It is only used up when a skill is dropped |
| Rearranging away from Faster labs would have made a running project longer | What already runs never gets worse |
| A skill you keep while rearranging might have been charged at a newer, higher cost | It keeps its cost and strength |
| Automatic Overclock could have started in the last second of paid time, for nothing | It starts only while paid time is left |
| The end of an absence was unclear when an hour was only half over | Orders come only after full hours |
| The design said nothing mentions Insights before the first ones, but the progress line names them | The progress line may, nothing else does |
| Changed settings for orders were saved only on leaving the tree | They are also saved when you leave the app |
| At Supercomputer the app would have promised a next stage that does not exist yet | It says that none is left in this era |
| The new limit of 36 hours would also have applied to today's list, which cannot meet it | Today's list keeps its limit of two days |
| In a season, skills that only help while away would do nothing | Noted for later: a season needs its own list. Seasons stay deferred |

## Consistency report

- **Coverage:** I compared the approved design with the requirements section by section. Rules that carry over from today's game are cited by number instead of being written twice.
- **Contradictions:** the ones I found are listed above and fixed in the design as well.
- **Links:** no duplicate or unknown requirement numbers.
- **Tests:** all 1,161 server and engine tests pass. I did not run the app tests again, because neither the app nor the contract changed. The project's own check reports 167 requirements without a test. That is expected until phase 5.

**Not proven yet:** the pace, the 10% rule and the spread between branches. They hold in the trial, which approximated Second lab, automation and the second side of three choices. The finished engine decides in phase 6.

## Next

After approval, phase 4 looks for unusual situations that the requirements do not answer yet. Four are already on the list: an absence that is open during the update, a very old save that meets all changes at once, a stage reached between two automatic orders, and an update of the list while someone is rearranging skills.
