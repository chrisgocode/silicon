import CryptoKit
import Foundation
@testable import SiliconGame

typealias JSON = [String: Any]
func json(_ v: some Encodable) -> Any { try! JSONSerialization.jsonObject(with: canonical(v)) }
func decode<T: Decodable>(_ type: T.Type, _ v: Any) -> T { try! JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: v)) }
func iso(_ d: Date) -> String { d.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) }
func date(_ s: Any?) -> Date? { (s as? String).flatMap { t in (try? Date(t, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))) ?? (try? Date(t, strategy: .iso8601)) } }
/// Valid JSON in an unusual order and spacing. An app that decodes and writes it again would change the bytes.
func odd(_ v: Any) -> String {
    if let o = v as? JSON { return "{ " + o.keys.sorted(by: >).map { "\"\($0)\" : \(odd(o[$0]!))" }.joined(separator: " , ") + " }" }
    if let a = v as? [Any] { return "[ " + a.map(odd).joined(separator: " , ") + " ]" }
    return String(decoding: try! JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed, .withoutEscapingSlashes]), as: UTF8.self)
}
func digest(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }

struct Sent: @unchecked Sendable {
    let method: String, path: String, key: String?, token: String?, bytes: Data?, at: Double
    /// The build that the app names for itself.
    var build: String?
    var route: String { "\(method) \(path)" }
    var body: JSON { bytes.flatMap { try? JSONSerialization.jsonObject(with: $0) as? JSON } ?? [:] }
    var events: [JSON] { body["events"] as? [JSON] ?? [] }
    var actions: [JSON] { events.compactMap { $0["action"] as? JSON }.filter { $0["kind"] as? String != "wait" } }
    var position: Int? { (body["base"] as? JSON)?["revision"] as? Int }
}
struct Offline: Error {}

/// A small stand-in for the Worker. It keeps saves, confirms uploads with the test engine and checks each request
/// against the API contract. Tests change `saves` or answer a route themselves to create rarer situations.
final class FakeCloud: Transport, @unchecked Sendable {
    struct Save {
        var id: String, state: MachineState, linked: String?
        var registered = Date.distantPast, generation = 1, revision = 0, anchor: Date? = nil, catalog: any Published = foundation
        var next: [String: Int] = [:], conflicts: [String] = [], recoveredFrom: JSON? = nil
        var history: [Int: MachineState] = [:], rules: [Int: any Published] = [:], log: [(revision: Int, device: String, event: TestEngine.Event)] = [], archives: [JSON] = []
        var checkpointId: String { "cp-\(id)-\(generation)-\(revision)" }
        var position: JSON { ["generation": generation, "revision": revision, "checkpointId": checkpointId] }
    }
    enum Answer { case normal, status(Int, String?, JSON, [String: String]), offline, loseReply, json(Int, Any), bytes(Int, Data) }

    private let lock = NSRecursiveLock()
    let clock: TestClock
    private(set) var sent: [Sent] = [], wrong: [String] = []
    /// The server still checks both saves, so nothing can be chosen.
    var undecided = false
    var saves: [String: Save] = [:], people: [String: String] = [:], conflicts: [String: JSON] = [:], catalogs: [String: any Published] = ["foundation.1": foundation]
    var bootstrap: JSON = [:], recovery: JSON = ["status": "none"], evidence: [JSON] = [], outcomes: [String: Data] = [:], known: Set<String> = []
    /// How long the app collects decisions. Most tests send each one alone. Nil means an older server that does not say.
    var syncSeconds: Int? = 0
    /// The ranking: how many are ahead of the player and behind, and the player's own entry. `portrait` counts the changes too.
    var ahead = 0, behind = 0, own: JSON = ["status": "shown", "name": "Quiet Relay 41", "portrait": 0]
    func ranked(_ place: Int) -> JSON {
        let mine = own["status"] as? String == "shown" && place == ahead + 1
        return ["place": place, "name": mine ? own["name"]! : "Lunar Byte \(place)", "portrait": mine ? own["portrait"]! : place % 4, "stage": "server", "step": 1 + place % 3, "digits": "123456789012345", "length": 60 - min(place, 40), "own": mine]
    }
    private var standing: JSON { own["status"] as? String == "shown" ? own.merging(["place": ahead + 1]) { $1 } : own }
    /// How far the server's clock differs from true time.
    var offset = 0.0
    /// The save is damaged: sync and uploads are refused until proof arrives, then uploads are held.
    var onHold = false
    /// Seconds the next confirmation says it removed.
    var removed = 0
    /// Whether Apple's proof is accepted, and whether a refusal names the registration time as newer servers do.
    var acceptsProof = true, namesRegistration = true
    /// Set when a first upload reached back further than registration.
    private(set) var limited = false
    /// Changes the state that uploads are confirmed with, for one upload.
    var adjust: ((inout MachineState) -> Void)?
    private var sessions: [String: (save: String, device: String)] = [:], refreshes: [String: (save: String, device: String)] = [:], uploads: [String: [[JSON]]] = [:]
    private var answers: [String: [Answer]] = [:], gates: [String: [Int: CheckedContinuation<Void, Never>]] = [:], held: Set<String> = [], counter = 0

    init(clock: TestClock) { self.clock = clock }
    func locked<T>(_ work: () throws -> T) rethrows -> T { lock.lock(); defer { lock.unlock() }; return try work() }
    var now: Date { clock.truth.addingTimeInterval(offset) }

    /// Answers the next requests to a route, such as "POST /v1/replays", in order. A prefix matches too.
    func answer(_ route: String, _ list: Answer...) { locked { answers[route, default: []] += list } }
    static func problem(_ status: Int, _ code: String, _ more: JSON = [:], retry: Int? = nil) -> Answer { .status(status, code, more, retry.map { ["Retry-After": String($0)] } ?? [:]) }
    /// Requests to this route arrive but get no reply until `release`.
    func hold(_ route: String) { locked { _ = held.insert(route) } }
    func release(_ route: String) { locked { held.remove(route); for g in gates.removeValue(forKey: route) ?? [:] { g.value.resume() } } }
    /// Ends every session of a save, or of all saves.
    func revoke(_ save: String? = nil) { locked { sessions = sessions.filter { save != nil && $0.value.save != save }; refreshes = refreshes.filter { save != nil && $0.value.save != save } } }
    func forget() { locked { sent = [] } }
    func requests(_ route: String) -> [Sent] { locked { sent.filter { $0.route.hasPrefix(route) } } }
    var uploadsSent: [Sent] { requests("POST /v1/replays") }

    func send(_ r: Request) async throws -> Response {
        let route = "\(r.method) \(r.path)"
        let header = { (n: String) in r.headers.first { $0.key.lowercased() == n.lowercased() }?.value }
        let s = Sent(method: r.method, path: r.path, key: header("Idempotency-Key"), token: header("Authorization").map { String($0.dropFirst(7)) }, bytes: r.body, at: clock.continuous, build: header("Silicon-Build"))
        let answer: Answer = locked {
            sent.append(s)
            let before = wrong.count; inspect(s)
            if wrong.count > before { return .status(400, "badInput", ["detail": wrong.last!], [:]) }
            guard let match = answers.first(where: { route.hasPrefix($0.key) && !$0.value.isEmpty })?.key else { return .normal }
            return answers[match]!.removeFirst()
        }
        if case .offline = answer { throw Offline() }
        var response: Response = locked {
            switch answer {
            case .status(let status, let code, let more, let headers): return reply(status, body(status, code, more), headers)
            case .json(let status, let value): return reply(status, value)
            case .bytes(let status, let data): return Response(status: status, headers: headers(), body: data)
            default: return handle(s)
            }
        }
        if let gate = locked({ held.first { route.hasPrefix($0) } }) {
            // A request that the app gives up on ends at once, as in URLSession.
            let ticket = locked { counter += 1; return counter }
            await withTaskCancellationHandler {
                await withCheckedContinuation { c in locked { if held.contains(gate) && !Task.isCancelled { gates[gate, default: [:]][ticket] = c } else { c.resume() } } }
            } onCancel: { locked { gates[gate]?.removeValue(forKey: ticket)?.resume() } }
            try Task.checkCancellation()
        }
        if response.headers["X-Server-Time"] != nil { response.headers["X-Server-Time"] = locked { iso(now) } }
        if case .loseReply = answer { throw Offline() }
        return response
    }
    private func inspect(_ s: Sent) {
        guard let o = Contract.operation(s.method, s.path) else { wrong.append("\(s.route) is not in the contract"); return }
        if let name = o["body"] as? String { wrong += Contract.problems(name, s.body).map { "\(s.route): \($0)" } }
        if s.method == "POST", s.key == nil { wrong.append("\(s.route) has no Idempotency-Key") }
    }
    private func headers() -> [String: String] { ["Content-Type": "application/json", "X-Request-Id": "r\(sent.count)", "X-Server-Time": iso(now)] }
    private func reply(_ status: Int, _ value: Any, _ more: [String: String] = [:]) -> Response {
        Response(status: status, headers: headers().merging(more) { $1 }, body: Data(odd(value).utf8))
    }
    private func body(_ status: Int, _ code: String?, _ more: JSON) -> JSON {
        ["type": "https://silicon.example/problems/\(code ?? "none")", "title": code ?? "Problem", "status": status, "requestId": "r\(sent.count)", "code": code ?? "internalFault"].merging(more) { $1 }
    }
    private func fail(_ status: Int, _ code: String, _ more: JSON = [:]) -> Response { reply(status, body(status, code, more)) }
    private func fresh(_ prefix: String) -> String { counter += 1; return "\(prefix)-\(counter)" + String(repeating: "x", count: 40) }

    func create(_ id: String, linked: String? = nil, rules: String = "foundation.1") { locked { let c = catalogs[rules]!; saves[id] = Save(id: id, state: try! TestEngine.run([], from: nil, catalog: c).0, linked: linked, registered: now, catalog: c); if let linked { people[linked] = id } } }
    func reference(_ c: any Published) -> JSON { ["catalogId": c.catalogId, "digest": digest(try! canonical(c))] }
    func checkpoint(_ id: String, device: String = "elsewhere", state: MachineState? = nil) -> JSON {
        let s = saves[id]!
        var c: JSON = ["position": s.position, "catalog": reference(s.catalog), "state": json(state ?? s.state), "nextSequence": s.next[device] ?? 1, "streamId": "stream-\(id)-\(device)-\(s.generation)", "proof": "k1.\(s.checkpointId)-signature-\(String(repeating: "p", count: 24))"]
        if let a = s.anchor { c["anchor"] = iso(a) }
        return c
    }
    private func session(_ save: String, _ device: String, _ status: Int) -> Response {
        let access = fresh("access"), refresh = fresh("refresh")
        sessions = sessions.filter { $0.value.device != device }; sessions[access] = (save, device); refreshes[refresh] = (save, device)
        return reply(status, ["profileId": save, "deviceId": device, "sessionId": "session-\(device)", "linked": saves[save]!.linked != nil, "accessToken": access, "accessExpiresAt": iso(now + 900), "refreshToken": refresh, "refreshExpiresAt": iso(now + 2_592_000)] as JSON)
    }
    /// Another device plays and is confirmed.
    func playElsewhere(_ id: String, _ events: [TestEngine.Event]) {
        locked {
            var s = saves[id]!
            s.history[s.revision] = s.state
            s.state = try! TestEngine.run(events, from: s.state, catalog: s.catalog).0
            s.revision += 1; s.anchor = min(now, (s.anchor ?? now) + Double(events.map(\.deltaSeconds).reduce(0, +))); saves[id] = s
        }
    }
    /// Another device moves the save to other rules.
    func moveElsewhere(_ id: String, to c: any Published) throws {
        try locked {
            var s = saves[id]!; s.history[s.revision] = s.state; s.rules[s.revision] = s.catalog
            s.state = try TestEngine.run([], from: s.state, catalog: c).0; s.catalog = c; catalogs[c.catalogId] = c
            s.revision += 1; saves[id] = s
        }
    }
    func branch(_ id: String, _ device: String, _ state: MachineState, purchases: Int, rules: any Published = foundation) -> JSON {
        ["branchId": id, "deviceName": device, "state": json(state), "catalog": reference(rules), "purchaseCount": purchases, "eligible": true]
    }
    func conflict(_ save: String, _ n: Int, proposed: MachineState, purchases: Int, more: JSON = [:]) -> JSON {
        let s = saves[save]!
        return ["conflictId": "conflict-\(save)", "comparisonId": "comparison-\(n)", "comparedAt": iso(now), "rechecking": false, "expected": s.position, "common": ["generation": s.generation, "revision": max(0, s.revision - 1), "checkpointId": "cp-common"],
         "cloud": branch("cloud", "Other iPad", s.state, purchases: 1), "proposed": branch("proposed", "Test iPhone", proposed, purchases: purchases),
         "choices": ["cloud", "proposed"], "claimedSeconds": 0, "lastSyncAt": iso(s.anchor ?? now), "reason": "divergence"].merging(more) { $1 }
    }

    private func handle(_ s: Sent) -> Response {
        let path = s.path.split(separator: "?")[0], parts = path.split(separator: "/").map(String.init)
        switch "\(s.method) \(path)" {
        case "GET /v1/bootstrap":
            return reply(200, (["serverTime": iso(now), "active": reference(foundation), "migratesFrom": [String](), "minimumBuild": 1, "policyRevision": 1, "ranked": false, "commerce": false] as JSON).merging(syncSeconds.map { ["syncSeconds": $0] } ?? [:]) { $1 }.merging(bootstrap) { $1 })
        case "POST /v1/guests":
            guard catalogs[s.body["catalogId"] as! String] != nil else { return fail(409, "unsupportedVersion", ["catalogId": "foundation.1"]) }
            let id = "guest-\(saves.count + 1)"; create(id, rules: s.body["catalogId"] as! String); return session(id, fresh("device").prefix(12) + id, 201)
        case "POST /v1/apple/challenges": return reply(201, ["challengeId": fresh("challenge"), "nonce": fresh("nonce"), "expiresAt": iso(now + 300)])
        case "POST /v1/apple/sign-in":
            let person = s.body["identityToken"] as! String
            if people[person] == nil { create("apple-\(person)", linked: person) }
            return session(people[person]!, "device-\(person)-\(s.body["installationId"]!)", 200)
        case "POST /v1/sessions/refresh":
            guard let r = refreshes.removeValue(forKey: s.body["refreshToken"] as! String) else { return fail(401, "unauthorized") }
            return session(r.save, r.device, 200)
        case let x where x.hasPrefix("GET /v1/catalogs/"):
            guard let c = catalogs[parts[2]] else { return fail(404, "notFound") }
            return Response(status: 200, headers: headers(), body: try! canonical(c))
        case "POST /v1/account/deletion" where outcomes[s.key!] != nil: return reply(202, ["deletionId": "deletion-1", "acceptedAt": iso(now)])
        case let x where x.hasPrefix("GET /v1/deletions/"): return reply(200, ["status": "purging", "updatedAt": iso(now)])
        default: break
        }
        guard let me = s.token.flatMap({ sessions[$0] }), var save = saves[me.save] else { return fail(401, "unauthorized") }
        defer { saves[me.save] = save }
        switch "\(s.method) \(path)" {
        case "POST /v1/apple/link":
            let person = s.body["identityToken"] as! String
            if people[person] != nil { return fail(409, "accountExists") }
            save.linked = person; people[person] = save.id; saves[save.id] = save
            return session(save.id, me.device, 200)
        case "POST /v1/sessions/session-\(me.device)/revoke":
            sessions = sessions.filter { $0.value.device != me.device }; refreshes = refreshes.filter { $0.value.device != me.device }
            return reply(200, ["jobId": "job-revoke", "status": "succeeded"])
        case "POST /v1/apple/reauthenticate": return reply(200, ["deletionProof": fresh("proof"), "expiresAt": iso(now + 300)])
        case "POST /v1/account/deletion": outcomes[s.key!] = s.bytes; revoke(save.id); return reply(202, ["deletionId": "deletion-1", "acceptedAt": iso(now)])
        case "GET /v1/sync" where onHold: return fail(409, "recoveryHold")
        // Like the server, a save of rule 5 goes only to a build that can read it.
        case "GET /v1/sync" where save.state.stateVersion > 4 && (s.build.flatMap { Int($0) } ?? 0) < save.catalog.minimumBuild:
            return fail(409, "unsupportedVersion", ["requiredBuild": save.catalog.minimumBuild])
        case "GET /v1/sync":
            var r: JSON = ["head": checkpoint(save.id, device: me.device), "serverTime": iso(now), "benefits": [Any](), "conflicts": save.conflicts, "uploads": [String]()]
            if let f = save.recoveredFrom { r["recoveredFrom"] = f }
            return reply(200, r)
        case "GET /v1/recovery": return reply(200, (["updatedAt": iso(now)] as JSON).merging(recovery) { $1 })
        case "POST /v1/recovery/evidence": evidence.append(s.body); return reply(202, ["jobId": "job-evidence", "status": "queued"])
        case "POST /v1/recovery/restore": recovery = ["status": "published"]; onHold = false; save.generation += 1; save.revision = 1; save.anchor = now; return reply(200, ["jobId": "job-restore", "status": "succeeded", "position": save.position])
        case "POST /v1/saves/import":
            let c = s.body["checkpoint"] as! JSON
            save.state = decode(MachineState.self, c["state"]!); save.revision = 1; save.anchor = date(c["anchor"]); saves[save.id] = save
            return reply(200, checkpoint(save.id, device: me.device))
        case "POST /v1/migrations":
            save.history[save.revision] = save.state; save.rules[save.revision] = save.catalog
            let before = save.catalog; save.catalog = catalogs[(s.body["target"] as! JSON)["catalogId"] as! String]!; save.state.repeatCeiling = nil
            // Up to rule 4 a plan needs every project to stay the same, and from rule 5 on only its own. The move to fixed prices keeps it.
            let projects = { (c: any Published) -> [[String]]? in ((c as? NetworksCatalog)?.research ?? (c as? SkillsCatalog)?.research)?.map { [$0.feature, $0.baseCost, "\($0.costPower) \($0.limit)"] } }, own = save.state.plan?.order ?? []
            let same = if (before is SkillsCatalog || (before as? NetworksCatalog).map { $0.ruleVersion < 6 } == true) && (save.catalog as? NetworksCatalog).map({ $0.ruleVersion > 5 }) == true { true } else if let a = projects(before), let b = projects(save.catalog) { save.catalog is NetworksCatalog ? a.filter { own.contains($0[0]) } == b.filter { own.contains($0[0]) } : a == b } else { false }
            if !same { save.state.plan = nil }
            guard let moved = try? TestEngine.run([], from: save.state, catalog: save.catalog).0 else { return fail(409, "unsupportedVersion") }
            save.state = moved; save.revision += 1; saves[save.id] = save
            return reply(200, checkpoint(save.id, device: me.device))
        case "GET /v1/ranking":
            let shown = own["status"] as? String == "shown", all = ahead + behind + (shown ? 1 : 0), place = ahead + 1
            let from = min(place - 2, all - 3), places = !shown || place < 7 ? Array(1...max(1, min(7, all))) : [1, 2, 3] + Array(from...min(all, from + 3))
            return reply(200, ["players": all, "entries": all == 0 ? [] : places.map(ranked), "own": standing])
        case "GET /v1/ranking/top": return reply(200, ["entries": (1...max(1, min(100, ahead + behind + 1))).map(ranked)])
        case "POST /v1/ranking/entry":
            if let old = s.body["anotherThan"] as? String, old == own["name"] as? String { own["name"] = "Copper Comet \(sent.count)" }
            if let p = s.body["portrait"] { own["portrait"] = p }
            if let hidden = s.body["hidden"] as? Bool { own["status"] = hidden ? "hidden" : "shown" }
            return reply(200, standing)
        case "GET /v1/archives": return reply(200, ["items": save.archives])
        case let x where x.hasPrefix("POST /v1/archives/"): save.generation += 1; return reply(200, ["jobId": "job-archive", "status": "succeeded", "position": save.position])
        case "GET /v1/conflicts/\(save.conflicts.first ?? "none")": return reply(200, conflicts[save.conflicts[0]]!.merging(undecided ? ["choices": [String]()] : [:]) { $1 })
        case let x where x.hasPrefix("POST /v1/conflicts/"):
            guard save.conflicts.contains(parts[2]) else { return fail(409, "staleComparison") }
            let mine = s.body["choice"] as? String != "cloud"
            if mine { save.state = decode(MachineState.self, (conflicts[parts[2]]!["proposed"] as! JSON)["state"]!) }
            save.conflicts = []; save.generation += 1; save.revision = 0; saves[save.id] = save
            for (id, body) in outcomes {
                guard var o = try? JSONSerialization.jsonObject(with: body) as? JSON, o["conflictId"] as? String == parts[2] else { continue }
                o["status"] = mine ? "committed" : "archived"; if mine { o["head"] = checkpoint(save.id, device: me.device); o["trimmedSeconds"] = 0 }
                outcomes[id] = Data(odd(o).utf8)
            }
            return reply(200, ["jobId": "job-choice", "status": "succeeded", "position": save.position])
        case let x where x.hasPrefix("GET /v1/replays/"):
            guard let r = outcomes[parts[2]] else { return fail(404, "notFound") }
            return Response(status: 200, headers: headers(), body: r)
        case let x where x.hasPrefix("GET /v1/jobs/"): return reply(200, ["jobId": parts[2], "status": "succeeded", "position": save.position])
        case "POST /v1/replays": return replay(s, &save, me.device)
        default: return fail(404, "notFound")
        }
    }
    private func replay(_ s: Sent, _ save: inout Save, _ device: String) -> Response {
        let b = s.body, id = b["uploadId"] as! String, index = b["chunkIndex"] as! Int
        if let done = outcomes[id] { return Response(status: 200, headers: headers(), body: done) }
        if save.anchor == nil, save.revision == 0, (b["base"] as! JSON)["revision"] as! Int == 0, index == 0 {
            let proven = b["appTransaction"] != nil && b["deviceVerificationId"] != nil && acceptsProof
            guard b["startedAt"] != nil, proven || b["limitToRegistration"] as? Bool == true else { return fail(409, "downloadProofRequired", namesRegistration ? ["registeredAt": iso(save.registered)] : [:]) }
            if !proven, let start = date(b["startedAt"]), start < save.registered { removed = Int(save.registered.timeIntervalSince(start).rounded(.up)); limited = true }
        }
        if onHold { return evidence.isEmpty ? fail(409, "recoveryHold") : reply(202, ["uploadId": id, "nextChunk": index + 1, "status": "held"]) }
        var chunks = uploads[id] ?? []
        if index == chunks.count { chunks.append(b["events"] as! [JSON]) }
        uploads[id] = chunks
        guard b["final"] as! Bool else { return reply(202, ["uploadId": id, "nextChunk": chunks.count, "status": "receiving"]) }
        let raw = chunks.flatMap { $0 }, events = raw.map { decode(TestEngine.Event.self, $0) }, base = b["base"] as! JSON
        var expected = save.next[device] ?? 1
        for e in raw { if e["sequence"] as! Int != expected { return fail(409, "gap", ["expectedSequence": expected]) }; expected += 1 }
        // Like the server, time without a decision joins whatever another device confirmed meanwhile.
        let position = base["revision"] as! Int, current = position == save.revision || events.allSatisfy { $0.action.kind == "wait" }
        let from = current ? save.state : save.history[position]
        // Play on earlier rules is confirmed with them and moves afterwards, if nothing but the move has happened meanwhile.
        let before = current ? nil : save.rules[position], moved = before != nil && position + 1 == save.revision, rules = before ?? save.catalog
        if !current, b["catalogId"] as? String != rules.catalogId { return fail(422, "illegalAction", ["eventIndex": 0, "uploadId": id]) }
        guard base["generation"] as! Int == save.generation, let from else { return reply(200, ["uploadId": id, "nextChunk": chunks.count, "status": "held", "retryReason": "unknownBase"]) }
        // From an older base, this device's own confirmed events since then come first.
        let earlier = current ? [] : save.log.filter { $0.device == device && $0.revision > base["revision"] as! Int }.map(\.event)
        guard var after = try? TestEngine.run(earlier + events, from: from, catalog: rules).0 else { return fail(422, "illegalAction", ["eventIndex": 0, "uploadId": id]) }
        if before != nil { after = try! TestEngine.run([], from: after, catalog: save.catalog).0 }
        save.next[device] = expected
        let result: JSON
        if current || moved {
            save.history[save.revision] = save.state
            save.state = after; adjust?(&save.state); adjust = nil; save.revision += 1; save.anchor = (save.anchor ?? date(b["startedAt"]) ?? now) + Double(events.map(\.deltaSeconds).reduce(0, +) - removed); save.log += events.map { (save.revision, device, $0) }; saves[save.id] = save
            known.formUnion(events.map(\.eventId))
            result = ["uploadId": id, "nextChunk": chunks.count, "status": "committed", "head": checkpoint(save.id, device: device), "trimmedSeconds": removed]; removed = 0
        } else {
            save.conflicts = ["conflict-\(save.id)"]
            conflicts["conflict-\(save.id)"] = conflict(save.id, conflicts.count + 1, proposed: after, purchases: events.filter { $0.action.kind == "buy" }.count)
            result = ["uploadId": id, "nextChunk": chunks.count, "status": "review", "conflictId": "conflict-\(save.id)"]
        }
        outcomes[id] = Data(odd(result).utf8)
        return Response(status: 200, headers: headers(), body: outcomes[id]!)
    }
}
