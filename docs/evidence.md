# Requirements shown by measurement

These active requirements cannot be proved by an automated test on a computer. Each needs a real iPhone, a staging deployment or a change that has not happened yet. Rows marked **Shown** are settled. The others say what is still to measure. `npm run trace` checks that every other active requirement has a test.

| Requirement | How it will be shown | When |
|---|---|---|
| CLI-PIC-042 | The measuring page in the settings: ten minutes of the busiest picture on your iPhone. A test covers the picture itself and how late frames are counted | First TestFlight build with the picture |
| CLI-PIC-043 | The same page: 20 taps while the busiest picture is drawn | First TestFlight build with the picture |
| CLI-UI-008 | 1,000 taps on the oldest supported iPhone, timed from touch to feedback | First build on that iPhone |
| ECO-PERF-001 | 1,000 warmed purchases and quotes on the same iPhone | First build on that iPhone |
| ECO-PERF-002 | **Shown.** At most 23 ms of CPU for a call that replays 128 decisions, storage included ([report](staging-load-test.md)) | 22 December 2026 |
| ECO-PERF-004 | **Shown.** 566 KiB and 8 ms on staging ([report](staging-load-test.md)) | 22 December 2026 |
| ECO-PERF-005 | At most 15 MB reported with eight uploads in flight. Still to confirm that this includes the engine's own memory ([report](staging-load-test.md)) | Before release |
| ECO-PERF-006 | The recorded comparison results, checked before an engine is used in production | First staging deployment |
| OPS-ENV-003 | A migration rehearsal in staging in which the old and new versions read the same data | First storage change |
| OPS-DR-016 | A timed recovery of one test player in staging | Before release, then as scheduled |
| OPS-PERF-001 | 171 ms for 95% of purchases, close to Cloudflare. Still to measure with two phones racing one player and an 80 ms round trip ([report](staging-load-test.md)) | Before release |
| OPS-PERF-002 | 1.24 s for 95% of uploads, close to Cloudflare. Still to measure at an 80 ms round trip ([report](staging-load-test.md)) | Before release |
| OPS-PERF-003 | **Shown.** [Report](staging-load-test.md) | 22 December 2026 |

There are 19 tests in `ios/UITests`. Five new ones for the living machine and three changed ones have not run yet. The others pass on a simulator. Those from before the living machine cover CLI-UI-005, CLI-UI-006, CLI-UI-024, CLI-UI-029, CLI-UI-052, CLI-UI-053 and CLI-UI-059, including Apple's accessibility audit of the full machine, and CLI-UI-086, CLI-UI-092, CLI-UI-094, CLI-UI-095, CLI-UI-098 and CLI-UI-107 for the skill tree.

`LiveServerTests.swift` plays the real app against the real Worker on a computer. It proves that both sides agree. It proves nothing about speed, Apple's own servers or Cloudflare's network.
