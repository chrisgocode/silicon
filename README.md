# SILICON

**Start with the [high-level design](docs/high-level-design.md)** and [server architecture decision](docs/decisions/player-authority.md). The target is a native Swift app with offline solo play and a Cloudflare backend. The [project instructions](AGENTS.md) define strict Linked-Intent Development reviews.

## Status

**In development · All six eras are built.** Four-tab navigation: [Phase 1 is approved](docs/navigation-phase-1-review.md). [Phase 2 is approved](docs/navigation-phase-2-review.md). [Phase 3 is approved](docs/navigation-phase-3-review.md). [Phase 4 is approved](docs/navigation-phase-4-review.md). [Phase 5 is approved](docs/navigation-phase-5-review.md). [Phase 6 is approved](docs/navigation-phase-6-review.md) with 61 simulator tests passing. [Try the 8-bit game study](docs/ideas/pixel-navigation.html) with Machine, Build, Lab and Skills. Designs lives in Build. Tap the portrait for Profile and Settings. [Read the screen review](docs/navigation-screen-review.md).

**The big skill tree is built:** 90 skills on one page that can be moved and enlarged, crowns with levels without an end, and Insights that never stop. See the [review](docs/big-tree-review.md).

**The free half of the season pass is live on staging:** 50 levels in five weeks, and a new season is only data. See the [review](docs/season-pass-review.md).

**Daily is live on staging:** five goals a day and seven prizes a week. See the [review](docs/daily-review.md).

**Perks stand beside the tree:** see the [review](docs/perks-review.md).

**Infinite, the last era, is live on staging** with universes that grow with your Operations, an ending and no last star: see the [review](docs/infinite-review.md). The [research plan](docs/research-plan-review.md) then lost its price limit and holds every project from the start.

**Expansion, the fifth era, is live on staging** with outposts that grow by themselves: see the [review](docs/expansion-review.md).

**Awakening, the fourth era, is live on staging** with nine AI companions: see the [review](docs/awakening-review.md).

**Fixed prices.** A stage no longer raises any price, and production grows ten times with each one: see the [review](docs/fixed-prices-review.md).

**Networks, the third era, is live on staging** with the Hub, jobs, Challenges and Breakthroughs: see the [phase 6 review](docs/networks-phase-6-review.md).

**The first version is built and runs on a staging server and an iPhone.** The Machines era, the update with more upgrades and the skill tree are built and live on staging: see the [Machines phase 6 review](docs/machines-phase-6-review.md), the [more upgrades phase 6 review](docs/more-upgrades-phase-6-review.md) and the [skill tree phase 6 review](docs/skill-tree-phase-6-review.md). The next update, the living machine, is built: see its reviews for phases [1](docs/living-machine-phase-1-review.md), [2](docs/living-machine-phase-2-review.md), [3](docs/living-machine-phase-3-review.md), [4](docs/living-machine-phase-4-review.md), [5](docs/living-machine-phase-5-review.md) and [6](docs/living-machine-phase-6-review.md), and the [plan for the full game](docs/full-game-proposal.md). Gentler prices and automatic research as a skill are live on staging too: see their [review](docs/upgrade-prices-review.md). To read about the first version, start with the [Phase 6 review](docs/phase-6-review.md). Earlier reviews: [2](docs/phase-2-review.md), [3](docs/phase-3-review.md), [4](docs/phase-4-review.md), [5](docs/phase-5-review.md). The [LID 1.5.0 workflow](docs/lid/workflow.md) is available offline.

| Folder | What it holds |
|---|---|
| `engine` | The rules in Rust, their tests, and the WebAssembly build that the server uses |
| `worker` | The Cloudflare server in TypeScript |
| `ios` | The Swift package with the game, and its tests |
| `ios/App` | The Xcode project for the app |
| `docs/intent` | Designs, requirements and the API contract |

## Build and run

**App.** Xcode Cloud builds it, runs the simulator tests and sends it to TestFlight: see [Xcode Cloud](docs/xcode-cloud.md). To run it on a Mac with Xcode 27, open `ios/App/Silicon.xcodeproj`, choose an iPhone simulator and press Run.

The built engine is in the repository, so neither needs Rust. After a change in `engine/rust`, run `sh scripts/build-engine-apple.sh` and commit `ios/SiliconEngine.xcframework` with `ios/SiliconEngine.sha256`. This needs [Rust](https://rustup.rs) but no Mac.

A Debug build uses the staging server, `silicon-staging.chrisgo.dev`. A Release build has no server address yet, so it plays offline. To run it on an iPhone, sign in to Xcode with an account in the team that the project names.

Without Xcode Cloud, `node scripts/testflight.mjs` sends a build to TestFlight. It builds on the Mac, uses the staging server, and needs the App Store Connect key in `~/.config/silicon/builds-key.json`, but no Mac password.

**Server.** You need Node 24. Run `npm ci` once.

| Command | What it does |
|---|---|
| `npm run check` | Every check below that this computer can run, with the time of each part |
| `npm test` | Tests the engine and server |
| `npm run test:changed` | Only the tests that uncommitted changes touch. Add `-- main` for the whole branch |
| `npm run typecheck` | Checks the TypeScript |
| `npm run trace` | Checks that every requirement has a test and is named in the code |
| `npm run build:engine -- --check` | Checks that the committed WebAssembly matches the Rust source. Needs Rust |
| `scripts/test-app.sh` | Tests the app's logic on Linux, and checks that all Swift files parse. Its first lines say which Swift it needs |
| `swift test --package-path ios` | The same tests on a Mac, with the Keychain test |
| `node scripts/live-server.mjs` | Runs the real server on this computer with test keys and empty storage |
| `SILICON_SERVER=http://127.0.0.1:8799 swift test --package-path ios --filter Live` | Plays the real app against that server. Add `RULES=machines` for the Machines rules, `RULES=designs` for the rules with designs or `RULES=skills` for the ones with skills, on a fresh server and with at most five random games (`GAMES=5`, or `GAMES=3` with designs or skills), because the server limits staff changes |
