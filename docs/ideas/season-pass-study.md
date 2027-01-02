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

**What fits SILICON:** two lanes, buying late pays everything, and a theme for each season. **What does not:** the phone's clock, looks that never return, and a percentage of production for money.

## What Apple asks

- Currency that was bought [may not expire](https://developer.apple.com/app-store/review/guidelines/). A lane that never closes is safely within that.
- An app without important account features must be usable without signing in. We found no rule that forbids asking for it before a purchase. We do not ask for it.
- Apple keeps 15% in its [Small Business Program](https://developer.apple.com/app-store/small-business-program/), which one has to join, and 30% otherwise.
- The product would be a consumable, bought once for each season. Then a new season needs no new product in the store. Apple does not restore these, so our server has to remember them.

## What players say

Single voices and no survey. There is little about idle games in particular.

- [PC Gamer](https://pcgamer.com/games/third-person-shooter/helldivers-2-and-marvel-rivals-convinced-me-battle-passes-should-never-expire) argues that passes should never expire. [The Gamer](https://www.thegamer.com/halo-infinites-battle-pass/) praises the same in Halo Infinite.
- [Videogamer](https://www.videogamer.com/features/marvel-rivals-battle-pass-still-gives-players-massive-fomo-and-it-should-be-fixed) finds that a pass that cannot be bought later still creates pressure, even if it never expires once bought. So earlier seasons stay open for buying.

## How much the lanes may pay

Each row is one whole game with daily.1 and every goal finished, where the additional Insights were spread over the week's goals. A "step" is the Insights that one step of the present stage pays. The week began on the first day.

| Additional steps a week | Player | Neural Network | Ending begins | First ten stars together |
|---|---|---:|---:|---:|
| None, as today | Regular | day 9.6 | day 17.4 | 41 days |
| 2 | Regular | 8.9 | 16.7 | not played |
| 6 | Regular | 8.8 | 16.4 | 34 days |
| 12 | Regular | 8.1 | 15.4 | 31 days |
| None, as today | Light | 11.1 | 20.0 | not played |
| 6 | Light | 10.0 | 18.3 | not played |

With every goal finished, a player climbs 8.75 levels a week. **The free lane is then worth about 1.5 steps a week and both lanes together 8.75.** So a player without the pass should reach the ending near day 16.7, and a buyer between day 15.4 and 16.4. These two are read from the table and were not played as such.

**Insights help less and less.** Three times as many bring the ending only a quarter of a day sooner, six times as many 1.3 days. So the pass is useful, and a player without it is not left behind.

## Not measured

The lanes exactly as proposed, buying late, players who finish only some goals, and more than ten stars.
