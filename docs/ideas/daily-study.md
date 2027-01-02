# SILICON · Daily study

Research and measurements behind [Daily](../high-level-design.md#daily), 2 January 2027. The [drawing](daily-goals.html) can be tapped.

## What Orbivore does

Read from its version 1.1.3 and from the two screenshots of 2 January. Only numbers and behavior were studied. Nothing of its pictures, texts or code is used.

| | Orbivore |
|---|---|
| Challenges | 5 new ones every 24 hours, chosen by chance from 8 kinds |
| Amount | Ten minutes of the player's own pace, measured over the last 20 minutes of play |
| Swapping | One unfinished challenge for 1 of the skill currency |
| Week | Monday to Sunday by the phone's calendar |
| Prizes | After 1, 5, 10, 15, 20, 25 and 30 challenges |
| First four | 5, 10, 15 and 20 minutes of income |
| Last three | Skill currency, half to all of what the present stage pays, and a little more |
| Missed days | 35 are possible, so one day can be missed |
| Not collected | Paid by itself when the week turns |

**What fits SILICON:** the two levels, the seven prizes, the missed day and that nothing expires. **What does not:** chance, paying for a swap, and the phone's calendar, because changing the clock would bring new days. Minutes of income are too little for a game that is mostly played in short visits.

## What players say

There is little about daily tasks in idle games in particular, so these are single voices and no survey.

- [PC Gamer](https://www.pcgamer.com/daily-quests-arent-fun-theyre-tedious) and [a player of an idle game on Steam](https://steamcommunity.com/app/1891700/discussions/0/3802778829232928209) call daily tasks a chore. The player also misses variety.
- [Out of Games](https://outof.games/news/9981-the-best-daily-quests-know-when-to-leave-you-alone/) finds that stored tasks, swaps and weekly targets absorb a break, while broken streaks and vanished currency turn it into a penalty.
- [One publisher](https://d3go.helpshift.com/hc/faq/912) lets players skip 15 of 35 tasks a week and still get the whole prize.

## Which goals can always be finished

The real engine played perks.2 from the first second to five days after the ending. The light player comes four times a day for one minute, the regular one seven times for three minutes. The table has the lowest full day of each.

| Kind | Offered from | Goal | Light, lowest day | Regular, lowest day |
|---|---|---:|---:|---:|
| Buy parts | Computer | 100 | 181 | 175 |
| Buy upgrades | Computer | 50 | 97 | 104 |
| Use Overclock | Computer | 5 | 8 | 14 |
| Finish projects | Computer | 10 | 13 | 16 |
| Finish projects | Orbital Computer | 50 | 106 | 108 |
| Reach a step | Computer, until the ending | 1 | 2 | 2 |
| Finish jobs | Compute Grid | 10 | 30 | 29 |
| Raise companions | General Intelligence, until the ending | 2 levels | 3 | 9 |
| Climb with outposts | Lunar Grid | 10 stages | 13 | 17 |
| Make Operations, spend Cycles | Computer | 4 hours' worth | not counted | not counted |

Purchases count with those of the automation. By hand alone the light player had days with only 6 parts or 3 upgrades. Buying several at once counts here as one, so the real numbers are higher. The four hours follow from the time away, which is at least two hours for each of four visits. They still have to be measured.

## How large the prizes should be

Each row is one whole game. Every goal was finished every day, which is the most that Daily can give. A "step" is the Insights that one step of the present stage pays. Week 1 began either on the first or on the fourth day of the week.

| Cycles for 1, 5, 10, 15 | Insights for 20, 25, 30 | Player | Neural Network | Ending begins |
|---|---|---|---:|---:|
| None | None | Regular | day 10.9 | day 19.6 |
| 1, 2, 3, 4 hours | None | Regular | 10.9 | 19.6 |
| **1, 2, 3, 4 hours** | **1, 2, 3 steps** | **Regular** | **9.8 to 10.5** | **17.7 to 18.8** |
| 1, 2, 3, 4 hours | 2, 3, 5 steps | Regular | 9.6 to 10.2 | 17.2 to 18.4 |
| 2, 4, 6, 8 hours | 2, 3, 5 steps | Regular | 9.6 | 17.3 |
| None | None | Light | 12.7 | 22.3 |
| **1, 2, 3, 4 hours** | **1, 2, 3 steps** | **Light** | **11.1** | **20.0** |
| 1, 2, 3, 4 hours | 2, 3, 5 steps | Light | 10.6 | 19.0 |

Each finished goal paid 10 minutes of income, or 15 in the row with 8 hours. "Ending begins" is the last step before the ending.

**Cycles change the pace by less than a tenth of a day,** even when they are doubled. They feel good at that moment and no more. **Insights make the difference.** The larger ones bring the ending only about half a day to a day sooner than the smaller ones.

## Not measured

Stars after the ending, prizes larger than these, players who finish only some goals, and the first hours before Computer.
