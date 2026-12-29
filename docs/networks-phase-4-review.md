# Networks · Phase 4 review

**Status: approved on 29 December 2026, with all three recommendations.** You asked for an independent audit of the design before phase 5. Phase 4 looked for situations that the requirements leave open and for rules that clash when combined. It also brings the pictures of the five new stages and a faster era, as you asked. No game, server or app code has changed.

There are **12 new requirements** and 23 reworded ones. The update now has 210 new requirements in total.

## Progress is faster

You said that progress must not feel slow. I shortened the Networks era by more than a third and made jobs count for less, as you approved.

| For a player who looks in seven times a day | Before | Now | New limit |
|---|---:|---:|---:|
| Whole era | 15.8 days | 9.8 days | 8 to 12 days |
| A new stage every | 3 days | 2 days | |
| Longest wait for something never had before | 31 hours | 20 hours | 24 hours |
| Longest wait for a stage, a step or something new | | 11 hours, over night | 12 hours |
| Without any jobs | about 3 times as long | 62% longer | twice as long |
| Four visits a day of one minute | 49% longer | 25% longer | |

Every purchase, skill and Breakthrough still matters by at least 10%. The weakest is Equipment leasing at 10%. The steps now pay for the whole skill tree, so nobody has to do jobs to finish it.

## The pictures

[Open the moving pictures](ideas/networks-scenes.html). Each new stage has a place of its own around the machine, a drawing of the machine on the screen, and a message. The machine's picture alone would have been a small change on a small screen.

## Your decisions

### 1. The five places

**Recommended: use them as drawn.** The room of today stays for the first nine stages.

### 2. Automatic jobs are on or off

The design let you set short, medium or long. In the trial all three ended the era within 2% of each other. **Recommended:** a plain switch. The machine does the three offers in turn.

### 3. The live game has the same slow stretch

Server takes five days today and Supercomputer four. The longest wait for something new there is 26 hours. In Networks a stage takes two. **Recommended:** shorten these two stages in phase 6 to about three days each. Nobody loses anything: a lower goal is simply reached sooner. The numbers of Networks are then fitted again, and I report them.

## Mistakes the audit prevented

| Found | Now |
|---|---|
| **A trick to finish any job in minutes.** Drop the strong skills, let the running job shrink, learn them again | A job never shrinks. Every second counts for at least its fair share, so it still ends in the promised time |
| A rebuild of the tree checked the old row of skills and not the new branches | It checks the skill that opens each one |
| With Priority lanes a job said three hours and took one and a half | It shows the time that it really takes at most |
| Two phones that both started a job offline would have made you choose a save | The start that has no place is left out. It cost nothing |
| Memory was green in the picture and violet in Build | The picture uses the colors of Build in every stage |

## Gaps found and closed

| Question the requirements left open | Answer now |
|---|---|
| A later list changes how long jobs take | Running jobs keep their time |
| The Challenge ends while you play | One short message says so and that you can choose |
| Several jobs end at once, or during the zoom to a new stage | One message with the total, after the zoom |
| When does the place change? | Within the two seconds of the zoom. When a save opens, at once |
| Could something cover the machine's screen? | Only the card of a new stage |
| Which picture is the hardest to draw? | The measurement takes the stage with the most to draw, no longer Supercomputer |

## Checked and unaffected

- A machine that waited 120 days at Supercomputer still has 3.8 days of the era before it. The limit is three.
- Starting a job right after dropping skills can still finish that one job sooner. It is possible once in a stage, for at most two jobs, and production is lower meanwhile. I left this as it is, like the same case with research.
- Accounts, recovery, uploads, the store and older app versions. Seasons stay deferred.

## Checks

- The API contract is now draft 20. A running job holds its seconds, and automatic jobs are a yes or no. The draft list and a sample save fit it.
- App logic tests: all 405 pass.
- Server and engine tests: 1,976 of 1,981 passed in the full run, which shared the computer with a heavy measurement. Five server tests failed there. The one error I saw was a time limit; I did not record the other four. All 452 tests in those five files passed when run again alone.
- 210 requirements have no test yet, which is expected until phase 5.
- I did this audit myself. No independent reader took part.

**Not proven yet:** the numbers. They come from a changed copy of the engine, which does not have the new rule for a job's fair share or for automatic jobs in turn. The finished engine decides in phase 6.

## Next

After approval, phase 5 writes the tests, which must fail at first. Phase 6 then builds the update.
