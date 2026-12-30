# Networks · Phase 6 review

**Status: built, tested and live on staging since 30 December 2026. The app is TestFlight build 30000025 and SILICON OTA 30000025. Approved by the user on 30 December 2026.** The code is in [pull request 5](https://github.com/chrisgocode/silicon/pull/5).

## What was checked

| Check | Result |
|---|---|
| Engine | 1,143 of 1,143 passed, with random games against the separate slow calculator |
| Pace, with the real engine and all four daily routines | 135 of 135 passed |
| Server | 1,256 of 1,256 passed |
| App, logic | 465 of 465 passed |
| Screens on a simulator, with Apple's accessibility audit | 81 of 81 passed (Xcode Cloud build 30000024) |
| The same screens on the smallest supported iPhone | All pass except one false alarm (below) |
| Real app against the real server code | Two phones moved a machines.4 save to networks.1 and played random games through 12 stages. The four older sets of rules passed too |
| Speed on Cloudflare | 19 ms of processor time for 128 decisions late in the game. The limit is 30 ms |
| Looked at by eye | Every page of the Hub, the skill tree, Build, Designs, Lab and the five new places, on two phone sizes and at the largest text |
| Requirements | 1,452 active: 1,432 have a test, 20 need other evidence. 19 are still open, all of them from before this era ([Evidence](evidence.md)) |

## The pace for a regular player

| Reached | In the game today | With Networks |
|---|---:|---:|
| Supercomputer | 6.7 days | **4.7 days** |
| Its last step | 10.8 days | **6.5 days** |
| Data Center | | 6.8 days |
| Edge Network | | 8.4 days |
| Compute Grid | | 10.3 days |
| Quantum Computer | | 12.5 days |
| Neural Network | | 14.6 days |
| The last step of the era | | **16.3 days** |

- Server takes three days, as you approved. Supercomputer became shorter than the three days we aimed for: about two.
- **The 10% rule holds for everything.** Cluster was too weak at 9.6% and is now 11.4%. The weakest upgrade of the new era is Deep layers at 12.9%.
- Taking the other side of any choice in the skill tree changes the era by at most 7%.

## The numbers that changed

You allowed this in phase 5. What each thing does, the 10% rule and the limits on waiting are as approved. Server and Supercomputer open earlier than planned, so everything after them was fitted again. A row lists the stage and then its steps, or what an upgrade needs and then its price.

| What | Approved | Now |
|---|---|---|
| Data Center | 9.7 × 10^49, 5.1 × 10^52, 9.8 × 10^53, 1.3 × 10^55, 7.6 × 10^55 | 7.5 × 10^49, 5.8 × 10^52, 6 × 10^53, 8.7 × 10^54, 10^56 |
| Edge Network | 7.1 × 10^56, 9 × 10^59, 7.4 × 10^60, 1.3 × 10^62, 1.2 × 10^63 | 5.6 × 10^56, 7.4 × 10^59, 1.1 × 10^61, 10^62, 1.3 × 10^63 |
| Compute Grid | 10^64, 3.6 × 10^67, 4.5 × 10^68, 3.4 × 10^69, 2.8 × 10^70 | 6.3 × 10^63, 2.2 × 10^67, 4.5 × 10^68, 3.5 × 10^69, 5.7 × 10^70 |
| Quantum Computer | 2.1 × 10^71, 2.3 × 10^75, 1.5 × 10^78, 3 × 10^80, 7.6 × 10^81 | 3.6 × 10^71, 1.1 × 10^76, 1.4 × 10^78, 6.1 × 10^80, 1.3 × 10^82 |
| Neural Network | 2.9 × 10^83, 2.5 × 10^88, 4 × 10^90, 10^95, 4.8 × 10^96 | 5.3 × 10^83, 5.4 × 10^88, 3.2 × 10^90, 4.3 × 10^95, 2.2 × 10^97 |
| Backbone | 8.1 × 10^11 links · 8.3 × 10^34 | 9.9 × 10^11 links · 1.8 × 10^35 |
| Blade servers | 1.9 × 10^12 cores, 2.3 × 10^12 memory · 9.2 × 10^37 | 1.6 × 10^12 cores, 1.8 × 10^12 memory · 5.9 × 10^37 |
| Cold aisles | 6.4 × 10^12 supplies · 2.1 × 10^39 | 5.1 × 10^12 supplies · 10^39 |
| Cloud region | 3.1 × 10^13 cores, 1.8 × 10^13 memory, 1.8 × 10^13 supplies, 1.5 × 10^13 links · 5.4 × 10^40 | 2.8 × 10^13 cores, 2.1 × 10^13 memory, 2.1 × 10^13 supplies, 2.1 × 10^13 links · 5.6 × 10^40 |
| Edge nodes | 4.2 × 10^13 links · 10^42 | 4.7 × 10^13 links · 7.1 × 10^41 |
| Battery banks | 1.2 × 10^14 supplies · 7.2 × 10^42 | 1.4 × 10^14 supplies · 9.6 × 10^42 |
| Content delivery | 3.2 × 10^14 links, 9.7 × 10^14 memory · 4.2 × 10^44 | 3.5 × 10^14 links, 7.6 × 10^14 memory · 1.6 × 10^44 |
| Equipment leasing | 9.8 × 10^14 cores, 10^15 supplies · 6.7 × 10^45 | 10^15 cores, 1.3 × 10^15 supplies · 6.4 × 10^44 |
| Accelerator cards | 3.1 × 10^15 cores · 1.9 × 10^47 | 3.2 × 10^15 cores · 8.2 × 10^46 |
| Shared grid | 1.6 × 10^16 links · 3.8 × 10^48 | 1.5 × 10^16 links · 5.2 × 10^48 |
| Volunteer computing | 5.2 × 10^16 cores, 3.9 × 10^16 links · 5 × 10^49 | 5.1 × 10^16 cores, 3.6 × 10^16 links · 5.2 × 10^49 |
| Distributed storage | 1.1 × 10^17 memory · 6 × 10^50 | 1.4 × 10^17 memory · 1.2 × 10^51 |
| Qubit array | 3.9 × 10^17 cores · 3.7 × 10^52 | 4.3 × 10^17 cores · 4.6 × 10^52 |
| Entangled links | 2.1 × 10^18 links · 9.8 × 10^55 | 3.3 × 10^18 links · 10^56 |
| Cryostat | 2.4 × 10^19 supplies · 1.8 × 10^58 | 2.4 × 10^19 supplies · 2.3 × 10^57 |
| Surface code | 8.4 × 10^19 cores, 9.2 × 10^19 memory · 6.6 × 10^59 | 1.2 × 10^20 cores, 1.3 × 10^20 memory · 1.2 × 10^60 |
| Deep layers | 5.3 × 10^20 cores · 2.5 × 10^62 | 6.5 × 10^20 cores · 6.8 × 10^62 |
| Synapses | 10^21 links · 3.2 × 10^62 | 1.5 × 10^21 links · 2.9 × 10^63 |
| Self-wiring | 8 × 10^20 cores, 8.7 × 10^20 memory, 8.5 × 10^20 supplies, 1.1 × 10^21 links · 8.2 × 10^63 | 9.1 × 10^20 cores, 1.3 × 10^21 memory, 8.8 × 10^20 supplies, 2.5 × 10^21 links · 3.5 × 10^64 |
| Reward signals | 4.3 × 10^22 memory · 2.5 × 10^68 | 5.5 × 10^22 memory · 7.3 × 10^68 |
| Fiber optics | Data Center · 1.9 × 10^35 | Data Center · 1.7 × 10^35 |
| Virtualization | Data Center · 1.9 × 10^35 | Data Center · 1.7 × 10^35 |
| Smart routing | Edge Network · 2.6 × 10^40 | Edge Network · 1.5 × 10^40 |
| Edge cache | Edge Network · 2.6 × 10^40 | Edge Network · 1.5 × 10^40 |
| Smart grid | Compute Grid · 2 × 10^47 | Compute Grid · 4.2 × 10^45 |
| Faster decoding | Quantum Computer · 5.3 × 10^50 | Quantum Computer · 10^51 |
| Learning rate | Neural Network · 2.4 × 10^60 | Neural Network · 2.3 × 10^59 |
| The First Thought | 1.5 × 10^79 | 2 × 10^79 |
| Server | 4.3 × 10^29, 6.8 × 10^40, 5.6 × 10^42, 5.8 × 10^43, 3.5 × 10^44 | 4.3 × 10^29, 4.4 × 10^39, 10^42, 1.5 × 10^43, 10^44 |
| Supercomputer | 1.2 × 10^45, 2.5 × 10^47, 9.3 × 10^47, 2.7 × 10^48, 1.2 × 10^49 | 3.4 × 10^44, 1.4 × 10^47, 5.5 × 10^47, 3.8 × 10^48, 10^49 |
| Power planes | 27,500 | 30,000 |

## Requirements that changed

| Where | Change | Reason |
|---|---|---|
| `CLI-TREE-031` | A skill leaves out a value that reads the same before and after, and says its effect in words only if no value is left | Some cards showed "3 → 3" |
| `CLI-EDIT-014` to `018`, `020` to `023`, `025`, `026`, `CLI-UI-098`, `099`, `109`, `110` | Removed | They described the old editor for automatic orders. Its page in the Hub saves every tap at once, so there is no draft to protect |
| `CLI-EDIT-001`, `009`, `013`, `019`, `CLI-SYNC-025` | No longer mention that editor | Same reason |

## Tests that changed after approval

| Test | Change | Reason |
|---|---|---|
| Lists, prices and goals | The numbers above | They are the approved tuning |
| Pinned examples for the app | They now also count the work steps of the engine | The slow calculator that wrote them does not count steps |
| Goals of Server and Supercomputer | May be lower than in the old list, never higher | They open sooner. A new test shows that a machine already past such a goal gets the stage at once |
| The four new pace tests for older saves | Allow that the move itself brings the next stage | Same reason |
| Breakthrough question, goal key, automation page | The shorter wording of the finished screens | The tests had the wording of the drawings |
| Skills and orders in the app | The tests of the removed editor are gone. New ones cover the page in the Hub | See the requirements above |
| Navigation | Five tabs instead of three, and Designs as a tab of its own | Approved in phase 1 |
| Busiest picture | Compares every stage by its drawing work | It assumed that Supercomputer stays the busiest |
| An app that is too old for the new list | Runs twice, with and without a decision that was under way | The first version covered only one of the two |
| Pace tests | May take five minutes instead of one | They play far longer games now |

## What looking at it changed

- The keys "Start" and "Busy" broke into two lines on the larger iPhone. They stay on one line now, and a test guards it.
- VoiceOver names both skills at each "or" of the tree.
- The rules engine was too slow for late machines, at 64 ms for a whole upload. It is 2.4 times faster now and gives exactly the same results.

## Known and accepted

On the smallest iPhone, Apple's audit reports too little contrast for the tab names Build and Lab. They are light text on almost black, with the same colors that pass on the larger phones.

## Staging

- The new list is active as policy revision 6. The app and the server hold the same bytes. Saves from all five older lists can move to it.
- Shown on staging with a throwaway player, deleted afterwards: a machines.4 save with Overclock running moved to networks.1 with everything in it. An old app was then told that it needs an update, and a save that has not moved stays playable in the old app.
- The server is 1.8 MB and starts in 8 ms. The limits are 12 MB and 500 ms.
- Your saves move when the new app opens them. A copy from before the change is in `/root/silicon-backups/2026-12-30-before-networks`. Nothing was played between the copy and the switch.
- It created nothing that costs money. The temporary server for the speed measurement is deleted.

## Not shown yet

- **Your own saves moving to the new list.** They are encrypted, so I cannot try it ahead of you. Saves built like them passed.
- **Speed and heat on a real iPhone** and the other open rows in [Evidence](evidence.md).
- The cloud check now takes 14 minutes, because the era added screens and tests. The goal is under 5.
