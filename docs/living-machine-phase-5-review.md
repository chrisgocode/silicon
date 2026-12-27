# The living machine · Phase 5 review

**Status: approved on 27 December 2026. Positions, sizes, line patterns and the strength of the glow may be adjusted on a real screen. The nine pictures, the number of places, the colors, the zoom and the messages stay.** Phase 5 wrote the tests for the living machine before the living machine itself. They fail now, as they should. Phase 6 builds the update until they pass. Your save, the server and the released app have not changed.

**All 949 active requirements are covered:** 938 have a test and 11 are shown in another way, such as a measurement on a real iPhone ([list](evidence.md)). 62 of them are new in this update. Two of the new ones, smooth frames without heat and quick answers to taps, also need the measuring page on your iPhone, because no test on a computer can prove them.

## What was built

| Part | Tests | What they check |
|---|---:|---|
| What the picture shows | 21 | Every place of all nine stages against the tables of the design, lines, pulses, coolers, research, designs, Overclock, what VoiceOver says |
| Zooming out | 14 | Within two seconds, never twice, waiting until you see it, also after the app was closed, and none when the stage came from another device |
| Purchases arriving | 8 | The right place for every kind of purchase, nothing for a refused one, and no flashing however fast you tap |
| Messages | 4 | The 15 texts, their order and what each one needs |
| Colors, sizes, strip, saving power | 7 | Contrast, always dark, when the strip shows, Low Power Mode and a hot phone |
| Measuring page | 6 | Counting late frames, heat, battery and taps, and that the App Store version does not offer it |
| iPhone simulator | 5 new, 3 changed | The real screens: dark, strip, machine alone, buying during a zoom, reduced motion, the measuring page. Not run yet |

All 60 new app tests fail on the present code. All 259 older app tests pass. I removed two older tests of the present circuit drawing, because the new ones check the same requirements for the picture.

## How far you can trust the tests

A failing test proves little until something correct has made it pass. So I built a throwaway version of everything except the drawing on the screen. It is not in the game.

| Part | Trust | Why |
|---|---|---|
| App tests | **High** | The throwaway version passes all 60, and passed them again in ten more runs. It showed that nine test setups were wrong or unreliable, now corrected. Then I put 97 mistakes in it, one at a time. The tests caught 92 at first. Two of the others were real gaps and are closed. The last three change nothing you could see |
| Two of them, always dark and Smart Invert | **Low** | They only read the code. The simulator test for dark colors checks the real screen. Nothing can test Smart Invert, so I look at it once |
| Simulator | **Lowest** | They have not run. Expect a few corrections in phase 6 |
| How it looks | **None** | No test can say whether it is beautiful. You see it in TestFlight |

I will list every expected result that changes in phase 6, instead of changing it silently.

## What changed in the approved design

No requirement changed. I corrected one sentence: the design said that some older saves count to a different number for their next stage. That was wrong, because every save moves to the numbers of the present list.

## One decision for phase 6

**May I adjust how the pictures are drawn, once they run on a real screen?** The drawings you approved were made in a browser.

- **Recommended: yes, only positions, sizes, line patterns and how strongly things glow.** The nine pictures, the number of places, the colors, the zoom and the messages stay as approved. You judge the result in TestFlight.
- Alternative: I ask you about each change.

## Next

After approval, phase 6 goes in this order:

1. Everything that needs no screen, until the 60 tests pass.
2. The drawing, the strip, the machine alone, the messages and the measuring page.
3. The full check in Xcode Cloud, then a TestFlight build for your iPhone.
4. You start the measurement once and leave the phone for ten minutes. If the picture is too slow or too warm, I draw it with the graphics chip directly before anything else follows.

It creates nothing new that costs money.
