# SILICON · Hub study

Research and comparison behind [the Hub](../high-level-design.md#the-hub), 29 December 2026. The [pictures](hub.html) use sample numbers.

## The question

The Networks era adds jobs, a Grand Challenge and Breakthroughs. Later eras add companions, sites and universes. The first draft put jobs into Lab. The player was unsure about that and pointed to the middle tab of Orbivore.

## How Orbivore's Nexus works

I read version 1.1.3 in the local copy and opened the page in an isolated session, once early and once late in the game. Line numbers refer to `index.html`.

- **It is the middle of five tabs.** Events and Nexus are fixed. The player can replace the other three (from 3255).
- **It is a page of tiles, not a list.** Twelve places in three groups, three in a row, each with its own color and icon (`hubItems`, just before 19820). Everything fits one phone screen.
- **It never changes its shape.** The page I saw after three stages and the one near the end have the same tiles in the same places. Closed ones are grey, with a lock and the stage that opens them.
- **The top says what comes next.** One wide card names the next thing that opens and where, with a strip of 52 small steps (`hubPaint`).
- **Marks sit on the tile that needs you**, for example FREE or 3/3, and again on the tab.
- **The main screen has a shortcut** to whatever is waiting (21385 to 21425).

**What I do not copy.** Four of its twelve tiles repeat a tab, because players can rearrange the bar. A tile there says only its name, so you must open it to learn how things stand. No artwork, styling or code of Orbivore goes into SILICON.

## What others say

- Apple: "Use a tab bar to support navigation, not to provide actions" and "Don't disable or hide tab bar buttons, even when their content is unavailable." Also: "Reserve badges for critical information so you don't dilute their impact and meaning." ([Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
- Nielsen Norman Group: a page that only leads to other pages costs "an extra step (back to the hub) for each use". It suits visits in which people do one thing. Above five options a bar gets hard to fit. This is their judgment, without test numbers. ([Mobile navigation patterns](https://www.nngroup.com/articles/mobile-navigation-patterns/))
- The makers of Idle Outpost added a home base because "the experience was kinda chaotic". It "shows your progress, your status, available activities, bonuses". They report about 3% better early retention, without saying how they measured it. ([PocketGamer.biz](https://www.pocketgamer.biz/how-rockbite-games-transformed-its-idle-game-into-an-idle-rpg))

I found no published test of a middle tab in an idle game. The evidence supports the parts of this design. The whole remains a judgment.

## Four ways to place the new systems

Taps are counted from Machine until a new job runs.

| | Taps | Room for later eras | Weakness |
|---|---|---|---|
| Jobs inside Lab | 2 | None. Lab gets longer with every system | Mixes making the machine better with using it |
| A tab for each system | 2 | One more, then the bar is full | Six tabs in era 4 |
| Middle tab with sections, as in Build | 2 or 3 | About five names fit | Shows one system at a time |
| **Middle tab with tiles** | **2 with the shortcut, 3 without** | **Eight tiles and four small keys** | One step more, so the tiles must say something and Machine needs a shortcut |

## Why Designs becomes a tab

A middle needs as many tabs on its left as on its right. Lab and Skills are on the right. Build alone would be on the left.

Designs is the natural fifth. With Network, Build would have five sections in half a screen. Without Designs it keeps four. Designs already has its own filters, and quantities do not apply there. The [first navigation review](../navigation-phase-1-review.md#a--five-tabs) described a Designs tab as well. It lost because Machine was a tab then and no place would have been left for a new era. Machine has since left the bar.

I rejected three other ways: an empty place, a tab for Overclock, which is an action, and Lab as a tile, which would put a daily place one step further away.

## Does it fit?

I drew it at 320 × 610, close to the smallest phone we support. The fullest version has seven tiles and three keys, does not scroll, and its smallest tile is about 75 points high. This was measured in a sketch, not in the app. Larger text will scroll.

| Era | New tiles | Total |
|---|---|---|
| 1 to 3 | Jobs, Challenge, Breakthroughs, Automation | 4 |
| 4 Awakening | Companions | 5 |
| 5 Expansion | Sites | 6 |
| 6 Infinite | Universes | 7 |
| Without an era | Small keys below, for example ranking and events | up to 4 keys |
