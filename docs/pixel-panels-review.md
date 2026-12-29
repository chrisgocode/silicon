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

## Exceptions

- **Sign in with Apple** keeps Apple's own button and font. Apple requires it.
- **Names typed by a player** use Apple's font for characters that the pixel font lacks.
- **Saves & account** can still gain a block with choices, such as signing in or loading a cloud save. It is a decision and not a message. It appears when the account's state changes.
- **Lab and Skills** still fill the area between header and tabs. The request named only Build.

## Requirements

Reworded: CLI-TIME-011, CLI-NAV-006, -007, -023 to -025, -028, -029 and -031, CLI-BUY-025, CLI-LAB-002, -006 and -010, CLI-TREE-017, CLI-UI-013, -085, -098 and -110, CLI-SET-001. New: CLI-NAV-032 and CLI-LAY-018 to -021. They are in the [client requirements](intent/client/client-specs.md), and the reasons are in the [client design](intent/client/client-design.md).

## Checks

The Linux checks passed. The simulator tests have not run on this version yet, because a second look at every screen comes first.

## Still open

- Review saves could be decided automatically: the save that is further along stays, and the other remains recoverable for 90 days. This would be a separate change to syncing.
- A real iPhone and iPad have not been checked with VoiceOver, Switch Control or a keyboard.
