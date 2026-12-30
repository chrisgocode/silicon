import Foundation
import os

/// Turned off once, when the player leaves a save or the app closes it. Work that is still running stops at its next step.
final class Lifetime: Sendable {
    private let over = OSAllocatedUnfairLock(initialState: false)
    var ended: Bool { over.withLock { $0 } }
    func end() { over.withLock { $0 = true } }
}
/// Opens once. Whoever waits for it goes on then, or after the given time.
final class Latch: Sendable {
    private struct State { var open = false, waiting: [CheckedContinuation<Void, Never>] = [] }
    private let state = OSAllocatedUnfairLock(initialState: State())
    func open() { state.withLock { s in s.open = true; defer { s.waiting = [] }; return s.waiting }.forEach { $0.resume() } }
    func wait(atMost seconds: Double, _ clock: any DeviceClock) async {
        Task { try? await clock.sleep(seconds: seconds); open() }
        await withCheckedContinuation { c in if state.withLock({ s in if !s.open { s.waiting.append(c) }; return s.open }) { c.resume() } }
    }
}
/// Something the player asked for could not finish. Nothing was lost.
public struct NotNow: Error, LocalizedError, Equatable {
    public var errorDescription: String?
    static let offline = NotNow(errorDescription: "Can’t reach the server. Your save is safe here.")
    static let gone = NotNow(errorDescription: "This is no longer available.")
}

/// Exchanges one save with the server. Everything it needs later is in the save file, so it can be stopped at any point.
actor Courier {
    enum Stop: Error { case retry(after: Double?), wait }
    struct Refused: Error { var status: Int, problem: ProblemAnswer }
    struct Expired: Error {}
    struct Answer: Sendable {
        var status: Int, body: Data, heard: Store.Heard, retryAfter: Double?
        func read<T: Decodable>(_ type: T.Type = T.self) throws -> T { try JSONDecoder().decode(T.self, from: body) }
    }
    let store: Store, vault: Vault, environment: Environment, saveId: String, life = Lifetime()
    private let allowed: @Sendable () -> Bool, changed: @Sendable () async -> Void
    private var running: Task<Void, Never>?, everything = false, asked: [Latch] = [], wakeAt: Double?, notBefore = 0.0, serverWait = 0.0, failures = 0, pollAgain = false
    private var evidence: AppEvidence?, askAppStoreAt = 0.0
    /// How long decisions are collected while the app is open. The server may change it.
    private var pause = 30.0
    /// The request that is being sent, and the time after which nothing is sent for a player who is waiting.
    private var sending: Task<Response, any Error>?, deadline: Double?

    init(store: Store, saveId: String, environment: Environment, allowed: @escaping @Sendable () -> Bool, changed: @escaping @Sendable () async -> Void) {
        self.store = store; self.saveId = saveId; self.environment = environment; vault = Vault(store: environment.secrets); self.allowed = allowed; self.changed = changed
    }

    // MARK: When to sync

    /// A decision waits for those after it, so they travel in one upload. Opening the app or a new connection syncs at once.
    // @spec CLI-SYNC-001, CLI-SYNC-002, CLI-SYNC-003, CLI-SYNC-024
    func sync(everything all: Bool, answered: Latch? = nil) {
        if let answered { asked.append(answered) }
        let now = environment.clock.continuous
        if all { everything = true }
        schedule(all ? max(now, serverWait) : max(now + max(0.25, pause), notBefore))
    }
    /// The player is leaving, so a decision that still waits is sent now.
    // @spec CLI-SYNC-025
    func hurry() { if wakeAt != nil { schedule(max(environment.clock.continuous, notBefore)) } }
    /// Sends what is waiting before this save is left, and gives the server a moment to confirm it.
    // @spec CLI-SYNC-025, CLI-SYNC-026
    func handOver() async {
        guard allowed(), !life.ended, await store.decisions() > 0 else { return }
        hurry()
        let over = OSAllocatedUnfairLock(initialState: false), first = { @Sendable in over.withLock { done in defer { done = true }; return !done } }
        await withCheckedContinuation { c in
            Task { await idle(); if first() { c.resume() } }
            Task { [clock = environment.clock] in try? await clock.sleep(seconds: 3); if first() { c.resume() } }
        }
    }
    private func schedule(_ time: Double) {
        wakeAt = min(wakeAt ?? time, time)
        if running == nil { arm() }
    }
    private func arm() {
        guard let wakeAt, !life.ended else { return }
        let left = wakeAt - environment.clock.continuous
        if left <= 0 { return start() }
        Task { [clock = environment.clock, life] in try? await clock.sleep(seconds: left); if !life.ended { self.wake() } }
    }
    private func wake() { if running == nil, let wakeAt, wakeAt <= environment.clock.continuous { start() } }
    private func start() { wakeAt = nil; running = Task { await work() } }
    /// Returns when nothing is running or due.
    func idle() async {
        while !life.ended { if let running { await running.value } else { wake(); if running == nil { return } } }
    }
    private func work() async {
        if allowed() && !life.ended {
            let all = everything; everything = false; pollAgain = false
            do {
                try await pass(everything: all)
                failures = 0; notBefore = 0
                if pollAgain { everything = true; backOff(nil) }
            } catch Stop.wait { failures = 0 } catch {
                if all { everything = true }
                if case Stop.retry(let after) = error { backOff(after) } else { backOff(nil) }
            }
            if !life.ended { await changed() }
        }
        answer()
        running = nil
        arm()
    }
    /// Whoever waits for the newest save goes on, whether there was one or the server cannot be reached.
    // @spec CLI-SYNC-030
    private func answer() { asked.forEach { $0.open() }; asked = [] }
    // @spec CLI-SYNC-011
    private func backOff(_ after: Double?) {
        failures += 1
        let now = environment.clock.continuous, most = min(60, pow(2, Double(min(failures, 6)))), delay = max(after ?? 0, 1 + environment.random() * (most - 1))
        serverWait = now + (after ?? 0); notBefore = now + delay
        schedule(notBefore)
    }
    /// Nothing is sent after this time, and a request that is still open then is given up. Requests are saved first, so they can be repeated.
    // @spec CLI-ACCT-020
    private func limit(until end: Double?) {
        deadline = end
        if let end { Task { [clock = environment.clock] in try? await clock.sleep(seconds: end - clock.continuous); if self.deadline == end { self.sending?.cancel() } } }
    }
    /// Runs something the player asked for, while no other sync work runs. With a limit, running work has half of it to finish.
    func alone<T: Sendable>(within seconds: Double? = nil, _ work: @escaping @Sendable (isolated Courier) async throws -> T) async throws -> T {
        let start = environment.clock.continuous
        if let seconds, running != nil { limit(until: start + seconds / 2) }
        while let running { await running.value }
        limit(until: seconds.map { start + $0 }); defer { deadline = nil }
        let task = Task { try await work(self) }
        running = Task { _ = await task.result }
        let result = await task.result
        running = nil
        if case .failure(Stop.retry(let after)) = result { backOff(after) }
        arm()
        do { return try result.get() } catch is Stop { throw NotNow.offline } catch is Expired { throw NotNow.offline } catch is Refused { throw NotNow.gone }
    }

    // MARK: Talking to the server

    // @spec CLI-SYNC-009
    private func send(_ method: String, _ path: String, token: String? = nil, key: String? = nil, body: Data? = nil) async throws -> Answer {
        var headers = ["Accept": "application/json"]
        if let token { headers["Authorization"] = "Bearer \(token)" }
        if let key { headers["Idempotency-Key"] = key }
        if body != nil { headers["Content-Type"] = "application/json" }
        if path == "/v1/sync" { headers["Silicon-Build"] = String(environment.build) } // @spec CLI-SYNC-034
        let response: Response
        if let deadline, environment.clock.continuous >= deadline { throw Stop.retry(after: nil) }
        let call = Task { [transport = environment.transport, request = Request(method: method, path: path, headers: headers, body: body)] in try await transport.send(request) }
        sending = call; defer { sending = nil }
        do { response = try await call.value } catch { throw Stop.retry(after: nil) }
        if life.ended { throw Stop.wait }
        let header = { (name: String) in response.headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value }, wall = environment.clock.wall
        let heard = Store.Heard(server: instant(header("X-Server-Time")) ?? wall, continuous: environment.clock.continuous, wall: wall)
        if header("X-Server-Time") != nil { try await store.hear(heard) }
        let after = header("Retry-After").flatMap(Double.init)
        if response.status == 429 || response.status >= 500 { throw Stop.retry(after: after) }
        guard response.status < 400 else { throw Refused(status: response.status, problem: (try? JSONDecoder().decode(ProblemAnswer.self, from: response.body)) ?? ProblemAnswer(code: "unknown")) }
        return Answer(status: response.status, body: response.body, heard: heard, retryAfter: after)
    }
    // @spec CLI-SYNC-012, CLI-PLAY-005, CLI-SYNC-032, CLI-SYNC-033
    func authorized(_ method: String, _ path: String, key: String? = nil, body: Data? = nil) async throws -> Answer {
        guard var session = try vault.session(saveId) else { throw Expired() }
        let kind = "refresh.\(saveId)", refreshing = try vault.read("pending.\(kind)", as: Vault.Pending.self) != nil
        if !refreshing { do { return try await send(method, path, token: session.accessToken, key: key, body: body) } catch let r as Refused where r.status == 401 {} }
        do {
            let answer: SessionAnswer = try await secret(kind, "/v1/sessions/refresh", RefreshBody(refreshToken: session.refreshToken)).read()
            guard try vault.session(saveId)?.refreshToken == session.refreshToken else { throw Stop.wait }
            session = try keep(answer)
            return try await send(method, path, token: session.accessToken, key: key, body: body)
        } catch let r as Refused where r.status == 401 {
            if try vault.session(saveId)?.refreshToken == session.refreshToken { try vault.keep(nil, for: saveId) }
            throw Expired()
        }
    }
    private struct RefreshBody: Encodable { var refreshToken: String }
    private func keep(_ a: SessionAnswer, for save: String? = nil) throws -> Vault.Session {
        let s = Vault.Session(a)
        try vault.keep(s, for: save ?? saveId)
        return s
    }
    /// A request that carries secrets. It waits in the Keychain until its result is known.
    // @spec CLI-SYNC-004, CLI-SYNC-005
    private func secret(_ kind: String, _ path: String, _ body: some Encodable & Sendable, token: String? = nil) async throws -> Answer {
        let name = "pending.\(kind)", waiting: Vault.Pending? = try vault.read(name), request = try waiting ?? Vault.Pending(path: path, key: newId(), body: compact(body))
        if waiting == nil { try vault.write(name, request) }
        do {
            let a = try await send("POST", request.path, token: token, key: request.key, body: Data(request.body.utf8))
            try vault.write(name, nil as Vault.Pending?)
            return a
        } catch let r as Refused { try vault.write(name, nil as Vault.Pending?); throw r }
    }
    /// A request about the save. It waits in the save file until its result is known. `isNew` is false when an earlier one was finished instead.
    // @spec CLI-SYNC-004, CLI-SYNC-005
    private func change(_ kind: String, _ path: String, _ body: Data) async throws -> (answer: Answer, isNew: Bool) {
        let r = try await store.request(kind, path: path, body: body)
        do {
            let a = try await authorized("POST", r.path, key: r.key, body: r.body)
            try await store.finish(kind)
            return (a, r.isNew)
        } catch let refused as Refused { try await store.finish(kind); throw refused }
    }

    // MARK: One pass

    // @spec CLI-ACCT-022, CLI-ACCT-023, CLI-ACCT-024, CLI-DEL-013
    private func pass(everything all: Bool) async throws {
        try await finishDeletion(checkStatus: all)
        if all { try await endSessions() }
        let r = await store.record
        guard try !vault.blocked(saveId, r.profileId) else { return }
        try await store.reconcileHeld()
        guard !r.closed else { return }
        let rules = all ? try await bootstrap() : nil
        guard !r.signedOut, !r.needsApple, !r.cannotSync else { return }
        if all { await store.refreshForSync() }
        for attempt in 0... {
            do {
                do { try await exchange(everything: all || attempt > 0, rules) } catch let r as Refused where r.problem.code == "recoveryHold" { try await recover() }
                return
            } catch is Expired where attempt < 2 { continue } catch is Expired { throw Stop.retry(after: nil) } catch let r as Refused {
                if r.problem.code == "unsupportedVersion", let build = r.problem.requiredBuild { try await store.needs(build: build) }
                throw Stop.wait
            }
        }
    }
    // @spec CLI-REC-001
    private func exchange(everything all: Bool, _ rules: BootstrapAnswer?) async throws {
        guard try await account() else { return }
        if await store.record.importing { try await bringSave() }
        var all = all
        if await store.record.recovering {
            try await askRecovery()
            if await store.record.recovering { return try await recover() }
            all = true
        }
        try await resumeRestore()
        for kind in ["recover", "resolve"] { if let r = try await store.saved(kind) { _ = try? await change(kind, r.path, r.body); all = true } }
        try await upload(includingTime: false, onlyWaiting: true)
        if await store.needsCloudSave { all = true }
        if all { try await fetch() }
        try await upload(includingTime: all)
        try await decide()
        if let rules { try await migrate(rules) }
    }
    // @spec CAT-DIST-006, CLI-SYNC-024
    private func bootstrap() async throws -> BootstrapAnswer {
        let b: BootstrapAnswer = try await send("GET", "/v1/bootstrap?build=\(environment.build)").read()
        try await store.require(build: b.minimumBuild > environment.build ? b.minimumBuild : nil)
        if let s = b.syncSeconds { pause = Double(min(max(s, 0), 600)) }
        return b
    }
    private func download(_ ref: CatalogRef) async throws -> Bool { try await store.install(ref, send("GET", "/v1/catalogs/\(ref.catalogId)").body) }
    private func fetch() async throws {
        let a = try await authorized("GET", "/v1/sync"), s: SyncAnswer = try a.read(), raw = rawField("head", in: a.body)!
        try await store.needs(build: nil)
        for _ in 0..<6 {
            switch try await store.consider(s, raw: raw, heard: a.heard) {
            case .ignored, .adopted, .waiting: return answer()
            case .needsCatalog(let ref): guard try await download(ref) else { return }
            case .sendProof: try await prove(store.newestProof()); try await askRecovery()
            case .checkHeld: guard try await checkHeld(s, raw: raw, heard: a.heard) else { return }
            }
        }
    }
    /// Finds out what became of play that the server kept aside. Returns false while it is still undecided.
    // @spec CLI-REV-014
    private func checkHeld(_ s: SyncAnswer, raw: Data, heard: Store.Heard) async throws -> Bool {
        for u in try await store.heldUploads() {
            let a: Answer
            do { a = try await authorized("GET", "/v1/replays/\(u.id)") } catch let r as Refused where r.status == 404 || r.status == 410 { try await store.takeBack(u.id); continue }
            let o: UploadAnswer = try a.read()
            switch o.status {
            case "committed": _ = try await store.adopt(rawField("head", in: a.body)!, heard: a.heard, through: u.last, trimmed: o.trimmedSeconds ?? 0)
            case "expired": try await store.takeBack(u.id)
            case "rejected": try await store.takeBack(u.id, refused: true); return false
            case "review" where s.conflicts.contains(o.conflictId ?? ""): try await store.review(u.id, conflict: o.conflictId!)
            case "review", "archived": try await store.adoptRestored(raw, heard: heard, instead: true); return false
            default: pollAgain = true; return false
            }
        }
        return true
    }
    // @spec CLI-SYNC-014, CLI-SYNC-018, CLI-SYNC-027, CLI-REC-007
    private func upload(includingTime: Bool, onlyWaiting: Bool = false) async throws {
        var time = includingTime, gaps = 0, start: Store.Start?
        if onlyWaiting, await !store.uploading { return }
        while true {
            let u: Store.Outgoing
            switch try await store.nextUpload(start: evidence.map(Store.Start.proven) ?? start, includingTime: time) {
            case .nothing: return
            case .needsEvidence:
                if await proven() { continue }
                // Without a proof time counts from registration. The server says when that was if it is not known yet.
                start = await store.startWithoutProof
                if start == nil { await store.askForAppCheck(true); throw Stop.wait }
                continue
            case .send(let next): u = next
            }
            time = false
            try vault.mark(saveId, unplayed: false)
            let a: Answer
            do { a = try await authorized("POST", "/v1/replays", key: u.key, body: u.body) } catch let r as Refused where r.problem.code != "recoveryHold" {
                switch r.problem.code {
                case "gap" where r.problem.expectedSequence != nil && gaps < 3: gaps += 1; try await store.takeBack(u.id, next: r.problem.expectedSequence); continue
                case "gap", "busy": try await store.takeBack(u.id); throw Stop.retry(after: nil)
                case "downloadProofRequired":
                    try await store.takeBack(u.id, next: store.firstSequence)
                    if evidence != nil { evidence = nil; askAppStoreAt = environment.clock.continuous + 3600 }
                    guard let at = instant(r.problem.registeredAt), await store.record.registered == nil else { await store.askForAppCheck(true); throw Stop.wait }
                    try await store.change { $0.registered = at }; start = nil; continue
                case "unsupportedVersion", "disabled", "retired": try await store.takeBack(u.id); throw r
                default: try await store.takeBack(u.id, refused: true); return
                }
            }
            let o: UploadAnswer = try a.read()
            switch o.status {
            case "receiving": try await store.received(u.id, next: o.nextChunk)
            case "committed":
                try await store.keepReceipt(o)
                evidence = nil
                guard let raw = rawField("head", in: a.body) else { throw Stop.wait }
                if try vault.blocked(saveId, await store.record.profileId) {
                    try await store.holdCommit(raw, a.heard, u.last, o.trimmedSeconds ?? 0)
                    throw Stop.wait
                }
                // Another device may have moved the save meanwhile. Until this one has those rules, the answer waits at the server. @spec CLI-SYNC-035
                if let ref = try await store.missing(raw), try await !download(ref) { return try await fetch() }
                _ = try await store.adopt(raw, heard: a.heard, through: u.last, trimmed: o.trimmedSeconds ?? 0)
            case "review":
                try await store.review(u.id, conflict: o.conflictId!)
                // Only a moment is missing, so the server confirms it by itself. Ask again soon.
                if case .registration = start, await store.record.limited != true { pollAgain = true }
            case "held":
                try await store.hold(u.id); pollAgain = true
                if o.retryReason == "unknownBase" { try await prove(store.baseProof()) }
            case "expired": try await store.takeBack(u.id)
            case "rejected": try await store.takeBack(u.id, refused: true); return
            case "archived": try await store.hold(u.id); return try await fetch()
            default: throw Stop.retry(after: a.retryAfter) // Still being replayed. The same request asks again.
            }
            if onlyWaiting { return }
        }
    }
    /// Without a tap it asks at most once an hour, because the App Store may answer with a sign-in prompt.
    // @spec CLI-SYNC-013, CLI-SYNC-014, CLI-SYNC-022
    private func proven() async -> Bool {
        guard environment.clock.continuous >= askAppStoreAt else { return false }
        return (try? await checkApp(refresh: false)) != nil
    }
    func checkApp(refresh: Bool) async throws {
        do { evidence = try await appStore(refresh: refresh); await store.askForAppCheck(false) } catch { askAppStoreAt = environment.clock.continuous + 3600; throw Stop.wait }
    }
    /// StoreKit may never answer. Work goes on after a short wait, and an answer that comes later is still used.
    // @spec CLI-SYNC-023
    private func appStore(refresh: Bool) async throws -> AppEvidence {
        let answered = OSAllocatedUnfairLock(initialState: false), first = { @Sendable in answered.withLock { done in defer { done = true }; return !done } }
        return try await withCheckedThrowingContinuation { [environment] c in
            Task {
                do { let e = try await environment.appStore.evidence(refresh: refresh); if first() { c.resume(returning: e) } else { await self.arrived(e) } } catch { if first() { c.resume(throwing: error) } }
            }
            Task { try? await environment.clock.sleep(seconds: refresh ? 60 : 2); if first() { c.resume(throwing: NotNow.offline) } }
        }
    }
    private func arrived(_ e: AppEvidence) async {
        guard !life.ended else { return }
        evidence = e; await store.askForAppCheck(false); await changed()
        sync(everything: true)
    }
    // @spec CAT-MIG-002, CAT-MIG-010
    private func migrate(_ b: BootstrapAnswer) async throws {
        guard b.minimumBuild <= environment.build, let base = try await store.migrationBase(to: b.active, from: b.migratesFrom) else { return }
        if try await !store.has(catalog: b.active.catalogId), try await !download(b.active) { return }
        struct Body: Encodable { var expected: Position, target: CatalogRef }
        let last = try await store.lastRow()
        do {
            let a = try await change("migrate", "/v1/migrations", Data(compact(Body(expected: base, target: b.active)).utf8)).answer
            if a.status == 200 { _ = try await store.adopt(a.body, heard: a.heard, through: last) } else { pollAgain = true }
        } catch is Refused {} // Another device was faster, or the rules changed again. The next sync looks once more.
    }

    // MARK: Recovery

    /// Sends a signed save once. The body carries it exactly as the server sent it.
    private func prove(_ proof: (id: String, raw: Data)?) async throws {
        guard let proof, await store.record.proved != proof.id else { return }
        _ = try await change("evidence", "/v1/recovery/evidence", Self.checkpoint(proof.raw))
        try await store.proved(proof.id)
    }
    private static func checkpoint(_ raw: Data) -> Data { Data("{\"checkpoint\":".utf8) + raw + Data("}".utf8) }
    private func askRecovery() async throws { try await store.recovery(authorized("GET", "/v1/recovery").read()) }
    /// The cloud save is damaged. Send the newest signed save, then the play that came after it. The player keeps playing.
    // @spec CLI-REC-001, CLI-REC-002
    private func recover() async throws {
        try await store.change { $0.recovering = true }
        let proof = try await store.newestProof()
        try await prove(proof); try await askRecovery()
        if proof != nil, await store.record.recovering { try await upload(includingTime: false) }
        pollAgain = true
    }
    // @spec CLI-REC-004
    func restoreRecovered() async throws {
        guard let id = await store.record.candidate?.candidateId else { throw NotNow.gone }
        struct Body: Encodable { var candidateId: String }
        do { try await finished(change("recover", "/v1/recovery/restore", Data(compact(Body(candidateId: id)).utf8)).answer) } catch let r as Refused where r.status == 409 { try await store.change { $0.candidate = nil }; return try await askRecovery() }
        try await store.change { $0.candidate = nil }
        try await pass(everything: true)
    }
    /// Waits for a server job that did not finish at once.
    private func finished(_ a: Answer) async throws {
        guard a.status == 202 else { return }
        let id = try a.read(WorkAnswer.self).jobId
        for _ in 0..<20 {
            let w: WorkAnswer = try await authorized("GET", "/v1/jobs/\(id)").read()
            if w.status == "succeeded" { return }
            if w.status == "failed" { throw NotNow.gone }
            try await environment.clock.sleep(seconds: 1)
        }
        throw Stop.retry(after: nil)
    }

    // MARK: Two saves

    /// Two saves that cannot both go on. The one further along stays, and the server keeps the other for 90 days.
    // @spec CLI-REV-003, CLI-REV-006, CLI-REV-007, CLI-REV-008, CLI-REV-009, CLI-REV-015, CLI-REV-019
    private func decide() async throws {
        for _ in 0..<3 {
            // Later play goes first, so that the comparison holds everything made here.
            if await store.record.conflict != nil, await store.decisions(unsent: true) > 0 { try await upload(includingTime: false) }
            let r = await store.record
            guard let id = r.conflict, r.reviewing, !r.recovering else { return }
            let shown: ConflictAnswer
            do { shown = try await authorized("GET", "/v1/conflicts/\(id)").read() } catch let r as Refused where r.status == 404 || r.status == 410 { return try await fetch() }
            guard let choice = shown.further else { return }
            struct Body: Encodable { var choice: String, comparisonId: String, expected: Position }
            do {
                let r = try await change("resolve", "/v1/conflicts/\(shown.conflictId)/resolve", Data(compact(Body(choice: choice.rawValue, comparisonId: shown.comparisonId, expected: shown.expected)).utf8))
                try await finished(r.answer)
                return try await fetch()
            } catch let r as Refused where r.problem.code != "recoveryHold" { try await fetch() }
        }
    }
    struct ArchiveListing: Sendable {
        var items: [ArchivesAnswer.Item] = []
        var complete = false
    }
    // @spec CLI-REV-030, CLI-REV-031
    func archiveListing() async throws -> ArchiveListing {
        var result = ArchiveListing(), path = "/v1/archives", visited = Set<String>()
        while visited.insert(path).inserted {
            guard allowed(), let page = try? await authorized("GET", path).read(ArchivesAnswer.self) else { break }
            result.items += page.items
            guard let next = page.nextCursor else { result.complete = true; break }
            guard let cursor = next.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { break }
            path = "/v1/archives?cursor=" + cursor
        }
        return result
    }
    func archives() async throws -> [ArchivesAnswer.Item] {
        let result = try await archiveListing()
        guard result.complete else { throw NotNow.offline }
        return result.items
    }
    struct Preview: Sendable { let stage: String, id: String, save: String, position: Position, summary: String, expires: String }
    private func eligible(_ id: String) async throws -> ArchivesAnswer.Item {
        guard allowed(), let item = try await archives().first(where: { $0.archiveId == id }),
              let expiry = instant(item.expiresAt), expiry > environment.clock.wall + (await store.record.offset ?? 0)
        else { throw NotNow(errorDescription: "This archive is unavailable. Refresh your saves.") }
        return item
    }
    // @spec CLI-REV-012, CLI-ARCH-001, CLI-ARCH-003, CLI-ARCH-004, CLI-ARCH-005, CLI-ARCH-006
    func prepare(_ id: String) async throws -> Preview {
        try await syncNow()
        let item = try await eligible(id), position = try await store.restorePosition()
        let before = await store.record.state, after = item.branch.state
        return Preview(stage: Words.name(MachineStage(of:after).rawValue), id: id, save: saveId, position: position,
            summary: "\(Words.name(MachineStage(of:after).rawValue)) with \(Amount(after.operations).short) Ops from \(item.branch.deviceName) replaces \(Words.name(MachineStage(of:before).rawValue)) with \(Amount(before.operations).short) Ops. That save stays in Old saves for 90 days.", expires: item.expiresAt)
    }
    // @spec CLI-ARCH-007, CLI-ARCH-008
    func restore(_ preview: Preview) async throws {
        guard try await eligible(preview.id).expiresAt == preview.expires else { throw NotNow.gone }
        try await store.submitRestore(preview)
        try await resumeRestore()
    }
    // Keep the same operation until the replacement and the local tail commit together.
    // @spec CLI-ARCH-010, CLI-ARCH-011, CLI-ARCH-012, CLI-ARCH-013, CLI-ARCH-014
    private func resumeRestore() async throws {
        guard let r = try await store.saved("restore") else { return }
        let response: Answer
        do { response = try await authorized("POST", r.path, key: r.key, body: r.body) }
        catch let refusal as Refused { try await store.finish("restore"); throw refusal }
        do { try await finished(response) }
        catch is NotNow { try await store.finish("restore"); throw NotNow.gone }
        let result = try await authorized("GET", "/v1/sync"), sync: SyncAnswer = try result.read()
        if try await !store.has(catalog: sync.head.catalog.catalogId), try await !download(sync.head.catalog) { throw Stop.wait }
        guard let head = rawField("head", in: result.body) else { throw Stop.wait }
        _ = try await store.adopt(head, heard: result.heard, through: nil, finishing: "restore")
    }
    /// Loads the cloud save. Play it does not contain is kept on this device as a recoverable save.
    // @spec CLI-REV-013
    func loadCloudSave() async throws {
        if await store.record.awaiting { return try await pass(everything: true) }
        let a = try await authorized("GET", "/v1/sync"), s: SyncAnswer = try a.read()
        if try await !store.has(catalog: s.head.catalog.catalogId), try await !download(s.head.catalog) { throw NotNow.offline }
        try await store.adoptRestored(rawField("head", in: a.body)!, heard: a.heard)
    }

    /// The player asked to sync.
    // @spec CLI-SYNC-029
    func syncNow() async throws {
        guard allowed() else { throw environment.connection() == .none ? NotNow.offline : NotNow(errorDescription: "This device is on mobile data, and you chose to sync over Wi-Fi only.") }
        try await pass(everything: true)
    }

    // MARK: Accounts

    /// True when this save has a sign-in. A guest gets one the first time the server can be reached, because play may count from then, or when its old one is gone.
    // @spec CLI-ACCT-007, CLI-ACCT-010, CLI-ACCT-013, CLI-ACCT-015, CLI-ACCT-019
    private func account() async throws -> Bool {
        if try vault.session(saveId) != nil { return true }
        let r = await store.record
        if r.linked { try await store.change { $0.needsApple = true }; throw Stop.wait }
        if await store.confirmed { if !r.importing { try await store.change { $0.importing = true } } }
        else if r.profileId != nil { try await store.startOver() }
        struct Body: Encodable { var catalogId: String, deviceName: String, registrationSecret: String }
        let s = try keep(await secret("guest.\(saveId)", "/v1/guests", Body(catalogId: r.catalogId, deviceName: environment.deviceName, registrationSecret: Vault.secret())).read())
        if await store.untouched { try vault.mark(saveId, unplayed: true) }
        if await !store.record.importing { try await store.signedIn(s) }
        return true
    }
    /// Continues a guest's signed save on the new guest profile.
    // @spec CLI-ACCT-007, CLI-ACCT-008, CLI-ACCT-009, CLI-ACCT-013, CLI-ACCT-016
    private func bringSave() async throws {
        guard let proof = try await store.baseProof(), let session = try vault.session(saveId) else { return }
        do {
            let a = try await change("import", "/v1/saves/import", Self.checkpoint(proof.raw)).answer
            try await store.imported(a.body, session)
        } catch let r as Refused {
            try vault.keep(nil, for: saveId)
            switch (r.status, r.problem.code) {
            case (409, "accountExists"): try await store.change { $0.importing = false; $0.linked = true; $0.needsApple = true }
            case (403, _), (422, _): try await store.change { $0.importing = false; $0.cannotSync = true }
            default: throw Stop.retry(after: nil)
            }
            throw Stop.wait
        }
    }
    private struct Proof: Encodable { var authorizationCode: String, challengeId: String, deviceName: String, identityToken: String, installationId: String }
    private struct Challenge: Decodable { var challengeId: String, nonce: String }
    private func appleProof(_ purpose: String) async throws -> Proof {
        struct Body: Encodable { var installationId: String, purpose: String }
        let installation = try vault.installation(), body = Data(try compact(Body(installationId: installation, purpose: purpose)).utf8)
        // A challenge is worthless without the sign-in that follows, so a lost one is simply asked for again.
        let c: Challenge = try await (purpose == "signIn" ? send("POST", "/v1/apple/challenges", key: newId(), body: body) : authorized("POST", "/v1/apple/challenges", key: newId(), body: body)).read()
        limit(until: nil) // The player takes as long as they like in Apple's sheet.
        let apple = try await environment.apple.authorize(nonce: c.nonce)
        limit(until: environment.clock.continuous + 15)
        return Proof(authorizationCode: apple.authorizationCode, challengeId: c.challengeId, deviceName: environment.deviceName, identityToken: apple.identityToken, installationId: installation)
    }
    /// Links this guest to an Apple Account. False means that account already has its own save.
    // @spec CLI-ACCT-001, CLI-ACCT-011
    func link() async throws -> Bool {
        if try vault.session(saveId) == nil { try await pass(everything: true) }
        let proof = try await appleProof("link")
        guard let token = try vault.session(saveId)?.accessToken else { throw NotNow.offline }
        do { try await store.signedIn(keep(await secret("apple.link", "/v1/apple/link", proof, token: token).read())); return true } catch let r as Refused where r.problem.code == "accountExists" { return false }
    }
    func signIn() async throws -> SessionAnswer { try await secret("apple.signIn", "/v1/apple/sign-in", appleProof("signIn")).read() }

    private func end(_ l: Vault.Leaving) async throws { _ = try await send("POST", "/v1/sessions/\(l.session.sessionId)/revoke", token: l.session.accessToken, key: l.key) }
    /// Ends the sessions of saves that were signed out here. A failure never holds up the open save.
    // @spec CLI-ACCT-018
    private func endSessions() async throws {
        for var l in try vault.leaving() {
            let id = l.session.sessionId
            do {
                if l.refresh == nil {
                    do { try await end(l); try vault.keep(leaving: nil, for: id); continue } catch let r as Refused where r.status == 401 {
                        l.refresh = try Vault.Pending(path: "/v1/sessions/refresh", key: newId(), body: compact(RefreshBody(refreshToken: l.session.refreshToken)))
                        try vault.keep(leaving: l, for: id)
                    }
                }
                l.session = try Vault.Session(await send("POST", l.refresh!.path, key: l.refresh!.key, body: Data(l.refresh!.body.utf8)).read()); l.refresh = nil
                try vault.keep(leaving: l, for: id)
                try await end(l); try vault.keep(leaving: nil, for: id)
            } catch is Refused { try vault.keep(leaving: nil, for: id) } catch is Stop { pollAgain = true }
        }
    }

    // @spec CLI-ACCT-004
    func deleteAccount() async throws {
        guard try !vault.blocked(saveId, await store.record.profileId) else { throw NotNow.gone }
        let secret = Vault.secret(), body: String
        guard let starting = try vault.session(saveId) else { throw NotNow.offline }
        if await store.record.linked {
            struct StepUp: Decodable { var deletionProof: String }; struct Body: Encodable { var confirm = true, deletionProof: String, statusSecret: String }
            let proof = Data(try compact(await appleProof("delete")).utf8), step: StepUp = try await authorized("POST", "/v1/apple/reauthenticate", key: newId(), body: proof).read()
            body = try compact(Body(deletionProof: step.deletionProof, statusSecret: secret))
        } else {
            struct Body: Encodable { var confirm = true, refreshToken: String, statusSecret: String }
            body = try compact(Body(refreshToken: starting.refreshToken, statusSecret: secret))
        }
        guard let original = try vault.session(saveId), original.profileId == starting.profileId else { throw NotNow.gone }
        try vault.update(Vault.Deletion(saveId: saveId, request: .init(path: "/v1/account/deletion", key: newId(), body: body), statusSecret: secret, token: original.accessToken, profile: original.profileId))
        try await store.change { $0.askDeletion = false }
        try await finishDeletion(checkStatus: false)
        if await store.record.askDeletion { throw NotNow.gone }
    }
    // @spec CLI-ACCT-005, CLI-ACCT-006, CLI-ACCT-014
    private func finishDeletion(checkStatus: Bool) async throws {
        let operations = try vault.deletions()
        if checkStatus {
            for other in operations.values where other.saveId != saveId {
                try? await poll(other)
            }
        }
        guard var d = operations[saveId] else { return }
        if d.deletionId == nil {
            struct Accepted: Decodable { var deletionId: String }
            let session = try vault.session(saveId)
            guard let token = d.token ?? session?.accessToken else { throw Stop.wait }
            do {
                d.deletionId = try await send("POST", d.request.path, token: token, key: d.request.key,
                    body: Data(d.request.body.utf8)).read(Accepted.self).deletionId
                d.token = nil
                d.request.body = ""
                try vault.update(d)
            } catch let r as Refused where r.status == 403 {
                try vault.update(d, remove: true)
                try await store.change { $0.askDeletion = true }
                return
            }
        }
        if await !store.record.closed { try await store.change { $0.closed = true } }
        try vault.keep(nil, for: saveId)
        if checkStatus { try await poll(d) }
    }
    // @spec CLI-DEL-004, CLI-DEL-005, CLI-DEL-006, CLI-DEL-007, CLI-DEL-009, CLI-DEL-010, CLI-DEL-012, CLI-DEL-017
    private func poll(_ receipt: Vault.Deletion) async throws {
        guard let id = receipt.deletionId else { return }
        struct Status: Decodable { var status: String }
        if try await send("GET", "/v1/deletions/\(id)", token: receipt.statusSecret).read(Status.self).status == "complete" {
            try vault.update(receipt, remove: true)
        }
    }
}
