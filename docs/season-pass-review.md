# Season pass, free half · Review

**Status: built, waiting for your review.** The [idea](season-pass-phase-1-review.md) was approved on 2 January 2027. The paid half with RevenueCat follows with its own review.

![From left: the Hub with the new row, the list with three rewards to collect, a finished season with its medal, and the medals on Profile](images/season.png)

## What you get

1. **Season, a row of its own at the bottom of the Hub,** below Daily. It shows the season, your level and the days left.
2. **50 levels in five weeks.** Every finished goal of Daily moves you along: two goals for each of the first ten levels, three for each after. That is 140 goals, or four full weeks out of five.
3. **One list from top to bottom.** Most levels pay an hour of Cycles, every fifth pays Insights, and level 50 gives the medal of the season. One tap collects everything that is ready.
4. **After level 50 it goes on:** every three goals pay one more hour of Cycles.
5. **Nothing is lost.** What you did not collect is paid to you when a new week begins.
6. **Medals on Profile,** one for each season that you finished.

Season opens together with Daily, so it begins as soon as your save has the new rules. Goals from before do not count.

## A new season is data

There is one page for all seasons, and the app knows none of them by name. The published list gives each season its name, colors, length, levels and rewards. To add one, describe it in a short file:

```json
{ "item": "frost", "name": "Frost", "color": "9fe8ff", "light": "e4f9ff", "track": "standard" }
```

`node scripts/add-season.mjs frost.json` writes the next list. Once it is released, installed apps load it by themselves. A season can also bring its own length and levels. The [steps](intent/content/content-design.md#adding-a-season) are in the design.

A season that somebody may be playing never changes: the server refuses such a list. **A new kind of reward or new pictures still need a new app.**

## What differs from the approved idea

| What | Why |
|---|---|
| Your next season is the first one in the list that you have not had | So a new one can stand anywhere, also at the top |
| Each season has its own entry instead of sharing one set of levels | You asked for it on 2 January 2027 |

## The pace

With every reward collected, a player with seven visits a day reaches the ending on **day 16.6 instead of 17.4**, and no stage later.

## Your save

Everything stays as it is. **The move to the new rules is one-way,** as with Daily. The new rules are not switched on yet.
