# SILICON · Earlier navigation study

The [8-bit study](pixel-navigation.html) supersedes this visual treatment. The screen inventory and comparison below explain the four-tab choice.

This Phase 1 comparison records the alternatives behind the [selected four-tab layout](../high-level-design.md#four-places-to-play). It accompanies the [interactive study](navigation.html) and the [research brief](navigation-research.md). The phone uses sample amounts. Its drawing comes from our [living machine study](living-machine-pictures.html). No game state, network or store is connected.

## Where the scroll comes from

The [main SwiftUI screen](../../ios/Sources/SiliconGame/Screens/GameScreen.swift) puts purchases after the summary, machine picture, message, stage announcements, progress and wallet. The section selector scrolls away. A user who has reached Skills must first find the button below Designs. Overclock and the Lab move up and down as the selected list changes. The [existing strip](../intent/client/client-design.md#the-living-machine) helps players see income after scrolling but leaves that order intact.

The [current catalog](../../engine/catalogs/machines.3.json) has three parts and fourteen upgrades. Compute and Memory each reach five rows with their part. Power reaches seven. There are 23 one-time designs, six research projects and four skill branches with five places apiece. Four final choices have two alternatives each. Putting all these on different pages still leaves a long Power list and a potentially long Designs page. The solution needs both navigation and shorter individual tasks.

## What I saw in Orbivore

I opened the locally extracted game at 420 × 860 in an isolated session with remote requests blocked. The default bar showed Events, Upgrades, Nexus, Skills and Lab. In the local copy, the navigation definition is at index.html lines 3295–3297, shortcut customization at 19825–19848, unlock routing and grouped page selectors at 20039–20112 and return shortcuts at 21389–21420. This identifies the inspected build, with no claim about other releases.

The useful pattern is two levels. Five visible shortcuts lead to groups. Within a group the selector stays in one place while its contents change. Three shortcuts can be reassigned. Some options depend on progression, and an unlock can take the player to the relevant page. Lists still scroll. SILICON has fewer distinct systems. Keep the visible destinations and direct routes, omit shortcut editing until there is a demonstrated need, and give the living picture its own place. No Orbivore artwork or executable code goes into the study.

## Visual plan

Preserve the game's [wafer palette](../../ios/Sources/SiliconGame/Palette.swift). Use indigo #0D0E22 behind the machine, pale #EDF0FF for amounts, blue #86A2FF for Compute, green #55D6A2 for Memory, copper #FFB37A for Power and violet #B7A4FF for earned progress. Use system text with tabular numbers for stable quotes and the existing monospaced voice. Left-align names and gains. Right-align the purchase target. Reserve the strongest movement for the active circuit and an actual purchase.

```text
A · Five destinations        B · Four destinations       C · Shared picture
balance     rate     save    balance     rate     save    balance     rate     save
machine or current task      machine or current task      live picture on every page
local section and actions    Build includes Designs       shorter task area
five fixed tabs              four fixed tabs              four panel selectors
```

An early idea put a second dashboard of large counters above every list. It repeated information and consumed the height of two upgrade rows. Use one slim shared readout instead. Preserve the diagram as the biggest element on Machine. A shortcut into a task takes the player to its controls without buying anything. The alternatives differ in what they keep on screen, not in typography or economic rules.
