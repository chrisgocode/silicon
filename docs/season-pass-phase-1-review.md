# Season pass · Phase 1 review

**Status: waits for approval.** This phase changes the [high-level design](high-level-design.md#season-pass) only. No requirement, rule, server or app code has changed, and nothing was created in the App Store or at RevenueCat. The [drawing](ideas/season-pass.html) can be tapped, and the [study](ideas/season-pass-study.md) has the measurements.

## The idea

**Your daily goals fill a path of 30 levels.** Four goals make a level. Who finishes every goal needs 24 days.

| | Free | Copper lane, $4.99 |
|---|---|---|
| Most levels | 1 hour of Cycles | Insights of 1 step |
| Every fifth level | Insights of 1 step | the same |
| Levels 1, 8, 15, 22 and 30 | as above | a look: portrait, title, frame, Overclock light, room colors |
| Level 30 | a medal | room colors |

One step is 20 Insights at Neural Network and 100 after the ending. A whole season pays 5 steps for free and 25 more in the paid lane.

## What is different from Orbivore

- **A season does not end on a date.** It ends when you have finished it, and the next begins by itself. Nobody misses anything.
- **No points.** The goals you already have fill it.
- **An earlier season can still be bought.**
- **30 levels and not 100,** so that all are on one page without scrolling.

As in Orbivore, buying late pays everything you have already reached. The key says beforehand how much that is.

## The pace

| Every goal finished | Ending begins | First ten stars |
|---|---:|---:|
| Today | day 17.4 | 41 days |
| Free lane | about day 16.7 | not played |
| With the paid lane | between day 15.4 and 16.4 | 31 to 34 days |

## Decisions

1. **A season without an end date?** Recommended: yes. It works offline, needs no trusted clock and suits Apple's rule that bought currency may not expire. The price: less pressure to buy, so probably fewer sales than with a month that closes.
2. **Insights in the paid lane?** Recommended: yes. Looks alone are a thin offer. It does sell some speed, about one day until the ending.
3. **Buyers stay in the one ranking?** Recommended: yes. It pays nothing.
4. **Guests may buy?** Recommended: yes, with one offer to link Apple afterwards. A guest who loses the phone without linking loses the purchase.
5. **$4.99 for each season?** Recommended: yes. Of that, $4.24 remains after Apple's 15%, if you join its Small Business Program. RevenueCat is free up to $2,500 a month.
6. **The remaining phases of the free half in one go, with one review at the end?** Recommended: yes, as for Daily. The paid half gets a review of its own, because it is about money.

## Not known yet

- **The lanes exactly as proposed have not been played.** The numbers are read from similar games.
- **How many materials come with the first version.** Each needs a palette that looks good in every stage. The pictures here show one stage only.
- **Insights are not sold yet.** When they are, the paid lane should give clearly more than the same money there.

## After the approval

First the free half with its levels and page, which needs no store. Then RevenueCat, the product and the paid lane, tested in TestFlight without real money. Both are released together.
