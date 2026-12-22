# Requirements shown by measurement

These active requirements cannot be proved by an automated test on a computer. Each needs a real iPhone, a staging deployment or a change that has not happened yet. None has been measured. `npm run trace` checks that every other active requirement has a test.

| Requirement | How it will be shown | When |
|---|---|---|
| CLI-UI-008 | 1,000 taps on the oldest supported iPhone, timed from touch to feedback | First build of the main screen |
| ECO-PERF-001 | 1,000 warmed purchases and quotes on the same iPhone | Engine comparison, before choosing Rust or Swift |
| ECO-PERF-002 | CPU time of 128 decisions in the staging Worker | Engine comparison |
| ECO-PERF-004 | Bundle size and startup time that Cloudflare reports for the staging Worker | Engine comparison |
| ECO-PERF-005 | Memory during eight overlapping requests in staging | Engine comparison |
| ECO-PERF-006 | The recorded comparison results, checked before an engine is used in production | Engine comparison |
| OPS-ENV-003 | A migration rehearsal in staging in which the old and new versions read the same data | First storage change |
| OPS-DR-016 | A timed recovery of one test player in staging | Before release, then as scheduled |
| OPS-PERF-001 | Staging load test from the operations design, one purchase | Before release |
| OPS-PERF-002 | Staging load test, 500 decisions in four requests | Before release |
| OPS-PERF-003 | The staging load test report | Before release |

The three tests in `ios/UITests` cover CLI-UI-005 and CLI-UI-006 on a simulator. They can run only when the app target exists. Until then the app package checks the spoken text and motion rules without a screen.
