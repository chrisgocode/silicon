# The living machine · Phase 3 review

**Status: approved on 27 December 2026.** This phase turns the approved design into numbered, testable [requirements](intent/client/client-specs.md#the-living-machine). No code has changed, and there are no new tests yet. Rules, prices, saves and the server stay as they are.

## What changed

There are **56 new requirements**, all for the app. **4 existing ones** now ask for more than today's app does, so they are open again.

| Topic | New | Requirements |
|---|---:|---|
| Always dark, readable in sunlight | 2 | `CLI-UI-112`, `CLI-UI-113` |
| What the picture shows | 14 | `CLI-PIC-001` to `014` |
| Purchases that arrive | 5 | `CLI-PIC-015` to `019` |
| Zooming out | 6 | `CLI-PIC-020` to `025` |
| Size, the strip, and the machine alone | 8 | `CLI-PIC-026` to `033` |
| VoiceOver, Reduce Motion, contrast | 5 | `CLI-PIC-034` to `038` |
| Battery, speed and the measuring page | 10 | `CLI-PIC-039` to `048` |
| Messages | 6 | `CLI-MSG-001` to `006` |

Open again are `CLI-UI-006` (Reduce Motion), `CLI-UI-011` (Low Power Mode), `CLI-UI-021` (power as the third line) and `CLI-UI-048` (width of the lines). They described the present circuit and now describe the new picture.

## The requirements that matter most

| Promise | Requirement |
|---|---|
| Your whole earlier machine is inside each new picture | `CLI-PIC-002` |
| Within a stage the picture never loses anything | `CLI-PIC-005` |
| Every purchase is seen, however small | `CLI-PIC-015`, `CLI-PIC-027`, `CLI-PIC-028` |
| The picture never gets in the way of the buttons | `CLI-PIC-022`, `CLI-PIC-030` |
| You don't miss a zoom because you were scrolled down | `CLI-PIC-023` |
| Every device shows the same messages | `CLI-MSG-002` |
| Smooth and no more than slightly warm after ten minutes | `CLI-PIC-042` |
| A tap is answered within a tenth of a second | `CLI-PIC-043` |

## Gaps I found and closed

None of these changes a decision you made.

| Found | Now |
|---|---|
| In Transistor the spacing of the pulses could not be calculated, because it starts at 0 Operations | It counts from 1 Operation |
| After the very last step there is no goal to measure against | The pulses stay as close as they can |
| Buying the same upgrade very fast could have made half the picture flash many times a second | Large areas brighten at most twice a second, and a fast second tap renews the light |
| The strip could have covered the control that VoiceOver or Switch Control is on | It is left out while one of them runs |
| A second stage reached during a zoom had no answer | The first zoom ends, then the next one starts |
| A stage reached while only the machine is shown had no answer | It zooms there, and the card waits on the page |
| The message could have changed before the picture did | It changes when the zoom ends |
| It was open which color a design's mark gets when it helps the whole machine | The violet of the output |
| The phone would have locked during the ten minutes of measuring | The screen stays on, but only there |
| Ten minutes alone say nothing about how fast taps are answered | The page asks for 20 taps first |

## Consistency report

- **Coverage:** I compared the approved design with the requirements section by section.
- **Contradictions:** the gaps above are closed in the design too.
- **Links:** no duplicate or unknown requirement numbers.
- **Tests:** I did not run them, because no code changed. The project's own check reports 56 requirements without a test, which is expected until phase 5.

**Not proven yet:** smoothness, warmth and battery (`CLI-PIC-042`, `CLI-PIC-043`). Only your iPhone can show them, with the measuring page in phase 6. The battery number will be rough, because the phone reports whole percents.

## Next

After approval, phase 4 looks for unusual situations that the requirements do not answer yet. Three are already on the list: an update of the rules while the picture zooms, turning the phone during a zoom, and Overclock ending while the app is in the background.
