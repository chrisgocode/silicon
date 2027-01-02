# Daily · Review

**Status: live on staging for trying out since 2 January 2027, not merged yet.** TestFlight build 30000059 has it. The [idea](daily-phase-1-review.md) was approved on 2 January 2027. Rules, requirements, tests and code were done in one go, as agreed.

![From left: the Hub with the new row, the page with a prize to take, the page late in the game, and the grey key Perks](images/daily.png)

## What you get

1. **Daily, a row of its own at the bottom of the Hub.** Ranking and everything else stay where they were.
2. **Five goals a day,** such as Buy 100 parts or Overclock 5 times. Each one pays Cycles the moment it is done. The arrows swap a goal for another one, free and as often as you like.
3. **Seven prizes a week,** at 1, 5, 10, 15, 20, 25 and 30 goals. The first four pay 1 to 4 hours of Cycles, the last three pay the Insights of 1, 2 and 3 steps. A golden one is a button.
4. **Nothing is lost.** A prize that you did not take is paid to you when the new week begins. There are no streaks and no notifications.
5. **A grey key Perks** from the start, with the stage that opens it. Tap it to see all ten.

Daily opens with Computer, so you have it at once in your present game.

## The pace

| Every goal finished, every day | Ending without Daily | With Daily |
|---|---:|---:|
| Seven visits a day | day 19.6 | **day 17.4 to 18.4** |
| Four short visits a day | day 22.3 | **day 20.0** |

- **Nobody reaches anything later,** and the goals fit: the simulated players finished 34 or 35 of 35 in every full week.
- **Stars come sooner, but less evenly.** Thirty stars take about 123 days instead of 176. Most take three to five days. Single ones take longer, the longest 9.7 days, because the Insights of a week arrive at once and run ahead of the next star. Every star is still full earlier than without Daily.

## What differs from the approved idea

| What | Why |
|---|---|
| The stars after the ending no longer take four to nine days each | See above. I kept their amounts: raising them would have slowed down everybody who does not play Daily |
| The six tiles of the Hub are a little lower on small iPhones | So that the new row fits without scrolling, also late in the game |
| A goal also says what it pays | There was room for it |

## Your save

Everything stays as it is. **The move to the new rules is one-way.** You agreed to it on 2 January 2027, before the merge. Should something feel wrong, a newer list corrects it.

## What was checked

| Check | Result |
|---|---|
| Rules | 1,828 tests. In random games the engine and a separate calculator give the same answers |
| Older rules | The new engine returns the same bytes for every pinned example of all older lists |
| Pace | Simulated players with seven and with four visits a day up to the ending, and 20 stars after it, with and without Daily |
| Server | 1,604 tests |
| The app's logic | 681 tests, 70 of them the same again with older rules |
| The app with the real server code | Two phones on a bad connection finished, swapped and took prizes in three games, while days and weeks began. Both phones and the server agree |
| The screens | All 117 tests in Xcode Cloud, build 30000058. The Daily page also on a small iPhone, 375 by 667 points |
| Requirements | 2,027 active, none without a test or other evidence |
| Staging | Backed up, 42 of 42 objects. The new list is served byte for byte as in the repository. A trial player moved over, a new one started and played, and both asked for their deletion |

The cloud check first found one mistake: the text on the grey key Perks was too dark to read well. It now looks like the closed tiles in the Hub.

## Not checked yet

- **How it feels on a real iPhone.** That is your part. Look at the row in the Hub, swap a goal, finish one and take the first prize.
- **A real Monday.** Days and weeks were only played with a clock that jumps.
