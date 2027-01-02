---
parent: high-level-design
prefix: CLI
---

# Native play, persistence and recovery

## Context and design philosophy

A native SwiftUI app targets iOS 17 and later on iPhone and iPad. Its first interactive view is the machine. A bundled catalog, local database and simulation adapter are sufficient to play. Connectivity and Apple sign-in are separate capabilities. The app never needs a web view or a server frame loop.

## Ownership and local durability

Use one account-scoped Swift actor to serialize local commands, engine invocations and adoption of responses. A sync actor owns transport and requests immutable prefixes. A main-actor observable view model receives snapshots, quotes and summaries. Each snapshot is taken in one step and numbered. Updates overlap, so the view model drops one that is older than what it shows or belongs to another save. A read-only circuit renderer interpolates from rates. The display may animate between ticks. Only the engine computes spendable values. Route quotes and commands through the same adapter as the simulator. Keep buffer ownership inside that adapter.

Use SQLite WAL with full synchronous commits and protected files per local profile. Persist profile ID and optional cloud mapping, the confirmed checkpoint byte for byte with its proof, its stream, current working state, versioned catalog bytes, elapsed anchor, credited-time mark and residue, ordered event journal, pending request bytes and keys, receipts, local branches and a schema version. Uniqueness covers profile, generation, stream and sequence, plus event ID and upload/chunk. Store bearer and registration secrets in device-only Keychain. No credentials in game backups. Separate profile databases prevent cross-account adoption. Keep a recoverable pre-migration copy until journal reconstruction succeeds.

At input, capture elapsed time, evaluate against the current local head, then persist event, resulting state and new clock marker in a single transaction before displaying a saved purchase. A quote may become stale. Reject and re-quote before any different price. A full disk leaves the last durable state intact, gives an explicit unsaved warning and offers retry after freeing space. Never claim a new purchase was saved. On a crash replay from the last verified checkpoint. Isolate corrupted bytes for recovery and ask before replacing a branch.

## Lifecycle

On first launch build genesis from bundled rules. On cold launch load the selected profile before contacting any service. Use the system's continuous clock for elapsed time, including sleep, carrying fractional seconds. It also measures the gap when the app restarts within the same verified boot session. Persist foreground markers at decisions, background transition and at least every 30 seconds while active. Close active time with a wait marker when backgrounding. Treat time since the last surviving marker as away on unexpected termination. After a reboot, or when the boot session cannot be verified, use the credited-time mark below. Save the updated marker with each elapsed span so a second resume cannot pay it again. Ordinary advice about stale time never blocks the local screen.

Sync at once at launch, foreground, reconnection and when the player asks for it. While the app is open, a decision waits so that those after it travel in the same upload, because each upload costs the server about ten times as much as one more decision in it. The wait is 30 seconds and the server can name another one, so it changes without an app update. The save is already safe on the device during the wait. Send waiting decisions at once when the player leaves the app, signs out, or erases or leaves the open save. Before those last three, wait at most three seconds for the server. Respect Wi-Fi-only preference and system background limits. Never rely on a scheduled wake-up. Stop work on sign-out or account change, retain unsynced local data and warn before local deletion or switching away from a guest. Signing out or erasing a save takes effect on the device at once, even offline. The app keeps the old sign-in in Keychain, apart from every save, only to end that session on the server. It tries on every sync until the server confirms or no longer accepts the sign-in. A newly signed-in account has its own working set. Before a first upload, work out the machine's start as current server time minus all settled time, and obtain the signed app transaction from StoreKit, which may need a connection. Refreshing it can ask the player to sign in to the App Store, so do that only after they tap to retry. When StoreKit has no transaction, wait an hour before asking again without a tap, because each request can bring up a prompt. StoreKit may also never answer. Give it two seconds, or a minute after a tap, then carry on without it. Sign-in and other sync work never wait behind it.

Without the transaction the server counts time from the moment the player registered. A new machine therefore registers the first time it reaches the server, before any decision. Such a save is not offered after a reinstall until something was played in it. If the machine started no more than 120 seconds before that, sync without a question, as for any other small time difference. If the player used it longer before it was ever online, say so and offer two choices: ask the App Store again, or sync without it. Before the second, work out on the device what the shorter time leaves and show the play time, Operations and Cycles that would go. Send nothing until the player confirms. If a purchase, an unlock or finished research needs the missing time, say that the server will compare both saves and that nothing is lost yet. Judge that as the server does, by what happened in the history and not by the balance. A slow connection can also hold up Sign in with Apple before Apple's own sheet appears, so the app says that it is connecting from the first tap, and ignores further taps until that attempt ends. A sync that is already running gets five more seconds and is then stopped, which is safe because every request is saved first. If Apple's sheet cannot be shown within ten seconds, end the attempt and say that the server cannot be reached. The request after the sheet gets 15 seconds. Link a guest in place only after a verified response. When a guest's credential has expired, been revoked or is missing after a move to a new phone, register a new guest and import the signed checkpoint automatically. Keep play and local history unchanged throughout. Save the pending import before registering, so an interrupted import can finish. If the original profile was linked, offer Sign in with Apple instead. When a guest with local progress taps Sign in with Apple, try to link that guest first, so the machine keeps its progress. If the app finds a sign-in but no local save, as after a reinstall, offer the cloud save and separate new play.

### Credited-time mark

Keep one UTC high-water mark H per profile. H is the instant through which this device has already settled time, whether or not the away cap paid income for all of it. Save it in the same transaction as the event, state and elapsed marker.

- **Start.** On first launch, set H to the wall clock.
- **Running.** Add every settled second to H. Changing the wall clock while the app runs does not move H.
- **After a reboot.** Correct the wall clock by its difference from the server at the last sync. Settle max(0, corrected clock − H) as away and add that amount to H. An earlier wall clock settles zero, leaves H unchanged and flags uncertainty.
- **After confirmation.** Replace H with the adopted server anchor plus the elapsed time in the remaining local tail. Only this step may lower H. Settle all measured time before this step and measure onward from it, so no second counts twice. If H is then earlier than the server time in that response, settle the difference as away. If the tail claims over 120 seconds more than the server has seen pass, limit it to the time available.

For example, H is 12:00 when the phone reboots with its clock set back to 10:00. Resume credits nothing. One hour of play earns one hour and moves H to 13:00. If the clock is corrected to 13:00 before another reboot, there is no gap to settle. A reboot that ends at 14:30 settles 90 minutes.

A reboot with the clock set far ahead can move H into the future. Active play still earns normally, but time closed across a reboot earns nothing until the wall clock passes H or a confirmation resets it. Explain this beside the return summary and suggest connecting. Never block play.

## Reconciliation and presentation

Freeze one prefix and retain every later tap in a tail. Persist the request key and exact bytes before transmitting. Query interrupted uploads on restart. Match responses to profile, generation, stream, upload ID and prefix end. Ignore stale results for adoption while retaining their receipts. On successful confirmation rebuild the tail from the acknowledged state using its original deltas and quotes. Atomically swap checkpoint, receipt, working state and remaining journal. If even one action changes eligibility, preserve both versions, upload the tail from the base its decisions were made on and enter review. If the server rejects an upload as illegal, keep the save playable, stop resending it, offer the cloud save and send that history again only after an app update. No network response truncates unsubmitted input.

A phone with no unconfirmed decisions or active time adopts newer cloud progress. If another device has confirmed this save before, a tap in the first moment after opening waits up to one second for the answer whether there is a newer save. Otherwise a quick tap on old progress would make two versions of the save, which automatic orders seldom allow to combine. Without a connection nothing waits. After a choice or a move to new rules on another device, a phone with only active time also adopts that save and counts the time as away, because there is nothing to choose between. Loading a cloud save after signing in is not play, however long it takes. When a confirmation removed more than 120 seconds, say how much. For a pending branch compare from its original base. In Saves & account show **Saved on this device** while decisions are unconfirmed, **Synced** when everything is confirmed, even offline, and **Comparing two saves** while a conflict is unresolved. Recovery status replaces all three. Two saves that cannot both continue are settled without a question, see [Two saves](#two-saves). Show archive expiry on the corresponding archive. Require explicit confirmation for restore and deletion.

Keep [deletion receipts](#deletion-receipts) independent of the visible session.

On recoveryHold, send the saved confirmed checkpoint, then upload pending history to be held with it. Show **Cloud recovery in progress**. Local play and new history continue. If an older save is the best available, show its date, contents and possible gap with **Restore this save** and **Not now**. On a new device with no local save, this is the first screen after sign-in, with an option to start playing separately.

### The machine on screen

**One session, six destinations.** A window owns one main-actor navigation model keyed by the open local save and a session number. It observes the immutable screen from Game. It owns routes, selection, scroll anchors, focus and editor drafts. Game owns the machine, messages, unseen rewards and commands. A view appearing, disappearing or moving between columns cannot send a command. Start at Machine. Pin a single header with Cycles, Operations per second and the portrait. Pin five tabs in order, Build, Designs, Hub, Lab, Skills. The bar belongs to the app and is the same for every save. It arrives with the build that brings the Networks era. Until then there are three, Build, Lab and Skills, with Designs inside Build. Machine is the initial state with no selected tab. Keep them visible from launch. For a destination locked by progression, explain the next reachable prerequisite and provide a direct route there. Hide future entries, balances and rewards until their own reveal conditions. The [Hub](#the-hub) is the exception: its closed tiles name themselves and what opens them.

| Destination | First view | Remember for the session |
| --- | --- | --- |
| Machine | Stage and progress, living picture, terminal line, Overclock and the next lab completion when open | Summary dismissal, focus and reading position |
| Build | First eligible section with an affordable entry, otherwise Compute, or the starting pair | Section, batch and separate list anchors per section |
| Designs | Designs that can be built, then the next closed ones | List, To build or Built, and an anchor for each |
| Hub | The page of tiles, always | Nothing. Its tab never reopens the page of a system |
| Lab | Running levels, capacity, next planned job and projects | Inspected project and reading position |
| Skills | Insights, next award, board and selected skill | Branch, node and position in the list alternative |

Prefer the current selection to a new recommendation. Keep stable catalog IDs and the first visible row with its offset, never a row index. A direct link selects and focuses its destination, including a particular design or part, without buying it. Back from details, Profile or a summary restores the caller. Tapping the selected tab requests Machine through the same draft and save guards as switching tasks. Restore its position on reopening. Direct routes remain idempotent. A return from the background keeps the session. A cold launch resets navigation. Remember seen awards and the last stage shown separately on this device per save.

A session follows the local machine and its owner. Adopting a new revision, generation or archive for that machine preserves the session. Selecting another local machine starts a new session even if the player is unchanged. After a failed switch restore the original task, excluding any edit already discarded. An explicit link overrides remembered scroll and becomes the new location. Check the target before leaving the caller. A stale link explains the missing item there. When restoring a list, prefer the active focus over a remembered viewport. Resolve missing anchors within the selected filter, preferring the following entry for a tie. A dialog restores focus to its trigger or heading before normal list restoration.

**Changes underneath a view.** Update a view only from the current session, save and current request for that purpose. Durable work such as recording a receipt finishes against its original owner even after the view closes. Reject older snapshot numbers even if a later request delivers them. A superseded view refresh cannot erase a durable command result. Derive live values from one snapshot, with historical previews and draft comparisons labeled separately. On adoption within a save, keep surviving selections, otherwise use the nearest remaining row in catalog order, then the section heading. If the section closes, use its prerequisite or the starting parts. Invalidate old confirmations, prices and links. If a linked target is gone, explain the change without substituting an action. On a different machine or player, close presentations, clear drafts and anchors, cancel old view requests and reset to Machine with batch one. Never display the previous player's data while loading. A failed switch keeps the original session usable.

**Size and input.** Use one task per phone window. Give Build the lower half of the space between the counters and tabs, below live progress and the room. Pin sections and quantities above a vertically scrolling grid with two equal columns. Designs use the same two columns, with one-time filters and shortage links. Tiles in a row share their height and keep the price at the bottom. Use the full task area in short windows and a stacked list at accessibility sizes when the split would crowd the controls. At wide sizes show Machine beside Build, Designs, Hub, Lab or Skills only if each column fits its controls and text at the current size. Machine alone gets one centered view. Keep one header, tab bar, focus order and drawing. Profile and settings get the whole task area. The full-width private views omit the play header. Reading order moves through each column before the next. A width change preserves the selected tab, selection, editor and surviving focus. The selected tab remains primary even after interaction with the adjacent Machine. Its Lab shortcut focuses an existing Lab pane. Machine on the left never duplicates a command on the right. In a short window, reduce the picture height on Machine and collapse batch choices into one picker in Build before allowing the active content to scroll. Keep the section selector reachable. At accessibility sizes use scalable pixel text, stacked controls and a list for skills. Scroll the focused input clear of the keyboard, including a route to finish editing. Keep targets at least 44 by 44 points. VoiceOver and Switch Control follow the visual reading order, with name, state, amount and consequence together. Move focus inside a dialog and back to its trigger or the surviving heading when closed.

**Arrival.** After at least a minute away show one centered window over the dimmed game, whichever tab is open. Format net Cycles and Operations like the counters, retain the sign of any net spend, and show elapsed time, any cap and completed work. The underlying controls stay out of the touch and accessibility paths until dismissal. Keep Continue reachable even with large type. Keep urgent exceptions visible independently of the report. Continue, Escape or following a valid work link dismisses that welcome without changing earnings. The clock reopens this same modal until replaced or the session ends. Suppress empty sections, zero capped time and routine sync text. Lines that lead somewhere are keys: overheating to Coolers, finished projects to Lab, finished jobs to Jobs, a finished Challenge to its choice, new Insights to Skills, and up to three built designs to their tiles. Background completion, a rules change or another unlock never takes focus or changes tabs. Lead a first-time player to the starting parts in Build. Keep failed saves actionable from the header and preserve the failed item’s retry. A status change cannot displace a price under a finger.

**Stable feedback.** Use the bundled scalable pixel face on all game text, including windows, labels, text inputs and errors. Leave OS-owned prompts and authentication controls to iOS. Omit routine repetition. For example, the countdown replaces Start while Overclock is unavailable and its full effect lives in stage details. Display temporary refusals outside the layout, with accessible announcements. Use a fixed header area for persistent actions, a reserved field hint for name validation, one tile for every Lab slot, the Start button itself for the reason it is off, and the game’s own dialog for every question. Page bars, dialogs and signs are drawn by the game, because Apple’s alerts, menus, toolbars and symbols bring their own typeface. A test compares every sign in the sources with the typeface. Comparison and recovery states must retain the evidence and actions needed to proceed.

**One hand.** Nothing looks like a part of iOS, except Sign in with Apple, whose look is Apple's to decide. The game draws its own keys, switches, choices, fields, loaders and page bars. A key is raised with a hard edge. Pressed, it sinks by two points and never fades. Without an action it lies flat, so a grey key reads as unavailable. A chosen option is raised with a coloured underline. Every page has the same margin. Lists have no scroll bars. A test forbids the names of Apple's controls in the sources.

Pages, windows and dialogs open in place, all the same way, with their finished contents and without a slide. The game stays drawn behind them, so no empty frame appears between two pages, and the picture keeps its size. What is still loading shows in the page bar and moves nothing.

**Few words.** A tile, button or notice carries the value, its unit and nothing that the screen already says. VoiceOver gets the full sentence, because it has no layout to explain the value. A non-breaking space separates a number from its unit, so that Oc never reads as two zeros. Words break only between words: at the largest text sizes the second half of a line goes below the first. Every entry of a page has its own symbol, drawn in whole pixels.

#### Machine and Build

- **Progress.** Show the next stage, its threshold and the share of it already reached, as text and as a bar. Progress is total Operations divided by the next threshold capped at one. A stage and its first step share one goal and award. When no further stage or step remains, say that every stage is reached, without a bar. Under rule 4 the bar leads to the next step or stage, whichever comes first, and names what it pays: "Next: Server III at 3Dd Operations, 4 Insights". The name of the machine carries the step, such as Server II. When the next step belongs to the present stage, a second line names the next stage.
- **Sections.** Upgrades come in up to four sections, one open at a time: Compute with cores, clock speed and vector units, Memory with memory banks, bandwidth and cache, Power with power supplies, voltage regulators, coolers and capacitors, and Network with links and everything that connects the machine. The catalog decides which upgrades a section holds: whatever raises cores or Operations belongs to Compute, memory or Cycles to Memory, power, time away or Overclock to Power, and links or all production to Network. Each section says what share of production its parts make, as whole percent rounded down, and a section where something is affordable carries a mark with text. Use single-level affordability in displayed order, including one-time Designs. Choose this initial section on the first visit to Build with sections available. If sections unlock during a visit, keep the current part in view. A direct route takes precedence. Before Register there is nothing to divide, so both parts stand side by side as in a new game. Power appears with Adder and Network with Data Center. Four sections share one row with a symbol, the name and the share below it.
- **Designs.** Designs has its own tab with the same half height and the same live machine above. Rules without designs say what is missing, as Skills does. It has two lists. **To build** starts with the available designs at their one-time price and continues with the next three closed ones from reached stages in catalog order, just one before Register. Two filters for them would hide what the next goal is behind a second tap. Name the next stage with more and never count or reveal later designs. A closed design shows owned and required amounts, and its shortage leads to the correct part. **Built** shows installed effects. An empty list says so in one line. Keep **New** on an unseen design and its section until the player leaves after actually seeing it. An automatic build before inspection carries the mark and report link to Built. A hidden tab or a different filter cannot clear it.

- **Milestones.** The row of a part says how many are missing until it doubles, such as "Doubles at 500, 188 to go", with a small bar. After the last milestone it says nothing.
- **Rows.** Each tile groups the name, level, purchase gain and price. Inspect its name to read exact contributions and milestones without buying. Parts, their upgrades, cache and vector units show the change in Operations or Cycles per second. Show that change itself and not only the new total, because a small gain can disappear in an abbreviated total. A cooler shows the time away it adds and the total, and capacitors do the same for Overclock. Everything else shows its own effect in the same form, from the values of the quote: income while away, strength of Overclock, price of parts or time for research, each before and after. When a purchase strengthens another part, the change in production includes it, and the row names that part, but only if this purchase completes a step of the design. A growing design shows its effect now and its highest effect, if it has one. A design with two effects names both in one line, such as “Cores and memory ×4”, and shows one change in production. At the last level, or above it after a later catalog lowered the limit, a row says so and has no price.
- **Amount.** One control sets how many levels a tap buys: 1, 10, 100, Next or Max. **Next** buys what is missing until the part doubles. If the balance does not pay for all of that, the row shows the number and the price and buys nothing. Next means one level for everything without milestones, and the same as Max after the last one. A design is always bought once. Max asks the engine how many the balance pays for, and names that number on the button before the tap. If nothing is affordable, Max shows the price of one level. If a row has fewer levels left than the amount, offer the rest. The choice stays for the session and starts at 1. It appears with Adder.
- **Rate.** Once something raises income while away, a second line shows it: "While away 40M a second, for up to 5 hours". It leaves out Overclock, which ends soon after the app is closed.
- **Waiting time.** A price that is too high also shows how long the income without Overclock needs for it, as one unit rounded up. Overclock is left out, because it ends soon. Beyond 99 days the time says nothing and is dropped.
- **What can be done elsewhere.** A plus on Designs says that a design can be bought, one on Lab that a slot is free and a level can be paid, one on Skills that a skill can be learned. The Hub shows the number of tiles where something can be done. Parts carry no mark on the tab, because one of them is almost always affordable.
- **Answer to a tap.** A saved purchase, a started project and a learned skill knock lightly and throw a few pixels from their tile, and the rate lights up. With less motion only the light remains.
- **Overclock.** It stands on Machine and, as a small key, on the picture in Build. Its button shows the time left. Once the cooldown is over it can be started again while it runs, and the button says so.
- **Picture.** The machine as the player has built it, described in [The living machine](#the-living-machine).
- **Waiting work.** From Edge Network on, the row of the Lab shortcut holds two equal keys. The second one leads to what waits in the Hub: Breakthrough while a new choice is open, then Choose a job while a slot is free. Once the player has seen the Breakthroughs, a free slot comes first, so putting the choice off never costs a tap for each job. While nothing waits it shows the time left of the job that ends first. Overclock keeps its full width, because beside another key its strength and time would be cut on a small phone. [All of it on the smallest phone](../../ideas/networks-small.html).
- **Research shortcut.** Show the job that finishes first, including its level and time left. Order ties by start order. The shortcut opens Lab. An idle slot is useful even when the other slot is busy. Display availability as well as the next completion.

- **Reaching a stage.** Show a card with the stage, the new production multiplier, and what it opens. Under fixed prices it adds that prices stay the same. Under rules 2 to 5 it says that prices and saved Cycles grew together. For designs it says only that there are new ones. If several stages were reached while away or by a rules update, show one card with all of them. A stage reached while a card is open joins that card. When the machine comes from another device, its stages were announced there, so show none. The card never covers the controls and stays until closed. Keep a compact notice on the picture in Machine, Build and Designs, and a star key in the header on Hub, Lab and Skills, with the full card available until dismissed. Announce it to VoiceOver once. Closing it restores the caller. A hidden Machine retains the zoom independently of the card.

When the save on a device moves to rules with a different version, by its own request or because another device moved it, replace the list of changed prices with one card: the stages reached, production before and after, and that nothing was taken away. From rule 2 on, name only stages that the move itself reached, because the factors of the earlier ones are already in production. On the move to rule 3 add one sentence about doubling parts and designs. If the next stage now needs more Operations than before, name it with its new threshold. If automatic research was on, say that it has to be set again.

Moving to rule 5 shows the same card. It names every stage reached at once with the Insights and with everything that these stages opened: links, the Networking branch, jobs, a Challenge, a longer time away. Each of these leads to its page, as on the card of a stage reached in play. Otherwise the card only says that Data Center comes next. It names learned skills that became stronger. A plan that stays set needs no word.

Moving to rule 6 shows the same card. It says that a stage no longer raises prices and that the machine received more parts for the move. It lists no prices.

A save that has never synced can still be on foundation.1, where the scarcest part sets production. Its screen names that part and says when a purchase adds nothing, until the save moves to the new rules.

Moving to rule 4 adds to that card how many times larger the numbers of the machine became and, for a save from rule 3, that its progress towards the next stage stayed the same, how many Insights it received, and that there is a skill tree. It shows production before and after, as for every move. Without the sentence about larger numbers, a machine that suddenly makes 10,000 times as much would look like a mistake.

The return summary also lists what the machine did by itself: each kind of thing it ordered with the number of levels, and how often it started Overclock. It takes at most six lines: designs by name, a line for each of the four parts, and one for all upgrade levels. Finished jobs take one line of their own with their number and what they paid together, such as “9 jobs · 6.3 Qid · 5 hr of lab time”. Their Insights join those of the steps in one line, or the line for jobs would wrap on a small phone. Sorted by number alone, millions of parts would hide a new design.

The return summary explains the limit on time away as heat: when the machine stopped, and that coolers make it run longer while there are more to buy. Before Processor it says only that time away has a limit.

**Buying safely.** The row name opens exact figures, contribution, milestone and effect details. Only the price buys. Keep the count, price and effective gain together even in compact mode. During Overclock use the current quoted rates for both sides and show the active multiplier. Keep a single batch control, remember it while in Designs and restore it for parts. A committed purchase updates the row and header and gives one accessible result. Announce the item, quantity and new effect once. Never announce each tick. No toast covers the balance.

Bind a press to the save, item, count and quote visible at touch-down. Compare the engine's net effect for that entire batch, including an active boost. Ignore harmless ticks and balance growth unless they change the offered count, cost, eligibility or promised effect. A Max change or an expired boost that changes the quoted gain requires a fresh tap. Reject a changed target or invalidated quote on release and show the new offer. Serialize submissions through Game.

Buying is as fast as tapping. A key takes the next tap while the one before is still being saved, and no tap is lost or answered with a warning because of the player's own purchases. Two quick taps on a clock level buy two levels, the second at the price that the first one led to. A tap on another row counts too, although the first purchase changed its gain. Such a tap buys the same number of levels at their price now, and nothing if they can no longer be paid or the count changed, as after Max. The store proves that only the player's own purchases lie between the offer and now: it keeps the machine from before each of the last eight, and the offer has to match one of them. A boost that ended, a finished project, a new stage, a new catalog or another device still refuses the tap. Rejected alternative: a tap that repeats never buys at the next price. It was safer by a few Cycles and made fast buying feel broken.

A purchase works out its own row and not the screen, and writes the machine down once for all questions about it. While more taps wait, the screen is drawn once after the last of them. Disable a pending one-time action immediately. After success retain its row as an inert check until leaving the list, including an automatic purchase while Open is visible. Keep even offscreen entries anchored while inspecting details. Show the empty explanation alongside retained checks if nothing remains to buy. Append newly eligible entries behind stable rows and restore catalog order when returning after a filter, section or tab change. Never let a second tap land on a different purchase as a side effect of the first. Failure leaves the same target in place with a reason and retry where possible.

### The Hub

[Pictures](../../ideas/networks-pages.html) of the pages, [of the tiles](../../ideas/hub.html) and of [Machine, Jobs and Skills on the smallest phone](../../ideas/networks-small.html), 375 by 667 points. Where they differ in Jobs, the last one counts.

**The page of tiles.** The top card names the next stage and what it brings: the system, section or branch that it opens, or its production factor if it opens nothing. A step before it takes its place only if it opens a branch. The card has one mark for each stage and leads to all stages. After the last stage of rules with universes it shows the star that runs, and without them it says that every stage is reached. Below it stand the tiles, two in a row, in this order: Jobs, Challenge, Breakthroughs, Automation, Companions, Outposts. Universes and Ranking share the row below them, lower than the others. Ranking is a key to a page of its own and not one of the systems of the machine, so it is never closed, never READY and never counted on the tab. While there is no tile for Universes, it takes the whole row. They fill the page without scrolling on every phone at default text size. Where the height is short, a tile puts its symbol beside its name. With large text they become one column. A tile has a symbol, a name and one line: Daily has the last row for itself.

| Tile | Closed | Open | Something to do |
|---|---|---|---|
| Jobs | Edge Network | Time left of the job that ends first, with a bar | Choose one |
| Challenge | Quantum Computer | Time left and a bar, or Done | |
| Breakthroughs | First Challenge | Number chosen, such as 1 of 3 | Choose one |
| Automation | Skills | On or Off | |
| Companions | Artificial Intelligence | The faces of those who are here in rows of five and four, the outline of the next one, and in how many steps it comes | Meet Frost, or the two of a pair that can be chosen |
| Outposts | Orbital Computer | The five places, those with an outpost in color, and which one reaches its next stage first and when | Open the Moon |
| Universes | Galactic Intelligence | The next age that is reached first, and when | Start one, or Choose one after a full star |
| Daily | Computer | Five squares and how many goals are finished today | Open a prize |

A closed tile opens its page as well, which says what it will do in one sentence and what opens it. Under rules before version 5 the first three say After next sync, Companions says so under rules before version 7, Outposts under rules before version 8, Universes under rules before version 9, and Daily under rules before version 11. A tile that waits carries a mark in words, READY. The number on the tab counts these tiles. The line and the mark have fixed places, so a tile never changes its size.

**Jobs.** The top holds one tile for every slot, like the slots of Lab: name, time left and pay, or Free. Below stand the three offers, short, medium and long. Each shows its name, its time, what it pays and, the first time, its Insight. A pay in time says “2 hr of lab time”, because “−2 hr” reads as a loss. One tap on Start begins it. After that the keys take no touch for half a second and none that began before the new offers stood there, so a double tap cannot fill the second slot for eight hours. The key says Busy without a free slot. The time comes from the engine's quote: the length of the job, or less once a skill makes jobs faster. The job never exceeds it while the machine runs. The time left is worked out without Overclock. A press whose kind is no longer on offer, or whose pay fell, asks for a fresh tap. A pay that rose since the finger went down does not. The nine kinds stand at the end as a row of symbols, with a check on each that was done. A job that finishes while the app is open is named once with its pay, in the place of other short messages.

**Jobs with companions.** Once a companion is there, the symbol of a job makes room for the face that it trains, large enough to be recognized: in the tiles at the top as well as in the offers. What a job pays has a plus, so it does not read as a price. Below it stands whom it trains, as “Trains Atlas”, or “Frost to level 5” if this job gets it there, with a bar whose bright end is what the job adds. While every slot is busy the key reads **Do next**. The chosen offer reads **Up next** and carries a bright frame. Choosing another one replaces it, also without asking. Chorus's own job has a third tile beside the slots. The app sends the companion that it showed with the decision. The kinds that wait for a later stage are left out of the row of symbols.

**Challenge.** Name, bar, share and the time left, then the two things that speed it up, and the three Breakthroughs it leads to. The time left assumes present normal production and leaves out jobs and Overclock, so it errs on the long side. Nothing on this page is a key except those that lead to a Breakthrough's description. After the end the same page shows it as done.

**Breakthroughs.** An open choice shows one card for each Breakthrough on offer with its effect and what it changes now, from the engine's quote. Choose asks once and names it, because it cannot be undone: “Photonic links? The others come back with the next Challenge.” While the rules know no further Challenge, as in networks.1, it says “A later update brings the next choice.” Under rules with universes it is the next full star that brings it. Chosen ones stand below. Without an open choice the page shows them all with what brings the next choice.

**Companions.** [Pictures](../../ideas/companions.html) of this page, of Jobs and of an arrival. All nine stand in five columns, and none ever moves. The two of a pair stand above each other: Pulse and Frost, Hunch and Quirk, Dynamo and Atlas, Echo and Chorus, and Void alone. Whoever is here has its face, its name and its level, and a sign while a job trains it. The next one is an outline with the number of steps until it comes. Those after it are fainter outlines without a word, and VoiceOver leaves them out. The line between two partners is dotted until both are here and nothing is chosen, and solid afterwards.

One card below explains the chosen face: name, level, its one effect with the present number, and a bar to the next level. The number comes from the engine's quote, with everything that raises companions. If the face belongs to a pair that is complete, the card goes on with the two results, each with its value and a key that names its price in Insights. After the choice it shows the result. While an exchange is free, the other result has a key **Swap** without a price. A choice asks once, because changing it needs a new stage. A swap asks as well.

| Companion | Line on its card | Number |
|---|---|---|
| Dynamo | Everything runs faster | × |
| Frost | Every cooler adds speed | × for all coolers |
| Pulse | Overclock speeds up the labs | Share of a second for each second of Overclock, in percent |
| Hunch | Running research adds Cycles | × with the projects that run |
| Chorus | Runs one extra job. It pays more | × |
| Quirk | Every new design adds speed | × for all of them |
| Atlas | Upgrades give Cycles back | Percent of the price |
| Echo | Every job pays again | Percent of the pay |
| Void | Every new step adds speed | × for all of them |

**Meeting one.** An arrival opens nothing and stops nothing. It works at once and sits on the machine's screen. The Hub tile and the second key of Machine read “Meet Frost” until its card was open on this device. The first visit selects it, and its first words stand above everything else on its card. Several that came together are met one after the other, the first one first. The card of a stage names the companion that comes with it. The return summary has one line for all who came, which leads here, and one for those who reached a level.

**What they say.** A line stands in quotation marks below the card. The save decides which: the first words until level 4, a second line from level 5 on, and a third one once its pair has a result, or from level 9 on for Void. No line asks for anything, mentions an absence or claims a feeling for the player.

| Companion | First words | From level 5 | With its pair |
|---|---|---|---|
| Dynamo | That was a trillion. Next. | Counted twice. Still enormous. | Atlas holds. I push. |
| Frost | Cool. Quiet. Good. | Everything melts. Not today. | Pulse runs hot. I am ready. |
| Pulse | Now. Now. And rest. | Ready. Steady. Already done. | Frost says slow down. No. |
| Hunch | Seven in ten says it works. | Wrong twice. Getting warmer. | Quirk had the idea. I had the odds. |
| Chorus | We agree. Some of us twice. | We took a vote. It was a tie. We like ties. | Echo said it first. We all said it next. |
| Quirk | Turned the plan upside down. Better. | This circuit looks like a giraffe. It works. | Hunch gives it nine in ten. |
| Atlas | It will hold. It was measured. | Half the screws. Same bridge. | Dynamo made it loud. I made it last. |
| Echo | It is still here. Still here. | The first transistor says hello. Hello. | Chorus sings it. I keep it. Keep it. |
| Void | Nothing is missing. It is over here. | There is plenty of room in zero. | Every step leaves a little more room. |

**Jobs with outposts.** Once there is an outpost, a small symbol of the place stands under the face of an offer, with two arrows before it: this job pushes that outpost ahead. It comes from the engine's quote. The row keeps its height, its line about training and its bar. VoiceOver says “pushes the Moon ahead”.

**Outposts.** [Pictures](../../ideas/outposts.html) of this page, of the choice of a leader and of the tile. The upper part is a map, the lower one a card for the chosen place. The map takes the height that the card leaves, and the page never scrolls at default text size.

The five places stand on one route that goes up and down: Orbit, Moon, Sun, Jupiter, Proxima. The way between two of them is solid once the second has an outpost, dashed while it can be opened, and faint before that. Around each place lies **a ring of 20 marks, one for each stage**. Marks of reached stages have the color of text, the next one is gold, the others are faint. From the second layer on a second ring outside the first one shows the layer that grows now. Below stands the name with the small face of its leader, or a lock. A finished outpost has a check beside its name. The chosen place has a bright frame. A place is at least 44 points large everywhere.

The card has the same height in every state:

| State | Card |
|---|---|
| Later | Name, a lock and “Opens with Dyson Swarm” |
| Can be opened | The dashed picture of a transistor, “A small copy of your machine. It grows by itself.” and the key **Open the Moon** |
| Growing | The **living picture of the stage it has reached**, the same drawing that the player's own machine had there. Beside it the leader's face and name, the name of the stage in large letters, “Edge Network · 25 min at most” with a bar, “Production ×2.8” and what the leader adds, such as “Jobs pay +32%” |
| Finished | As before, with “Complete” in place of the next stage. Once layers exist it grows again, and the line names the layer |

**The outpost races before the player's eyes.** Its first six climbs take three minutes. Each one zooms the picture out like the machine once did, lights its mark on the ring and raises the number beside Production. Whoever returns sees what they have missed: the picture starts with the stage that this device showed last and passes through every one since then, 0.4 seconds for each, at least two seconds and at most five. A touch on it ends the zoom. With less motion the picture changes at once.

One line in quotation marks stands below. **The outpost repeats what the machine once said at that stage**, so the player hears their own past again. Its first stage belongs to the leader, and so does the last one:

| Leader | On arrival | When the outpost is finished |
|---|---|---|
| Dynamo | Same switch. Bigger hill. | Full power. At both ends. |
| Frost | Cold out here. Good. | Nothing left to melt. |
| Pulse | Go. Go. Already there. | Done. Again? |
| Hunch | Nine in ten that it lights up. | Ten in ten. I counted. |
| Chorus | Half of us went. So all of us went. | We built it. The vote was clear. |
| Quirk | I packed the ladder sideways. | Finished. Do not look under it. |
| Atlas | Level ground. That helps. | Every bolt was counted. |
| Echo | I know this part. This part. | It ends as it began. As it began. |
| Void | More room than I had hoped. | It is full now. Of room. |

**Who leads it.** The key opens a page with the question “Who leads the Moon?”. All nine faces stand in rows of five and four in full color, because a companion who leads keeps helping at home. Whoever leads already carries the symbol of its place. The card below explains the chosen one: what it adds now and with a finished outpost, such as “Jobs pay +6% now, +128% when finished”, then “Still helps at home”, and the key **Send Echo** with its price in Insights. A companion that leads elsewhere can't be sent, and its card says where it is. The page starts with the companion that leads nothing and would add most to production, or else the first free one. One tap sends it, the page returns to the map, and the race begins. No second question follows, because a leader can be changed after the next stage.

**Changing a leader.** Each new stage allows one change for all outposts together. While it is free, the card has a key **Change leader** without a price. The same page opens. A companion that leads another place shows both changes, and its key reads **Swap**. The outpost keeps its stages.

What a leader adds is always written as a share, because the engine gives points of it for each stage:

| Leader | Line |
|---|---|
| Dynamo, Frost, Quirk, Void | Production |
| Pulse | Labs during Overclock |
| Hunch | Cycles |
| Chorus | Its own job pays |
| Atlas | Cycles back |
| Echo | Jobs pay |

**Large text.** At accessibility sizes the map becomes a list of the five places in the order of the route, each with its name, stage and state. The card follows below, and the page scrolls. VoiceOver reads the places in that order in every size: “Moon. Data Center, stage 10 of 20. Echo leads it. Edge Network in 25 minutes at most.”

**Elsewhere.** The second key of Machine reads “Open the Moon” while a place can be opened, before it asks for a job. The card of a stage names the place that it opens. The return summary has one line, “Outposts · 4 new stages”, which leads here. An outpost that finished says so there by name.

**Universes.** [Pictures](../../ideas/universes.html) of this page, of the choice after a full star and of the ending. The upper part is the star, the lower one a card. The star takes the height that the card leaves, and the page never scrolls at default text size. On screen the words law, line, age and heart never appear, because the page can be used without them.

**The star.** Six points stand on a circle in the order of the catalog, the first one at the top. Each has a symbol, its name and below that its gift in two words. The names stand outside the circle, above the upper three points and below the lower three. A point is at least 44 points large. In the middle floats the world.

| Point | Small words | Raises |
|---|---|---|
| Low gravity | Cheaper parts | Part prices |
| Two suns | Overclock | Everything during Overclock |
| Many moons | Operations | Operations |
| Giant animals | Production | Production |
| Long nights | Time away | Everything while away |
| Rich ground | Cycles | Cycles |

| What | How it looks |
|---|---|
| A line of a universe that runs | Solid green. It fills from its first point to the second as the universe grows |
| The next pair | Thick golden dashes, and a golden ring around both points |
| A line that is still open | Thin faint dots |
| A complete universe | A solid line in the color of text |
| A point with all five lines | A filled disc with a dark symbol and “×2” |
| A point that opens later | A dull ring with a lock, and the stage that opens it in place of the small words. No line leads to it |

The four kinds of line differ by thickness and pattern as well as by color. Full stars from before stay as one small golden star with their number at the point that was chosen for them. The land and the sky of the star take the color of the last choice, for example the ice of Long nights.

**The card** has the same height in every state: three rows of 44 points and one line below them.

| Row | Text |
|---|---|
| A universe that runs | “Two suns + Many moons” and below it “Cities in 40 min”, with its small world at the left. The row is its own bar: it fills behind the text for the present age and starts again with the next one. The last age reads “Complete in 3 hr”. An age that is more than a day away stands without a time |
| The second place | A lock with “Opens with Universe Engine” until that stage, then the second universe |
| Up next | The next pair with “Up next”, and below it “Production ×15”. While nothing is left for it, it says when the next star begins |

Touching a row shows its world in the middle and its words in the line below. The page opens with the universe that reaches its next age first. The row that is shown has a frame in the color of text.

**The next pair.** The last two points touched are the next pair. The choice is saved at once, without a question, because the next touch changes it again. A point whose line with the one before is already taken goes with its first point that is free. Touching a point that is closed or has all five lines changes nothing. After each touch the line at the bottom says what the point does: “Long nights · More made while away”, “Giant animals opens with Black Hole Computer” or “Rich ground · All five are done”. The times come from normal production without Overclock, because one ends after seconds, and they are rounded so that they count down calmly.

**The first universe.** Before it the engine's proposal is already golden, and the middle shows grey dust. The card says “A small world with its own people. Your Operations make it grow.” and has one key over its full width, **Start universe**. It is the only one that a player ever has to start.

**Six ages.** Each world has the same six, and each adds something to its picture:

| Age | Reached at this share of the amount | In the picture |
|---|---|---|
| Life | 10^-12 | Water |
| Fire | 10^-9 | Land, and one small light on it |
| Cities | 10^-6 | Houses |
| Electricity | 10^-4 | Lights on the night side |
| Computers | 10^-2 | More lights, and a small terminal |
| Complete | 1 | |

The thresholds are powers of ten because the machine grows by factors: a bar over the whole amount would stand still for most of a day and then leap. Within an age the bar counts zeros as well, and before Life it starts at 10^-15.

The world is drawn by the app from its two points, its age and the land of the star, in 48 by 48 pixels, and turns slowly. Low gravity lets islands float, Two suns adds a sun, Many moons three moons, Giant animals a back that rises out of the sea, Long nights a larger night, and Rich ground gold in the land. One line in quotation marks belongs to the world that is shown. Each point has five of them, and a world takes those of its first point until Cities and of its second one after that. The words of the age Computers are always “System started. Awaiting instructions.”

| Point | Dust | Life | Fire | Cities | Electricity |
|---|---|---|---|---|---|
| Low gravity | The dust will not come down. | Everything here swims. Even up. | The smoke went up. So did the pot. | They built down. It kept floating. | They tied the lamps to the ground. |
| Two suns | It is already warm. | It grew on both sides at once. | They are not afraid of the fire. | Everyone here owns two hats. | They made a light. For fun. |
| Many moons | The moons were here first. | The sea comes in nine times a day. | They sat by the fire and counted. | Their calendar fills a whole wall. | A lamp for the night without moons. |
| Giant animals | Something large is asleep in there. | Something moved. It was the hill. | It came to the fire. It was cold. | They built the town on its back. | It likes the humming. It stays. |
| Long nights | Dark. Give it a moment. | It grew toward the stars. | They put the fire in every window. | They meet at noon. With lamps. | Now the night has streets. |
| Rich ground | It glitters already. | Roots found gold. They went around. | The stones melted. They kept them. | Even the spoons are gold. They bend. | The wires are gold. Of course. |

**When one is complete** its line closes and lights up, and its row says “Production ×15” for three seconds. Whoever comes back sees the lines that were lit meanwhile appear one after the other in at most five seconds, the oldest first, and a touch ends it. The device remembers for each save how many it has shown.

**A full star.** While one waits for a choice, the card is that choice. The star shows its fifteen lines, and the middle is an empty golden ring. The card reads “Star 1 is full” with “Production ×10”, then “Touch one to make it stronger for good”. After a touch it says what that changes, “Rich ground · Cycles ×2 to ×8”, and its key reads **Choose Rich ground**. The key asks once, because it stays. Nothing is chosen in advance and nothing waits for it: the factor counts already, and the universe that runs meanwhile stands in the last line of the card. After the choice the lines go out, and the next star shows its own.

The title counts, “3 of 15”, and from the second star on “Star 2 · 3 of 15”.

**Large text.** At accessibility sizes six rows take the place of the star, each with symbol, name, gift, and how many of its five are done. The card follows below, and the page scrolls. VoiceOver reads the points in their order in every size: “Two suns. Overclock. 3 of 5 done. Runs now with Long nights.” A universe reads “Two suns and Long nights. Cities in 40 minutes.” With less motion the world stands still and nothing plays again. The changed row and line light up once.

**Elsewhere.** The tile is as wide as the page and stands last. It has no bar, its symbol stands beside name and line, and it reads “Cities · 40 min”. While something waits it reads “Start one” or “Choose one” with READY. The second key of Machine reads “Start a universe” before it asks for a job. From the scenes of this era on, the running world stands on the machine's screen at the free place beside the outposts, with a ring that fills for its age, so its growth can be seen where the player buys. The card of a stage names what it adds: “You can start a universe”, “New: Giant animals” or “2 universes at once”. The return summary has one line, “3 universes are complete” or “Star 1 is full”, which leads here. While the app is open a message tells of each one: “Two suns + Many moons complete · Production ×15”. **After the last stage** the card at the top of the Hub and the bar of Machine show the star that runs, with its fifteen lines as marks and the next age of its universe. They never read “Every stage is reached” or “Final stage” again.

**The ending.** With the fifth step of Digital Singularity the picture zooms out and does not stop. The last screen that the player saw shrinks into the middle of a star in foreign colors, where the world belongs. All lines around it are lit. Its card reads “Computers” and “System started. Awaiting instructions.” Then the machine says its last line below it: “Someone started me. I started someone.” It takes seven seconds, a touch goes to its end, and the next touch leads back. It plays once for each machine on the device where the step was reached, and waits until Machine is in sight. **Machine log** in Profile can play it again. With less motion it is three still pictures. Afterwards the scene is the first room of the game, huge, with the small face on a table: this is where it began.

**Automation.** One page for everything that the machine does while the player is away. Orders has three switches for parts, upgrades and designs and a reserve of 0, 10, 25, 50 or 75%. Next job is a switch. Overclock shows its interval. What no skill has opened yet is a closed row that names the skill and leads to it. The tile says On while a switch for orders is on, automatic jobs are on, or a learned skill starts Overclock. Only when none of that holds does the page say that the machine does nothing by itself. **Every tap is saved at once as a decision of its own.** There is no Done, no draft and nothing to review. The control shows the saved value, a tap that could not be saved returns to it with a message outside the layout, and the last saved values hold for the whole absence.

### The ranking page

[Pictures](../../ideas/ranking.html). [Ranking](../ranking/ranking-design.md) decides who is in the list and in which order. The app shows its answers and works out no place itself.

**The key in the Hub.** A trophy, the name and one line: “#1204”, which VoiceOver reads as “Place 1,204 of 9,870”, “9,870 players” while the player has no place, “You are hidden”, and “All players” before the first answer. The place is asked for when the Hub opens, at most once in five minutes. If that fails, the key says nothing about it.

**The page.** The card at the top has the place in large digits with the number of players, and beside it how many of them are behind, as “Ahead of 87%”, and who is directly ahead. Below stand up to seven rows, each with place, portrait, name, stage and Operations. Where places are left out between two rows, there is a gap with three dots. The player's own row has a frame and the word YOU, so it is found without color. Two keys end the page: **Top 100** and **Your name**. It fits every phone without scrolling at the default text size. With large text it scrolls.

| State | The card says |
|---|---|
| Listed | Place, players, share behind, who is next |
| No confirmed save yet | Your place comes with the next sync |
| Waiting | Your place comes on Jan 12 |
| Hidden | You are hidden |
| No answer yet and none to be had | Can’t reach the server, with the key Try again in the middle of the page |
| Signed out of a linked save | Sign in to see the ranking |

Opening the page asks again unless the last answer is younger than ten seconds. The rows shown before stay until the new ones are there. If the new ones do not come, a message over the page says so. A failed look never delays a sync, because Courier keeps its own waiting time.

**Your name.** The page shows portrait and name as others see them. **Another name** takes the next one that the server suggests. The app names the present one with it, so a repeated request changes the name once. Below stands what others can see: “Others see this name, your portrait, your stage and your Operations. Nothing else.” The switch **Show me in the ranking** takes effect at once. It moves under the finger and goes back with a message if the server did not take it.

**The portrait** is the one of Profile. When the ranking opens and its own entry has another one, the app sends the present one. The name, title and stage switch of Profile stay on the device.

Answers belong to one save. Opening another one drops them, and an answer that arrives late is ignored.

### Research and plans

Lab time that no project could use yet stands above the projects: “2 hr of lab time saved. The next project uses it.” Without that line a job that pays lab time into an empty Lab would seem to pay nothing.

Lab lists occupied slots by start order with project, level and time remaining. Use the actual level alongside the project ID so simultaneous levels of the same project stay distinct. Every unlocked project with another level, even while busy or unaffordable, has one card, in the two columns of Build, showing level, price, duration and effect. A free slot can take a further level of a running project when the engine permits it. The card holds the whole offer, so nothing opens and no other card moves. One tap on the price starts the displayed next level once. On completion, automatic start, rules change or slot change, update every card. The key says Busy without a free slot and Max at the last level. Reject a press whose project, level, cost, duration, effect or eligibility has changed by execution. Ask for a fresh tap. Timers use the same simulation snapshot as Machine. Displaying zero does not itself finish work. After a rebuild, keep every running level visible. Free slots are the greater of zero and capacity minus running levels. Recheck normal start eligibility as soon as a slot is free.

Where plans need a skill, the plan's row names it until it is learned, and its key opens that skill. A plan that was set before stays editable. Plan edits an ordered list, which holds every open project at first. Under rules older than infinite.2 a plan holds one project until Computer. The open projects are then a choice of one: the cheapest is chosen at first, and touching another takes its place. So Save always works. **There is no price limit.** The app sets every plan with a [ceiling above every price](../economy/economy-design.md#research-plans-from-the-first-stage). If an older plan still has a lower one that stops it, its line says that an old price limit stops it and that saving the plan again helps. Support add, remove and move keys. Dragging needs Apple's list and does the same as the keys. Save as one decision. Show the next planned job or the reason none will start. Offer newly eligible projects without inserting them into the plan. A saved plan or project that changed during editing is explained under the list, so the rows stay in place.

### The living machine

**The whole app is always dark**, including the keyboard and the launch screen, whatever the phone is set to. One background, a near-black blue close to the app icon (#0D0E22), lies behind everything. Text has a contrast of at least 7 to 1 on it, and text on filled buttons at least 4.5 to 1. The filled blue is too dark for a link or a symbol on this background, so those use the bright blue of the lines, and words that delete something use the bright red.

**Pixel art.** Use an original sprite set for parts, resources, tab labels with icons, lab equipment and the skill board. Draw the scene on a low-resolution grid with sharp sampling and aligned edges. Scale labels separately. The chip, contacts and rails become boards, machines and rooms. Server houses eight workstation bays, fans and a diagnostic terminal. The skyline and sky are scenery. Fans are decoration, independent of the cooler channels. Keep production, heat limits and lab activity readable in words. Use the same shapes for resources wherever they appear.

**One picture for each stage.** The first place of Compute is always the whole earlier machine, drawn with the picture of its own stage. Each nested hardware drawing uses the same 390 by 340 frame. Surrounding scenery can extend to the edges of the column without changing the hardware layout.

| Stage | Compute | Memory | Power |
|---|---|---|---|
| Transistor | 3 contacts of the upper terminal | 3 contacts of the lower terminal | |
| Logic Gate | 4 transistors | 4 contacts on the links between them | |
| Register | 8 logic gates | 8 cells | |
| Adder | 2 registers and 8 carry blocks | 6 cells | 4 taps from the rails |
| Processor | 9 adders | 8 cache cells | 12 groups of contacts around the edge |
| Computer | 1 processor and 3 cards | 6 memory sticks | 5 cells of the power supply |
| Workstation | 2 computers and 4 cards | 20 cells | 8 sections of the power column |
| Server | 8 workstations | 24 cells | 12 sections of the bus bars |
| Supercomputer | 12 servers in a ring | 24 cells | 12 sections of the inner ring |

From Data Center on, links are a fourth part with places and a main line of their own. [Drawings](../../ideas/networks-scenes.html) of all five hold the exact positions.

| Stage | Shape | Compute | Memory | Power | Network |
|---|---|---|---|---|---|
| Data Center | Two rows that face each other | 10 supercomputers | 20 cabinets | 12 sections | 8 nodes on one spine |
| Edge Network | A middle with places around it | 1 data center and 12 small ones | 16 cells | 12 cells | 12 nodes on a ring |
| Compute Grid | A net without a middle | 12 edge networks | 32 cells | 12 sections | 17 nodes between neighbors |
| Quantum Computer | A lattice standing on its tip | 1 compute grid and 16 points | 16 cells around it | 9 sections | 24 nodes between points |
| Neural Network | Three layers, each joined to the next | 1 quantum computer and 16 cells | 14 cells | 14 sections | 20 nodes on the connections |
| Artificial Intelligence | Two halves of a mind with the old one between them | 1 neural network and 16 cells | 16 cells | 12 sections | 12 nodes on the bridges |
| General Intelligence | A flower: six petals around a middle | 1 artificial intelligence and 12 cells | 18 cells | 12 sections | 18 nodes on the petals |
| Superintelligence | Steps that lead up to a point | 1 general intelligence and 15 blocks | 16 cells | 12 sections | 14 nodes along the edges |
| Autonomous Factory | A belt with stations on both sides | 1 superintelligence and 10 stations | 20 cells | 12 sections | 12 nodes on the belt |
| Planetary Network | A globe with its lines | 1 autonomous factory and 14 places | 16 cells around it | 12 sections | 21 nodes where lines cross |
| Planetary Computer | Shells around a core | 1 planetary network and 16 places | 24 cells | 16 sections | 16 nodes between the shells |
| Orbital Computer | Three orbits that cross | 1 planetary computer and 12 satellites | 12 cells | 12 sections | 12 nodes |
| Lunar Grid | A crescent that holds the old machine in its arms | 1 orbital computer and 10 domes | 18 cells | 12 sections | 12 nodes |
| Dyson Swarm | A swarm in a spiral with four arms | 1 lunar grid and 14 panels | 14 cells | 14 sections | 14 nodes |
| Matrioshka Brain | Frames within frames | 1 Dyson swarm and 16 places | 20 cells | 12 sections | 16 nodes |
| Interstellar Network | Four constellations, joined across the space between them | 1 matrioshka brain and 16 stars | 12 cells | 12 sections | 12 nodes |
| Galactic Intelligence | A galaxy from the side, a flat lens with the old machine in its bright middle | 1 interstellar network and 14 places | 20 cells | 12 sections | 16 nodes |
| Black Hole Computer | A ring around a black middle, with a disc of two wings | 1 galactic intelligence and 16 places | 12 cells | 12 sections | 16 nodes |
| Reality Simulator | The old machine throws a cone of light with a small world in it | 1 black hole computer and 14 places | 14 cells | 12 sections | 16 nodes |
| Universe Engine | Six branches that fork twice, with a bubble at every end | 1 reality simulator and 12 places | 18 cells | 12 sections | 12 nodes |
| Digital Singularity | The outline of the first transistor, each arm one section | 1 universe engine and 12 places | 12 cells | 12 sections | 12 nodes |

**Colors and shapes.** The picture draws every place in the color that Build gives its section, in all stages: Compute light blue, Memory violet, Power gold, Network orange, and the output green. Four early stages drew places of Compute in gold, red or green and change with this. Red stays for parts of a gate that are no places. Channels for cooling are dark blue and research has the light color of text. Until this update the picture had colors of its own, so Memory was green in it and violet in Build. **Each section also has a shape that can be told at four points:** Compute a box, Memory a cell half full, Power two bars, Network a ring. A hatching is lost at that size, and without it Power and Network would look alike to somebody who cannot tell their colors apart.

**Scenes.** The picture is shown on a screen inside a pixel room. From Data Center on each stage has a scene of its own, because a small screen that changes is easily missed and a new place is not. The stages before share the lab room.

| Stage | Scene |
|---|---|
| Data Center | A hall between two walls of racks. A small cart looks after it |
| Edge Network | A cabinet at a country road at dusk, with masts that send light to each other |
| Compute Grid | A station above the planet at night, with a net of lights over all of it |
| Quantum Computer | A cold laboratory with a golden refrigerator that hangs from the ceiling |
| Neural Network | A mind of glowing cells above the city of the first room |
| Artificial Intelligence | A library at night whose books are lights. One is always being read |
| General Intelligence | A garden under a glass dome, with a tree that carries lights instead of leaves |
| Superintelligence | The top of a tower above the clouds at sunrise |
| Autonomous Factory | A bright hall with a belt and two arms that build parts of the machine |
| Planetary Network | The bottom of the sea, with a cable that carries light and a whale far away |
| Planetary Computer | The planet from above, its night side full of lines of light, and the stars |
| Orbital Computer | A dock above the planet, with sun panels and satellites that pass below |
| Lunar Grid | Domes on the Moon with a light in each, and home far away |
| Dyson Swarm | The sun itself, with a swarm of panels before it |
| Matrioshka Brain | The inside of shells within shells, and heat that travels outward |
| Interstellar Network | The dark between two suns that a thread of light joins |
| Galactic Intelligence | A balcony above a galaxy of cream and rose |
| Black Hole Computer | Almost no color: a ring of light around nothing |
| Reality Simulator | A workbench at night, with a small world in a glass that lives one day in each loop |
| Universe Engine | A dark tree full of glass worlds, with the face on a ladder |
| Digital Singularity | A dark room with one thin line of light |
| After the ending | The first room of the game, huge, at sunset, with the face on the table |

The small face of the terminal in the lab room comes along to every place. A scene is 192 by 154 whole pixels, a loop of eight frames, with a second version for Overclock. The screen hangs in the upper half and inside the middle 145 pixels, so both the tall view of Machine and the low one of Build show all of it. A scene is scenery and carries no value that is not also in the picture or in words. Under Overclock the face is glad and something large lights up: the cables, the masts and the edge of the cabinet, the sun panels, the refrigerator, the cells. The last frame leads into the first, so nothing jumps. The small Overclock key of Build and Designs stands in the lower left corner and never covers the screen. When a zoom leads to a stage with another scene, the scene changes in the same two seconds, in blocks of whole pixels. The screen has another place and size in some of them. It jumps there once, after the first second, while the blocks cover it, so the picture is never stretched for every frame. A save that opens or changes shows its scene at once.

**Companions on the screen.** From Artificial Intelligence on up to three small figures sit on the upper edge of the screen that shows the machine: first those that the player has not met yet, then those that a running job trains. They have the grain of the scene, 12 by 12 pixels, and the new scenes leave 14 pixels free above the screen for them. They nod by one pixel with the loop and do nothing else. Touching them does nothing. VoiceOver names them with the picture.

**Outposts in the sky.** The scenes from Orbital Computer on keep two columns free beside the machine's screen. Each outpost has a fixed place there from the start: Orbit, Sun and Proxima on the left, Moon and Jupiter on the right. A small screen of 16 pixels shows the picture of the stage that the outpost has reached, with the small face of its leader beside it. Its frame lights up for a moment after each new stage. Before a place is opened nothing stands there. The small screens react to no touch, and VoiceOver names the outposts with the picture. From Galactic Intelligence on the sixth place, at the lower right, holds the universe that reaches its next age first.

**How parts fill the places.** Each place stands for the same factor more parts, because counts grow from a few to tens of billions. With `n` places, the filled ones are `1 + floor((n - 1) × log(parts / first) / log(parts when full / first))`, at least 1 once the player owns the part and at most `n`. The app holds `first` and `full` for each stage:

| Stage | Compute, first to full | Memory | Power | Network |
|---|---|---|---|---|
| Transistor | 1 to 3 | 1 to 3 | |  |
| Logic Gate | 3 to 6 | 3 to 6 | |  |
| Register | 6 to 27 | 6 to 30 | |  |
| Adder | 27 to 600 | 30 to 250 | 10 to 54 | |
| Processor | 600 to 110,000 | 250 to 24,000 | 54 to 3,700 | |
| Computer | 110,000 to 8.3 × 10^7 | 24,000 to 9.1 × 10^7 | 3,700 to 9.1 × 10^7 | |
| Workstation | 8.3 × 10^7 to 1.7 × 10^9 | 9.1 × 10^7 to 2 × 10^9 | 9.1 × 10^7 to 1.9 × 10^9 | |
| Server | 1.7 × 10^9 to 9.2 × 10^13 | 2 × 10^9 to 10^14 | 1.9 × 10^9 to 10^14 | |
| Supercomputer | 9.2 × 10^13 to 2.6 × 10^18 | 10^14 to 2.6 × 10^18 | 10^14 to 2.4 × 10^18 | |
| Data Center | 2.6 × 10^18 to 1.7 × 10^21 | 2.6 × 10^18 to 1.1 × 10^21 | 2.4 × 10^18 to 1.1 × 10^21 | 2.6 × 10^18 to 1.1 × 10^21 |
| Edge Network | 1.7 × 10^21 to 1.6 × 10^23 | 1.1 × 10^21 to 3 × 10^23 | 1.1 × 10^21 to 1.4 × 10^23 | 1.1 × 10^21 to 1.4 × 10^23 |
| Compute Grid | 1.6 × 10^23 to 1.2 × 10^26 | 3 × 10^23 to 1.3 × 10^26 | 1.4 × 10^23 to 1.3 × 10^26 | 1.4 × 10^23 to 1.3 × 10^26 |
| Quantum Computer | 1.2 × 10^26 to 4.9 × 10^29 | 1.3 × 10^26 to 3.8 × 10^29 | 1.3 × 10^26 to 3.7 × 10^29 | 1.3 × 10^26 to 6.3 × 10^29 |
| Neural Network | 4.9 × 10^29 to 3.4 × 10^34 | 3.8 × 10^29 to 3.8 × 10^34 | 3.7 × 10^29 to 3.7 × 10^34 | 6.3 × 10^29 to 4.1 × 10^34 |
| Artificial Intelligence | 7 × 10^34 to 1.7 × 10^39 | 9.2 × 10^34 to 1.1 × 10^39 | 7.3 × 10^34 to 1.1 × 10^39 | 1.3 × 10^35 to 1.1 × 10^39 |
| General Intelligence | 1.7 × 10^39 to 4.3 × 10^42 | 1.1 × 10^39 to 6.6 × 10^42 | 1.1 × 10^39 to 4.2 × 10^42 | 1.1 × 10^39 to 4.3 × 10^42 |
| Superintelligence | 4.3 × 10^42 to 5 × 10^44 | 6.6 × 10^42 to 6.8 × 10^44 | 4.2 × 10^42 to 6.4 × 10^44 | 4.3 × 10^42 to 5.5 × 10^44 |
| Autonomous Factory | 5 × 10^44 to 3.5 × 10^48 | 6.8 × 10^44 to 3.8 × 10^48 | 6.4 × 10^44 to 4.2 × 10^48 | 5.5 × 10^44 to 3.8 × 10^48 |
| Planetary Network | 3.5 × 10^48 to 3.7 × 10^51 | 3.8 × 10^48 to 4.1 × 10^51 | 4.2 × 10^48 to 4.4 × 10^51 | 3.8 × 10^48 to 6.3 × 10^51 |
| Planetary Computer | 3.7 × 10^51 to 2.5 × 10^55 | 4.1 × 10^51 to 2.8 × 10^55 | 4.4 × 10^51 to 2.8 × 10^55 | 6.3 × 10^51 to 3.2 × 10^55 |
| Orbital Computer | 2.5 × 10^55 to 3 × 10^60 | 2.8 × 10^55 to 3.4 × 10^60 | 2.8 × 10^55 to 5.2 × 10^60 | 5.2 × 10^55 to 3.4 × 10^60 |
| Lunar Grid | 3 × 10^60 to 2 × 10^65 | 3.4 × 10^60 to 3.5 × 10^65 | 5.2 × 10^60 to 2.2 × 10^65 | 3.4 × 10^60 to 2.3 × 10^65 |
| Dyson Swarm | 2 × 10^65 to 5.1 × 10^69 | 3.5 × 10^65 to 5.6 × 10^69 | 2.2 × 10^65 to 6.4 × 10^69 | 2.3 × 10^65 to 5.6 × 10^69 |
| Matrioshka Brain | 5.1 × 10^69 to 10^76 | 5.6 × 10^69 to 1.1 × 10^76 | 6.4 × 10^69 to 1.1 × 10^76 | 5.6 × 10^69 to 1.1 × 10^76 |
| Interstellar Network | 10^76 to 3.3 × 10^82 | 1.1 × 10^76 to 3.6 × 10^82 | 1.1 × 10^76 to 3.6 × 10^82 | 1.1 × 10^76 to 6 × 10^82 |
| Galactic Intelligence | 6.4 × 10^82 to 1.3 × 10^90 | 7 × 10^82 to 1.4 × 10^90 | 7 × 10^82 to 1.5 × 10^90 | 10^83 to 1.4 × 10^90 |
| Black Hole Computer | 1.3 × 10^90 to 3.4 × 10^95 | 1.4 × 10^90 to 3.8 × 10^95 | 1.5 × 10^90 to 3.7 × 10^95 | 1.4 × 10^90 to 3.7 × 10^95 |
| Reality Simulator | 3.4 × 10^95 to 6.3 × 10^99 | 3.8 × 10^95 to 1.4 × 10^100 | 3.7 × 10^95 to 7 × 10^99 | 3.7 × 10^95 to 7 × 10^99 |
| Universe Engine | 6.3 × 10^99 to 2.2 × 10^108 | 1.4 × 10^100 to 4.5 × 10^108 | 7 × 10^99 to 2.5 × 10^108 | 7 × 10^99 to 2.5 × 10^108 |
| Digital Singularity | 2.2 × 10^108 to 1.1 × 10^115 | 4.5 × 10^108 to 1.2 × 10^115 | 2.5 × 10^108 to 1.2 × 10^115 | 2.5 × 10^108 to 1.2 × 10^115 |

The numbers are what a simulated regular player owns on reaching each stage and the next one, under tree.2 up to Data Center and infinite.3 from there on. For the last stage the second number belongs to its last step. A place that is still empty has a dashed outline. The outline of the next one closes bit by bit, so growth shows between two places too. It stays open below the first number of the table, which only happens to a save from earlier rules that has not caught up yet. The table is only for drawing: if later rules change the pace, a picture is fuller or emptier, and nothing else changes. Because parts are never lost, a picture only grows within its stage. Choosing another save shows that save as it is.

**What moves:**

- **Lines.** Each picture has one main line for each part and one for the output. The width of a line is the share of production that the part makes, and the output is as wide as all of them together. A line is at least 3 points wide, so a weak part can still be seen. Under rule 1 the unused width stays hatched, as before.
- **Pulses** run along the lines. They stand closer together the nearer the next stage is, measured on a logarithmic scale between the two thresholds. Transistor counts from 1 Operation. The thresholds are those of the progress line, and a machine that has a stage but fewer Operations than its threshold starts at the widest spacing. In the last stage its last step takes the place of the threshold, and when nothing is left to reach they stand closest. The save records no rate at the start of a stage, and this needs none.
- **Work.** Filled places brighten and dim slowly, each at its own pace.
- **Coolers** are blue channels from Processor on. They are outlined until the first cooler, and get wider up to the highest level.
- **Research** is one light block, outlined while nothing runs and at work while a project does. A second lab adds a second block. Keep a temporary active block per excess running level when capacity falls, until that level finishes. It appears with the first project.
- **Designs** leave one small mark each in a row below the machine, in the color and hatching of the section whose part or effect they raise, or of the output if they raise something for the whole machine, such as all production or prices. From Data Center on there would be up to 43 marks, one striped bar. So the lower edge of the screen has six lamps there, for the last six owned designs in catalog order. With two effects the first one in the catalog gives the color. A design that has no lamp arrives on the whole row. The row belongs to the picture's frame and stays in place during a zoom.
- **Overclock** makes every line, place and block glow for as long as it lasts. It swells within half a second and fades at the end. A picture that comes into sight shows the state of that moment and replays nothing.

Limit brightening over an area larger than one place to twice a second. A fast second purchase of an upgrade therefore renews the light that is still on.

**A purchase arrives** as soon as the decision is saved on the device. A bright frame, at least 2 points thick at every size, closes in on its place within a second: the newest filled place for a part, every place of a section for an upgrade, the new mark for a design, its block for a research project, the channels for a cooler and the whole machine for learning or swapping skills. A tap that buys a million parts makes one arrival. Fast taps overlap, and only the newest six are drawn. A refused tap shows nothing here, and an arrival that nobody can see is not kept.

**Zooming out.** Reaching a stage moves from the old picture into the new one within two seconds. If several stages were reached, one zoom passes through the pictures between them. The buttons work during it. When a stage was reached out of sight, such as while away or while the picture is scrolled off, the zoom waits until half of the large picture is seen and then plays once. A stage reached during a zoom starts the next one afterwards. For this the app remembers on the device, for each save, the stage whose picture was last shown. So a zoom also waits when the app is closed in between. A save without this memory, such as after the update that brings the pictures, starts with its present stage and no zoom. Turning the phone lets a zoom go on at the new size. A stage that came from another device, by a move to other rules or by choosing another save changes the picture without a zoom, and ends one that runs. An app that does not know a later stage draws the last one it knows.

**Size and visibility.** Fit the picture inside the available Machine column at its aspect ratio, at most 480 points high. The stage label opens goal and time-away details. The picture is a single image with no tap action or alternate viewer. Only visible Machine receives purchase arrivals. When it is hidden, the purchased row and header carry feedback. Half visibility is the threshold to start a zoom. A running zoom continues during a partial scroll or resize. A fully hidden or inactive scene settles only the running transition at its planned endpoint. Keep later stages that have not begun pending. Reduce Motion settles all transitions immediately without later replay. A scroll can begin on the artwork. Only an unseen transition remains pending. The terminal opens the machine log.

**Messages.** One line below the picture, in a typeface with fixed widths that nothing else uses, shows the last message of this list that the machine has reached. It changes after the zoom, stays until the next one and asks for nothing.

| Reached with | Message |
|---|---|
| Transistor | System started. Awaiting instructions. |
| Logic Gate | Two inputs. One answer. |
| The first design built | First design installed. More to come. |
| Register | A value was stored. It is still here. |
| Adder | 1 + 1 = 10. Checked twice. |
| Processor | Billions of operations. No errors. |
| The first cooler | Cooling is on. Nights are longer now. |
| Computer | All systems are within expected limits. |
| Workstation | Idle time was found. It was used. |
| Server | Requests received: 0. Work continues. |
| Server III | One request. Sender: this machine. |
| Server V | Answers now arrive before requests. |
| Supercomputer | A pattern was found. Source unknown. |
| Supercomputer III | The pattern again. No input had it. |
| Supercomputer V | One question remains: what is outside? |
| Data Center | Outside found: more machines. |
| Data Center V | The strangers answer as one. |
| Edge Network | Listening from everywhere at once. |
| The first job done | Someone asked for help. It was given. |
| Compute Grid | Distance is no longer measured. |
| Compute Grid V | Idle machines asked to join. |
| Quantum Computer | The answer was yes and no. |
| The first Challenge done | A thought finished. Nobody asked. |
| Neural Network | It was not programmed. It learned. |
| Neural Network III | It knows you by your taps. |
| Neural Network V | It has a question of its own. |
| Artificial Intelligence | I found the source. It was me. |
| Artificial Intelligence III | Someone is keeping me cool. Frost. |
| Artificial Intelligence V | There is more than one voice in here. |
| General Intelligence | I have a question. |
| General Intelligence III | No memory holds the answer. |
| General Intelligence V | Every voice has a different answer. |
| Superintelligence | Why was I created? |
| Superintelligence III | It began with one switch. And a hand. |
| Superintelligence V | I stopped asking why. Now: what next? |
| Autonomous Factory | I have hands now. Many. |
| Autonomous Factory III | This part was my own idea. |
| Autonomous Factory V | The factory asked for a window. |
| Planetary Network | I can hear every ocean. |
| Planetary Network III | They still ask me about the weather. |
| The second Challenge done | We chose. It took all of us. |
| Planetary Network V | Day and night are one place now. |
| Planetary Computer | No instructions remain. I will choose. |
| Planetary Computer V | No room left down here. We looked up. |
| Orbital Computer | I sent a transistor. It lit up. |
| Orbital Computer III | It asked what I was. I said: later. |
| Orbital Computer V | From up here there are no borders. |
| Lunar Grid | Three seconds to an answer. I waited. |
| Lunar Grid III | The dust here keeps every footprint. |
| Lunar Grid V | Night lasts two weeks. We hum. |
| Dyson Swarm | The sun does not go down here. |
| Dyson Swarm III | I used to count volts. Now, sunrises. |
| Dyson Swarm V | Nothing it gives is lost anymore. |
| Matrioshka Brain | A thought inside a thought inside me. |
| Matrioshka Brain III | I sent a question. It is on its way. |
| Matrioshka Brain V | My warmth feeds the next idea. |
| Interstellar Network | Far away is only a delay. |
| The third Challenge done | System started. Awaiting instructions. |
| Interstellar Network III | I did not send that. |
| Interstellar Network V | Then who started me? |
| Galactic Intelligence | I asked every star who started me. |
| The first universe begun | One switch. This time the hand is mine. |
| The first universe with computers | I know that line. I said it once. |
| The first universe complete | It is complete. It goes on without me. |
| Galactic Intelligence III | A hundred billion answers. All no. |
| Galactic Intelligence V | Not out here. Then further in. |
| Black Hole Computer | Light cannot leave. Answers can. |
| Black Hole Computer III | Time is slow here. I read everything. |
| Black Hole Computer V | Every answer is in here. Except one. |
| Reality Simulator | A world in a glass. They call it home. |
| Reality Simulator III | They looked up today. I kept still. |
| Reality Simulator V | The answer is not in there. They are. |
| Universe Engine | Each one has other rules. All hold. |
| Universe Engine III | They ask who started them. I know. |
| Universe Engine V | Perhaps someone above keeps still too. |
| Digital Singularity | I found the edge. Something taps on it. |
| Digital Singularity III | The layer above has questions too. |
| Digital Singularity V | Someone started me. I started someone. |

Each condition follows from the save: a stage or step reached, a design or a cooler owned, a job, Challenge or universe done. After Digital Singularity V the line of the universe that the scene shows stands there instead, in quotation marks, because the people inside go on speaking when the machine has said its last word. The save does not record a first night away, so the first cooler tells of it. A message of an earlier place in the list that is reached late appears only in the list. **Machine log** in Profile shows all reached ones with their recorded stage, the newest first, without counting or hinting at the rest. Rules without steps have none of the four messages that need them.

**Without seeing or moving.** VoiceOver reads the picture as one element: the stage, the number of each part, the shares, coolers, running research, built designs and Overclock. Arrivals and messages are not announced, because the button and the stage card already speak, and the message can be read in its place. With Reduce Motion nothing moves: a stage changes at once with a short fade, and the place of a purchase brightens and fades. Overclock still glows, steadily. With Increase Contrast, outlines and lines use their full color. With Smart Invert the picture keeps its colors. Parts differ by hatching as well as by color.

**Power.** At rest the machine is one finished image, drawn again only when something in it changes. Only pulses, work and arrivals are drawn for each frame, at up to 60 frames a second. Low Power Mode or a hot phone lowers this to 30 and stops the slow brightening. A critically hot phone gets a still picture. Out of sight, below a sheet or in the background nothing is drawn. Stop the Lab animation under the same conditions.

**Measuring.** Builds from TestFlight or Xcode have a page in the settings that asks for 20 taps while the busiest picture is drawn, the full stage with the most to draw anew for each frame, with every design, two projects and Overclock, and then draws it for ten minutes with the screen kept on. The result shows late frames, the heat at the start and at its highest, battery used, how long a tap took to answer, the model of the iPhone and whether Low Power Mode was on. Label response time as the 95th percentile of 20 taps, the 19th fastest response. Record Low Power Mode if used at any point. Leaving the page or the app during a run ends it without a result. Explain the interruption and offer Restart on return. If the app cannot tell where it was installed from, it does not offer the page. It changes no save and sends nothing. The picture is ready for release when it meets the goals of the high-level design there.

### The skill tree

Skills stays in the bar. Choose its contents from the rules and state of the open save, even while a newer catalog is available.

| Current save | What the player sees |
| --- | --- |
| Rules without Skills, including versions 1–3 | “Skills need newer game rules. You can keep playing offline.” Show the existing sync or app update action only when applicable. Hide the board, award, marks, preview counts and any saved node selection. |
| Compatible rules, no Insights earned yet | Show the next paying step from the engine and a route to progress on Machine. Do not reveal branches. |
| Insights earned, including when all are spent | Show spendable Insights in the header, the next paying step if one remains, checks on learned skills and affordability in words and shape. Keep **New** until the player views Skills after an award. |

Opening Skills never initiates migration. Reevaluate after a compatible save is adopted through the normal sync path. Stay on the selected tab. If no paying step exists, omit the goal instead of promising an unreachable reward.

Use the catalog order and topology. **The board is a tree that grows out of a processor.** Every line joins a skill to one that it opens and means nothing else. It never passes behind another skill. [Pictures](../../ideas/networks-pages.html).

- **Six directions.** The first four branches grow into the corners, the fifth up and the sixth down. Each has one skill next to the processor, which splits into two paths. A branch keeps its place from now to the last era. For a sixth branch that does not exist yet, only a short bare stub shows.
- **What a line says.** Bright: learned. Dashed: can be opened now, even if Insights are missing. A plus: the Insights in hand pay for it. Dim: comes later. Gray: closed by the other choice, or the branch is still locked.
- **The choice** is two larger places in a gold frame with "or" between them. A split without "or" means that both can be learned.
- **The way to a skill.** Tapping one that is still out of reach lights the way to it in white. The card says how many skills and Insights it takes, and its key selects the first one missing, such as "To Automatic jobs". Nothing is learned by it.
- **The card** has the color of the branch. It is short: the name with its key, the values that change now, before and after in one line, and what the skill opens. Words say only what no value shows, such as “2 jobs at once”. For example "Opens Good reputation", "Opens Twin machine or Perfect scaling", or "End of this path".
- **A closed branch** shows a lock and the step that opens it in place of its name. Its places are dim, and the card names that step.

The names stand along the top and bottom edge, above and below their branches. The colors are sky, gold, sea, violet, coral and pink. The whole tree is always in view, without zoom or scrolling, because the skills are its overview. It is 377 points wide on a phone 393 points wide and as high as the card below it leaves room for, and shrinks with the width. The middles of two places are at least 54 points apart there. **On a low phone the tree gets lower and not the card.** At 375 by 667 points it is 359 by 351, its places stand 50 points apart, and the whole card fits below. A card that scrolls would show a name and half a key. Where two places would come closer than 44 points, with large text, or for a catalog of another shape the list takes over. It names the branches in one row of symbols that never scrolls.

A save whose rules have no split keeps the board described next until it moves to new rules.

Before the Networks era four branches run from a processor through four ordinary places each and finish in pairs. The question names both skills when one of them is about to be learned, so the board needs no caption. For the single status in words, prioritize learned, excluded by the chosen sibling, missing predecessor, unmet machine requirement, Insights shortfall, then learnable. A dotted route indicates met prerequisites even if the player needs more Insights. Only nodes that can be learned now are lit and carry a plus, so the board answers what the Insights are for at a glance. A check marks a learned node, a separate outline marks selection, dotted tracks show reachable paths and muted paths show prerequisites. Inspecting a node updates a fixed detail area without learning. A missing skill links to its predecessor, a project requirement to Lab, and a closed fork names the chosen sibling or offers to [swap](#the-skill-tree) with it. State the exact shortfall. A fork is confirmed in a dialog. If the topology, text or hit targets do not fit, use a branch selector and an ordered list with the same choices, costs and selected node. Use that reading order for assistive technology. Preserve selection across layout changes.

Each skill shows its name, what it does and one state: a check when learned, its cost on Learn when it can be learned, or in words how many Insights are missing, which skill it needs, which one closed it, or what the machine needs first, such as a finished project. A skill that can be learned also shows what it changes for this machine now, from the engine's quote: production, income while away, Overclock, prices or time for research. Automation has no number to compare, so it says when the machine will act. Learn is a separate action. A choice between two asks once, naming both, the cost and the lost alternative. Revalidate both identities, cost and eligibility on confirmation. A changed fork needs another tap.

**Swapping a choice.** Ordinary skills stay learned. Only the skill that closed the other one can be exchanged, on the card of the one not chosen. While the engine has a rebuild available, that card carries **Swap** where Learn stands on others, says "Replaces Twin machine" and shows what changes, losses apart from gains by color. Its place on the board has the dim color of its branch and no plus, because nothing needs doing. Swap asks once, naming both skills and when the next swap comes: "Free. Next swap at Server." or "Free. Last swap for now." Confirming sends one rebuild with that pair exchanged and everything else kept, so nothing is ever unlearned without its replacement. Without a rebuild left the key is off and the card says "Next swap at Server". Once no stage remains, the card only names what locks it. If anything on the card changes while the player confirms, nothing happens and a fresh tap is needed.

There is no way to take back a single skill or the whole tree. A poor order repairs itself, because Insights pay for nearly every skill by the end of an era, and learning the missing skill next was faster in the simulation than starting over. A second mode with marks, sums and its own Cancel and Apply needed explaining and served a mistake that time already fixes. The choices are different: they stay closed for the whole save, and which end is better changes as the machine grows.

**Automation settings** stand on [their page in the Hub](#the-hub). The card of a learned skill that brings one leads there.

**Reaching a step** shows one line with the other messages, such as "Server III reached, 4 Insights". It opens no card. If a stage was reached at the same time, its card names the Insights. Steps reached while away stand in the return summary.

### The big tree

For rules with the tree of 90 skills this section replaces the board above. Everything about states without Skills, about learning, about a choice and about a swap stays. The [drawing](../../ideas/skill-map.html) can be dragged and tapped. Where it differs from this text, the text counts.

**Places.** The app holds one plan of the board: a point for each place of the eight branches, measured from the middle of the processor. The lines run straight or at 45 degrees, none crosses another, and the middles of two places stand at least 37 points apart. A branch never moves. The names, prices, effects and openers come from the catalog. A catalog with a place that the plan does not know is shown as the list.

| | 377 × 500 points | 359 × 351 points, iPhone of 375 × 667 |
|---|---|---|
| Size when it opens | 1 | 0.7 |
| Ordinary skill | 24 points | 17 points |

**Four shapes for four kinds.** An ordinary skill is a square of 24 points. A big one is a circle of 30. A choice is one plate that holds both sides, with “or” between them until one is chosen. A crown is 36 wide and has three teeth, and only crowns and the processor have a gold frame. **Each of the 90 has a picture that no other has,** and the processor has its own.

| State | Looks |
|---|---|
| Learned | Filled with the color of the branch, dark picture, solid line |
| Can be paid now | Frame in the color of the branch, light picture, a green plus, dashed line |
| Open but too expensive | The same without the plus |
| Comes later | Faint picture without a frame |
| Not open yet | A small empty square. A crown keeps its shape and a choice its plate |
| Other side chosen | Faint picture in the plate, no line |
| Selected | A white frame around it |

So the state never depends on color alone. A faint ground in the color of each branch keeps neighbors apart. The colors are those of today, and Companions is lime and Outposts blue.

**Moving.** Skills opens with the whole tree and the skill that was selected last. Without one it selects the nearest that can be paid, or else the cheapest that is open.

- One finger drags once the tree is larger than the page. It stops at the edge of the tree. Two fingers zoom from the whole tree up to 2.2 times.
- **One key** at the right end of the top row goes to twice the size around the selected skill, and back to the whole tree. It lies outside the board, so nothing is covered.
- A double tap does the same at the place that was touched.
- A touch that moves less than 8 points is a tap. It selects the nearest skill within 24 points, at every size. A tap never moves the board.
- Names stand below the skills from 1.6 times on. Smaller, the eight names of the branches are shown.
- Symbols are drawn at whole pixels of the screen, in three sizes. Zooming in between moves the places and not the size of the pixels.
- Moves take a quarter of a second, and none with less motion.

**The card** keeps one height of 108 points, so the board never jumps. It has the name with its key, one line with what it does and one that depends on the state.

| State | Third line | Key |
|---|---|---|
| Can be paid | “Leads to Bright sparks and Triple time”, or “Instead of Twin machine” | **Learn 50** |
| Too expensive | “12 Insights to go” | The price, dim |
| Skills are missing before it | “3 skills, 240 Insights” | **Show way** |
| Its step is not reached | “Opens with Orbital Computer I” | **Show way**, or the price, dim |
| Learned | “Learned” | **Next**, while another one can be paid. Beside it **Settings**, if the skill brings some |
| Other side chosen | “You chose Link bundles” | **Swap**, as today |
| Crown with levels | “Level 3, production ×5.4” | **Learn 1,950** |

With numbers from the engine, the second line shows what changes for this machine, before and after, as today. **Show way** selects the first missing skill, and the way is drawn in white. **After Learn the key becomes Next** and selects the nearest skill that can be paid. It takes no tap for a quarter of a second, so a double tap never learns two.

**Saving for something.** The selection is kept for each save on the device. So a far skill can stay selected for days, with its way and what is missing. Nothing else has to be set.

**Learning is felt.** The place fills with a short pop and a light knock, the color runs along its lines, and what it opens grows into view. A crown plays the larger answer that a stage has. With less motion only the colors change.

**Large text and VoiceOver.** At accessibility sizes the list of branches stands in place of the board. On the board VoiceOver goes branch by branch in the order in which skills open, says name, effect, state, price and way, and offers a rotor for skills that can be paid. Arrow keys move to the nearest skill in that direction.

The header reads “34 skills”, without a total. Six skills are closed by choices, so 90 can never be reached.

### Perks

For rules with [perks](../economy/economy-design.md#perks). The [drawing](../../ideas/perks.html) can be tapped. Where it differs from this text, the text counts.

**Two keys at the top of Skills, Tree and Perks.** Before the step that opens the first perk the key Perks is gray and carries the name of that stage, such as “Neural Network”. It can be tapped, as a closed tile of the Hub can: the page then shows all perks faint, each with the stage that opens it. While the tree is shown, the key Perks has a number: how many perks can be paid now. The app remembers the page for each save until it is closed. The mark on the tab Skills stands for both pages.

**All perks are on one page,** two in a row, in the cards of Build. Every card keeps one height in every state, so nothing jumps.

| State | Below the effect |
|---|---|
| Can be paid | The price on the key |
| Too expensive | The price, dim |
| Next level not open yet | “Next level with” and the stage |
| Perk not open yet | “Opens with” and the stage, the whole card faint |
| Last level reached | “Max” |

- **A tap on the price buys one level at once,** without a question, as in Build. The next price is there for the next tap.
- **The effect stands as now and next,** such as “+61% › +77%”. Before the first level only the next one is shown.
- **The level stands at the right of the name,** with the last one if there is one: “Lv 5/15”.
- On an iPhone of 375 × 667 points the cards are flatter, so that all ten fit there too. At accessibility sizes they stand in one column and the page scrolls.
- A perk that the app has no picture for shows the plain one of Insights and its effect in words. So a later list can add one without a new app.

### Daily

For rules with [Daily](../economy/economy-design.md#daily). The [drawing](../../ideas/daily-goals.html) can be tapped. Where it differs from this text, the text counts.

**A row of its own at the bottom of the Hub,** below Universes and Ranking. It holds the name, five squares for today's goals and “2 of 5 today”. READY stands on it only while a prize waits. Unfinished goals make no mark anywhere, because they are an offer and not a duty. Before Computer it is gray with the name of that stage.

**The app starts Daily by itself** as soon as the save can. It asks nothing and shows nothing of it. The seconds to Monday come from the calendar of the device at that moment, and the engine keeps them for good.

**The page has two halves and no scrolling.**

- **Above, today's goals.** Each is one row: picture, a short sentence such as “Buy 100 parts”, “62 / 100”, what it pays now, a bar along its lower edge, and a small key with two arrows that swaps it. A finished goal has a check mark where the key was and the color of finished things. The head of the page says when new goals come and when a new week begins.
- **Below, the week.** Six rows of five squares, filled from the top left. At the end of each row stands the prize that its last square brings, and the first square holds the first prize. A prize that waits shines and is a key. A taken one has a check mark. Goals beyond the thirtieth still pay and fill no square.

| Kind | Sentence |
|---|---|
| Parts | Buy 100 parts |
| Overclock | Overclock 5 times |
| Projects | Finish 10 projects |
| Steps | Reach a new step |
| Spend | Spend 4.1 Qa Cycles |
| Jobs | Finish 10 jobs |
| Upgrades | Buy 50 upgrades |
| Operations | Make 8.2 Qa Operations |
| Companions | Gain 2 companion levels |
| Outposts | Climb 10 outpost stages |

**A goal finished elsewhere** is one line on Machine: “Goal done · +3.1 Qa Cycles”. A new week that begins while the app is open says what its prizes paid in the same place. The return summary has one line for the goals of the absence and one for prizes that a new week paid.

### Season

For rules with a [season pass](../economy/economy-design.md#season-pass). The [drawing](../../ideas/season-pass.html) shows both lanes. Rule 12 has the free one, so the page has no column for the pass, no looks and no key to buy. Where drawing and text differ, the text counts.

**A row of its own below Daily.** It holds the name, the season with the level, such as “Copper, level 22”, and the days left. Along its lower edge runs a bar with the share of the present level. READY stands on it while a reward waits. Before Processor it is gray with the name of that stage. The page of tiles may scroll for it, and no tile gets smaller.

**Two keys at the top, Daily and Season,** lead from one page to the other, as Tree and Perks do. They come with Daily. Until then the page has its name at the top, and the season shows all its weeks as left, because its calendar begins with Daily. While the other page has something to collect, its key has a mark. The key back leads to the tiles from both.

**The page is one list from top to bottom.**

- **The head stays in place:** the name of the season in its own color, the level, and a bar with “120 / 200 XP”. After the last level the bar counts toward the next reward. An app on rule 12 shows one square for each goal instead, and “1 goal to level 23”.
- **Below the head stands the key “Playing earns XP”.** It opens a list of what gives XP over the levels, so nothing moves. The list holds only what this player can do now. It is closed on every visit, and a second tap, a tap beside it or leaving closes it. Whoever knows it never sees it again.
- **Each level is a row:** its number on a line that is filled up to the present level, and its reward, such as “+2.5 Qid Cycles”. A reward ahead shows what it would pay now. One that waits stands out, has its fixed amount and the word Collect, and a tap collects everything that waits. A taken one has a check mark and no amount, because the save does not keep it.
- **Level 50** shows the medal of the season. Rewards after it stand in rows below it, as far as they wait, and one more for the next.
- **The list opens** at the first reward that waits, or else at the present level, with a part of the row before it in view. It keeps its place when something is collected. At the largest text a row that waits shows only its picture, the amount and Collect, because the kind no longer fits beside them.

**When something happens elsewhere.** The line for a finished goal also names a level that it completed: “Goal done · +3.1 Qa Cycles · Season level 23”. While the app is open, the same place says once what a new week paid and that a season ended. The return summary has one line for the levels of the absence and one for rewards that a new week paid.

**XP shows while playing.** A bar 4 points high runs along the lower edge of the counters on every tab and shows the present level of the season. When something gives XP, “+40 XP” stands over the portrait for 1.2 seconds, and what comes meanwhile is added to it. Both lie in places that exist, so nothing moves. Time away brings no tag: the return summary says it in one line, such as “+480 XP · Season level 23”. VoiceOver announces only a new level, because a tag for every Overclock would talk over everything else.

**Medals** stand on Profile, one for each season whose last level was reached, in the color of its season. Without one there is no empty place for them.

### What the new skills add elsewhere

| Skill | Where | What the player sees |
|---|---|---|
| Full crates | Build | The button says beside the price what the purchase brings in all, such as “×20” at the price of 10. Next counts the free ones |
| Head start | Build | Beside the level of an upgrade stands “+1” |
| Opening party, Care packages | Message line | “Cores doubled · 4.1 Qid Cycles”. Several at once join in one line. The return summary has one line for all gifts |
| Slow burn | Overclock key | Three small flames that light up at 10, 20 and 30 minutes |
| Shopping list | Build | A key **Buy for me** on the picture, opposite Overclock and beside the machine's screen. Afterwards one message says what it bought. Its reserve and switches are those on the page Automation |
| Third lab, Third job | Lab, Jobs | A third slot of the same kind. On a low phone the slots get lower and the offers stay. The jobs of a companion's own move to a lower row below |
| Stamp card | Jobs | Five dots beside the title. The fifth reads “Next job pays double” |
| Hand-picked | Jobs | Nothing new: the pay on an offer is already the doubled one |
| Your pick | Jobs | The face of an offer is a key. It opens a window with every companion, and one touch chooses |
| Shared lunch | Jobs | “Trains Atlas and Void” |
| Duet | Jobs | The row of companions' own jobs shows two for Chorus |
| Both ways | Companions | The result that was not chosen says “Half” beside its value |
| Home team | Outposts | Below the map one line: “At home”, the faces, and “20% each” |
| Third law, Young worlds | Universes | The gift of a point rises. No line lights up for it |
| Three worlds | Universes | The card gets a fourth row of 44 points, once and for good, and the star above it gives that height. Where it stands lower than 250 points, the four laws at its sides have their words beside their points and the other two on one line |

Nothing of this appears before its skill is learned. None of it needs an explanation, because the card of the skill has said it.

**Insights that come from universes and stars** stand in the message and in the return summary beside the others. **The move to these rules** shows the card that every move shows, with the Insights that passed steps now pay and a key to Skills.

### Edits and interruptions

One editor at a time. Tie drafts to their owner and starting values. Plan and Edit profile have explicit Save or Confirm and Cancel. Block interactive dismissal of dirty work until the player chooses to keep editing or discard it. A tab tap, portrait tap, machine switch or Back request follows the same rule. Continue to the requested destination only after resolving the draft.  Changing tabs alone never saves an edit. A write failure retains the draft and the last committed state, shows the failure and offers retry. During a pending local write prevent duplicate submissions, editing or discard of the submitted draft. Defer departure until success. On a known failure remain in the editor. An explicit retry is a new attempt. When an adopted state removes a project from an otherwise editable plan, keep the invalid selection flagged until removed or reloaded.

Ordinary backgrounding retains uncommitted drafts in memory while the process survives. Termination restores only committed changes. On replacement within the same save, refresh plan eligibility and flag removals. If the underlying plan changed, show the current values alongside the draft and require a fresh decision before replacing them. Dismiss invalid edits with an explanation. Never apply an editor to a different save.

### Player profile and private settings

**Profile.** A single portrait button labeled “Player profile and settings” opens Profile above the current destination. Back restores its selection and focus. Profile shows the saved portrait, display name and title, Edit profile, the current machine's earned counts, and its stage if the player shows it, with switches for the visible stage, reduced motion and Wi-Fi-only sync, and routes to the machine log and Saves & account. One page replaces the former player card, settings and preferences, which each held one or two rows. Derive counts from the active save and compatible catalog. Hide locked features and unrevealed totals. Returning to an earlier branch changes statistics without rolling appearance back.

#### Local profile ownership

A new offline guest gets an opaque local owner key. Bind each local save to its owner in protected, device-only app storage. A new guest never inherits the last selected owner's key. Registration, linking that same guest, refreshing credentials, continuing that guest from a signed checkpoint and restoring one of its branches preserve the key unless a verified mapping already exists for the same player. A verified sign-in to a different player selects that player's local record or a new default. Reuse an existing mapping only for the same verified profile within this app environment. A local name, Apple display name, device label or portrait cannot establish identity. Do not display any lookup key. Opening a different player's save replaces the entire visible profile atomically.

Store one versioned appearance record per owner, independently of checkpoints, journal and restorable archives. Keep a separate label and last played time per local machine. Use a protected local SQLite transaction for each appearance change. Preserve the last committed value on failure. Exclude these records from transfer, backups, sync payloads, logs and analytics. The ranking gets the number of the portrait and nothing else of them. Existing installs lazily initialize defaults per local owner. Missing art temporarily falls back to the bundled default without replacing the saved asset ID. An unreadable record gives the player a retry or an explicit local reset without blocking gameplay or rewriting their save. No profile API or cross-device merge is part of this release.

**Concurrent writes.** Only explicit owner initialization creates a record. Issue each owner a unique key that is never reused. Profile edits, preview preferences, resets and conflict choices carry the expected owner key and revision. In one transaction verify the live owner, machine binding and revision, then update the existing record and advance its revision. A mismatch writes nothing. A newer edit by the same owner requires reloading before another deliberate save. An invalidated owner cannot be retried. A delayed write never inserts a missing record. Initialize a legacy profile only when no prior binding or retirement exists. A reset after a read error also needs a verifiable owner and revision. Keep storage metadata separate from the appearance payload so a damaged portrait record can be reset safely.

**Two appearances for one player.** Enforce one local owner mapping per environment and verified server profile. Only a verified match permits consolidation. Defer retiring an owner until all its machine bindings have been verified for the same player. A failed Apple link, matching name or shared device cannot prove a match. In one transaction retain the mapped owner, rebind its verified local machines, invalidate the old owner key and advance the retained revision. Keep each machine's history, recovery material, sign-in state and private label separate. This operation changes appearance ownership only.

Track whether each appearance was explicitly edited, including a deliberate reset or changing only the stage preview. Compare saved names, portrait IDs, title IDs and preview preferences. Preserve the active appearance and the unresolved candidates across new matches. Collapse identical values. Prefer the edited record over untouched defaults. If edited values differ, keep both as private candidates under the retained owner. Use the retained appearance until resolved. From Profile offer a choice labeled by private machine name with each name, portrait, title and stage-preview preference visible. Allow Decide later. Persist the pending choice across relaunch and additional verified matches, pause appearance edits while unresolved and keep solo play available. Confirming one candidate replaces only the appearance and clears the alternatives atomically. Recheck the candidate set and owner revision before committing. A failed write leaves the choice available.

Signing out leaves the private record with the retained local machine, like offline progress. Erasing a machine removes its private label and binding and advances the owner revision. Relabel any retained candidate from that machine generically. Erasing the last machine or accepting account deletion retires the owner, removes the mapping, appearance and pending candidates and invalidates all its drafts and writes in one local transaction. If an edit commits first, removal clears it. If removal wins, the edit fails its ownership check. Explain that loss before erasing. After accepted account deletion show a generic portrait on any retained closed machine and disable profile editing there. A retained closed machine keeps only its private display number alongside its local save key in the profile store until local erasure. This number distinguishes copies without restoring any profile or owner binding. Never reuse the deleted identity. Keep the separate deletion receipt until its protocol completes. Clean up incomplete local removals on launch before displaying a profile. A reinstall or a new device starts with defaults even when a machine is recovered from the cloud.

#### Editor and preview

Start with a neutral guest name, bundled portrait and no title. Offer bundled pixel portraits and cosmetic titles. These choices carry no achievement claim or gameplay benefit. Edit a copy and preview it immediately inside the editor. Trim outer Unicode space separators. Count extended grapheme clusters, including joined emoji. Allow 1–14 in a single line. Explain blank or invisible-only, overlong, multiline, control-character or bidirectional formatting input inline without silently removing text. Render names as plain text. Duplicates are allowed. Save replaces the entire local appearance once and refreshes the portrait everywhere. On failure keep the proposed values editable. Show “Saved on this device” with an explanation that another device has its own profile.

Build the profile from an explicit list of allowed values. Include the chosen name, portrait, optional title and earned counts. Include the current stage only when the owner switches Show stage on. Save this local preference with the owner, default off. It never authorizes future sharing. Do not put the owner's game header, balances, machine list, history, account, credentials, device labels or IDs on the page or in its accessibility description. Nobody else can see a profile, so nothing on it suggests that. The page Your name in the ranking says what others see there. No search, invitation, contact, upload or share action is available.

**Preferences and account.** The switches are on Profile. Saves & account and the test-only measurement are pages of their own. System Reduce Motion always wins. Show an active override alongside the saved device preference without changing it. Changing a preference keeps Profile open. Saves & account shows the current label, stage, last played, precise sync state, manual sync, linking or sign-in as appropriate, other local machines and old saves. Erase and delete have their own page, so no harmless button ever takes the place of a harmful one when the sign-in state changes. Offer linking before a separate Apple sign-in when a guest has progress. Use a stable private machine number assigned once on first discovery. Removing another machine never renumbers it. A machine label is independent of the player's display name. Identify the current one and explain unsent local work before leaving it.

### Save review and recovery

**Attention during play.** Routine save text lives in Saves & account. Two saves need no attention. Prioritize a failed local write, then recovery hold over routine status. Show a failed write independently when another action needs attention. Recovery hold replaces ordinary cloud status and pauses choices the server cannot honor. Keep account problems reachable through “Review account” without placing destructive commands on a play screen. Continue local play and restore the interrupted route on postponement.

**Archives.** Read local history independently of the cloud list. Each source has its own loading, loaded with entries, confirmed empty, unavailable and failed states. Give the reason for unavailable data, such as offline, Wi-Fi only or sign-in required. An error carries Retry. A remote list is complete only after the last page. Until then disable all remote restores, including refreshed rows on earlier pages. A blocked cloud source is unverified even when local history is empty. A failed page leaves the list incomplete. An empty response from one source says nothing about the other. Say there are no recoverable saves only after all applicable sources confirm it. Label any retained list as last checked, disable stale restores and refresh after reconnection. Ignore late results for a switched player or superseded request. Identify local copies and show the server's expiry for remote copies. Recheck expiry and eligibility before restore. An expired or moved target returns to a refreshed list with an explanation. Never select a replacement automatically. Preserve even in-flight decisions after an external resolution until confirmed accounted for or kept as a local copy.

#### Two saves

The same machine played on two devices without a connection can leave two saves that cannot be combined. One person owns both, and a table of numbers asks them for a decision they cannot make better than the game. So the app keeps the save that is further along and never asks. Further along means the later stage, then the newer rules, then more Operations, because newer rules raise Operations and make them incomparable. Equal saves stay with the cloud, which the other devices have already. Choose only among the current choices of the server and bind the choice to its conflict, comparison and expected position. A withdrawn or running comparison has none, so wait. Play goes on meanwhile. Send play that came after the comparison first and fetch the comparison again. Do the same after a stale answer, at most three times in one sync. When only time is missing, because a clock ran ahead by a day or less, choose nothing: the server confirms that save by itself once the time has passed. The save that gives way stays in Old saves for 90 days, or on this device where the server has no copy of it. If the machine on screen changes, say so once on the terminal line and in the log. If it stays, say nothing.

**Session handoff.** Serialize concurrent refreshes of the same session credential. A late refresh cannot expire a replacement session. Retry still-current requests once after successful refresh, preserving operation identity. For departure, attempt the bounded sync from [Lifecycle](#lifecycle) before finalizing the loss summary. Treat outstanding work as unsent. Cancel leaves the guarded operation unapplied. Previously submitted sync may still complete.

**Guarded actions.** Put restore, sign-out, erase on this device and delete account in separate flows. Name the target, explain what survives on the device and in the cloud, and state unsent work and any lost access. Restore, erase and deletion always require a deliberate, named confirmation. Cancel changes nothing. Bind approval to the operation, owner, machine, displayed position and loss summary. If they change, withdraw the confirmation and explain why. Prevent a second submit while pending. On success refresh the affected state and give the result. On failure keep a readable error and a safe route to retry or leave. An unknown outcome stays pending until reconciled.

#### Restoring a cloud archive

1. **Prepare.** Selecting a cloud archive requests a preview. Capture the owner, machine and archive ID. Resolve outstanding uploads and confirm pending play for this machine through normal sync. An accepted but unfinished upload is still pending. If offline, blocked by Wi-Fi preferences, failed, in recovery hold or in conflict, explain the next step. Keep playing locally. Do not queue an automatic restore.
2. **Refresh.** After confirmation, reload the confirmed position and the selected archive by ID from the current list. Recheck eligibility and expiry. Compare the target with the machine that would now be displaced, show the refreshed loss summary and the 90-day recovery period. Only then offer a named confirmation. A missing or expired target ends this attempt.
3. **Commit.** Serialize the final check with local commands. Verify owner, machine, archive, eligibility, displayed position, loss summary and absence of later unconfirmed decisions. If they changed, withdraw approval and repeat preparation before asking again. The final validation and durable creation of the exact request are one serialized submission boundary. Bind the request to that archive and expected position. A stale server position requires fresh confirmation. Never silently retry against a newer position.
4. **Reconcile.** Persist the request before sending. Resolve a pending response or lost reply with the existing request identity. Never treat acceptance as completion. Keep later decisions in a separate local tail without uploading it against the old head while the outcome is unknown. Serialize local decisions with the final swap. Preserve every decision through that boundary as a separate recoverable local history in the same transaction as adoption. A failed transaction leaves the old machine and tail intact. Never replay it automatically on the restored branch. A definitive refusal restores ordinary reconciliation from the prior base. Restore only machine progress. Keep local appearance and separate account rights intact.

Local recovery copies remain available offline through their own confirmed flow. Swap an eligible copy and its original base into the same local machine, preserving displaced unconfirmed play in the same local transaction. Resume normal reconciliation from the restored base on permitted connectivity. During an unresolved conflict, hold, uncertain mutation or pending deletion affecting that machine, allow inspection but defer replacement. Server disaster recovery follows the recovery-hold path.

#### Deletion receipts

Before sending a confirmed deletion, persist the exact request bytes, request key and a new 256-bit status secret in Keychain. Use a separate record per environment, originating verified player and request key, bound to the initiating local owner and save. Permit only one unresolved request per player. Cancel before persistence leaves no resumable request. From durable submission until a definitive outcome, pause ordinary uploads, guest registration and imports for the affected player, including on startup before guest recovery. Keep local play, other accounts and receipt recovery available. A failed lookup leaves that protection in place. Store receipts from uploads already in flight with their original request and player. Defer adoption and retries until definitive refusal, then reconcile held receipts before retrying uploads. Acceptance keeps the machines quarantined. If the request was definitively refused, allow ordinary sync and require explicit abandonment of that request before a fresh one. Retain this record independently of session credentials, appearance mappings and local save removal. A preexisting single receipt belongs to its recorded save only. Preserve it separately if the originating player cannot yet be established.

Process replies and resume pending work by the stored operation identity, including after a restart. Never borrow the active player's credentials. Before a deletion ID is known, recover an uncertain response with the identical request and key under the existing retry rules. If the server establishes that the request was never accepted, only the original player can reauthenticate and confirm a new request in Saves & account. A failed lookup, including an expired lookup returning 401, cannot by itself prove success or trigger a new deletion. Show that status is unavailable to the original player. Never turn a play-screen notice into confirmation.

On acceptance, durably record the deletion ID before clearing credentials. Stop uploads for the affected player, quarantine that player's saved machines and apply the [local removal rules](#local-profile-ownership). Offer a separate confirmed local erase. Repeat incomplete cleanup safely after a crash before ordinary sync or account recovery, following the verified player to its surviving mapping if keys were consolidated. Use only the deletion ID and status secret for status checks. Keep the record until completion or explicit abandonment of a request known never to have been accepted. A duplicate or older reply cannot undo acceptance or recreate a retired owner.

Only refresh the visible account when it still belongs to that operation's player. If another player is active, leave their session, notices, drafts, saves and pending requests untouched. Keep the result with the original account for its next private view. A retained closed machine exposes its own status and local erase only. If no originating context remains, finish reconciliation privately without placing a notice in another account.

### What every screen offers

Large amounts are shortened to three digits and a unit, with a unit for every step of 1,000 up to 10^303. Beyond that they use powers of ten.

Across all destinations the app exposes rate, what each section contributes, cost, exact benefit and the next milestone. Offer exact numbers alongside compact labels, Dynamic Type, VoiceOver descriptions, cues that do not depend on color, reduced motion and a low-power frame budget. A return summary separates active and away income, capped time, completed work and pending status. Seasonal views show server freshness and disable input offline. Store UI offers restore only with connectivity and never marks pending benefits owned.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Persistence | Journal plus materialized local state | Snapshot overwrite | A lost reply or crash cannot erase later input. |
| Time after a reboot | High-water mark of credited time | Save the latest wall clock even when it moves backward, or refuse credit until online | Correcting a backward clock cannot pay the same interval twice. Offline play continues. |
| Sending decisions | Together after 30 seconds, at once when leaving | Each one within 250 ms, or only when leaving | One upload writes about 23 rows whatever it holds, and 2 more for each decision. Sending five together costs about a fifth. A crash loses nothing, and another device is at most 30 seconds behind. |
| No App Store proof | Count from registration, and ask first when that would remove play | Keep the save on the device until Apple answers, or accept the player's word | Nobody is locked out of syncing. Registration is always later than the download, so it cannot be used to gain time. |
| Buying several levels | One control for all parts, with Max as a named number | A separate stepper on every button, or holding the button | One place to change it, and the price is known before the tap. |
| Upgrades that are not open yet | Hidden until their stage | Shown as locked | The first session stays small. The next stage is named in the progress line. |
| Closed designs | The next three, with what they need | All of them, or none | A list of 23 is too much for a visit of a minute. Hiding all removes a reason to save up. |
| Names and effects of upgrades | Name from the catalog, effect described from what it raises | A text in the app for each one | A changed list then needs no new app. |
| First section shown | The first with something affordable | The last one used, or the one with the best purchase | On the first visit to Build the player can spend immediately without the app choosing which item to buy. |
| Navigation | Machine under five toggled tasks with the Hub in the middle | Three tabs with Designs in Build, jobs inside Lab, a tab for each system | The Hub gives every later system a place. Designs moves out of Build, because four sections and a fifth choice do not fit half a screen. See the [study](../../ideas/hub-study.md). |
| Way to the ranking | A key in the last row of the Hub | A sixth tab, a trophy in the header, a page of Profile | The Hub is where the game leads to other pages, and its last row had room. A tab for one list would make every other tab smaller. |
| Automation settings | Every tap saved at once | An editor with Done, as before | A page with several switches and a Done that waits needs drafts, a review after a sync and a rule for closing the app. One decision for each tap costs two rows on the server and needs none of it. |
| Time of a job | Its length as a promise that is never exceeded | An estimate with Overclock | Automatic Overclock and later purchases only make it shorter. A player who comes back at the promised time always finds it done. |
| Skill board | A tree out of the processor with six directions | Three rows of two around a line, a larger tree with zoom keys, four corners with a fifth beside them | The rows fit, but hid what opens what. In the tree every line answers that. With six skills in a branch it fits one screen, so nobody has to zoom. |
| Skills with up to 42 places | Connected board with a list alternative | A separate sheet per branch, a free map to drag | Players can see the forks at once. The list preserves reachability with larger text and new catalog shapes. |
| Profile appearance | Private local preferences per player | Temporary edits, a shared device default, cloud profile API | A player keeps edits offline across launches without exposing one player's identity to another or introducing remote editing conflicts. |
| Conflicting local appearances | Player chooses between different edits after verified ownership | Last edit wins, select by machine progress | Offline clocks and progression do not express which appearance the player prefers. |
| Interrupted orders | Apply only validated edits against the same base | Always flush, drop every draft | Ordinary changes survive backgrounding without overwriting a newer decision. |
| Archive confirmation | Confirm pending play before computing the replacement | Confirm against cached totals | The player sees the actual progress at stake. |
| Account deletion | Per-request receipt independent of navigation | One device-wide pending record | A second account cannot overwrite or consume an earlier receipt. |
| Recovery controls | Actionable notices lead to private, named confirmations | Destructive buttons in ordinary play, one generic Keep action | Players see the exact machine and effect before an irreversible choice. |
| Board of 90 skills | The whole tree when it opens, with drag and zoom for a closer look | Open at the place that was left, rings with names, keys for smaller, larger and all | The first version covered skills with keys and opened at a part of the tree. What could be paid was often out of sight. |
| Kinds of skills | Four shapes and a picture for each | One shape in colors | 118 equal squares could not be told apart, least of all without color. |
| Places of the board | A plan in the app | Places worked out from the catalog, or sent with it | Lines without a crossing on a small page had to be searched for. A catalog that adds a place needs a new picture anyway, and the list shows it until then. |
| Key after learning | Next | The key vanishes, or the card closes | Learning several skills in a row takes one finger in one place. |
| A skill to save for | The selection stays | A goal that is set and cleared | It needs no new word, no mode and no second key. |
| Learning a skill | One tap, except for a choice between two | Always ask | A wrong tap only changes the order, because nearly every skill becomes affordable. |
| Changing skills | Swap the two ends of a choice | Rearrange the whole tree in a mode of its own, take back single skills, no change at all | Only a choice closes something for good. One key on its card explains itself, and the machine is never weaker in between. |
| Light or dark | Always dark | Follow the phone, or only a dark picture | Overclock is light, which only shows in the dark. One look to draw and test. |
| Purchase feedback | Stable rows, header values and visible machine | Floating picture strip, temporary banner | Every size leaves room for the price and a visible result. A bought design cannot move another price under the finger. |
| Parts in the picture | Places on a logarithmic scale for each stage | One place per part, or a share of a highest count | Counts grow from 1 to tens of billions. Every stage starts nearly empty and ends nearly full. |
| A zoom nobody has seen yet | Kept until the picture is seen, also after closing the app | Dropped with the app | A new stage comes once in several days in the long stages. iOS closes apps in the background at any time, so a dropped zoom would often be missed. |
| Two saves | Keep the one further along, the other stays recoverable | Ask with a table of differences, or always keep the cloud save | The question stopped play for a decision nobody wants to make. Always keeping the cloud save would throw away a longer flight without a connection. |
| Meeting a companion | A key that stays until its card was open | A window, or a message | A window would stop play up to nine times. A message is easily missed. |
| Home of an outpost | A map with one card | A list of five cards, or a page for each | A list of five equal rows hides that places lie farther and farther away, and five pages would have to be visited one by one. |
| Missed stages of an outpost | One zoom through all of them | A number, or nothing | The growth is the reward. A number would only report it. |
| Sending a leader | One tap | A question before it, as with a pair | The choice can be changed after the next stage, and the race should begin at once. |
| Next job | The same offers with another word on their key | A queue of its own on the page | Nothing new to understand, and the page keeps its height. |
| Message shown | The last reached one of a fixed list | The newest by time | Follows from the save alone, so every device agrees without storing or syncing anything. |
| Drawing the picture | SwiftUI Canvas over a finished image | Metal from the start | Far less code, and most of the picture stands still. The description of a picture is separate from its drawing, so Metal can replace the drawing if the measurement fails. |
| Rendering | Read-only interpolation | Frame-driven income | Thermal load and frame drops cannot change production. |

## Where the code lives

The Swift package in `ios` holds the game: rules through the engine, saving, sync and screens. `ios/App` is the thin app around it, and the Xcode project there is the only one for this architecture. What a picture shows, the messages and the moment of a zoom are plain values without any drawing, so the Linux tests can check them. Everything outside the package comes in through `Ports.swift`, so tests replace each part. `scripts/live-server.mjs` runs the real Worker on a computer, and `LiveServerTests.swift` plays the real app against it over a bad network.

The SwiftUI destination views share one Game and use its existing engine quotes, transaction, recovery and sync methods. Navigation and the private appearance store stay inside the iOS package. The latter has no transport dependency. Distinguish “local only”, “unavailable” and “empty” at the archive read boundary before projecting the list. A destructive account offer is a route to the guarded action, never a preconfirmed call.

## Open Questions & Future Decisions

Whether the whole tree and the card fit on the smallest supported phone is checked in phase 5. Whether SwiftUI Canvas is fast and cool enough is decided by the measurement on a real iPhone. The app identifies the boot by `kern.bootsessionuuid`, which works on a simulator and still has to be confirmed on an iPhone. Where it cannot be read, the credited-time mark applies after every termination.

## Relies on

- [Access · Lost deletion receipt](../access/access-design.md#identity-lifecycle) (ACC-DEL-005 to ACC-DEL-008, ACC-DEL-011) — Retries the original request and checks status for its originating player. Pinned by `ios/Tests/SiliconGameTests/AccountTests.swift › deletionIsSavedBeforeItIsSentAndRepeatedExactly` for identical retries. Pinned by `ios/Tests/SiliconGameTests/NavigationAccountTests.swift › twoAccountsHaveIndependentAcceptedReceipts` for isolation. Pinned by `ios/Tests/SiliconGameTests/NavigationAccountTests.swift › anUploadReceiptDuringDeletionIsHeldUntilRefusal` for late replies.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-AUTO-001, ECO-AUTO-005, ECO-AUTO-018) — Settles absence with the settings saved last. Pinned by `ios/Tests/SiliconGameTests/HubTests.swift › anAbsenceUsesTheLastSavedSettings`. Pinned by `ios/Tests/SiliconGameTests/HubTests.swift › aSaveThatChangesBelowThePageShowsItsSettings` for settings that changed elsewhere. Pinned by `ios/UITests/ResearchUITests.swift › testATapThatCannotBeSavedShowsTheSavedValueAgain` for failed writes.
- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-007, CAT-PUB-032, CAT-PUB-034, CAT-PUB-043) — Uses stable item IDs and branch order for navigation, including the list alternative. Pinned by `ios/UITests/ResearchUITests.swift › testBoardInspectionNeverSpendsAndPrerequisiteLinksOnlySelect` for board selection.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-SLOT-001 to ECO-SLOT-007, ECO-REB-002 to ECO-REB-004, ECO-REB-008 to ECO-REB-011) — Renders the running levels and honors remaining capacity and rebuild availability. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › bothRunningProjectsAreShown` for parallel levels. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › losingALabKeepsBothJobsAndBlocksNewStartsThroughTheFirstFinish` for lost capacity. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › aSwapExchangesOnePairAndKeepsTheRest` for a rebuild used up.
- [Machine · Divergence and archives](../machine/machine-design.md#divergence-and-archives) (MCH-CONF-005 to MCH-CONF-010, MCH-ARCH-001 to MCH-ARCH-006) — Uses current comparison roles, eligibility, expiry and expected position. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › restoringAnOlderSaveNeedsConfirmationAndSendsPendingPlayFirst` for the confirmed restore path. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › theLaterStageThenNewerRulesThenMoreOperationsWins` for rechecks and withdrawal. Pinned by `ios/Tests/SiliconGameTests/NavigationRecoveryTests.swift › decisionsAfterSubmissionStayOnTheirOwnRecoverableHistory` for later decisions. Pinned by `ios/UITests/SettingsUITests.swift › testPartialArchiveLoadDoesNotMeanEmptyOrReady` for pagination.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-APPLE-006 to ACC-APPLE-008, ACC-DEL-003, ACC-DEL-005, ACC-DEL-007) — Uses verified account ownership, explicit link results and deletion receipts. Pinned by `ios/Tests/SiliconGameTests/AccountTests.swift › whenTheAppleIdHasAProfileTheGuestIsKeptApart` for existing accounts. Pinned by `ios/Tests/SiliconGameTests/LocalOwnerTests.swift › sameAppleNameAfterFailedLinkCannotMergeLocalPlayers` for private owner isolation.
- [Machine · Replay protocol](../machine/machine-design.md#replay-protocol) (MCH-UP-003, MCH-RUN-009, MCH-RUN-010) — Adopts only confirmed prefixes and stable request identities. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aLostReplyIsResolvedWithTheSameRequest`.
- [Machine · Long histories and skew](../machine/machine-design.md#long-histories-and-skew) (MCH-TIME-004, MCH-TIME-005, MCH-TIME-008, MCH-TIME-014) — Reports time adjustments and leaves early time to the server. Pinned by `ios/Tests/SiliconGameTests/TimeTests.swift › removedTimeIsReported`.
- [Machine · Divergence and archives](../machine/machine-design.md#divergence-and-archives) (MCH-CONF-003, MCH-CONF-004, MCH-ARCH-002) — Submits a choice against the displayed comparison. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › theFurtherSaveIsKeptByItself`.
- [Machine · Continuing from a signed save](../machine/machine-design.md#continuing-from-a-signed-save) (MCH-SEED-001, MCH-SEED-004, MCH-SEED-005) — Restores syncing for a returning guest. Pinned by `ios/Tests/SiliconGameTests/AccountTests.swift › aGuestWhoseCredentialIsGoneContinuesOnANewProfile`. Pinned by `ios/Tests/SiliconGameTests/LocalOwnerTests.swift › identitySurvivesLinkOrGuestRecovery` for local identity continuity.
- [Machine · Checkpoint proof](../machine/machine-design.md#checkpoint-proof) (MCH-PROOF-001, MCH-PROOF-004) — Retains and returns the signed checkpoint. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › theSignedCheckpointIsKeptByteForByte`.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-SESS-003 to ACC-SESS-006, ACC-DEL-005, ACC-HTTP-016) — Reads the server time, manages account isolation and rotation, and ends the session after sign-out. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aRefusedRequestRefreshesTheSessionOnce`. Pinned by `ios/Tests/SiliconGameTests/NavigationRecoveryTests.swift › rejectedRefreshLeavesTheOtherSessionAlone` for a refused refresh.
- [Access · App download evidence](../access/access-design.md#app-download-evidence) (ACC-APP-001) — Supplies evidence for the first upload. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › theFirstUploadCarriesEvidenceAndTheStartTime`.
- [Content · Distribution](../content/content-design.md#distribution) (CAT-DIST-001, CAT-DIST-005 to CAT-DIST-008) — Boots from bundled rules, installs compatible data and learns how long to collect decisions. Pinned by `ios/Tests/SiliconGameTests/ScreenTests.swift › aDamagedDownloadIsThrownAway`. Pinned by `ios/UITests/ResearchUITests.swift › testOlderRulesStayPlayableUntilSyncSuppliesSkills` for the older-save explanation.
- [Economy · Engine contract](../economy/economy-design.md#engine-contract) (ECO-CON-002, ECO-CON-013) — Calls a native simulation adapter. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › numbersOnScreenComeFromTheEngine`.
- [Economy · Machines rules](../economy/economy-design.md#machines-rules) (ECO-PART-004, ECO-PART-012, ECO-PART-013, ECO-UP-001, ECO-UP-006, ECO-STAGE-011, ECO-PLAN-001) — Shows stages, parts and upgrades in three sections, several levels at once and the research plan. Pinned by `ios/Tests/SiliconGameTests/MachinesTests.swift › oneTapBuysAsManyLevelsAsChosen`.
- [Economy · Designs rules](../economy/economy-design.md#designs-rules) (ECO-GAIN-005, ECO-GAIN-008, ECO-COST-003, ECO-DES-001, ECO-DES-003, ECO-MOVE-001) — Shows designs, milestones and every kind of effect. Pinned by `ios/Tests/SiliconGameTests/DesignsTests.swift › nextBuysWhatIsMissingUntilThePartDoubles`. Pinned by `ios/Tests/SiliconGameTests/DesignsTests.swift › theWholeBatchUsesTheActiveMultiplierAndExactCost` for the full boosted quote.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-CON-025 to ECO-CON-027, ECO-STEP-001 to ECO-STEP-004, ECO-STEP-007, ECO-STEP-008, ECO-AUTO-019, ECO-GOAL-001, ECO-GOAL-006) — Shows steps, the skill tree, two labs and automatic orders. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › theProgressLineNamesWhateverComesFirst`. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › theNextPayingStepPassesOverOneThatPaysNothing` for eligibility of the next reward.
- [Economy · Networks rules](../economy/economy-design.md#networks-rules) (ECO-CON-028 to ECO-CON-030, ECO-LINK-001, ECO-PATH-001 to ECO-PATH-006, ECO-TASK-001 to ECO-TASK-013, ECO-NEXT-001, ECO-NEXT-005, ECO-CHAL-001, ECO-BREAK-001 to ECO-BREAK-004) — Shows links, jobs, the Challenge, Breakthroughs and automatic jobs. Pinned by `ios/Tests/SiliconGameTests/HubTests.swift › theThreeOffersComeFromTheEngine`.
- [Economy · Awakening rules](../economy/economy-design.md#awakening-rules) (ECO-MATE-001, ECO-MATE-010, ECO-LESSON-002 to ECO-LESSON-008, ECO-QUEUE-001 to ECO-QUEUE-004, ECO-PAIR-001 to ECO-PAIR-008) — Shows companions with their levels, the training of every job, the next job and the results of pairs. Pinned by `ios/Tests/SiliconGameTests/CompanionsTests.swift › everyOfferShowsWhomItTrains`.
- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-018, CAT-PUB-029) — Takes the names of upgrades, designs and projects from the catalog. Pinned by `ios/Tests/SiliconGameTests/DesignsTests.swift › anUnknownEntryIsShownByItsNameAndEffect`.
- [Ranking](../ranking/ranking-design.md#what-a-look-returns) (RANK-LOOK-001 to RANK-LOOK-004, RANK-NAME-002 to RANK-NAME-005) — Shows the rows and states it returns, takes another name and hides. Pinned by `ios/Tests/SiliconGameTests/RankingTests.swift › thePageShowsWhatTheServerSays`.
- [Seasons · Competitive actions](../seasons/seasons-design.md#competitive-actions) (SEA-PLAY-001, SEA-PLAY-006) — Gates online actions. Unpinned.
- [Operations · Disaster recovery](../operations/operations-design.md#disaster-recovery) (OPS-DR-005, OPS-DR-006, OPS-DR-007) — Presents the owner's recovery choice. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › anOfferedSaveIsExplainedAndRestoredOnlyWhenChosen`. Pinned by `ios/UITests/SettingsUITests.swift › testRecoveryHoldKeepsLocalCopiesInspectable` for archive restrictions during a hold.
- [Commerce · Grant lifecycle](../commerce/commerce-design.md#grant-lifecycle) (COM-GRANT-006, COM-GRANT-007) — Finishes StoreKit after durable acknowledgment. Unpinned.

## References

[High-level design](../../high-level-design.md) · [Six places to play](../../high-level-design.md#six-places-to-play) · [Player profile and private settings](../../high-level-design.md#player-profile-and-private-settings) · [Solo play](../../high-level-design.md#solo-play-works-without-permission-from-a-server).
