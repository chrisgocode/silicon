# Networks · Phase 3 review

**Status: approved on 29 December 2026, with both recommendations and the wish for faster progress.** The numbers below are those of that day. [Phase 4](networks-phase-4-review.md) replaced them. This phase turns the approved design into numbered requirements that can be tested. No game, server or app code has changed, and there are no new tests yet.

## What changed

There are **198 new requirements**. **15 existing ones** now ask for more than today's code does, so they are open again.

| Module | New | Open again | Covers |
|---|---:|---:|---|
| [Economy](intent/economy/economy-specs.md) | 104 | 0 | Links, exact numbers of parts, branches that split, jobs, lab time, the Challenge, Breakthroughs, moving a save, pace |
| [Client](intent/client/client-specs.md) | 63 | 15 | Five tabs, the Hub and its four pages, the skill tree, Network in Build, the return summary |
| [Content](intent/content/content-specs.md) | 24 | 0 | Checks on a new list before it goes live, and what a later list may change |
| [Machine](intent/machine/machine-specs.md) | 7 | 0 | Two phones that start different jobs while offline |
| **Total** | **198** | **15** | |

The rules that run today keep their requirements and tests. `ECO-VER-020` says that the new engine must give exactly the same results for them.

## The requirements that matter most

| Promise | Requirement |
|---|---|
| A job never takes longer than it says | `ECO-TASK-010`, `ECO-TASK-017` |
| Jobs take nothing from production | `ECO-TASK-005` |
| Every line on the skill tree means that one skill opens the other | `CLI-TREE-022` |
| You see the way to a skill further out | `CLI-TREE-024`, `CLI-TREE-025` |
| Every purchase, skill and Breakthrough adds something | `ECO-LINK-004`, `ECO-LINK-005`, `ECO-PATH-007` |
| Every one of them matters by at least 10% | `ECO-PACE-017`, `ECO-PACE-018`, `ECO-PACE-026` |
| No path through the tree is a trap | `ECO-PACE-019`, `ECO-PACE-020` |
| Never more than 36 hours without something new | `ECO-PACE-016` |
| Your save keeps everything, the research plan included | `ECO-MOVE-029`, `CAT-MIG-027` |
| Automation saves every tap at once | `CLI-AUTO-006`, `CLI-AUTO-007` |
| No tile in the Hub ever moves | `CLI-HUB-002`, `CLI-HUB-009` |

## Mistakes I found and fixed

| Found | Now |
|---|---|
| **A lab-time job that ran into a new stage paid 80 times too much.** The design multiplied its pay like Cycles | Only Cycles grow with a stage. I measured the whole era again |
| **Jobs weigh far more than I had reported.** Without any jobs the era takes about three times as long, not "more than 30% longer". My first runs stopped too early. Most of it comes from the 18 one-time Insights | A new limit: at most twice as long. See decision 2 |
| Swapping a skill could have made a running job take longer than promised | What is left of the job shrinks with it |
| A machine that starts jobs by itself could have given different results when the app settles the time in pieces | It starts one at the end of a full second |
| A branch could have needed the Insights of jobs to be affordable at all | Only Insights of steps count for that check |
| Nothing said what the five new stages look like | See decision 1 |

## The numbers after the correction

Only the last goal changed, to 5 × 10^97. All other prices and strengths are those of phase 2.

| Question | Result | Limit |
|---|---|---|
| Length of the era for a regular player | 15.8 days | 12 to 18 |
| Longest wait for something new | 31 hours | 36 |
| Weakest design | Deep layers, 13% | 10% |
| Weakest upgrade or project | Smart routing, 28% | 10% |
| Weakest skill | Good reputation, 24% | 10% |
| Slowest order in the Networking branch | 21% longer | 25% |
| Link bundles or Priority lanes | Equal | |
| Without a Breakthrough | 21% longer | at least 10% |
| Only Cycle jobs, or only lab-time jobs | 5% longer, and no difference | 15% |
| Four visits a day of one minute | 49% longer | |

A machine that has waited at Supercomputer keeps its lead:

| Waited until day | Enters at | Rest of the era |
|---|---|---|
| 14 | Data Center I | 14 days |
| 30 | Data Center II | 11 days |
| 60 | Data Center IV | 8.5 days |
| 120 | Edge Network I | 6.7 days |

These numbers come from a changed copy of the engine. The finished engine decides.

## Decisions

### 1. Five new pictures of the machine

The design never said what Data Center to Neural Network look like. Without new pictures you would look at the Supercomputer for two weeks. **Recommended:** each stage gets its own picture and message in this update. I draw them in phase 4 and show them to you before anything is built.

### 2. Jobs count for less

**Recommended:** without any jobs the era takes at most twice as long. In a test, one Insight for each new kind of job in place of two, with the others paid by the stages, and smaller pay came to 1.9 times. The exact numbers follow when the real engine runs, and I report every change.

## Consistency

- I compared the design with the requirements section by section. There are no duplicate or unknown requirement numbers.
- The project's own check reports 198 requirements without a test. That is expected until phase 5.
- The editor for automatic orders is replaced by the page in the Hub. Its 14 requirements hold until that page is built and are then removed.

## Next

After approval, phase 4 looks for unusual situations that the requirements do not answer yet, and brings the pictures.
