# SILICON · Phase 5 review

**Status: approved on 22 December 2026, including the design changes below.** Phase 5 writes the tests before the game. The engine, server and app are still empty shells. Phase 6 builds them until these tests pass.

**511 requirements: 451 active and 60 deferred.** 440 active requirements have at least one test. The other 11 need a real iPhone, a staging deployment or a future storage change. They are listed with their method in [Evidence](evidence.md).

## What was built

| Part | Tests | Runs on | Result today |
|---|---|---|---|
| Engine: production, prices, research, away time | 120 | This computer, in TypeScript | All fail: not built |
| Server: accounts, syncing, conflicts, recovery, staff actions | 235 | Cloudflare's local runtime, with fake Apple sign-in | All fail: 233 not built, 2 missing environment settings |
| App: offline play, saving, time, syncing, accounts, main screen | 97 | Mac, with a fake cloud and a clock the tests control | All fail: not built |
| App test tools | 3 | Mac | Pass, as they should |
| Accessibility on a simulator | 3 | iPhone simulator | Compile only. They need the app itself |

A test that passes before anything is built proves nothing, so I checked that none of the 452 game tests passes.

## How far you can trust the tests

- **Engine tests: well proven.** I wrote a slow calculator that follows the rules one second at a time. It passes 117 tests. The other 3 test speed and hosting, which it cannot show. I then put 22 deliberate mistakes in it. The first run caught 18 of 21. Two misses were real gaps and now have tests. The third changes nothing a player could see.
- **Server tests: partly proven.** They ran against made-up replies. Nine could not reach their last line, because they read storage that does not exist yet. This showed that requests fit the API contract, but not that every expected value is right.
- **App tests: least proven.** They compile, and I checked each by reading. None can run past opening the app until the app exists. Expect a few corrections in Phase 6. I will list any change to an expected result instead of making it silently.

Nothing has run on Cloudflare or on a real iPhone. Speed has not been measured.

## Changes to the approved design

### From your Phase 4 decisions

- Play from two devices combines automatically: `MCH-MERGE-008`, `CLI-SYNC-010`.
- Extra time from a fast clock is removed and reported when it changed nothing: `MCH-TIME-004`, `MCH-TIME-005`, `CLI-TIME-017`.
- Saves move to new rules automatically and never backward: `CAT-MIG-010`, `CAT-MIG-011`, `CAT-MIG-012`, `CAT-DIST-001`.

### Gaps found while writing tests

| Gap | Repair |
|---|---|
| A core bought on the phone and memory bought on the iPad would still have been a conflict, because each changes the production rate | Purchases are compared by the level they grant: `MCH-MERGE-002` |
| The server could not check that Apple's download record belongs to the device | The first upload includes Apple's device ID. The server uses it once and does not store it: `CLI-SYNC-013` |
| Automatic research had no agreed name, so the app and server could have disagreed | It is named by research and level: `ECO-RES-012` |
| Work that failed ten times waited for you forever | You are alerted, and it is tried again after 24 hours: `OPS-DEL-011` |
| The operations design left out some fields that the staff log must record | Role, action, request ID and result were added |

## Choices that Phase 6 will follow

- The engine takes and returns plain bytes, so it can be replaced without touching the app or server. The same 18 pinned examples check every version of it.
- The app reaches the engine, network, clock, Keychain and App Store through small replaceable parts.
- Your staff role and second factor come from Cloudflare Access sign-in. I still need to confirm the exact field names when you set up that account.
- Alerts are single log lines with a fixed name, such as `clockRollback` or `workOverdue`.
- Each design names the test that would fail if another part changed a decision it relies on. The entries left without one concern seasons, the store and D1 read replicas, which do not exist locally.

## Run them yourself

In the project folder on a computer with Node 24, run `npm ci`, then:

- `npm test` for the engine and server
- `ORACLE=1 npm run test:engine` for the engine tests against the calculator
- `npm run trace` to check that every requirement is covered

On the Mac, run `swift test --package-path ios` for the app tests.

## What happens after approval

Phase 6 starts with the engine. I would build it in Rust and in Swift, measure both, and keep the one that meets the limits you approved. The server comes next, then the app. Setting up Cloudflare and Apple accounts will need you.
