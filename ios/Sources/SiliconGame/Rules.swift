import Foundation
import SiliconEngine

/// The engine built for this device. It must return the same bytes as the Worker's.
public func shippedEngine() throws -> any SimulationEngine {
    guard silicon_abi() == 1 else { throw EngineFailure(cause: "This app does not know engine version \(silicon_abi())") }
    return RustEngine()
}
struct EngineFailure: Error { var cause: String }

/// Copies every answer out of the engine's memory, so nothing outside this type handles its pointers.
private struct RustEngine: SimulationEngine {
    func describe() throws -> Data { try take(silicon_describe()) }
    func evaluate(_ input: Data) throws -> Data { try input.withUnsafeBytes { try take(silicon_evaluate($0.baseAddress!.assumingMemoryBound(to: UInt8.self), $0.count)) } }
    func quote(_ input: Data) throws -> Data { try input.withUnsafeBytes { try take(silicon_quote($0.baseAddress!.assumingMemoryBound(to: UInt8.self), $0.count)) } }
    private func take(_ answer: UnsafeMutablePointer<UInt8>?) throws -> Data {
        guard let answer else { throw EngineFailure(cause: "The engine stopped") }
        defer { silicon_release_answer(answer) }
        let length = (0..<4).reduce(0) { $0 | Int(answer[$1]) << (8 * $1) }
        return Data(bytes: answer + 4, count: length)
    }
}

/// A decision or a stretch of time, as the engine and the server read it.
struct Move: Codable, Sendable, Equatable {
    var kind: String, item: String? = nil, quotedCost: String? = nil, ceiling: String? = nil, levels: Int? = nil, order: [String]? = nil, quotedInsights: Int? = nil, skills: [String]? = nil, orders: OrderSettings? = nil
    static let wait = Move(kind: "wait")
    var decides: Bool { kind != "wait" }
}
struct Entry: Codable, Sendable, Equatable { var eventId: String, deltaSeconds: Int, activity: String, action: Move }

/// One catalog and the engine that runs it. Every amount, price and rate in the app comes from here.
// @spec CLI-PLAY-006
struct Rules: Sendable {
    enum Run { case complete(MachineState), refused(String) }
    /// `present` is the machine before the action and the rest the machine after it. Rule 1 names what limits production, rule 2 what each part makes.
    struct Quote: Decodable {
        struct Rates: Decodable, Equatable { var operationsMilli: String, cyclesMilli: String }
        struct Share: Decodable { var item: Item, bps: Int }
        struct Output: Decodable { var rates: Rates, shares: [Share] }
        /// Everything that entries of rules 3 and 4 can change besides production. Prices and research time are what is left of them, in millionths.
        struct Extra: Decodable {
            struct Away: Decodable, Equatable { var rates: Rates, seconds: Int }
            struct Overclock: Decodable, Equatable { var seconds: Int, cyclesBps: Int, opsBps: Int }
            struct Grown: Decodable { var item: String, bonus: Int }
            var away: Away, overclock: Overclock, partPrices: Int, researchTime: Int, growing: [Grown]
            /// How many projects can run at once. Only from rule 4 on.
            var labs: Int?
            func bonus(_ design: Item) -> Int { growing.first { $0.item == design.rawValue }?.bonus ?? 0 }
        }
        var reason: String? = nil, price: String? = nil, rates: Rates? = nil, limiting: [Item]? = nil, present: Output? = nil, most: Int? = nil, seconds: Int? = nil, insights: Int? = nil
        /// Only from rule 3 on: the same values before and after the action.
        var before: Extra? = nil, after: Extra? = nil
        private enum Key: String, CodingKey { case reason, price, rates, limiting, present, most, seconds, insights, growing }
        init() {}
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            reason = try c.decodeIfPresent(String.self, forKey: .reason); price = try c.decodeIfPresent(String.self, forKey: .price); rates = try c.decodeIfPresent(Rates.self, forKey: .rates)
            limiting = try c.decodeIfPresent([Item].self, forKey: .limiting); present = try c.decodeIfPresent(Output.self, forKey: .present)
            most = try c.decodeIfPresent(Int.self, forKey: .most); seconds = try c.decodeIfPresent(Int.self, forKey: .seconds); insights = try c.decodeIfPresent(Int.self, forKey: .insights)
            if c.contains(.growing) { after = try Extra(from: decoder); before = try c.decode(Extra.self, forKey: .present) }
        }
    }
    private struct Answer: Decodable { var result: String, state: MachineState?, reason: String?, cause: String?, effects: [Effect]? }
    /// `levels` counts what an automatic order bought.
    struct Effect: Decodable { var kind: String, sourceId: String, targetId: String, level: Int?, cyclesDelta: String?, levels: Int? }
    let engine: any SimulationEngine, catalog: Rulebook, text: String

    init(engine: any SimulationEngine, catalog data: Data) throws {
        self.engine = engine; catalog = try JSONDecoder().decode(Rulebook.self, from: data); text = String(decoding: data, as: UTF8.self)
    }
    /// The machine after a history and what happened in it, without when. The server compares two histories in the same way. Nil if one decision is refused.
    // @spec CLI-SYNC-028
    func outcomes(_ state: MachineState, _ entries: [Entry]) throws -> (state: MachineState, events: [String])? {
        var events: [String] = []
        guard case .complete(let end) = try run(state, entries, { events.append("\($0.kind) \($0.sourceId) \($0.targetId) \($0.level ?? 0) \($0.cyclesDelta ?? "")") }) else { return nil }
        return (end, events)
    }
    /// Leave out `state` to create a new machine.
    func run(_ state: MachineState?, _ entries: [Entry] = []) throws -> Run { try run(state, entries, { _ in }) }
    func run(_ state: MachineState?, _ entries: [Entry], _ happened: (Effect) -> Void) throws -> Run {
        // A very long history is split, because one engine input has a size limit.
        if entries.count > 2000 {
            let first = try run(state, Array(entries.prefix(2000)), happened)
            guard case .complete(let half) = first else { return first }
            return try run(half, Array(entries.dropFirst(2000)), happened)
        }
        let start = state?.tick ?? 0, end = start + entries.reduce(0) { $0 + $1.deltaSeconds }, events = try compact(entries), machine = try state.map { ",\"state\":\(try compact($0))" } ?? ""
        var continuation = ""
        while true {
            let input = "{\"catalog\":\(text),\"context\":{\"eventAllowance\":100000,\"initialTick\":\(start),\"mode\":\"solo\",\"targetTick\":\(end)}\(continuation),\"events\":\(events)\(machine)}"
            let output = try engine.evaluate(Data(input.utf8)), answer = try JSONDecoder().decode(Answer.self, from: output)
            answer.effects?.forEach(happened)
            switch answer.result {
            case "complete": return .complete(answer.state!)
            case "reject": return .refused(answer.reason!)
            case "yield": continuation = ",\"continuation\":" + String(decoding: rawField("continuation", in: output)!, as: UTF8.self)
            default: throw EngineFailure(cause: answer.cause ?? answer.result)
            }
        }
    }
    func quote(_ state: MachineState, _ move: Move) throws -> Quote { try asking(state).quote(move) }
    func offer(_ state: MachineState, _ move: Move) throws -> Quote { try asking(state).offer(move) }
    func asking(_ state: MachineState) throws -> Asked { Asked(rules: self, state: state, text: try compact(state)) }
    /// One machine and any number of questions about it. Writing the machine down takes longer than an answer, so it happens once.
    // @spec CLI-BUY-027
    struct Asked {
        let rules: Rules, state: MachineState, text: String
        func quote(_ move: Move) throws -> Quote { try ask(move, text) }
        /// The price and the rate afterwards, also when the player cannot pay yet. Neither depends on the balance.
        func offer(_ move: Move) throws -> Quote {
            let field = text.range(of: "\"cycles\":\"\(state.cycles)\"")!
            var answer = Quote()
            for digits in state.stateVersion < 2 ? [15, 60, 250] : [60, 250] {
                answer = try ask(move, text.replacingCharacters(in: field, with: "\"cycles\":\"\(String(repeating: "9", count: digits))\""))
                if answer.reason != "insufficientCycles" { break }
            }
            return answer
        }
        private func ask(_ move: Move, _ state: String) throws -> Quote {
            try JSONDecoder().decode(Quote.self, from: rules.engine.quote(Data("{\"action\":\(try compact(move)),\"catalog\":\(rules.text),\"state\":\(state)}".utf8)))
        }
    }
    /// What a machine makes now and what each part adds to it, from rule 2 on. A quote answers that only for an allowed action, and starting a cooled Overclock always is one.
    func present(_ state: MachineState) throws -> (output: Quote.Output, extra: Quote.Extra?) {
        var cool = state; cool.cooldownUntil = 0
        let q = try quote(cool, Move(kind: "overclock"))
        guard let now = q.present else { throw EngineFailure(cause: "no present rates") }
        return (now, q.before)
    }
    /// How many times larger the numbers of a machine become when it moves to these rules, because its goal rose.
    // @spec CLI-UI-104, CAT-MIG-022
    func growth(_ old: MachineState) throws -> Int? {
        var factor: Int?
        _ = try run(old, []) { if $0.kind == "goal" { factor = $0.level } }
        return factor
    }
    /// Production in one second from now, in thousandths.
    func rate(_ state: MachineState) throws -> String {
        guard case .complete(let next) = try run(state, [Entry(eventId: "rate", deltaSeconds: 1, activity: "active", action: .wait)]) else { return "0" }
        let whole = { (s: MachineState) in Digits.trim(s.operations + String(format: "%03d", s.opsRemainder)) }
        return Digits.subtract(whole(next), whole(state))
    }
}

/// Exact arithmetic on the engine's decimal strings, for showing differences.
enum Digits {
    static func trim(_ a: String) -> String { let t = a.drop { $0 == "0" }; return t.isEmpty ? "0" : String(t) }
    static func atLeast(_ a: String, _ b: String) -> Bool { a.count == b.count ? a >= b : a.count > b.count }
    /// Zero when `b` is larger.
    static func subtract(_ a: String, _ b: String) -> String {
        guard atLeast(a, b) else { return "0" }
        var out = Array(a.utf8), borrow = 0, small = Array(b.utf8)
        small = Array(repeating: 48, count: out.count - small.count) + small
        for i in out.indices.reversed() { var d = Int(out[i]) - Int(small[i]) - borrow; borrow = d < 0 ? 1 : 0; d += borrow * 10; out[i] = UInt8(48 + d) }
        return trim(String(decoding: out, as: UTF8.self))
    }
    static func times(_ a: String, _ n: Int) -> String {
        var out: [UInt8] = [], carry = 0
        for d in a.utf8.reversed() { let v = (Int(d) - 48) * n + carry; out.append(UInt8(48 + v % 10)); carry = v / 10 }
        while carry > 0 { out.append(UInt8(48 + carry % 10)); carry /= 10 }
        return trim(String(decoding: out.reversed(), as: UTF8.self))
    }
}

/// JSON with sorted keys and no spaces. The engine requires this form.
func compact(_ value: some Encodable) throws -> String {
    let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return String(decoding: try e.encode(value), as: UTF8.self)
}
/// The exact bytes of one field of a valid JSON object, so a signed value can be kept and returned as it was sent.
func rawField(_ name: String, in data: Data) -> Data? {
    let b = [UInt8](data); var i = 0
    func space() { while i < b.count, b[i] <= 32 { i += 1 } }
    func string() -> String { let start = i + 1; i = start; while i < b.count, b[i] != 34 { i += b[i] == 92 ? 2 : 1 }; i += 1; return String(decoding: b[start..<min(i - 1, b.count)], as: UTF8.self) }
    func value() {
        guard i < b.count else { return }
        if b[i] == 34 { _ = string() } else if b[i] == 123 || b[i] == 91 {
            var depth = 0
            repeat {
                if b[i] == 34 { _ = string(); continue }
                if b[i] == 123 || b[i] == 91 { depth += 1 } else if b[i] == 125 || b[i] == 93 { depth -= 1 }
                i += 1
            } while depth > 0 && i < b.count
        } else { while i < b.count, b[i] > 32, b[i] != 44, b[i] != 125, b[i] != 93 { i += 1 } }
    }
    space(); guard i < b.count, b[i] == 123 else { return nil }
    i += 1
    while true {
        space(); guard i < b.count, b[i] == 34 else { return nil }
        let key = string(); space(); i += 1; space()
        let start = i; value()
        if key == name { return Data(b[start..<i]) }
        space(); guard i < b.count, b[i] == 44 else { return nil }
        i += 1
    }
}
