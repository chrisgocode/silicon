# Requirements checked by measurement or observation

These active requirements cannot be proved by an automated test on a computer. Some need a device, assistive technology, visual inspection, a staging deployment or a change that has not happened yet. Rows marked **Shown** are settled. The others say what is still to measure. `npm run trace` checks that every other active requirement has a test.

| Requirement | How it will be shown | When |
|---|---|---|
| CLI-LAY-005 | On a wide iPad, edit a Lab plan, use the Machine column and narrow the window until the drawing disappears. Verify Lab keeps its editor, changes and focus. Expand again and check there is one drawing. | First native navigation build |
| CLI-LAY-011 | Traverse every tab, Profile and Saves & account with VoiceOver, then Switch Control. Record the order and verify each actionable element groups the name, state, amount and consequence. Repeat at accessibility text size. | First native navigation build |
| CLI-LAY-012 | With both assistive technologies, cycle past each end of a discard, fork and deletion dialog. No underlying control may receive focus or activation. | First native navigation build |
| CLI-LAY-013 | Dismiss a dialog after rotation and verify focus returns to its trigger. Repeat after sync removes the trigger. The heading must receive focus ahead of the adjacent row. | First native navigation build |
| CLI-TREE-008 | Inspect the board with a learned parent, selected child, reachable but unaffordable child and locked path. Check the tick, outline, dotted path and muted path in normal and increased contrast. | First native navigation build |
| CLI-TREE-049 | On the big tree with Reduce Motion, press the key that zooms and learn a skill. The board must stand at its new size at once, and learning may change only colors. Repeat without it: the board glides and the place pops. | First build with the big tree |
| CLI-UI-116 | Record a purchase, a started project and a learned skill at 60 frames. Pixels must leave the tile that was tapped, the rate must light up and nothing else may move. Repeat with Reduce Motion: only the frame lights up. Feel the knock on an iPhone, because a simulator has none. | OTA build 30000019 |
| CLI-PIC-055 | Compare the sprite sources and native captures of resources, parts, equipment, tab icons and machinery at 2× and 3×. Check provenance, sharp edges and grid alignment before and after enlarging Dynamic Type. | First native navigation build |
| CLI-PIC-056 | Inspect Server with every bay occupied and with one bay occupied. In both cases identify the workstation bays, fans and diagnostic terminal in the same room. | First native navigation build |
| CLI-PIC-057 | Freeze the sky and fans with Reduce Motion. Change production, heating and Lab occupancy one at a time. Each state must still be distinguishable and agree with the engine. | First native navigation build |
| CLI-PIC-042 | The measuring page in the settings: ten minutes of the busiest picture on your iPhone. A test covers the picture itself and how late frames are counted | First TestFlight build with the picture |
| CLI-PIC-043 | The same page: 20 taps while the busiest picture is drawn | First TestFlight build with the picture |
| CLI-UI-008 | 1,000 taps on the oldest supported iPhone, timed from touch to feedback | First build on that iPhone |
| ECO-PERF-001 | 1,000 warmed purchases and quotes on the same iPhone | First build on that iPhone |
| ECO-PERF-002 | **Shown.** At most 23 ms of CPU for a call that replays 128 decisions, storage included ([report](staging-load-test.md)) | 22 December 2026 |
| ECO-PERF-004 | **Shown.** 1.8 MiB and 8 ms on staging | 30 December 2026 |
| ECO-PERF-005 | At most 15 MB reported with eight uploads in flight. Still to confirm that this includes the engine's own memory ([report](staging-load-test.md)) | Before release |
| ECO-PERF-006 | The recorded comparison results, checked before an engine is used in production | First staging deployment |
| ECO-PERF-009 | **Shown.** 19 ms of CPU at the 95th percentile for the engine alone, and 40 ms for the whole call with storage ([report](staging-load-test.md#late-machines-30-december-2026)) | 30 December 2026 |
| OPS-ENV-003 | A migration rehearsal in staging in which the old and new versions read the same data | First storage change |
| OPS-DR-016 | A timed recovery of one test player in staging | Before release, then as scheduled |
| OPS-PERF-001 | 171 ms for 95% of purchases, close to Cloudflare. Still to measure with two phones racing one player and an 80 ms round trip ([report](staging-load-test.md)) | Before release |
| OPS-PERF-002 | 1.24 s for 95% of uploads, close to Cloudflare. Still to measure at an 80 ms round trip ([report](staging-load-test.md)) | Before release |
| OPS-PERF-003 | **Shown.** [Report](staging-load-test.md) | 22 December 2026 |

The [Phase 5 review](navigation-phase-5-review.md) records the simulator run against the existing single-screen app. Repeat the audit on the native redesign. For each observation above, record the build, device, accessibility settings and outcome. Keep screenshots or a focus traversal record with the run.

`LiveServerTests.swift` plays the real app against the real Worker on a computer. It proves that both sides agree. It proves nothing about speed, Apple's own servers or Cloudflare's network.
