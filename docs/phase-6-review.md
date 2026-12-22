# SILICON · Phase 6 review

**Status: approved on 22 December 2026.** The engine, server and app are built. The game is playable offline on an iPhone simulator, and it syncs with the real server code running on this computer. Nothing is online yet.

**513 requirements: 442 built and tested, 11 waiting for a real iPhone or Cloudflare, 60 deferred.** The deferred ones are seasons, the store and a second staff member. The 11 waiting are listed in [Evidence](evidence.md).

## What was built

| Part | Built with | Tests | Result |
|---|---|---|---|
| Engine: production, prices, research, away time | Rust | 139 | All pass |
| Server: accounts, sync, conflicts, recovery, staff actions | TypeScript, on Cloudflare's local runtime | 258 | All pass |
| App: offline play, saving, sync, screens | Swift and SwiftUI | 102 | All pass |
| App and server together | The real app code against the real server code | 6 | All pass |
| Accessibility, including Apple's own audit | iPhone simulator | 3 | All pass |

**Random play.** Two phones shared one account on a bad network, with lost requests, lost replies and the app killed at random. All 100 of the last random games ended correctly. Another 700 random games on the server alone also passed.

**The engine is Rust, not Swift.** Both were built and were equally fast. A Swift engine that hits an internal fault closes the whole app. With Rust, the app catches the fault and you keep playing. The [comparison](intent/economy/decisions/portable-engine.md#result) has the measurements.

## Bugs that only appeared with the app and server together

| Problem | Repair |
|---|---|
| Signing in on a new phone could fail to load the cloud save if it took longer than a second | Loading time is no longer counted as play: `CLI-ACCT-017` |
| After you chose a save on one phone, an idle second phone asked you to choose again | It takes the chosen save without asking: `CLI-SYNC-021` |

**These two requirements are new, so please check them.** They are the only changes to the approved requirements.

I also made deliberate mistakes in 23 of the server's checks. The tests caught 9. I added tests that catch 10 more. The last 4 change nothing today: 3 are second checks behind another one, and the fourth belongs to the deferred second staff member.

## Tests whose expected result changed

You approved the tests in Phase 5, so here is every change to them. No rule of the game changed.

| Test | Change | Reason |
|---|---|---|
| Eight pinned engine examples | A counter of internal steps has the engine's real value | The slow calculator that wrote them counts every second, so it could not know this number |
| App test tools | Ignore the same counter | Same reason |
| App test engine | It can pause more than once | It paused only once, whatever the test asked for |
| Archive restore | Waits 29 days instead of just under 30 | Sign-in lasts 30 days, so the old test could not sign in |
| Queue retry | Reads the delay a different way | The test tool does not report it |
| All server tests | The test clock starts in 2037 | The old clock started in January 2027. Within ten days the real date would have passed it and broken the tests |
| Server test phone | Renews an expired sign-in first | The real app does this |

## Not tested

- **Cloudflare.** Nothing has been deployed. Speed, memory and cost there are unknown.
- **A real iPhone.** The app has run only on a Mac and in a simulator.
- **Apple's servers.** Sign in with Apple and the App Store download check ran against stand-ins.
- **Staff recovery** of a damaged player has only a few tests. Rehearse it in staging.

## Good to know

- Signing out removes the sign-in from the phone, but the server does not hear about it. The old sign-in expires within 30 days. I recommend also ending it on the server.
- Two devices that automatically start different research can still ask you to choose a save. The approved rules require this.
- Every confirmed save keeps about 1 KB on the server forever.
- The app saves the time every 5 seconds. The requirement asks for at least every 30.
- The names of your staff role and second factor in Cloudflare's sign-in are my best reading of its documentation. Confirm them when the account exists.
- The app's ID is a placeholder, `example.silicon`, and it has no server address. Without one, it is a complete offline game.

## What I need from you

1. **Review this phase**, especially the two new requirements.
2. **An Apple developer team and an app ID**, to run it on your iPhone. Signing registers the ID with Apple, so I will ask before doing it.
3. **A Cloudflare account and a domain**, for a staging server.

With those, the next step is staging and your iPhone. That settles most of the 11 open requirements before anything reaches players.

## Try it

On the Mac, open `Developer/Silicon/ios/App/Silicon.xcodeproj`, choose an iPhone simulator and press Run. The [README](../README.md#build-and-run) has the full instructions and every test command.
