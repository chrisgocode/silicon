# SILICON · Navigation research

Phase 1 evidence for the [four-tab proposal](../navigation-phase-1-review.md). The player selected Machine, Build, Lab and Skills, with Designs inside Build.

**Which parts of play deserve a permanent place on screen?** [Short-session players](../high-level-design.md#target-users) want to understand a night away and make a worthwhile purchase in under a minute. Optimizers want to compare gains. [Today’s screen](../../ios/Sources/SiliconGame/Screens/GameScreen.swift) puts the return summary, machine, upgrades and research on one scrolling page. Skills and the research plan open in sheets.

## What the evidence supports

- **Destinations and actions serve different purposes.** [Apple’s tab bar guidance](https://developer.apple.com/design/human-interface-guidelines/tab-bars) favors stable, labeled top-level sections that preserve each section’s place. Overflow makes destinations harder to find. [Apple’s game guidance](https://developer.apple.com/videos/play/wwdc2024/10085/) encourages removing irrelevant gameplay actions. These fit together. A player might revisit Research, while starting a project or activating Overclock acts on the current machine.
- **The same destinations can occupy different positions.** [Apple shows](https://developer.apple.com/videos/play/wwdc2025/282/?time=182) bottom tabs on iPhone and top tabs on iPad. [iPadOS 18 introduced](https://developer.apple.com/videos/play/wwdc2024/10147/) a compact top bar with an optional sidebar for deeper navigation. SILICON [supports iOS 17 onward](../intent/client/client-design.md#context-and-design-philosophy). A route available only through that newer sidebar would leave older devices without it.
- **Allow room for touch and text.** [Apple’s game designers](https://developer.apple.com/videos/play/wwdc2024/10085/?time=704) recommend 44 × 44 pt touch targets on both devices. They reserve 28 pt for less critical controls and suggest scrolling before shrinking text. [Apple’s VoiceOver guidance](https://developer.apple.com/documentation/uikit/supporting-voiceover-in-your-app) calls for meaningful names, selected state and logical reading order. SILICON already supports Dynamic Type and VoiceOver and omits the [small machine strip](../../ios/Sources/SiliconGame/PictureMotion.swift#L127) at accessibility sizes, with VoiceOver or Switch Control, and in short windows. The strip alone cannot carry essential feedback.
- **Visibility affects discovery.** In [NN/g and WhatUsersDo’s study](https://www.nngroup.com/articles/hamburger-menus/) of 179 participants across six websites, phone users used navigation in 86% of tasks with some links visible and 57% with all links hidden. These are navigation-use rates. The phone study omitted an all-visible condition and tested websites. It cannot establish an ideal tab count, faster purchases or an advantage over scrolling in a native idle game.

## Choices for review

| Approach | What players gain | What players may lose |
| --- | --- | --- |
| Keep one page with labeled jumps to sections | A direct route down the page while purchases still visibly change the machine | Repeated comparisons may require finding the previous row again as the catalog grows. |
| Give frequent destinations persistent tabs | Quick switching with a remembered place in each list | A purchase away from the machine can obscure its effect. The bar also competes with purchase feedback for phone space. |
| Keep the machine visible and group secondary tools in a menu or sheets | More room for the picture and immediate purchase choices | Returning players may miss newly unlocked tools or spend an extra tap on each visit. |

**Discovery.** The proposal keeps the bar stable and reveals the contents of each tab with progression. [CLI-UI-081–084](../intent/client/client-specs.md#main-screen) place Skills below Designs only after the first Insights. A permanent Skills tab would change that reveal. A stable parent section could preserve it at the cost of another level.

**Leaving a task.** The proposal separates switching tabs from exiting an editor. Today [CLI-UI-095 and CLI-UI-099](../intent/client/client-specs.md#main-screen) discard an unconfirmed rebuild on exit but save changed automation settings. A persistent Skills destination makes the meaning of exit consequential. Neither platform guidance nor the study settles that choice.

## Looking at the game screens again

I viewed the local Orbivore build in an isolated 420 × 860 session with a simulated later stage and no outside requests. The skill view has a central origin, connected branches, a highlighted selection and a fixed action area below it. The in-game upgrade panel groups categories and exposes quantity and cost together. Research presents occupied and free slots before its longer list. The local tree layout is in index.html around lines 16581–16595. No reference-game sprites, styling or executable code are part of SILICON's [new study](pixel-navigation.html).

I kept the ability to compare paths while reading about one skill. SILICON's catalog has four branches with five places each and a mutually exclusive last pair in each branch. A four-quadrant circuit board fits 24 individual choices without panning the default view. An overview and a selected detail can coexist on one screen. This differs from the earlier sketch, which required a branch switch to inspect every path.

### Art references

- [PICO-8 specifications](https://www.lexaloffle.com/pico-8.php) describe a small pixel grid and 16 colors. The study uses a custom 192 × 154 scene and a larger palette, with a dark outline, warm windows and brighter signal lights. The design aims for an 8-bit look without emulating hardware limits.
- [Roman Gurbanov’s illustrated game menu lesson](https://pixelart.school/learn/pixel-art-game-ui) shows how an inventory, controls and messages can reuse the same frame and familiar icons. The SILICON study carries its currency, board symbols and monitor through the screens.
- [Soft Type Jersey](https://github.com/scfried/soft-type-jersey) supplies the display lettering. The standalone study includes Jersey 10 and the SIL Open Font License. The scene, controls, paths and icons were drawn for this proposal.
