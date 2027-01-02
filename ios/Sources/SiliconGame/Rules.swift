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
    /// Levels are a number up to rule 4 and text from rule 5 on.
    struct Levels: Codable, Sendable, Equatable { var count: String, text: Bool
        init(_ count: String, text: Bool) { self.count = count; self.text = text }
        init(from decoder: any Decoder) throws { let c = try decoder.singleValueContainer(); if let n = try? c.decode(Int.self) { self.init(String(n), text: false) } else { self.init(try c.decode(String.self), text: true) } }
        func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); if !text, let n = Int(count) { try c.encode(n) } else { try c.encode(count) } }
    }
    var kind: String, item: String? = nil, quotedCost: String? = nil, ceiling: String? = nil, levels: Levels? = nil, order: [String]? = nil, quotedInsights: Int? = nil, skills: [String]? = nil, orders: OrderSettings? = nil, on: Bool? = nil, companion: String? = nil
    /// The pair for the next universe, and the number of the universe that it is for.
    var laws: [String]? = nil, number: Int? = nil
    static let wait = Move(kind: "wait")
    var decides: Bool { kind != "wait" }
    /// A highest price above every price that a project can have under these rules, with room for the stages that multiply it up to rule 5.
    // @spec CLI-LAB-014
    static func unlimited(_ rule: Int) -> String { "1" + String(repeating: "0", count: rule > 7 ? 1000 : rule > 1 ? 200 : 15) }
    /// The same decision in the form of these rules.
    // @spec CLI-SYNC-036
    // @spec CLI-SYNC-037
    func written(for rules: Rules) -> Move { var m = self; if let n = levels, n.text != rules.countsInText { m.levels = rules.levels(n.count) }; return m }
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
            /// One bonus up to rule 4, and one for each effect from rule 5 on.
            struct Grown: Decodable { var item: String, bonuses: [Int]
                private enum Key: String, CodingKey { case item, bonus, bonuses }
                init(from decoder: any Decoder) throws { let c = try decoder.container(keyedBy: Key.self); item = try c.decode(String.self, forKey: .item); bonuses = try c.decodeIfPresent([Int].self, forKey: .bonuses) ?? [c.decode(Int.self, forKey: .bonus)] }
            }
            /// How many jobs can run at once, and the factors of their pay and their speed in millionths.
            struct Tasks: Decodable, Equatable { var slots: Int, pay: Int, work: Int }
            var away: Away, overclock: Overclock, partPrices: Int, researchTime: Int, growing: [Grown], tasks: Tasks?
            /// How many projects can run at once. Only from rule 4 on.
            var labs: Int?
            /// The points of every companion of the rules, also of one that is still to come. Only from rule 7 on.
            var companions: [Grown]?
            /// Every open outpost: its factor for production in millionths, the points of its leader, and the longest time until it climbs, unless it has finished for now. Only from rule 8 on.
            struct Outpost: Decodable, Equatable { var item: String, climbed: Int, factor: Int, points: [Int], seconds: Int? }
            var outposts: [Outpost]?
            /// What every law gives in millionths, the universes that run with the seconds they still need at normal production, and the one that begins next. Only from rule 9 on.
            struct Gift: Decodable, Equatable { var item: String, factor: String }
            struct World: Decodable, Equatable { var laws: [String], number: Int, star: Int, size: String, done: String, seconds: Int? }
            struct Ahead: Decodable, Equatable { var laws: [String], number: Int, star: Int, size: String }
            struct Universes: Decodable, Equatable { var gifts: [Gift], places: Int, running: [World], next: Ahead? }
            var universes: Universes?
            /// The points by which the running Overclock has grown, with the skill for it. From rule 10 on.
            var burn: Int?
            /// What a goal of today pays and what every prize of the week is worth, in thousandths. From rule 11 on.
            struct Daily: Decodable, Equatable { var pays: String, prizes: [MachineState.Networks.Daily.Prize] }
            var daily: Daily?
            /// What each kind of reward of the present season would pay now. Cycles are in thousandths. From rule 12 on.
            struct Pass: Decodable, Equatable {
                struct Pay: Decodable, Equatable { var seconds: Int?, steps: Int?, cycles: String?, insights: Int? }
                var pays: [Pay]
                func now(_ r: NetworksCatalog.Pass.Reward) -> Pay? { pays.first { $0.seconds == r.seconds && $0.steps == r.steps } }
            }
            var pass: Pass?
            func bonus(_ design: Item) -> Int { growing.first { $0.item == design.rawValue }?.bonuses.max() ?? 0 }
        }
        var reason: String? = nil, price: String? = nil, rates: Rates? = nil, limiting: [Item]? = nil, present: Output? = nil, most: String? = nil, seconds: Int? = nil, insights: Int? = nil
        /// What a job pays with every bonus, in thousandths of a Cycle or of a second.
        var pay: String? = nil
        /// Whom a job trains and how much, from rule 7 on.
        var companion: String? = nil, lessons: Int? = nil
        /// The outpost that a job would push ahead, from rule 8 on.
        var outpost: String? = nil
        /// From rule 10 on: the parts that come free, the Cycles of one gift, in thousandths, and what an order would buy.
        var free: String? = nil, gift: String? = nil, buys: [Effect]? = nil
        /// Only from rule 3 on: the same values before and after the action.
        var before: Extra? = nil, after: Extra? = nil
        private enum Key: String, CodingKey { case reason, price, rates, limiting, present, most, seconds, insights, growing, pay, companion, lessons, outpost, free, gift, buys }
        init() {}
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            reason = try c.decodeIfPresent(String.self, forKey: .reason); price = try c.decodeIfPresent(String.self, forKey: .price); rates = try c.decodeIfPresent(Rates.self, forKey: .rates)
            limiting = try c.decodeIfPresent([Item].self, forKey: .limiting); present = try c.decodeIfPresent(Output.self, forKey: .present)
            most = try (try? c.decodeIfPresent(Int.self, forKey: .most)).map { $0.map(String.init) } ?? c.decode(String.self, forKey: .most); pay = try c.decodeIfPresent(String.self, forKey: .pay); seconds = try c.decodeIfPresent(Int.self, forKey: .seconds); insights = try c.decodeIfPresent(Int.self, forKey: .insights)
            companion = try c.decodeIfPresent(String.self, forKey: .companion); lessons = try c.decodeIfPresent(Int.self, forKey: .lessons); outpost = try c.decodeIfPresent(String.self, forKey: .outpost)
            free = try c.decodeIfPresent(String.self, forKey: .free); gift = try c.decodeIfPresent(String.self, forKey: .gift); buys = try c.decodeIfPresent([Effect].self, forKey: .buys)
            if c.contains(.growing) { after = try Extra(from: decoder); before = try c.decode(Extra.self, forKey: .present) }
        }
    }
    private struct Answer: Decodable { var result: String, state: MachineState?, reason: String?, cause: String?, effects: [Effect]? }
    /// `levels` counts what an automatic order bought, and `bought` the same from rule 5 on. A finished job names the Cycles or seconds that it paid.
    struct Effect: Decodable { var kind: String, sourceId: String, targetId: String, level: Int?, cyclesDelta: String?, levels: Int?, bought: String?, cyclesMilli: String?, labSeconds: Int?, insights: Int?, companion: String?, lessons: Int?, outpost: String?, push: Int?, laws: [String]?
        /// The parts that came with a purchase without being paid for, from rule 10 on.
        var free: String?
    }
    let engine: any SimulationEngine, catalog: Rulebook, text: String
    var countsInText: Bool { catalog.ruleVersion > 4 }
    func levels(_ count: String) -> Move.Levels { .init(count, text: countsInText) }
    func levels(_ count: Int) -> Move.Levels { levels(String(count)) }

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
            // Every rule version allows a number of digits of its own. The prices of rules 8 and 9 stay below their own limits of 1,024 and 4,096.
            // @spec CLI-UI-139
            for digits in state.stateVersion < 2 ? [15, 60, 250] : state.stateVersion < 5 ? [60, 250] : state.stateVersion < 8 ? [120, 250] : state.stateVersion < 9 ? [120, 250, 1000] : [120, 250, 1000, 4000] {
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
    /// As far as an Int holds it, with room for sums.
    static func whole(_ a: String) -> Int { a.count > 17 ? 100_000_000_000_000_000 : Int(a) ?? 0 }
    static func least(_ a: String, _ b: String) -> String { atLeast(a, b) ? b : a }
    static func plus(_ a: String, _ b: String) -> String {
        var out: [UInt8] = [], carry: UInt8 = 0, x = Array(a.utf8), y = Array(b.utf8)
        while !x.isEmpty || !y.isEmpty || carry > 0 { let d = (x.popLast() ?? 48) - 48 + (y.popLast() ?? 48) - 48 + carry; out.append(48 + d % 10); carry = d / 10 }
        return trim(String(decoding: out.reversed(), as: UTF8.self))
    }
    /// How many times `b` goes into `a`, rounded up. Nil if that is more than a phone will ever count.
    static func over(_ a: String, _ b: String) -> Int? {
        guard b != "0" else { return nil }
        guard a != "0", case let share = ratio(a, b), share < 1e12 else { return a == "0" ? 0 : nil }
        var n = max(1, Int(share.rounded(.up)))
        while n > 1, atLeast(times(b, n - 1), a) { n -= 1 }
        while !atLeast(times(b, n), a) { n += 1 }
        return n
    }
    /// The leading digits as a number, and how many follow them. This holds for numbers of any length.
    private static func lead(_ a: String) -> (Double, Int) { let head = a.prefix(17); return (Double(head) ?? 0, a.count - head.count) }
    /// `a` divided by `b`, for drawing and for times.
    // @spec CLI-UI-139
    static func ratio(_ a: String, _ b: String) -> Double { let (x, p) = lead(a), (y, q) = lead(b); return x == 0 ? 0 : x / max(1, y) * pow(10, Double(p - q)) }
    /// The part of `whole` that is done, from 0 to 1.
    static func share(_ done: String, of whole: String) -> Double { min(1, ratio(done, whole)) }
    /// The natural logarithm, and 0 for nothing.
    static func log(_ a: String) -> Double { let (x, p) = lead(a); return Foundation.log(max(1, x)) + Double(p) * Foundation.log(10) }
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
