import Foundation

// Small worlds that grow with Operations, as plain data. The engine gives every amount and factor, and the catalog the names.

/// How far a universe has come. It follows from the share of its amount alone, and each age adds something to the picture of its world.
public enum Age: Int, Sendable, CaseIterable, Comparable {
    case dust, life, fire, cities, electricity, computers
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    /// Each age begins at one part in ten to this power of the whole amount, and the bar before the first one at 10^-15.
    private static let zeros = [15, 12, 9, 6, 4, 2, 0]
    /// What comes after this age. The last word is the end of the universe.
    var next: String { ["Life", "Fire", "Cities", "Electricity", "Computers", "Complete"][rawValue] }
    /// What the next age needs of an amount.
    func goal(_ size: String) -> String { let cut = Self.zeros[rawValue + 1]; return size.count > cut ? String(size.dropLast(cut)) : "1" }
    /// The age, and the part of its way that is done, counted in zeros.
    // @spec CLI-UNI-006
    static func of(_ done: String, _ size: String) -> (age: Age, share: Double) {
        let age = allCases.last { $0 == .dust || Digits.atLeast(done, Self(rawValue: $0.rawValue - 1)!.goal(size)) }!
        guard done != "0" else { return (age, 0) }
        let zeros = (Digits.log(size) - Digits.log(done)) / log(10), from = Double(Self.zeros[age.rawValue]), to = Double(Self.zeros[age.rawValue + 1])
        return (age, min(1, max(0, (from - zeros) / (from - to))))
    }
}
/// One of the six points of the star. `done` counts its complete lines in this star, `hearts` the full stars given to it, and `opens` is the stage that opens it while it is closed.
public struct LawPoint: Sendable, Equatable { public var item: Item, name: String, gift: String, done: Int, hearts: Int, opens: String?, runs: Bool, spoken: String
    public var full: Bool { done == NetworksCatalog.Universes.own }
}
/// The line between two points, by their places in the star.
public struct StarLine: Sendable, Equatable {
    public enum Look: Sendable, Equatable { case open, runs(Double), complete }
    public var from: Int, to: Int, look: Look
}
/// A universe that runs. `text` is its next age with the time until then, and `words` belong to its world.
public struct UniverseRow: Sendable, Equatable { public var number: Int, star: Int, laws: [Face], age: Age, share: Double, seconds: Int?, text: String, factor: String, words: String, globe: Globe, spoken: String
    public var name: String { laws.map(\.name).joined(separator: " + ") }
}
/// The universe that begins next. `star` is on while it only comes with the next star.
public struct NextUniverse: Sendable, Equatable { public var laws: [Item], number: Int, factor: String, star: Bool }
/// What a full star would do for one law.
public struct Heart: Sendable, Equatable { public var item: Item, name: String, gift: String, was: String, now: String, spoken: String }
/// A star that waits for a choice.
public struct FullStar: Sendable, Equatable { public var number: Int, factor: String, hearts: [Heart] }
/// `closed` says in one sentence what universes are and what opens them.
public struct UniversesPage: Sendable, Equatable {
    public var closed: String? = nil, star = 1, lit = 0, points: [LawPoint] = [], lines: [StarLine] = [], rows: [UniverseRow] = [], next: NextUniverse? = nil
    /// Whether one ever began, how many are complete, and the stage that opens one more place.
    public var begun = false, done = 0, more: String? = nil
    /// How many can run at once.
    public var places = 1
    public var full: FullStar? = nil
    /// The complete lines by their places in `lines`, in the order in which they were lit.
    public var late: [Int] = []
    /// The law that was chosen last. It gives the star its colors.
    public var land: Item? = nil
}
extension UniversesPage {
    // @spec CLI-HUB-008, CLI-HUB-014
    public var ready: Bool { closed == nil && (full != nil || !begun && next != nil) }
    /// The one that reaches its next age first.
    // @spec CLI-UNI-011, CLI-HUB-007
    public var nearest: UniverseRow? { rows.min { ($0.seconds ?? .max, $0.number) < ($1.seconds ?? .max, $1.number) } }
    // @spec CLI-UNI-022
    public var title: String { (star > 1 ? "Star \(star) · " : "") + "\(lit) of \(NetworksCatalog.Universes.lines)" }
    private func free(_ a: Int, _ b: Int) -> Bool { a != b && lines.contains { ($0.from, $0.to) == (min(a, b), max(a, b)) && $0.look == .open } }
    /// What touching a point does: the pair that comes next from then on, unless it stays, and the words for the last line.
    public struct Touch: Sendable, Equatable {
        public var pair: [Item]?
        public var text: String
    }
    // @spec CLI-UNI-008, CLI-UNI-009
    public func touch(_ item: Item, after last: Item?, pair: [Item]) -> Touch {
        guard let i = points.firstIndex(where: { $0.item == item }) else { return Touch(pair: nil, text: "") }
        let p = points[i], place = { (x: Item?) in points.firstIndex { $0.item == x } }
        if let stage = p.opens { return Touch(pair: nil, text: "\(p.name) opens with \(stage)") }
        let partners = points.indices.filter { free(i, $0) }
        guard !partners.isEmpty else { return Touch(pair: nil, text: p.name + (p.full ? " · All five are done" : " · All its pairs are taken for now")) }
        let says = "\(p.name) · \(Words.gives(p.gift))"
        guard next?.star == false, last != item, let other = place(last).flatMap({ partners.contains($0) ? $0 : nil }) ?? (last == nil ? pair.contains(item) ? place(pair.first { $0 != item }) : pair.lazy.compactMap(place).first(where: partners.contains) : nil) ?? partners.first else { return Touch(pair: nil, text: says) }
        let new = [min(i, other), max(i, other)].map { points[$0].item }
        return Touch(pair: new == pair ? nil : new, text: says)
    }
    /// The number of lines that became complete since this device last showed the star.
    // @spec CLI-UNI-017
    public func news(since shown: Int?) -> Int { shown.map { min(lit, max(0, done - $0)) } ?? 0 }
}
extension Desk {
    // @spec CLI-UNI-001, CLI-UNI-002, CLI-UNI-005, CLI-UNI-007, CLI-UNI-010, CLI-UNI-014, CLI-UNI-021
    func universes() throws -> UniversesPage {
        guard let rules = c.universes, let now = sky else { return UniversesPage() }
        let mine = s.universes, ladder = Growth(c).ladder, first = rules.stage(rules.laws[0])
        // The first one begins with the second after its choice.
        var page = UniversesPage(begun: mine.begun > 0 || mine.next != nil, done: mine.done, land: mine.heart.map { Item($0) })
        guard now.places > 0 else { page.closed = "Universes are small worlds that grow with your Operations. The first one opens with \(Words.name(first))."; return page }
        page.places = now.places
        let hearts = mine.laws.reduce(0) { $0 + $1.hearts }, waits = mine.full > hearts, shown = waits ? nil : mine.stars.min { $0.star < $1.star }
        page.star = waits ? hearts + 1 : shown?.star ?? mine.full + 1
        let open = rules.laws.map { law in law.from.map { from in ladder.firstIndex { "\($0.stage).\($0.number)" == from }.map { $0 < s.steps } ?? false } ?? true }
        let complete = { (pair: [String]) in waits || shown?.lit.contains(pair) == true }, face = { (id: String) in Face(item: Item(id), name: rules.laws.first { $0.item == id }?.name ?? Words.name(id)) }
        let factor = { (star: Int) in "Production ×\(star == 1 ? rules.gains.first : rules.gains.later)" }
        page.rows = now.running.map { w in
            let (age, share) = Age.of(w.done, w.size), last = age == Age.allCases.last, wait = Digits.over(Digits.subtract(age.goal(w.size), w.done), normal), told = wait.flatMap { $0 <= 86_400 || last ? $0 : nil }
            let laws = w.laws.map(face), globe = Globe(laws: w.laws, age: age, land: mine.heart), words = Words.world(w.laws, age)
            return UniverseRow(number: w.number, star: w.star, laws: laws, age: age, share: share, seconds: wait, text: age.next + (told.map { " in " + Brief.wait($0) } ?? ""), factor: factor(w.star), words: words, globe: globe,
                spoken: "\(Words.list(laws.map(\.name))). \(age.next)\(told.map { " in " + Words.span(Brief.calm($0)) } ?? " later"). \(words)")
        }
        let runs = page.rows.filter { $0.star == page.star && !waits }
        for a in rules.laws.indices { for b in rules.laws.indices where a < b && (waits || open[a] && open[b]) {
            let pair = [rules.laws[a].item, rules.laws[b].item], run = now.running.first { $0.star == page.star && $0.laws == pair }
            page.lines.append(StarLine(from: a, to: b, look: complete(pair) ? .complete : run != nil && !waits ? .runs(Digits.share(run!.done, of: run!.size)) : .open))
        } }
        page.lit = page.lines.filter { $0.look == .complete }.count
        let all = page.lines, place = { (pair: [String]) in all.firstIndex { [rules.laws[$0.from].item, rules.laws[$0.to].item] == pair } }
        page.late = waits ? Array(all.indices) : (shown?.lit ?? []).compactMap(place)
        for (i, run) in page.lines.enumerated() { if case .runs = run.look, let row = runs.first(where: { $0.laws.map(\.item.rawValue) == [rules.laws[run.from].item, rules.laws[run.to].item] }) { page.lines[i].look = .runs((Double(row.age.rawValue) + row.share) / Double(Age.allCases.count)) } }
        page.points = rules.laws.enumerated().map { i, law in
            let done = page.lines.filter { ($0.from == i || $0.to == i) && $0.look == .complete }.count, given = mine.laws.first { $0.item == law.item }?.hearts ?? 0
            let with = page.rows.filter { r in r.laws.contains { $0.item.rawValue == law.item } }.flatMap { r in r.laws.filter { $0.item.rawValue != law.item }.map(\.name) }
            let stage = open[i] ? nil : Words.name(rules.stage(law)), gift = Words.gift(law.raises), comes = now.next.map { $0.star == page.star && $0.laws.contains(law.item) } == true && !waits
            return LawPoint(item: Item(law.item), name: law.name, gift: gift, done: done, hearts: given, opens: stage, runs: !with.isEmpty,
                spoken: "\(law.name). \(gift). " + (stage.map { "Opens with \($0)." } ?? "\(done) of \(NetworksCatalog.Universes.own) done." + (done == NetworksCatalog.Universes.own ? " Counts twice." : "") + (given > 0 ? " \(given) full \(given == 1 ? "star" : "stars") given." : "") + (with.isEmpty ? "" : " Runs now with \(Words.list(with)).") + (comes ? " Comes next." : "")))
        }
        page.next = now.next.map { NextUniverse(laws: $0.laws.map { Item($0) }, number: $0.number, factor: factor($0.star), star: $0.star != page.star) }
        page.more = rules.places.dropFirst(now.places).first.map { Words.name(String($0.split(separator: ".")[0])) }
        // @spec CLI-UNI-014
        if waits {
            page.full = FullStar(number: page.star, factor: "Production ×\(rules.gains.full)", hearts: try rules.laws.map { law in
                let q = try machine.quote(Move(kind: "chooseHeart", item: law.item)), gift = Words.gift(law.raises), sign = law.raises == "partPrices" ? "÷" : "×"
                let value = { (e: Rules.Quote.Extra?) in sign + Words.factor(millionths: e?.universes?.gifts.first { $0.item == law.item }?.factor ?? "1000000") }, was = value(q.before), then = value(q.after)
                return Heart(item: Item(law.item), name: law.name, gift: law.raises == "partPrices" ? "Part prices" : gift, was: was, now: then, spoken: "\(law.name). \(gift), \(was) now, \(then) then.")
            })
        }
        return page
    }
    // @spec CLI-HUB-002, CLI-HUB-003, CLI-HUB-007, CLI-HUB-008
    func tile(_ page: UniversesPage) -> HubTile {
        guard let rules = c.universes else { return closed(.universes, "After next sync") }
        guard page.closed == nil else { return closed(.universes, Words.name(rules.stage(rules.laws[0]))) }
        let row = page.nearest, line = page.full != nil ? "Choose one" : !page.begun ? "Start one" : row.map { $0.text.replacing(" in ", with: " · ") } ?? "Growing"
        return HubTile(system: .universes, name: HubSystem.universes.name, line: line, ready: page.ready, spoken: "Universes\(page.ready ? ", ready. \(line)" : ". " + (row?.spoken.split(separator: ".").prefix(2).joined(separator: ".") ?? line)).")
    }
}
extension Words {
    /// What a law raises, in one or two words.
    static func gift(_ raises: String) -> String { ["partPrices": "Cheaper parts", "boosted": "Overclock", "operations": "Operations", "production": "Production", "away": "Time away", "cycles": "Cycles"][raises] ?? name(raises) }
    /// The same in a few more words.
    static func gives(_ gift: String) -> String { ["Cheaper parts": "Parts cost less", "Overclock": "More during Overclock", "Operations": "More Operations", "Production": "More production", "Time away": "More made while away", "Cycles": "More Cycles"][gift] ?? gift }
    /// A factor in millionths of any length.
    static func factor(millionths: String) -> String { millionths.count > 15 ? Amount(String(millionths.dropLast(6))).short : factor(tidy((Int(millionths) ?? 0) / 100 - 10_000) + 10_000) }
    /// What belongs to a world at each age: the words of its first law until Cities, and those of its second one after that.
    // @spec CLI-UNI-013
    static func world(_ laws: [String], _ age: Age) -> String { age == .computers ? "System started. Awaiting instructions." : worlds[(age > .cities ? laws.last : laws.first) ?? ""]?[age.rawValue] ?? "" }
    static let worlds: [String: [String]] = [
        "lowGravity": ["The dust will not come down.", "Everything here swims. Even up.", "The smoke went up. So did the pot.", "They built down. It kept floating.", "They tied the lamps to the ground."],
        "twoSuns": ["It is already warm.", "It grew on both sides at once.", "They are not afraid of the fire.", "Everyone here owns two hats.", "They made a light. For fun."],
        "manyMoons": ["The moons were here first.", "The sea comes in nine times a day.", "They sat by the fire and counted.", "Their calendar fills a whole wall.", "A lamp for the night without moons."],
        "giantAnimals": ["Something large is asleep in there.", "Something moved. It was the hill.", "It came to the fire. It was cold.", "They built the town on its back.", "It likes the humming. It stays."],
        "longNights": ["Dark. Give it a moment.", "It grew toward the stars.", "They put the fire in every window.", "They meet at noon. With lamps.", "Now the night has streets."],
        "richGround": ["It glitters already.", "Roots found gold. They went around.", "The stones melted. They kept them.", "Even the spoons are gold. They bend.", "The wires are gold. Of course."]
    ]
    /// What universes did meanwhile. A full star says more than its last line.
    // @spec CLI-UNI-023
    static func universes(_ was: MachineState, _ now: MachineState) -> String? {
        let a = was.universes, b = now.universes, done = b.done - a.done, full = b.full - a.full
        return full > 1 ? "\(full) stars are full" : full == 1 ? "Star \(b.full) is full" : done > 0 ? done == 1 ? "1 universe is complete" : "\(done) universes are complete" : nil
    }
    /// What a stage adds here: the first universe, one more at a time, or a law.
    // @spec CLI-UNI-025
    static func universes(from stage: String, _ c: NetworksCatalog) -> [String] {
        guard let rules = c.universes else { return [] }
        let place = rules.places.firstIndex { $0.split(separator: ".")[0] == stage }, laws = rules.laws.filter { $0.from != nil && rules.stage($0) == stage }.map(\.name)
        return (place.map { [$0 == 0 ? "You can start a universe" : "\($0 + 1) universes at once"] } ?? []) + (laws.isEmpty ? [] : ["New: " + list(laws)])
    }
}
extension Brief {
    /// The same time in seconds, rounded up to one unit.
    static func calm(_ seconds: Int) -> Int { let unit = seconds <= 55 ? 5 : seconds <= 59 * 60 ? 60 : seconds <= 23 * 3600 ? 3600 : 86_400; return (seconds + unit - 1) / unit * unit }
}
/// Universes that were completed while the app is open and that no message has told yet.
struct Finished: Equatable {
    var count = 0, name = "", factor = 0, star: Int? = nil, full = 0, insights = 0
    mutating func add(_ e: Rules.Effect, _ c: NetworksCatalog, star now: Int) {
        guard let rules = c.universes else { return }
        if e.kind == "starFilled" { star = e.level; full = rules.gains.full } else { count += 1; name = (e.laws ?? []).map { id in rules.laws.first { $0.item == id }?.name ?? Words.name(id) }.joined(separator: " + "); factor = now > 0 ? rules.gains.later : rules.gains.first }
    }
    // @spec CLI-UNI-024, CLI-NEW-015
    var message: String? {
        (star.map { "Star \($0) is full · Production ×\(full)" } ?? (count == 0 ? nil : count == 1 ? "\(name) complete · Production ×\(factor)" : "\(count) universes complete")).map { $0 + (insights == 0 ? "" : " · " + Words.insights(insights)) }
    }
}
/// Which universe stands in which row while the page is open. One that ends keeps its row for a moment, and the next one follows in the same place.
// @spec CLI-UNI-018
public struct Places: Sendable, Equatable {
    public static let seconds = 3.0
    public struct Spot: Sendable, Equatable { public var row: UniverseRow, ended: Double? = nil }
    public private(set) var spots: [Spot] = []
    public init() {}
    /// The time at which something has to change again.
    public var ends: Double? { spots.compactMap(\.ended).min().map { $0 + Self.seconds } }
    /// Takes in the present rows and says which universes have just ended.
    @discardableResult public mutating func update(_ rows: [UniverseRow], at time: Double) -> [Int] {
        var over: [Int] = [], new = rows.filter { r in !spots.contains { $0.row.number == r.number } }.sorted { $0.number < $1.number }
        for i in spots.indices {
            if let row = rows.first(where: { $0.number == spots[i].row.number }) { spots[i].row = row; continue }
            if spots[i].ended == nil { spots[i].ended = time; over.append(spots[i].row.number) }
            if time >= spots[i].ended! + Self.seconds, !new.isEmpty { spots[i] = Spot(row: new.removeFirst()) }
        }
        spots.removeAll { $0.ended.map { time >= $0 + Self.seconds } == true }
        // Whatever still waits for its row takes one only if no ended one keeps a place for it.
        let kept = spots.filter { $0.ended != nil }.count
        spots += new.dropFirst(kept).map { Spot(row: $0) }
        return over
    }
}
/// The lines that were completed since this device last showed the star, lit one after the other.
public struct Lighting: Sendable, Equatable {
    public var lines: Int, began: Double
    // @spec CLI-UNI-017, CLI-UNI-019
    public init?(lines: Int, began: Double, calm: Bool = false) { guard lines > 0, !calm else { return nil }; self.lines = lines; self.began = began }
    public var seconds: Double { min(5, Double(lines) * 0.6) }
    /// How many of them are still dark.
    public func dark(at time: Double) -> Int { max(0, min(lines, lines - Int((time - began) / seconds * Double(lines) + 1e-6))) }
}
/// Where the points of the star stand and how large everything is, in cells of a whole number of points.
public struct StarPlan: Sendable, Equatable {
    public static let point = 11
    public var cell: Double, columns: Int, rows: Int, radius: Int
    /// `label` is the height of a name with its small words. A cell has three points where the star still leaves room for them, and two on small phones.
    // @spec CLI-UNI-020
    public init(width: Double, height: Double, label: Double) {
        let room = { (cell: Double) in min(Int(height / cell / 2 - label / cell) - Self.point - 1, Int(132 / cell)) }, side = { (cell: Double) in Int(width / cell / 2) - Self.point - 6 }
        let cell = min(width / 128, height / 132) >= 3 ? 3.0 : 2
        self.cell = cell; columns = Int(width / cell); rows = Int(height / cell); radius = max(24, min(room(cell), Int(Double(side(cell)) / 0.87)))
    }
    /// How wide the words of a point can be, in points, so that they stay clear of the point beside it.
    public var words: Double { min(116, (Double(radius) * 0.866).rounded(.down) * cell - 2) }
    /// The middle of a point, in cells.
    public func at(_ i: Int) -> (x: Int, y: Int) { let a = -Double.pi / 2 + Double(i) * .pi / 3; return (columns / 2 + Int((cos(a) * Double(radius)).rounded()), rows / 2 + Int((sin(a) * Double(radius)).rounded())) }
}

// MARK: The world

/// The picture of a world, from its two laws, its age and the law that was chosen last, so it looks the same on every device.
public struct Globe: Sendable, Hashable {
    public var laws: [String], age: Age, land: String?
    /// One turn of the world takes this many pictures.
    public static let side = 48, turns = 96
    struct Colors { var sea: UInt32, sea2: UInt32, land: UInt32, land2: UInt32, sky: UInt32 }
    /// The colors that a star takes from the last choice.
    static func colors(_ land: String?, warm: Bool = false) -> Colors {
        switch land {
        case "lowGravity": Colors(sea: 0x4a7fc4, sea2: 0x345f9a, land: 0xcdbcf2, land2: 0x9c88cf, sky: 0x140d26)
        case "twoSuns": Colors(sea: 0x3f7fa8, sea2: 0x2d5f82, land: 0xe6a452, land2: 0xb87838, sky: 0x1c0f10)
        case "manyMoons": Colors(sea: 0x3f6fc8, sea2: 0x2e529a, land: 0x86d6c6, land2: 0x569e93, sky: 0x08161c)
        case "giantAnimals": Colors(sea: 0x3a8a9a, sea2: 0x2a6876, land: 0xa2c84e, land2: 0x74952f, sky: 0x0e160b)
        case "longNights": Colors(sea: 0x5a8fb8, sea2: 0x44709a, land: 0xe6eefc, land2: 0xb4c6e4, sky: 0x0a1424)
        case "richGround": Colors(sea: 0x4a80a0, sea2: 0x36607c, land: 0xdcc372, land2: 0xa98f48, sky: 0x17120a)
        default: warm ? Colors(sea: 0x3a86c8, sea2: 0x2b6399, land: 0xd2a24c, land2: 0xa87836, sky: 0x0b0918) : Colors(sea: 0x3a86c8, sea2: 0x2b6399, land: 0x58b368, land2: 0x3d8a52, sky: 0x0b0918)
        }
    }
    /// The rows of the picture from the top, each pixel as 0xAARRGGBB and nothing as 0.
    // @spec CLI-UNI-012
    public func pixels(turn: Int = 0) -> [UInt32] {
        let side = Self.side, r = 14, x = side / 2 - 1, y = side / 2 + 1, turn = ((turn % Self.turns) + Self.turns) % Self.turns
        var out = [UInt32](repeating: 0, count: side * side)
        func px(_ i: Int, _ j: Int, _ w: Int, _ h: Int, _ color: UInt32) { for b in j..<j + h { for a in i..<i + w where a >= 0 && a < side && b >= 0 && b < side { out[b * side + a] = 0xff00_0000 | color } } }
        func px(_ i: Int, _ j: Int, _ color: UInt32) { px(i, j, 1, 1, color) }
        func disc(_ i: Int, _ j: Int, _ r: Int, _ color: UInt32) { for b in -r...r { for a in -r...r where Double(a * a + b * b) <= Double(r * r) + Double(r) * 0.6 { px(i + a, j + b, color) } } }
        let has = { (law: String) in laws.contains(law) }, c = Self.colors(land, warm: has("twoSuns")), gold: UInt32 = 0xffd267, step = 2 * Double.pi / Double(Self.turns)
        // Whole waves around the world, so that it closes.
        func height(_ a: Int, _ j: Int) -> Double { let u = Double(a) * step, v = Double(j); return sin(u * 5 + 1.7) + sin(v * 0.41 + u * 3) + sin(u * 3 + v * 0.21 + 4) }
        // One fire on each side of the world, on the first dry spot.
        let fires = age == .fire ? [0, Self.turns / 2].compactMap { half in (half..<half + Self.turns / 2).first { height($0, -3) > 0.8 } } : []
        for j in -r...r { for i in -r...r {
            let d = Double(i * i + j * j)
            guard d <= Double(r * r) + Double(r) * 0.6 else { continue }
            let a = (i + r + turn) % Self.turns, n = height(a, j), dry = age >= .fire && n > 0.45, night = Double(i) + Double(j) * 0.35 > Double(r) * (has("longNights") ? -0.25 : 0.36), rim = d > (Double(r) - 1.4) * (Double(r) - 1.4)
            var f: UInt32
            if age == .dust { f = (a * 7 + j * 5 + 700) % 9 < 3 ? 0x6b6480 : (a * 3 + j * 11 + 700) % 7 < 2 ? 0x47415c : 0x575070; if has("twoSuns"), f == 0x6b6480 { f = 0x8a6a58 }; if night { f = 0x2c2740 }; if has("richGround"), (a * 7 + j * 13 + 700) % 9 == 0 { f = night ? 0xa87836 : gold }; px(x + i, y + j, f); continue }
            f = dry ? (a + j) & 1 == 1 && n < 0.8 ? c.land2 : c.land : (a * 3 + j + 700) % 7 == 0 ? c.sea2 : c.sea
            if night { f = dry ? 0x2a3a52 : 0x1a2748 } else if rim { f = dry ? c.land2 : c.sea2 }
            if has("richGround"), (a * 7 + j * 13 + 700) % 8 == 0, dry || age == .life { f = night ? 0xa87836 : dry ? gold : 0x8fb8a0 }
            // The sea already shines where the gold lies.
            if age >= .electricity, dry, night, age >= .computers ? (a * 5 + j * 11 + 700) % 3 == 0 : (a * 5 + j * 11 + 700) % 7 < 2 { f = gold }
            px(x + i, y + j, f)
            // Houses are pale by day and dark blue at night.
            if age >= .cities, dry, (a * 5 + j * 7 + 700) % 7 == 0 { px(x + i, y + j, 1, 2, night ? 0x5b6f96 : 0xe9e2f5) }
            if j == -3, fires.contains(a) { px(x + i - 1, y + j, 2, 2, 0xff9470); px(x + i - 1, y + j - 1, 1, 1, gold) }
        } }
        if has("lowGravity") { for (a, b, w) in [(-r - 4, -8, 7), (r - 3, -r + 2, 6), (-r + 3, r - 2, 5)] { px(x + a, y + b, w, 2, age < .fire ? 0x6b6480 : c.land); px(x + a + 1, y + b + 2, w - 2, 1, age < .fire ? 0x47415c : c.land2) } }
        if has("twoSuns") { disc(x - r - 3, y - r + 2, 3, gold); disc(x - r + 6, y - r - 4, 2, 0xff9470) }
        if has("manyMoons") { for (a, b, q) in [(r + 4, -8, 2), (r + 6, 3, 2), (r, r - 2, 1)] { disc(x + a, y + b, q, 0xd9d2ec) } }
        if has("giantAnimals") {
            for a in -5...5 { let h = Int((Double(30 - a * a).squareRoot() * 0.7).rounded()); px(x - 6 + a, y + 9 - h, 1, h, 0x1b2a42) }
            px(x - 13, y + 5, 2, 2, 0x1b2a42); px(x - 14, y + 3, 1, 2, 0x1b2a42); px(x - 6, y + 2, 1, 2, 0xe9f4ff); px(x - 7, y + 1, 0xe9f4ff); px(x - 5, y + 1, 0xe9f4ff)
        }
        if age >= .computers { px(x + r - 2, y - r - 5, 8, 6, 0x554c73); px(x + r - 1, y - r - 4, 6, 4, 0x0c2030); px(x + r, y - r - 3, 0x60f1c0); px(x + r + 3, y - r - 3, 0x60f1c0); px(x + r, y - r - 1, 4, 1, 0x60f1c0) }
        return out
    }
    /// A smaller one for the scene, where every second pixel in each direction counts.
    func small(turn: Int = 0) -> [UInt32] { let all = pixels(turn: turn), n = Self.side / 4; return (0..<n * n).map { all[($0 / n * 4 + 2) * Self.side + $0 % n * 4 + 2] } }
}
