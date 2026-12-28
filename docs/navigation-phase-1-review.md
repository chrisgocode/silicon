# SILICON · An 8-bit machine

**Phase 1 approved · Four tabs, pixel art, private profile and save safety.** The [high-level design](high-level-design.md#four-places-to-play) now groups purchases under Build. This is a proposal for the next client update before Networks. Build 30000014, the server, game rules and saves are unchanged. The [physical phone measurement](living-machine-phase-6-review.md) for the living machine remains open.

[Play with the 8-bit study](ideas/pixel-navigation.html) · [Screen-by-screen review](navigation-screen-review.md) · [Screen inventory and Orbivore observations](ideas/navigation-study.md) · [Research and sources](ideas/navigation-research.md)

## Try the revised design

**The portrait opens Profile in one tap.** This draft uses a pixel-art server room, a workbench for purchases, a moving laboratory and a connected circuit board for Skills. The compact header, currency symbols and tab icons stay put. Wide previews show two synchronized views of the same sample machine for comparison. The phone shows one at a time.

1. Start Overclock and watch the fans, server lights and diagnostic terminal. The room stays put when touched. Tap Server II for the next goal or the terminal for the log.
2. In Skills, select the purple plus marked by white corners. Learn Second lab for four Insights. Go to Lab, select Lithography and start it alongside Parallelism.
3. Use the other four Insights on an end node in Architecture. Inspect both options first. After confirming one, check what happens to the other.
4. Visit Build → Power, inspect Coolers by name, then buy one using the gold key. Visit Designs → Built, scroll down, switch to Skills and back to Build. The archive keeps its place.
5. Tap the robot portrait, choose Edit profile and change the name, portrait or title. Save, open Player card and try including your stage. Compare the preview with the private statistics on Profile.
6. From Profile open Settings → Saves & account → Show save conflict. Switch to Build. Tap Review two saves, then Decide later. You can keep playing. End the preview to clear the shortcut.

**Profile decision.** Use the portrait from every tab and keep Settings inside Profile. A permanent fifth tab would give occasional account actions the same prominence as play. A gear alone hides the player's identity. The portrait gives the player something recognizable across sessions. See [the proposed privacy boundary](high-level-design.md#player-profile-and-private-settings).

**Art decision.** I recommend a place the player can watch grow, with the current machine at its center. The proposed Server scene shows eight lit bays and a diagnostic terminal. It departs from the shipped abstract diagram. Keep the earlier stage inside the next one, the single zoom on arrival and the messages. Only Server is drawn here. The other eight stages, the transitions, and how the art represents every owned part remain design work. The dusk skyline is scenery and conveys no new game rule.

**Skill decision.** The four branches share a processor. Each has four ordinary nodes followed by two alternatives. Checks mark learned skills, bright dotted paths lead to available ones, and dim paths show prerequisites. Selection reveals a name, consequence and cost below the board. Inspection never spends Insights. Confirm the last choice with both names visible. Provide a branch-by-branch reading order and a text alternative for assistive technology and large type.

**Scope of the sketch.** This is a standalone design study with sample balances, prices, timers and unlocks. It demonstrates selection, purchases, a second research slot and a fork, without simulating every effect, plan, account action, rebuild or automation rule. The production game remains native SwiftUI. No account is connected. The profile, Wi-Fi preference and conflict are examples that reset on reload. No server feature is required for the study.

## The chosen layout

**Machine · Build · Lab · Skills** stay in the same order. The choice leaves room for a future tab without reserving an empty space today. A new era can use the same four tabs.

| Tab | What belongs here |
| --- | --- |
| Machine | Picture, progress, Overclock and a short summary of what happened while away. Tap through to reports or directly to completed work |
| Build | Parts and upgrades under Compute, Memory and Power. One-time purchases under Designs, with Open, Next and Built filters |
| Lab | Current research, free labs, projects, next planned work and a route to edit the plan |
| Skills | Insights, branches and the next available choice, with separate editors for rearranging skills and changing automatic orders |

**My recommendation for crowded screens** is to keep the choice visible. A player shopping for a cooler needs to know how many are included, what they cost and how much longer the machine earns while away. The history of previous milestones can wait until they tap the name. Only the price buys. For long lists and large text, let one task scroll while the navigation stays reachable.

## Alternatives considered

### A · Five tabs

Machine shows the current picture and message, progress, Overclock and the running research link. Upgrades puts the quantity control, Compute, Memory and Power above the purchase rows. Designs separates Open, Next and Built. Lab leads with work in progress and the next job in the plan. Skills keeps the number of Insights and the four branches in view. Each tab has an icon and a name. A player at Machine can inspect the open designs or a running project with a single tap. A visit to one section leaves all the others where they were.

This fits today's game especially well because a design is bought once, while ordinary upgrades are bought in batches. Separating them removes a quantity control that cannot affect designs. The cost is the loss of a spare destination. Networks should first be evaluated as a new machine era using these same places. If it brings a genuinely independent task, revisit the grouping. Avoid a sixth tab hidden under More. A permanent bar also reveals the names of systems before they unlock. Show a short, useful explanation of the next prerequisite and how to reach it, without revealing future content or displaying a disabled button.

### B · Four tabs with a shared Build screen · Selected

Machine, Build, Lab and Skills leave more room for large labels and a future independent area. The Build selector holds Compute, Memory, Power and Designs. Before parts split into sections, show the two starting parts together and one switch for Designs. A player who is interested in spending Cycles can compare all the ways to do so in the same place. Show the active quantity again on returning to ordinary parts. Omit it for one-time purchases.

The cost is one more choice to reach a design when another section is selected. Once inside Build, switching between Power and Designs takes one tap. Remember separate scroll positions within Build. Preserve a visible New marker when a design becomes available. A direct shortcut in a return report should bypass the Build selector and land on the new design. This option is strongest if the next era needs its own frequent destination or five translated labels become hard to read. It does little to save vertical space compared with A.

### C · Keep a live machine above the tools

Keep the current machine, progress and Overclock visible above every panel. The bottom row switches between Upgrades, Designs, Lab and Skills. Tap the picture to watch it alone. Tap the progress label for stage and away details. A purchase can light up its actual destination without waiting for a return to Machine. This retains the closest connection between buying and seeing the result. It also makes Overclock available without a trip back to Machine.

The tradeoff shows up most strongly on Power. A picture large enough for the rack and its lights to read uses several rows of a phone. A short window forces a smaller machine and longer panels at once. Some of the current strip's visibility and accessibility problems would remain. The renderer would be active while the player reads long lists, with a possible battery cost. On a wide iPad there is a better version of this idea. Show the machine beside the current task when both can fit comfortably. Use the compact navigation when the window narrows. This lets the player see purchases arrive without sacrificing the height of a list.

## Checks on the new study

In Chromium I checked Machine, Skills, Lab, Compute, Memory, Power and Open designs at five window sizes, including 320 × 627 and 375 × 627. All seven initial views fit without scrolling at the sample text size. I checked node hit areas, learning Second lab, starting another project, confirming one side of a fork, buying a cooler, inspecting a part, preserving the Built list position and selecting a purchase quantity. The smallest screens use the Per tap picker. Longer history, larger text and translated labels may need scrolling.

A second pass at widths of 320, 375 and 712 CSS pixels covered editing and previewing a profile, changing preferences, reviewing a simulated conflict, a rapid double tap on a design and a lab slot opening during inspection. The built-in preview tool could not start its Chrome sandbox. I verified the standalone file directly in a local Chromium session. These measurements cover the design study. Native layout, assistive technology, battery cost and performance on a phone remain unverified.

## Earlier layout comparison

The [previous mockup](ideas/navigation.html) records the navigation tradeoff only. The following CSS measurements refer to that earlier study.

I measured the difference between each task area's scroll height and visible height in local Chromium at default text size. The first state for each screen used the same sample Server, one running project, three open designs, the first skill branch and one level per tap. I checked the overview, Compute, Memory, Power, Open designs, Lab and Skills. In C the overview is integrated into the task area. The numbers describe the HTML study in CSS pixels. Native iPhone measurements and usability testing remain open.

| Content area | A · Five tabs | B · Four tabs | C · Picture above Power |
| --- | --- | --- | --- |
| 390 × 764 | All seven initial views fit | All seven fit | 137 px of Power below the fold |
| 375 × 627 | All seven fit with quantity in a menu | Same | 81 px below |
| 320 × 720 | All seven fit | All seven fit | 100 px below |

I also checked the four-tab navigation with pointer input at three widths, including a short phone. Inspecting Coolers left the balance unchanged. Returning from Lab preserved Power. Visiting Skills from a scrolled Built archive restored that position on return. Going back to Power restored the selected batch size.

The initial five-tab sketch also overflowed by 103 px on short-phone Power. Moving the quantity selector into a labeled button on short screens, tightening unused space and keeping the price targets at least 44 px high made the difference. A separate Lab summary previously repeated the running project in the list. Removing the duplicate recovered another row. No measured state had horizontal overflow. The Built archive, unusually long lists, long translations and large text may scroll. Even in those cases the controls to leave the list stay accessible.

## What changes and what stays

- **Arrival and saving.** Open on Machine. A compact return summary opens its full report and links directly to completed work. A change to the cloud save gets visible text and a direct route to review from any tab. Never allow a late update or a newly available purchase to switch sections under a finger.
- **Identity.** Keep the dark palette, stage messages and nested machine. Replace the separate picture viewer with the room on Machine. On other tabs show immediate feedback in the purchased row and in the rate or time allowance, with an accessible announcement. On a compact phone this replaces the current floating machine strip, which would take space from the purchase rows. A wide iPad can show the machine alongside the list. A pending zoom waits until Machine is actually visible. A purchase elsewhere cannot consume it.
- **Progression.** Retain the existing economic gates, hidden future design details and branch eligibility. All four tabs are visible from launch. Before a system opens, its tab explains the next prerequisite. A first purchase should be obvious on launch. Offer a direct route to the starting pair of parts. A notice can lead to a newly unlocked tab, never switch to it automatically.
- **Work in progress.** Keep confirmation, rearranging skills, research plan editing and account changes in explicit editors. A tab change cannot commit or discard a rebuild. Keep the existing automatic-order settings save boundary by giving that task a dedicated editor. Confirm the exit behavior in the next phase.
- **Accessibility.** Use system navigation, readable labels, selected state and logical focus order. Never make the bar disappear as a list scrolls. Keep price and consequence together. At accessibility sizes allow rows to grow, scroll and reflow before shrinking text or targets. Preserve Reduce Motion, VoiceOver and Switch Control. Give iOS 17 the same destinations as newer releases.

## Decision and scope

The [design tenets](high-level-design.md#tenets) now prioritize seeing the cost and consequence of the next action. The player selected four tabs and delegated how to handle crowded screens.

Client owns the navigation proposal. A future shared profile would also involve Identity and the server. The [current screen order](intent/client/client-design.md#the-machine-on-screen), [picture and strip](intent/client/client-design.md#the-living-machine), [skill sheet](intent/client/client-design.md#the-skill-tree) and [accessibility behavior](intent/client/client-design.md#what-every-screen-offers) are the affected boundaries. Adding another research project should change Lab alone. A long return report should affect no purchase row. A new machine stage should reuse Machine without moving the other destinations. These layout changes leave the economy and sync protocol alone.

**Approved direction.** The portrait, private Settings flow, preview defaults and [screen review priorities](navigation-screen-review.md#decisions-for-review) are part of the design. The [Phase 2 review](navigation-phase-2-review.md) covers the native client. Publishing profiles and multiplayer have a separate scope. The [LID workflow](lid/workflow.md) keeps requirements, tests and implementation in later phases.
