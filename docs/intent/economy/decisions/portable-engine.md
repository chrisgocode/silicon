---
node: economy
---

# Choosing the simulation engine

## Context

[Economy](../economy-design.md) owns numeric behavior. SwiftUI runs the installed game. A TypeScript Worker routes requests and player Durable Objects settle them. Cloudflare database bindings and Apple APIs stay in their hosts. One engine **contract** is the commitment. One Rust implementation is the leading hypothesis.

## Decision elements

**Gates.** Exact deterministic outcomes on every supported target, no privileged host imports, bounded memory, offline operation on iOS, reproducible build and fitness within the player recovery budget. An incompatible target eliminates the candidate. **Major** criteria are exposure to divergent offline replay and performance on physical phones and deployed Workers. **Moderate** criteria are build complexity, diagnostics, dependency risk and ability to support old versions. **Local play survives outages** and **Preserve player choices** make a single divergent accepted action a release blocker.

## Options in the domain

### Shared Rust

A pure Rust library builds as a static library for [Apple iOS targets](https://doc.rust-lang.org/rustc/platform-support/apple-ios.html), a native CLI library and [wasm32-unknown-unknown](https://doc.rust-lang.org/rustc/platform-support/wasm32-unknown-unknown.html). Bundle device arm64 and simulator arm64/x86_64 slices using an [XCFramework](https://developer.apple.com/documentation/xcode/creating-a-multiplatform-binary-framework-bundle). Swift owns the actor, persistence and UI. TypeScript loads the precompiled module in the player object.

- **Parity · Strong potential.** A single source includes big-number arithmetic, scheduler and migrations. Host time normalization, input decoding, traps and platform-dependent dependencies still need independent verification.
- **Performance · Unmeasured.** No runtime bridge per event. Serialization and allocator growth can dominate short actions.
- **Operations · Partial.** Adds Cargo, pinned target toolchains, symbol management, bridge packaging and a third language.

### Shared Swift

Share a restricted library across iOS, CLI and Swift Wasm builds. [Swift's WebAssembly SDK](https://www.swift.org/documentation/articles/wasm-getting-started.html) provides a route to evaluate. Inspect actual WASI imports, runtime initialization, allocation and supported libraries against [Workers' precompiled Wasm interface](https://developers.cloudflare.com/workers/runtime-apis/webassembly/). A normal Swift server executable cannot be loaded as a Worker module.

- **Parity · Strong potential.** Shared arithmetic and direct iOS integration.
- **Performance · Unmeasured.** Compare total runtime payload and startup with Rust using the same replay.
- **Operations · Partial.** Fewer source languages, additional uncertainty over runtime and required shims. Fail the gate if host capabilities change game semantics.

### Independent Swift and TypeScript

Use a shared catalog and portable protocol. Native Swift and TypeScript BigInt adapters implement identical behavior with independent arithmetic and serialization. Compare both against the same hand-derived reference histories.

- **Parity · Higher maintenance risk.** Every economy change needs two implementations and independent review. This is also useful as a reference calculation.
- **Performance · Unmeasured.** Avoids Wasm startup but requires measuring JS big integers and allocations.
- **Operations · Strong initially.** Familiar toolchains. Maintaining multiple historical engines increases long-term support cost.

## Selection

Evaluate Rust first. Keep dual-host calculation as a control and a viable fallback. Evaluate shared Swift on the same gates, starting with an import and packaging feasibility check. Select the simplest shared candidate that passes and meets the budgets below. If both pass with comparable performance and Swift needs no custom runtime shims, prefer Swift for the smaller toolchain. Prefer Rust where Swift requires fragile shims or materially worse headroom. If no shared engine passes, reconsider dual implementations against the same gates or revise the contract with owner approval. The [result](#result) records the choice.

## Portable boundary

Use one call per event batch. Exchange length-delimited UTF-8 bytes through a versioned C-compatible adapter. Native bindings use a caller-owned input buffer valid only for the synchronous call and a result buffer released once by the matching library. Wasm exposes ABI version, allocation, evaluation and release. Pointers are 32-bit offsets there. Validate lengths, alignment as required, bounds and non-overlap before access. Refresh typed array views after memory growth. Always copy output before release. Zero sensitive scratch memory. No Swift object, JS number representing currency, callback or borrowed pointer escapes. Convert panics, invalid return envelopes, timeouts and traps to an aborted evaluation with no economic write. Discard a trapped instance.

Keep compiled code reusable. Give each active evaluation exclusive scratch memory. Bound inputs and outputs to 1 MiB each, working memory to 16 MiB per instance. Cap concurrent instances by measured isolate headroom. Include version, artifact digest, compiler flags, target triple and dependency lock in a release manifest. The Worker may host historical engines under separate deployment versions. iOS uses only engines bundled with the app. Keep archives readable by version. No downloaded native code.

## Feasibility benchmark plan

The workloads live in `engine/bench`. Run them with `node engine/bench/run.mjs`. Candidate builds are disposable.

| Workload | Measurement and pass condition |
|---|---|
| One purchase and one quote | 1,000 warmed iterations on the oldest supported physical iPhone with iOS 17. Native call including the bridge p95 ≤ 8 ms. Local tap through durable save and feedback p95 < 100 ms |
| Time alone | Compare one minute, 24 hours and 365 days without scheduled events. One income interval, one more for each milestone crossed, and at most one capped tail. Same output for split and continuous elapsed input under the same activity markers |
| One representative day | 500 ordered decisions, a research completion, a boost expiry and two capped absences. End-to-end confirmation p95 < 5 seconds on 80 ms RTT, 10 Mbps up and down, no induced packet loss. Include transport, persistence and encoding |
| Heavy replay | 10,000 decisions, 256-digit operands, equal-tick effects, 30 days of automation. Each bounded chunk yields or finishes. Target p95 ≤ 30 ms Worker CPU for 128 ordinary actions. Report total CPU, wall time, calls and bytes |
| Faults and change | Simulate a stop at each chunk boundary, retry, missing catalog, invalid payload, overflow, stale revision and version migration. No extra grant or differing accepted prefix |
| Recursive stress | Synthetic workload only. Up to 64 child summaries at depth four and fixed parent allocation. Compare hosts for equal resulting allocation and ordered returns. Separate this result from foundation gameplay |

Use a pinned input corpus plus independently derived expected arithmetic, including the worked example. Compare every effect, decision, rejected index, milestone source and tick, away allowance, residue, timer and canonical final state. Compare resumed vs uninterrupted processing as well as host vs host. Record the first divergent step with its seed and minimized history. Reject any mismatch. Do not let a shared implementation serve as its own sole oracle.

Measure release artifacts, a real iOS device, native desktop, local workerd and isolated staging with real Durable Object storage. Separate 30 fresh instances from 200 warm repetitions per scenario and engine. Report p50/p95/p99 with sample counts, peak memory, startup, uncompressed bundle, Swift framework size and per-1,000-player-day cost inputs. Collect platform CPU telemetry and external wall time because [Workers limit local timing](https://developers.cloudflare.com/workers/reference/security-model/). Include empty bridge, equivalent native-only and whole-route measurements. Label local-only results inconclusive for deployment.

Target a combined Worker bundle ≤ 12 MiB uncompressed, startup ≤ 500 ms, total isolate memory ≤ 96 MiB under eight overlapping 128-event requests, including JS and Wasm. Measure physical thermal state and repeated memory growth. These are internal ceilings. Verify [Worker limits](https://developers.cloudflare.com/workers/platform/limits/) and [Durable Object limits](https://developers.cloudflare.com/durable-objects/platform/limits/) against the target plan at selection. A failed portability gate or unavailable device remains explicitly unresolved. Record results and obtain a selection decision before production integration.

## Result

**Rust is selected.** Measured on 22 December 2026, in Phase 6. Both candidates implement every rule. Both pass the same 139 engine tests, agree with the independent calculator on 3,000 random games and give byte-identical answers to every workload below.

| | Rust | Embedded Swift |
|---|---|---|
| WebAssembly size | 310 KB | 82 KB |
| Host functions it needs | 0 | 1, a random source it never uses |
| 128 decisions, WebAssembly, p95 | 0.57 ms | 0.60 ms |
| 128 decisions with 256-digit amounts, WebAssembly, p95 | 1.40 ms | 1.40 ms |
| 10,000 decisions in 79 calls, WebAssembly | 112 ms | 108 ms |
| Fresh instance and one purchase, p95 | 0.35 ms | 0.27 ms |
| Largest instance memory | 1.6 MiB | 0.8 MiB |
| One purchase, native on an M4 Mac, p95 | 0.013 ms | 0.013 ms |
| 500 decisions, native on an M4 Mac, p95 | 0.51 ms | 1.02 ms |
| An internal fault in the app | Reported to the app, which keeps running | Ends the app |

WebAssembly figures are 200 warm calls in Node 24 on the development server. Native figures are 1,000 warm calls.

**Why Rust.** Speed and size do not decide this. Both are far inside the budgets. The portable boundary requires the app to discard a failed engine and continue, and [ECO-CON-012](../economy-specs.md) states it. A Rust panic can be caught at the boundary. A Swift trap, such as an index out of range, always ends the process. A saved history that triggered one would close the app on every launch and block solo play. A test program on the Mac confirmed both behaviors.

Two smaller points agree. Ordinary Swift needs at least 5.6 MB and 14 host functions, including file access, so only the Embedded mode could be used, and that mode is still behind an experimental compiler flag. Embedded Swift also has no JSON decoder, SHA-256 or large integers, so the project would maintain its own.

**What this costs.** A third language, and a packaged library for iOS. If Swift gains a way to contain traps, the boundary, tests and workloads here allow the comparison to be repeated. The Swift candidate is in git commit `b34a935` under `engine/candidates/swift`.

**Still open.** These are local results and are inconclusive for deployment. ECO-PERF-001 needs the oldest supported iPhone. ECO-PERF-002, 004 and 005 need the staging Worker. ECO-PERF-006 blocks production use until they pass.
