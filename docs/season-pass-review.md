# Season pass, free half · Review

**Status: built and live on staging, waiting for your review.** TestFlight build 30000065 has it. The [idea](season-pass-phase-1-review.md) was approved on 2 January 2027. The paid half with RevenueCat follows with its own review.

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

Everything stays as it is. **The move to the new rules is one-way,** as with Daily. You agreed to it on 2 January 2027. Should something feel wrong, a newer list corrects it.

## What was checked

| Check | Result |
|---|---|
| Rules | 2,480 tests. In random games the engine and a separate calculator give the same answers |
| Older rules | The new engine returns the same bytes for every pinned example of all older lists |
| Pace | Simulated players up to the ending, with and without the season. Each season ends within its 30 full days |
| Server | 1,625 tests |
| The app's logic | 696 tests, 70 of them the same again with older rules. One of them plays a season that the app has never seen |
| The app with the real server code | Two phones on a bad connection climbed levels, collected and ended a season in three games. Both phones and the server agree |
| The screens | All 122 tests in Xcode Cloud, build 30000064. The Season page also on a small iPhone, 375 by 667 points |
| Requirements | 2,070 active, none without a test or other evidence |
| Staging | Backed up, 43 of 43 objects. The new list is served as in the repository. A trial player moved over, a new one started and played, and both asked for their deletion |

The checks found four mistakes, all corrected. The list opened one level too far down, so the first reward was half hidden. The coin on golden rows was a black dot. At the largest text a small iPhone cut off the word Cycles. And the engine kept an old value for a moment after a lab project was removed, which no published list could show.

## Not checked yet

- **How it feels on a real iPhone.** That is your part.
- **A real new week and the end of a real season.** Both were only played with a clock that jumps.
