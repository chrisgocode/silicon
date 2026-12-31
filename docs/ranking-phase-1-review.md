# Ranking · Phase 1 review

**Status: approved on 31 December 2026 with one change: a single list of everyone, and everybody is on it by default.** So there is no Same start and no joining, guests are listed too, and a switch hides whoever does not want to be seen. The rest was approved as written, with the remaining phases in one go. What was built is in the [review](ranking-review.md). Below is the proposal as it was.

This phase changes the [high-level design](high-level-design.md#the-ranking-shows-what-the-server-has-confirmed) only. No requirement, rule, server or app code has changed. The [pictures](ideas/ranking.html) show the pages, and the [study](ideas/ranking-study.md) has the research and measurements.

## The idea

**Players are ranked by the Operations that the server has confirmed. The first view compares you with the 50 active players who started closest to you, the second with everyone.**

## What changes in an approved decision

So far the design said that solo progress never counts for a ranking, because the server cannot prove when an offline tap was made. That still holds for prizes. A ranking that pays nothing can use the confirmed save, because the server recalculates every decision and bounds the time. The planned seasons with their own machine and badges stay as they are, for later.

## How it works

| Step | What happens |
|---|---|
| You play and sync, as today | The server recalculates your save and reports its position to the database |
| New: the same report carries your Operations | About two more rows on top of about 26 |
| Every five minutes | One pass stores the top 100 and a thousand marks with exact places |
| You open Ranking | The server finds the nearest mark and counts from there. Or it reads your 50 neighbors by start |

## Decisions

1. **Same start first, Everyone second?** Recommended: yes. Everyone alone would mostly show who installed the game first.
2. **Names suggested by the game instead of typed?** Recommended: yes. Typed names need a filter, reports, blocking and quick answers.
3. **Joining by choice, and only with Sign in with Apple?** Recommended: yes. It gives one entry for each person. Guests can look.
4. **No rewards?** Recommended: yes. Prizes would invite cheating and need the separate seasonal machine.

## Not known yet

- **How it feels with few players.** With fewer than 50 active players Same start shows all of them, however far apart they began. No invented players fill it up.
- **The real cost of a write** and the speed on D1. Phase 5 measures both.
- **Later purchases.** If the store ever sells something that raises Operations, its buyers need their own answer here.

## After the approval

Phase 2 settles the service, the database table, the addresses of the server, the word list for names and the pages, including offline, empty and signed-out states. App Store privacy details and the privacy policy must name the ranking before release.
