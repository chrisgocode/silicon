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

A phone with no unconfirmed decisions or active time adopts newer cloud progress. If another device has confirmed this save before, a tap in the first moment after opening waits up to one second for the answer whether there is a newer save. Otherwise a quick tap on old progress would make two versions of the save, which automatic orders seldom allow to combine. Without a connection nothing waits. After a choice or a move to new rules on another device, a phone with only active time also adopts that save and counts the time as away, because there is nothing to choose between. Loading a cloud save after signing in is not play, however long it takes. When a confirmation removed more than 120 seconds, say how much. For a pending branch compare from its original base. Show **Saved on this device** while decisions are unconfirmed, **Synced** when everything is confirmed, even offline, and **Review two saves** while a conflict is unresolved. Recovery status replaces all three. Keep a persistent but nonmodal review entry. Show device name, last shared sync, time adjustments, Operations, Cycles, purchases, jobs, affected decisions and archive expiry. Offer only eligible choices, explain the cloud recommendation and permit postponement. If the player continued locally after comparison, preserve the full updated branch and refresh the comparison before discarding or replacing anything. A superseded local tail remains recoverable. Require explicit confirmation for restore and deletion. Submit the comparisonId that is on screen. If the choice was made on another device, adopt it and keep any play that was not uploaded as a recoverable save. After staleComparison, load the replacement, mark what changed and ask again. Never resend the choice automatically against a new comparison.

Before requesting account deletion, generate the 256-bit status secret and save it in Keychain with the exact request bytes and key. Remove them only after the status reads complete or the player abandons a request the server never accepted. On recoveryHold, send the saved confirmed checkpoint, then upload pending history to be held with it. Show **Cloud recovery in progress**. Local play and new history continue. If an older save is the best available, show its date, contents and possible gap with **Restore this save** and **Not now**. On a new device with no local save, this is the first screen after sign-in, with an option to start playing separately.

### The machine on screen

The main screen keeps one order from top to bottom: return summary and notices, rate, the picture of the machine with its message, the card for a stage or for new rules, progress, balances, upgrades, skills, Overclock, research. A part, project or control appears once its stage opens it, so a new player sees no more than today's screen.

- **Progress.** Show the next stage, its threshold and the share of it already reached, as text and as a bar. After the last stage, say that every stage is reached, without a bar. Under rule 4 the bar leads to the next step or stage, whichever comes first, and names what it pays: "Next: Server III at 3Dd Operations, 4 Insights". The name of the machine carries the step, such as Server II. When the next step belongs to the present stage, a second line names the next stage.
- **Sections.** Upgrades come in three sections, one open at a time: Compute with cores, clock speed and vector units, Memory with memory banks, bandwidth and cache, and Power with power supplies, voltage regulators, coolers and capacitors. The catalog decides which upgrades a section holds: whatever raises cores or Operations belongs to Compute, memory or Cycles to Memory, and power, time away or Overclock to Power. Each section says what share of production its parts make, as whole percent rounded down, and a section where something is affordable carries a mark with text. The game opens on the first section where something is affordable, or on Compute if there is none, and does not switch by itself afterwards. Before Register there is nothing to divide, so both parts stand side by side as in a new game. Power appears with Adder.
- **Designs.** A fourth section stands below the three, across the whole width, and works like them. It lists the open designs first, then the next three closed ones of the stages already reached, each with its effect, what it needs and how much of that is owned. Below them it names the next stage that brings more, or says that every design is built, and one line opens the list of designs already built. In place of a share of production the section says how many designs are open. Closed designs beyond the next three are not shown or counted. The section carries the mark for something affordable, and **New** until the player leaves the section or the app after seeing a newly opened design on this device. Before Register, open designs and the next closed one stand below the two parts.
- **Milestones.** The row of a part says how many are missing until it doubles, such as "Doubles at 500, 188 to go", with a small bar. After the last milestone it says nothing.
- **Rows.** Every part and upgrade uses the same row: name, level, what it does now, what the purchase changes, and the price. Parts, their upgrades, cache and vector units show the change in Operations or Cycles per second. Show that change itself and not only the new total, because a small gain can disappear in an abbreviated total. A cooler shows the time away it adds and the total, and capacitors do the same for Overclock. Everything else shows its own effect in the same form, from the values of the quote: income while away, strength of Overclock, price of parts or time for research, each before and after. When a purchase strengthens another part, the change in production includes it, and the row names that part, but only if this purchase completes a step of the design. A growing design shows its effect now and its highest effect, if it has one. At the last level, or above it after a later catalog lowered the limit, a row says so and has no price.
- **Amount.** One control sets how many levels a tap buys: 1, 10, 100, Next or Max. **Next** buys what is missing until the part doubles. If the balance does not pay for all of that, the row shows the number and the price and buys nothing. Next means one level for everything without milestones, and the same as Max after the last one. A design is always bought once. Max asks the engine how many the balance pays for, and names that number on the button before the tap. If nothing is affordable, Max shows the price of one level. If a row has fewer levels left than the amount, offer the rest. The choice stays for the session and starts at 1. It appears with Adder.
- **Rate.** Once something raises income while away, a second line shows it: "While away 40M a second, for up to 5 hours". It leaves out Overclock, which ends soon after the app is closed.
- **Overclock.** Its button shows the time left. Once the cooldown is over it can be started again while it runs, and the button says so.
- **Picture.** The machine as the player has built it, described in [The living machine](#the-living-machine).
- **Research.** One row for each open project with its level, price, time and effect. The running one shows the time left, and the others say that research is busy.
- **Research plan.** Before Computer the research section offers automatic research for one project with a highest price. From Computer on, a sheet lists the projects in order, lets the player add, remove and reorder them, and sets the highest price for one level. Reordering also works without dragging. Save the plan as one decision. The research section always shows the plan in one line: what starts next, or why nothing will. When a stage opens a project that is not in the plan, say so there and offer to add it.
- **Reaching a stage.** Show a card with the stage, the new production multiplier, that prices and saved Cycles grew together, and what it opens. For designs it says only that there are new ones. If several stages were reached while away or by a rules update, show one card with all of them. A stage reached while a card is open joins that card. When the machine comes from another device, its stages were announced there, so show none. The card never covers the controls and stays until closed. Closing it goes back to the top of the machine. Announce it to VoiceOver. The picture zooms out with it. The card stands directly below the picture and its message, so it does not push the picture away while it zooms.

When the save on a device moves to rules with a different version, by its own request or because another device moved it, replace the list of changed prices with one card: the stages reached, production before and after, and that nothing was taken away. From rule 2 on, name only stages that the move itself reached, because the factors of the earlier ones are already in production. On the move to rule 3 add one sentence about doubling parts and designs. If the next stage now needs more Operations than before, name it with its new threshold. If automatic research was on, say that it has to be set again. When two saves in a review use different rules, say which one is on the older rules, and that its production and Cycles will be raised when it moves. Without that sentence the older save looks much weaker than it is.

A save that has never synced can still be on foundation.1, where the scarcest part sets production. Its screen names that part and says when a purchase adds nothing, until the save moves to the new rules.

Moving to rule 4 adds to that card how many times larger the numbers of the machine became and, for a save from rule 3, that its progress towards the next stage stayed the same, how many Insights it received, and that there is a skill tree. It shows production before and after, as for every move. Without the sentence about larger numbers, a machine that suddenly makes 10,000 times as much would look like a mistake.

The return summary also lists what the machine did by itself: each kind of thing it ordered with the number of levels, and how often it started Overclock. It takes at most five lines: designs by name, a line for each part, and one for all upgrade levels. Sorted by number alone, millions of parts would hide a new design.

The return summary explains the limit on time away as heat: when the machine stopped, and that coolers make it run longer while there are more to buy. Before Processor it says only that time away has a limit.

### The living machine

**The whole app is always dark**, including system sheets, the keyboard and the launch screen, whatever the phone is set to. One background, a near-black blue close to the app icon (#0D0E22), lies behind everything. Text has a contrast of at least 7 to 1 on it, and text on filled buttons at least 4.5 to 1. The filled blue is too dark for a link or a symbol on this background, so those use the bright blue of the lines, and words that delete something use the bright red.

**One picture for each stage.** The first place of Compute is always the whole earlier machine, drawn with the picture of its own stage. Every picture has the same shape, 390 wide to 340 high, so each fits into the next.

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

**How parts fill the places.** Each place stands for the same factor more parts, because counts grow from a few to tens of billions. With `n` places, the filled ones are `1 + floor((n - 1) × log(parts / first) / log(parts when full / first))`, at least 1 once the player owns the part and at most `n`. The app holds `first` and `full` for each stage:

| Stage | Compute, first to full | Memory | Power |
|---|---|---|---|
| Transistor | 1 to 3 | 1 to 3 | |
| Logic Gate | 3 to 6 | 3 to 6 | |
| Register | 6 to 27 | 6 to 30 | |
| Adder | 27 to 80 | 30 to 50 | 1 to 27 |
| Processor | 30 to 13,000 | 30 to 3,400 | 27 to 680 |
| Computer | 13,000 to 80,000 | 3,400 to 90,000 | 680 to 60,000 |
| Workstation | 90,000 to 2 million | 100,000 to 2.2 million | 80,000 to 1.6 million |
| Server | 2.5 to 4,600 million | 2.8 to 5,200 million | 2.5 to 5,400 million |
| Supercomputer | 4.7 to 38 billion | 5.4 to 44 billion | 5.5 to 45 billion |

The numbers come from three kinds of players simulated with the real engine. A place that is still empty has a dashed outline. The outline of the next one closes bit by bit, so growth shows between two places too. It stays open below the first number of the table, which only happens to a save from earlier rules that has not caught up yet. The table is only for drawing: if later rules change the pace, a picture is fuller or emptier, and nothing else changes. Because parts are never lost, a picture only grows within its stage. Choosing another save shows that save as it is.

**What moves:**

- **Lines.** Each picture has one main line for each part and one for the output. The width of a line is the share of production that the part makes, and the output is as wide as all of them together. A line is at least 3 points wide, so a weak part can still be seen. Under rule 1 the unused width stays hatched, as before.
- **Pulses** run along the lines. They stand closer together the nearer the next stage is, measured on a logarithmic scale between the two thresholds. Transistor counts from 1 Operation. The thresholds are those of the progress line, and a machine that has a stage but fewer Operations than its threshold starts at the widest spacing. In the last stage its last step takes the place of the threshold, and when nothing is left to reach they stand closest. The save records no rate at the start of a stage, and this needs none.
- **Work.** Filled places brighten and dim slowly, each at its own pace.
- **Coolers** are blue channels from Processor on. They are outlined until the first cooler, and get wider up to the highest level.
- **Research** is one violet block, outlined while nothing runs and at work while a project does. A second lab adds a second block. It appears with the first project.
- **Designs** leave one small mark each in a row below the machine, in the color and hatching of the section whose part or effect they raise, or of the output if they raise something for the whole machine, such as all production or prices. The row belongs to the picture's frame and stays in place during a zoom.
- **Overclock** makes every line, place and block glow for as long as it lasts. It swells within half a second and fades at the end. A picture that comes into sight shows the state of that moment and replays nothing.

Nothing larger than one place brightens more than twice a second, so that no one with photosensitive epilepsy is at risk. A fast second purchase of an upgrade therefore renews the light that is still on.

**A purchase arrives** as soon as the decision is saved on the device. A bright frame, at least 2 points thick at every size, closes in on its place within a second: the newest filled place for a part, every place of a section for an upgrade, the new mark for a design, its block for a research project, the channels for a cooler and the whole machine for learning or rearranging skills. A tap that buys a million parts makes one arrival. Fast taps overlap, and only the newest six are drawn. A refused tap shows nothing here, and an arrival that nobody can see is not kept.

**Zooming out.** Reaching a stage moves from the old picture into the new one within two seconds. If several stages were reached, one zoom passes through the pictures between them. The buttons work during it. When a stage was reached out of sight, such as while away or while the picture is scrolled off, the zoom waits until half of the large picture is seen and then plays once. The strip described below zooms at once. A stage reached during a zoom starts the next one afterwards. For this the app remembers on the device, for each save, the stage whose picture was last shown. So a zoom also waits when the app is closed in between. A save without this memory, such as after the update that brings the pictures, starts with its present stage and no zoom. Turning the phone lets a zoom go on at the new size. A stage that came from another device, by a move to other rules or by choosing another save changes the picture without a zoom, and ends one that runs. An app that does not know a later stage draws the last one it knows.

**Size.** The picture takes the full width of the page, and its height follows from its shape, at most 480 points. On a phone in landscape it is at most as high as the space below the top row.

**The strip.** The upgrades start below the first screen, so without help a purchase would arrive out of sight. When the page is scrolled so far that no more than 120 points of the picture's height are left below the top row, a strip of that height covers the rest and shows the machine small, beside production and the Cycles to spend. Purchases, Overclock and zooms show there too, and a tap on it goes back to the top. The strip lies over the page and moves nothing in it. It does not appear while a long return summary pushes the picture down, because it would cover that summary. It is left out at accessibility text sizes and in windows lower than 600 points, where it would take the space for reading. It is also left out while VoiceOver or Switch Control runs, because it could cover the control in focus, and everything in it is already on the page.

**Only the machine.** A tap on the picture shows it alone on the screen with its message. Another tap, a swipe down or a Close button ends it. The game goes on, a stage zooms there too, and its card waits on the page, and the phone locks as usual.

**Messages.** One line below the picture, in a typeface with fixed widths that nothing else uses, shows the last message of this list that the machine has reached. It changes after the zoom, stays until the next one and asks for nothing.

| Reached with | Message |
|---|---|
| Transistor | System started. Awaiting instructions. |
| Logic Gate | Two inputs. One answer. |
| The first design built | First improvement installed. More are possible. |
| Register | A value was stored. It is still here. |
| Adder | 1 + 1 = 10. Checked twice. |
| Processor | Billions of operations. No errors. |
| The first cooler | Cooling is running. The nights are longer now. |
| Computer | All systems are within expected limits. |
| Workstation | Idle time was found. It was used. |
| Server | Requests received: 0. Work continues. |
| Server III | Requests received: 1. Sender: this machine. |
| Server V | The answers now arrive before the requests. |
| Supercomputer | A pattern was found in the results. Its source is unknown. |
| Supercomputer III | The pattern was found again. It was not in the input. |
| Supercomputer V | One question remains in the queue: what is outside? |

Each condition follows from the save: a stage or step reached, a design or a cooler owned. The save does not record a first night away, so the first cooler tells of it. A message of an earlier place in the list that is reached late appears only in the list. **Messages** in the settings shows all reached ones, the newest first, without counting or hinting at the rest. Rules without steps have none of the four messages that need them.

**Without seeing or moving.** VoiceOver reads the picture as one element: the stage, the number of each part, the shares, coolers, running research, built designs and Overclock. It offers "Show only the machine". Arrivals and messages are not announced, because the button and the stage card already speak, and the message can be read in its place. With Reduce Motion nothing moves: a stage changes at once with a short fade, and the place of a purchase brightens and fades. Overclock still glows, steadily. With Increase Contrast, outlines and lines use their full color. With Smart Invert the picture keeps its colors. Parts differ by hatching as well as by color.

**Power.** At rest the machine is one finished image, drawn again only when something in it changes. Only pulses, work and arrivals are drawn for each frame, at up to 60 frames a second. Low Power Mode or a hot phone lowers this to 30 and stops the slow brightening. A critically hot phone gets a still picture. Out of sight, below a sheet or in the background nothing is drawn, and the picture and the strip never draw at the same time.

**Measuring.** Builds from TestFlight or Xcode have a page in the settings that asks for 20 taps while the busiest picture is drawn, a full Supercomputer with every design, two projects and Overclock, and then draws it for ten minutes with the screen kept on. The result shows late frames, the heat at the start and at its highest, battery used, how long a tap took to answer, the model of the iPhone and whether Low Power Mode was on. Leaving the page or the app ends it without a result. If the app cannot tell where it was installed from, it does not offer the page. It changes no save and sends nothing. The picture is ready for release when it meets the goals of the high-level design there.

### The skill tree

**One row** across the whole width, below Designs, opens the tree. It says how many Insights can be spent and carries the mark for something affordable, and **New** until the tree was opened after a step paid. It appears with the first Insights. Before that only the progress line names them, as what the next step pays.

**The tree is a sheet.** At the top stand the Insights to spend and the next step that pays. Below, one branch is open at a time, chosen from a list of all branches with the number of skills learned in each. The open branch shows its places from top to bottom, joined by a line that is filled as far as the player has come. The two skills of the last place stand together under the heading "Choose one".

Each skill shows its name, what it does, its cost and one state in words: learned, can be learned, how many Insights are missing, needs the skill above, not chosen, or what the machine needs first, such as a finished project. A skill that can be learned also shows what it changes for this machine now, from the engine's quote: production, income while away, Overclock, prices or time for research. Automation has no number to compare, so it says when the machine will act. Learning takes one tap, because a rebuild can undo it. A choice between two asks once, naming both.

**Rebuild.** While one is available, the sheet offers "Rearrange skills". The player marks the wanted skills on the same tree. The sheet shows the Insights left and the production, income while away and Overclock before and after, and one button confirms everything. Leaving without confirming changes nothing. The button stays off while nothing changed. Afterwards it says that the next stage brings the next chance, or that none is left in this era.

**Automation settings** stand in the Automation branch directly below Automatic orders once it is learned: three switches for parts, upgrades and designs, and a reserve of 0, 10, 25, 50 or 75%. A line says what happens: "Once an hour while you are away, the machine buys designs, then cheap upgrades, then parts, and keeps 25% of your Cycles." With all three off it says that nothing will be ordered. Save a changed setting as one decision when the player leaves the sheet or the app, not for every tap.

**Reaching a step** shows one line with the other messages, such as "Server III reached, 4 Insights". It opens no card. If a stage was reached at the same time, its card names the Insights. Steps reached while away stand in the return summary.

**Research with two labs** shows both running projects, each with its time left. The other rows say that research is busy only while both labs work.

The tree must work at the largest text size and with VoiceOver, where the places read from top to bottom with their state. No meaning depends on the line or on color alone.

### What every screen offers

Large amounts are shortened to three digits and a unit, with a unit for every step of 1,000 up to 10^66. Beyond that they use powers of ten.

The main panel exposes rate, what each section contributes, cost, exact benefit and the next milestone. Offer exact numbers alongside compact labels, Dynamic Type, VoiceOver descriptions, cues that do not depend on color, reduced motion and a low-power frame budget. A return summary separates active and away income, capped time, completed work and pending status. Ranked views show server freshness and disable input offline. Store UI offers restore only with connectivity and never marks pending benefits owned.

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
| First section shown | The first with something affordable | The last one used, or the one with the best purchase | A return usually starts with buying. Naming the best purchase would make the choice for the player. |
| Place of the tree | A sheet behind one row | A fifth section on the main screen, or a free map to drag | Skills change a few times a week, not in every visit. A map is hard to use at large text sizes and with VoiceOver. |
| Learning a skill | One tap, except for a choice between two | Always ask | A wrong tap costs little, because each stage allows a rebuild. |
| Light or dark | Always dark | Follow the phone, or only a dark picture | Overclock is light, which only shows in the dark. One look to draw and test. |
| Buying below the picture | A small strip with the machine, production and Cycles | Let the player scroll, or a picture that shrinks while scrolling | A purchase must be seen. A shrinking picture moves the buttons under the finger. |
| Parts in the picture | Places on a logarithmic scale for each stage | One place per part, or a share of a highest count | Counts grow from 1 to tens of billions. Every stage starts nearly empty and ends nearly full. |
| A zoom nobody has seen yet | Kept until the picture is seen, also after closing the app | Dropped with the app | A new stage comes once in several days in the long stages. iOS closes apps in the background at any time, so a dropped zoom would often be missed. |
| Message shown | The last reached one of a fixed list | The newest by time | Follows from the save alone, so every device agrees without storing or syncing anything. |
| Drawing the picture | SwiftUI Canvas over a finished image | Metal from the start | Far less code, and most of the picture stands still. The description of a picture is separate from its drawing, so Metal can replace the drawing if the measurement fails. |
| Rendering | Read-only interpolation | Frame-driven income | Thermal load and frame drops cannot change production. |

## Where the code lives

The Swift package in `ios` holds the game: rules through the engine, saving, sync and screens. `ios/App` is the thin app around it, and the Xcode project there is the only one for this architecture. What a picture shows, the messages and the moment of a zoom are plain values without any drawing, so the Linux tests can check them. Everything outside the package comes in through `Ports.swift`, so tests replace each part. `scripts/live-server.mjs` runs the real Worker on a computer, and `LiveServerTests.swift` plays the real app against it over a bad network.

## Open Questions & Future Decisions

Whether SwiftUI Canvas is fast and cool enough is decided by the measurement on a real iPhone. The app identifies the boot by `kern.bootsessionuuid`, which works on a simulator and still has to be confirmed on an iPhone. Where it cannot be read, the credited-time mark applies after every termination.

## Relies on

- [Machine · Replay protocol](../machine/machine-design.md#replay-protocol) (MCH-UP-003, MCH-RUN-009, MCH-RUN-010) — Adopts only confirmed prefixes and stable request identities. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aLostReplyIsResolvedWithTheSameRequest`.
- [Machine · Long histories and skew](../machine/machine-design.md#long-histories-and-skew) (MCH-TIME-004, MCH-TIME-005, MCH-TIME-008, MCH-TIME-014) — Surfaces time adjustments and review choices. Pinned by `ios/Tests/SiliconGameTests/TimeTests.swift › removedTimeIsReported`.
- [Machine · Divergence and archives](../machine/machine-design.md#divergence-and-archives) (MCH-CONF-003, MCH-CONF-004, MCH-ARCH-002) — Submits a choice against the displayed comparison. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › aChoiceNamesTheComparisonOnScreen`.
- [Machine · Continuing from a signed save](../machine/machine-design.md#continuing-from-a-signed-save) (MCH-SEED-001, MCH-SEED-004, MCH-SEED-005) — Restores syncing for a returning guest. Pinned by `ios/Tests/SiliconGameTests/AccountTests.swift › aGuestWhoseCredentialIsGoneContinuesOnANewProfile`.
- [Machine · Checkpoint proof](../machine/machine-design.md#checkpoint-proof) (MCH-PROOF-001, MCH-PROOF-004) — Retains and returns the signed checkpoint. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › theSignedCheckpointIsKeptByteForByte`.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-SESS-003, ACC-SESS-004, ACC-SESS-006, ACC-DEL-005, ACC-HTTP-016) — Reads the server time, manages account isolation and rotation, and ends the session after sign-out. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › aRefusedRequestRefreshesTheSessionOnce`.
- [Access · App download evidence](../access/access-design.md#app-download-evidence) (ACC-APP-001) — Supplies evidence for the first upload. Pinned by `ios/Tests/SiliconGameTests/SyncTests.swift › theFirstUploadCarriesEvidenceAndTheStartTime`.
- [Content · Distribution](../content/content-design.md#distribution) (CAT-DIST-005, CAT-DIST-007, CAT-DIST-008) — Boots from bundled rules, installs compatible data and learns how long to collect decisions. Pinned by `ios/Tests/SiliconGameTests/ScreenTests.swift › aDamagedDownloadIsThrownAway`.
- [Economy · Engine contract](../economy/economy-design.md#engine-contract) (ECO-CON-002, ECO-CON-013) — Calls a native simulation adapter. Pinned by `ios/Tests/SiliconGameTests/PlayTests.swift › numbersOnScreenComeFromTheEngine`.
- [Economy · Machines rules](../economy/economy-design.md#machines-rules) (ECO-PART-004, ECO-PART-012, ECO-PART-013, ECO-UP-001, ECO-UP-006, ECO-STAGE-011, ECO-PLAN-001) — Shows stages, parts and upgrades in three sections, several levels at once and the research plan. Pinned by `ios/Tests/SiliconGameTests/MachinesTests.swift › oneTapBuysAsManyLevelsAsChosen`.
- [Economy · Designs rules](../economy/economy-design.md#designs-rules) (ECO-GAIN-005, ECO-GAIN-008, ECO-COST-003, ECO-DES-001, ECO-DES-003, ECO-MOVE-001) — Shows designs, milestones and every kind of effect. Pinned by `ios/Tests/SiliconGameTests/DesignsTests.swift › nextBuysWhatIsMissingUntilThePartDoubles`.
- [Economy · Skills rules](../economy/economy-design.md#skills-rules) (ECO-CON-025 to ECO-CON-027, ECO-STEP-007, ECO-AUTO-019, ECO-GOAL-006) — Shows steps, the skill tree, two labs and automatic orders. Pinned by `ios/Tests/SiliconGameTests/SkillsTests.swift › theProgressLineNamesWhateverComesFirst`.
- [Content · Catalog lifecycle](../content/content-design.md#catalog-lifecycle) (CAT-PUB-018, CAT-PUB-029) — Takes the names of upgrades, designs and projects from the catalog. Pinned by `ios/Tests/SiliconGameTests/DesignsTests.swift › anUnknownEntryIsShownByItsNameAndEffect`.
- [Seasons · Competitive actions](../seasons/seasons-design.md#competitive-actions) (SEA-PLAY-001, SEA-PLAY-006) — Gates online actions. Unpinned.
- [Operations · Disaster recovery](../operations/operations-design.md#disaster-recovery) (OPS-DR-005, OPS-DR-006, OPS-DR-007) — Presents the owner's recovery choice. Pinned by `ios/Tests/SiliconGameTests/ReviewTests.swift › anOfferedSaveIsExplainedAndRestoredOnlyWhenChosen`.
- [Commerce · Grant lifecycle](../commerce/commerce-design.md#grant-lifecycle) (COM-GRANT-006, COM-GRANT-007) — Finishes StoreKit after durable acknowledgment. Unpinned.

## References

[High-level design](../../high-level-design.md) · A normal game session and Solo play works without permission from a server.
