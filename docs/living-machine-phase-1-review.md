# The living machine · Phase 1 review

**Status: approved on 26 December 2026, with look A and the other three recommendations.** The whole app will always be dark. This phase changes the [high-level design](high-level-design.md#the-living-picture) only. No requirement and no code has changed.

The [moving drawing](ideas/living-machine-pictures.html) shows the idea. It is a sketch for this decision and will not be part of the app.

## What the update adds

**Every stage gets its own picture, and your whole earlier machine is one tile in it.** Reaching a stage zooms out.

| Stage | What you see |
|---|---|
| Transistor | One gate across a strip of silicon |
| Logic Gate | Four transistors |
| Register | Eight gates, each with a cell that keeps a value |
| Adder | Two registers, and a carry that runs down a diagonal between power rails |
| Processor | Nine adders on a die with contacts around its edge. The first blue cooling channels |
| Computer | The processor on a board, with memory and power supply |
| Workstation | Two computers around one power column |
| Server | A rack of eight workstations |
| Supercomputer | Twelve racks in a ring around one centre |

**The picture shows your own machine.** Parts fill its places, every purchase is seen arriving, coolers are blue channels, running research is a block at work, each design leaves a mark, and Overclock lights up everything.

**The machine speaks, rarely.** One line below the picture. First drafts:

| Stage | Message |
|---|---|
| Transistor | System started. Awaiting instructions. |
| Logic Gate | Two inputs. One answer. |
| Register | A value was stored. It is still here. |
| Adder | 1 + 1 = 10. Checked twice. |
| Processor | Six billion operations. No errors. |
| Computer | All systems are within expected limits. |
| Workstation | Idle time was found. It was used. |
| Server | Requests received: 0. Work continues. |
| Supercomputer | A pattern was found in the results. Its source is unknown. |

A few first times get a message too, such as the first night alone. The machine does not say "I" before it becomes an artificial intelligence.

**Only the app changes.** Rules, prices, saves and the server stay as they are.

## Decisions

### 1. The look

| Option | For | Against |
|---|---|---|
| A · The whole app is always dark | Closest to your vision. One look to draw and test | Harder to read in sunlight, and it ignores the phone's setting |
| B · Everything follows the phone, as today | Fits every phone | In light colors nothing can glow, so Overclock only gets darker. Every picture has to be drawn and tested twice |
| **C · The picture is always dark, the rest follows the phone** | Overclock glows for everyone, and text stays easy to read. One set of pictures. On a dark phone it looks like A | On a light phone the picture is a dark block in a light page |

**Recommended: C.**

### 2. When to zoom out

**Recommended:** at every stage. The first plan did it only at a new era, which would be once a week or less. Now it happens nine times up to Supercomputer.

### 3. How large the picture is

**Recommended:** the full width of the screen and about 340 points high instead of 240. A tap on it shows only the machine, to watch it. The upgrades start a little further down the page.

### 4. The messages

**Recommended:** one line below the picture that stays until the next message. It opens no card and needs no tap. A list in the settings keeps all messages so far.

## What is not certain

- **Battery and warmth.** Moving pictures cost power. The goal is in the design, but only a real iPhone can show it. I would measure on yours before this goes to TestFlight for good.
- **How parts fill the places.** You own tens of billions of parts by the end of Supercomputer, so one place stands for many. Phase 2 sets the exact scale.
- **Sound** is not part of this update.

## Next

After approval, phase 2 describes each picture, the zoom, the marks for designs, and how it works with VoiceOver, large text, Reduce Motion and Low Power Mode.
