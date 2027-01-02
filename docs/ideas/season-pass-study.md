# SILICON · Season pass study

Research and measurements behind the [season pass](../high-level-design.md#season-pass), 2 January 2027. The [drawing](season-pass.html) can be tapped.

## What Orbivore does

Read from its version 1.1.3 and from the screenshot of 2 January. Only numbers and behavior were studied. Nothing of its pictures, texts or code is used.

| | Orbivore |
|---|---|
| Length | One calendar month by the phone's clock |
| Levels | 100, each 40 points |
| Points | From nearly everything: waves, rivals, challenges, gifts. No limit per day |
| Free lane | 2.5 minutes of income on each level, some small echoes, 30 of the skill currency, a badge |
| Paid lane | $4.99. 200 of the skill currency, as many as its $9.99 chest, 16 larger production bonuses, 8 looks and a title |
| Buying late | Pays every level already reached |
| After the last level | A few small extra levels |
| When the month turns | Rewards that wait are paid. The looks of that month never return |

**What fits SILICON:** two lanes, buying late pays everything, and a theme for each season. **What does not:** the phone's clock, one date for everybody, and a percentage of production for money.

## How long, and how many levels

**Three known phone games have passes with 50 levels, and they run for one to one and a half months.** The numbers come from pages about each game, some of them a few years old.

| Game | Levels | Season |
|---|---:|---|
| [Brawl Stars](https://supercell.com/en/games/brawlstars/blog/news/incoming-changes-to-the-brawl-pass/) | 50 | 1 month |
| [Marvel Snap](https://outof.games/marvel-snap/guides/275-a-guide-to-marvel-snaps-season-pass/) | 50, then small prizes | a new one each month |
| [Honkai: Star Rail](https://prydwen.gg/star-rail/guides/nameless-honor) | 50, later 70 | 45 days |
| [Clash Royale](https://trophycoach.com/guides/pass-royale-q2-2026-rewards-guide) | 35 in [2019](https://gamerefinery.com/battle-pass-trend-mobile-games) | 28 or 35 days, whole weeks |
| [Idle Miner Tycoon](https://gamerefinery.com/battle-pass-trend-mobile-games) | not found | 1 month |
| [A browser idle game](https://dev.to/idlecultivation/what-a-season-teaches-browser-idle-games-2061) | 30 | 6 weeks |
| [AFK Journey](https://parsers.vc/news/250105-the-monetization-mechanics-of-afk-journey/) | 100 | 75 days |
| Orbivore | 100 | 1 month |

What people who write about passes advise. None of them shows the data behind it.

- [Cubix](https://www.cubix.co/blog/battle-pass-design/): 50 to 60 levels for four to six weeks, 100 for eight to twelve.
- [Deconstructor of Fun](https://www.deconstructoroffun.com/blog/2022/6/4/battle-passes-analysis): one month is the usual length on phones, shorter is better, and a repeating reward belongs after the last level. Somebody who buys a long pass in its last week has to play very much.
- [Playio](https://blog.playio.co/battle-pass-monetization): a player in the intended group should finish about a week early.
- [One collection of numbers](https://voxbooster.com/blog/battle-pass-statistics-2026/) says that 38.5% of buyers finish 100 levels. It names a source but links none, so we do not rely on it.
- Players complain when a pass becomes work, as with [The Finals](https://gamesradar.com/the-finals-battle-pass-takes-more-than-100-hours-to-finish-and-players-are-urging-the-dev-not-to-make-it-such-a-huge-time-sink-in-the-future), whose first pass took more than 100 hours.

**What follows for SILICON.** Five weeks lie between the 30 and 40 days that the owner named, and match the weeks of Daily.

| | Goals possible | Goals needed | Each day | Full weeks that can be missed |
|---|---:|---:|---:|---:|
| 30 days, 50 levels | 150 | 140 | 4.7 of 5 | none |
| **35 days, 50 levels** | **175** | **140** | **4 of 5** | **1** |
| 42 days, 50 levels | 210 | 140 | 3.3 of 5 | 2 |
| 35 days, 100 levels | 175 | 140 | 4 of 5 | 1 |

A hundred levels in the same time would need 1.4 goals each. Every goal already pays Cycles at once, so most levels would say nothing new, and each could pay only half as much.

## What Apple asks

- Currency that was bought [may not expire](https://developer.apple.com/app-store/review/guidelines/). Insights that were paid out stay for good. Levels that were never reached were not paid out. Apple does not name this case, but it is how passes with an end date work everywhere.
- An app without important account features must be usable without signing in. We found no rule that forbids asking for it before a purchase. We do not ask for it.
- Apple keeps 15% in its [Small Business Program](https://developer.apple.com/app-store/small-business-program/), which one has to join, and 30% otherwise.
- The product would be a consumable, bought once for each season. Then a new season needs no new product in the store. Apple does not restore these, so our server has to remember them.

## What players say

Single voices and no survey. There is little about idle games in particular.

- [PC Gamer](https://pcgamer.com/games/third-person-shooter/helldivers-2-and-marvel-rivals-convinced-me-battle-passes-should-never-expire) argues that passes should never expire. [The Gamer](https://www.thegamer.com/halo-infinites-battle-pass/) praises the same in Halo Infinite.
- [Videogamer](https://www.videogamer.com/features/marvel-rivals-battle-pass-still-gives-players-massive-fomo-and-it-should-be-fixed) finds that a pass that cannot be bought later still creates pressure, even if it never expires once bought. The owner decided for an end date. What softens it: time for a missed week, nothing earned is lost, and everybody has the full five weeks.

## How much the lanes may pay

Each row is one whole game with daily.1 and every goal finished, where the additional Insights were spread over the week's goals. A "step" is the Insights that one step of the present stage pays. The week began on the first day.

| Additional steps a week | Player | Neural Network | Ending begins | First ten stars together |
|---|---|---:|---:|---:|
| None, as today | Regular | day 9.6 | day 17.4 | 41 days |
| 2 | Regular | 8.9 | 16.7 | not played |
| 3 | Regular | 8.9 | 16.5 | not played |
| 6 | Regular | 8.8 | 16.4 | 34 days |
| 12 | Regular | 8.1 | 15.4 | 31 days |
| 16 | Regular | 7.8 | 14.8 | 29 days |
| None, as today | Light | 11.1 | 20.0 | not played |
| 2 | Light | 10.4 | 18.8 | not played |
| 12 | Light | 9.6 | 17.8 | not played |

With every goal finished, a player reaches level 15 in the first week and about 12 more in each of the next three. **The free lane is then worth 2 or 3 steps a week. Both lanes together are worth 16 steps in the first week and 12 or 13 after that.** So a regular player without the pass should reach the ending near day 16.6, and a buyer from the first day between day 14.8 and 15.4. Both are read from the table, because the rules of the season do not exist in the engine yet.

**Insights help less and less.** Six times as many as in the free lane bring the ending 1.3 days sooner. So the pass is useful, and a player without it is not left behind.

## Not measured

The lanes exactly as proposed, buying late, players who finish only some goals, and more than ten stars.
