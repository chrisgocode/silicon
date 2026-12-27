# The living machine · Phase 2 review

**Status: approved on 27 December 2026, with all three recommendations.** This phase writes the [detailed design of the app](intent/client/client-design.md#the-living-machine). No requirement, test or code has changed. Rules, prices, saves and the server stay as they are.

The [three screens](ideas/living-machine-screens.html) show the idea with a Processor. They are a sketch and will not be part of the app.

## What fills up in each picture

| Stage | Compute | Memory | Power |
|---|---|---|---|
| Transistor | 3 contacts | 3 contacts | |
| Logic Gate | 4 transistors | 4 contacts | |
| Register | 8 gates | 8 cells | |
| Adder | 2 registers, 8 carry blocks | 6 cells | 4 rail taps |
| Processor | 9 adders | 8 cache cells | 12 contact groups |
| Computer | 1 processor, 3 cards | 6 memory sticks | 5 cells |
| Workstation | 2 computers, 4 cards | 20 cells | 8 sections |
| Server | 8 workstations | 24 cells | 12 sections |
| Supercomputer | 12 servers | 24 cells | 12 sections |

You own 3 cores at the start and about 38 billion at the end. So one place stands for more and more parts. I simulated a light, a regular and a keen player with the real engine:

| Question | Result |
|---|---|
| Does every stage start nearly empty? | Yes, with 1 to 3 places of each part. Only the power of Adder is bought in one go and full at once |
| Does it end nearly full? | Yes, with one exception: a light player is through Adder so fast that its Compute and Memory hardly fill |
| How often does a new place fill? | 3 to 7 times in Computer, 19 to 37 times in Server and Supercomputer |

Because Computer fills slowly, **the outline of the next place closes bit by bit**, so growth shows in between too. And every purchase is seen arriving, whether or not it fills a place.

## What I found

- **Your purchases would arrive out of sight.** With a picture of 340 points the upgrades start below the first screen. Decision 1 solves this.
- **The save does not record a first night away.** The first cooler gets that message instead.
- **Server and Supercomputer last five to seven days each**, too long for one message. Two steps in each get their own.
- **The blue of today's links is too dark on a dark page**, with a contrast of 2.9 to 1. They get the bright blue of the lines, with 7.8 to 1. All other text colors reach at least 7 to 1, which also helps in sunlight.

## Decisions

### 1. A strip keeps the machine in view while you buy

**Recommended:** when you scroll down, a strip of 120 points stays at the top with the small machine, your production and your Cycles. You see each purchase arrive and what it does to your numbers. It goes away at the top of the page, and is left out at very large text sizes and on low screens. Without it, most purchases would arrive unseen.

### 2. The messages

**Recommended:** these 15. Six are new since phase 1, and Processor no longer names a number that a later update could change.

| Reached with | Message |
|---|---|
| Transistor | System started. Awaiting instructions. |
| Logic Gate | Two inputs. One answer. |
| **First design** | First improvement installed. More are possible. |
| Register | A value was stored. It is still here. |
| Adder | 1 + 1 = 10. Checked twice. |
| Processor | Billions of operations. No errors. |
| **First cooler** | Cooling is running. The nights are longer now. |
| Computer | All systems are within expected limits. |
| Workstation | Idle time was found. It was used. |
| Server | Requests received: 0. Work continues. |
| **Server III** | Requests received: 1. Sender: this machine. |
| **Server V** | The answers now arrive before the requests. |
| Supercomputer | A pattern was found in the results. Its source is unknown. |
| **Supercomputer III** | The pattern was found again. It was not in the input. |
| **Supercomputer V** | One question remains in the queue: what is outside? |

The last one leads to the Networks era.

### 3. How battery and warmth are measured

**Recommended:** a page in the settings, only in test builds. You start it, leave the phone for ten minutes and send me a screenshot of the result. It sends nothing by itself, and needs neither your Mac nor a cable. If the picture is too slow or too warm, I replace the way it is drawn before release.

## Also decided in the design

- A stage reached while you were away or scrolled down keeps its zoom until you see the picture. Several stages make one zoom.
- A stage that came from your other device changes the picture without a zoom.
- Reduce Motion: nothing moves, purchases light up in place. Low Power Mode or a hot phone: half the frames.
- Nothing brightens and dims more than twice a second, for people with photosensitive epilepsy.
- VoiceOver reads the whole picture as one sentence and does not announce every purchase.
- Old saves on earlier rules get the same pictures.

## Next

After approval, phase 3 writes the testable requirements.
