# SILICON · Half-height panels and quiet screens · Review

You approved the design on 29 December 2026 and asked for the remaining phases together, with this one review at the end.

## What changed

| You asked for | What the app does now |
| --- | --- |
| Remove the larger return view | It is gone. The clock beside the stage opens the same small window again. |
| No messages that move the screen | Errors lie over the page. Reasons stand inside the button they concern ("Need more Cycles"). Hints have a fixed place, and notices that come from the server stand last on their page. |
| Only the 8-bit font | Dialogs, page bars, menus, symbols and spinners are the app's own. A test reads every sign in the sources and fails if the font lacks it. |
| Only text that is needed | Title bars, help pages, repeated sentences and duplicate links are removed. VoiceOver still gets the full sentence where the screen shows a short form. |
| No Machine tab | Build, Lab and Skills remain. Tapping the open tab again shows the machine. |
| Build takes half the screen | The live machine stays above it, and the panel scrolls by itself. |
| Two columns | Parts and Designs both use two equal columns. |

## The full UI and UX pass

You approved all 58 findings of the [UI and UX review](ux-review-december.md) and asked for every phase in one build.

| Phase | What the app does now |
| --- | --- |
| No Apple look | Switches, windows, spinners, scroll bars, press effects and the name field are the game's own. |
| Settled pages | Every page opens at once and in the same way. Profile and Preferences are one page. Questions use one dialog. Nothing on a page moves when a state changes. |
| Fewer words | Labels are a few words long. Each thing has one name. Large numbers have a gap before the unit. |
| Lab | Two columns of cards with effect, time and price. One tap starts a project. |
| Knowing what to do | Prices say how long you have to wait. Build, Lab and Skills carry a mark when something can be done there. The skill board lights only what you can learn. Upcoming designs stand in the same list as the ready ones. |
| Answers to a tap | A purchase, a started project and a learned skill knock lightly and throw pixels. |
| Overclock | Also on the picture in Build. |
| Coming back | The return window opens on any tab. Its lines lead to Coolers, Lab, Skills and the built designs. |
| Two saves | The game keeps the save that is further along and never asks. The other one stays in Old saves for 90 days. |

## Exceptions

- **Sign in with Apple** keeps Apple's own button and font. Apple requires it.
- **Names typed by a player** use Apple's font for characters that the pixel font lacks.
- **Saves & account** can still gain a block with choices, such as signing in or loading a cloud save. It is a decision and not a message. It appears when the account's state changes.
- **The keyboard** is Apple's. iOS draws it, and an own one would not know the languages and settings of the player.
- **Lab and Skills** still fill the area between header and tabs. The request named only Build.

## Requirements

Reworded: CLI-TIME-011, CLI-NAV-006, -007, -023 to -025, -028, -029 and -031, CLI-BUY-025, CLI-LAB-002, -006 and -010, CLI-TREE-017, CLI-UI-013, -085, -098 and -110, CLI-SET-001. New: CLI-NAV-032 and CLI-LAY-018 to -021. They are in the [client requirements](intent/client/client-specs.md), and the reasons are in the [client design](intent/client/client-design.md).

## Checks

The Linux checks passed, including 369 tests of the app's logic. All 66 simulator tests passed, with Apple's accessibility audit on the main pages. That audit also complains about rows that the tab bar or the list's upper edge covers, often without naming them. The tests therefore scroll covered rows into view, audit again and measure the contrast of each visible text themselves whenever a complaint has no name. The lowest measured value is 7.0 to 1.

The app tests against a live server were adapted to the new rule for two saves and passed for all four sets of rules. Xcode Cloud's Check passed on both machines.

## Still open

- The pixels and the knock after a purchase, a started project and a learned skill (CLI-UI-116) need a look on a real iPhone.
- A real iPhone and iPad have not been checked with VoiceOver, Switch Control or a keyboard.
