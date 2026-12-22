# SILICON

**Start with the [high-level design](docs/high-level-design.md)** and [server architecture decision](docs/decisions/player-authority.md). The target is a native Swift app with offline solo play and a Cloudflare backend. The [project instructions](AGENTS.md) define strict Linked-Intent Development reviews.

## Status

**The first version is built and runs on a staging server and an iPhone.** The next content, the Machines era, has its tests but is not built yet: see the [Machines phase 5 review](docs/machines-phase-5-review.md). To read about the first version, start with the [Phase 6 review](docs/phase-6-review.md) or the [offline reader](docs/Phase-6.html), which contains every design, requirement and API operation. Earlier reviews: [2](docs/phase-2-review.md), [3](docs/phase-3-review.md), [4](docs/phase-4-review.md), [5](docs/phase-5-review.md). The [LID 1.5.0 workflow](docs/lid/workflow.md) is available offline.

| Folder | What it holds |
|---|---|
| `engine` | The rules in Rust, their tests, and the WebAssembly build that the server uses |
| `worker` | The Cloudflare server in TypeScript |
| `ios` | The Swift package with the game, and its tests |
| `ios/App` | The Xcode project for the app |
| `docs/intent` | Designs, requirements and the API contract |

## Build and run

**App.** You need a Mac with Xcode 27 and [Rust](https://rustup.rs).

1. Run `sh scripts/build-engine-apple.sh` once, and again whenever `engine/rust` changes.
2. Open `ios/App/Silicon.xcodeproj`, choose an iPhone simulator and press Run.

A Debug build uses the staging server, `silicon-staging.chrisgo.dev`. A Release build has no server address yet, so it plays offline. To run it on an iPhone, sign in to Xcode with an account in the team that the project names.

To send a build to TestFlight, run `node scripts/testflight.mjs`. It builds on the Mac, uses the staging server, and needs the App Store Connect key in `~/.config/silicon/builds-key.json`, but no Mac password.

**Server.** You need Node 24. Run `npm ci` once.

| Command | What it does |
|---|---|
| `npm test` | Tests the engine and server |
| `npm run typecheck` | Checks the TypeScript |
| `npm run trace` | Checks that every requirement has a test and is named in the code |
| `npm run build:engine -- --check` | Checks that the committed WebAssembly matches the Rust source. Needs Rust |
| `swift test --package-path ios` | Tests the app, on a Mac |
| `node scripts/live-server.mjs` | Runs the real server on this computer with test keys and empty storage |
| `SILICON_SERVER=http://127.0.0.1:8799 swift test --package-path ios --filter LiveServerTests` | Plays the real app against that server |

## The first prototype

Everything below describes the earlier Swift and PostgreSQL experiment. The game above does not use it.

A native Swift game architecture for a growing computer. The first working loop buys CPU cores and memory, earns Cycles from useful throughput and activates Overclock. It demonstrates what happens when a tap races another device, a response disappears or the server restarts.

Read [the local prototype architecture](docs/Architecture.md) for the game design, client and server responsibilities, offline rules, scaling and production plan. [The local protocol](docs/Protocol.md) defines commands, responses and recovery.

## Run the prototype on a Mac

You need Xcode with Swift 6.2 or newer, an iOS Simulator runtime and PostgreSQL command-line tools including initdb. The project was built with Xcode 27.2 and Swift 6.4.2. PostgreSQL 17 was used for integration tests. On a Homebrew Mac, `brew install postgresql@17` supplies the tools. There is no need to register a service. The script also detects Postgres.app.

1. In Terminal, change to the directory containing this file. On the development Mac use `cd ~/Developer/Silicon`.
2. Run `Tools/run-local.sh`. The first build downloads Swift dependencies. Wait for the server to listen on 127.0.0.1 port 8181.
3. Open [Silicon.xcodeproj](Silicon.xcodeproj) in Xcode. Choose the Silicon scheme and an iPhone simulator. Press Run.
4. Buy one core. Memory now limits throughput. Buy memory and start Overclock. Quit the app for a minute, then reopen it. The server settles the missing interval. A second simulator shares this demo machine.
5. Stop the server with Control-C. The script stops its own database. It stores the development cluster and a local password under the ignored `.silicon-local` directory.

**Local only.** The server binds to loopback. The app points to loopback and sends a fixed demo marker. Every local client controls the same test account. Never expose this build publicly. A physical iPhone needs a separate configured HTTPS environment and identity.

## Verify the prototype

- `swift test --package-path Core` runs the rules tests without a database.
- `swift build --package-path Server` compiles the HTTP server.
- `xcodebuild -project Silicon.xcodeproj -scheme Silicon -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` builds the native target.
- Stop the normal server and run `Tools/run-local.sh --test` for a fresh temporary database. In a second terminal run `python3 Tools/check_http.py` then `Tools/check-client.sh`. Use a fresh test cluster for each run. Keep the UI closed during these tests. The HTTP test spends demo currency. The last check compiles the app’s networking and session code for macOS and reads back revision 3. Control-C stops the test server. The temporary cluster is left in the printed temporary directory.

For a separately managed local PostgreSQL database, create a fresh database, export `PGDATABASE`, `PGUSER`, `PGPASSWORD`, `PGPORT` and `PGHOST=127.0.0.1`, apply `psql -v ON_ERROR_STOP=1 -f Server/Database/001_init.sql`, then run `SILICON_LOCAL=1 swift run --package-path Server SiliconServer`.

## Prototype source map

| Path | Responsibility |
|---|---|
| [Machine.swift](Core/Sources/SiliconCore/Machine.swift) | Deterministic rules, time integration and wire types |
| [EconomyTests.swift](Core/Tests/SiliconCoreTests/EconomyTests.swift) | Boundary, spending and partition tests |
| [GameSession.swift](App/GameSession.swift) | URLSession, outstanding command, projection and reconnect |
| [SiliconApp.swift](App/SiliconApp.swift) | SwiftUI diagnostic console for iOS 17+ |
| [main.swift](Server/Sources/SiliconServer/main.swift) | Local HTTP adapter, database clock, locked transaction and receipts |
| [001_init.sql](Server/Database/001_init.sql) | PostgreSQL constraints and persistence |
| [Verification](docs/Verification.md) | Results and known gaps |
