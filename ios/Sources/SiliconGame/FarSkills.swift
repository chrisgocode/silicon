import Foundation

// What the skills of rule 10 show on the other pages. Nothing of it is there before its skill is learned.
// @spec CLI-NEW-014

extension Growth {
    /// What the learned skills give together for one thing, or nil if none of them raises it.
    func points(_ raises: String, _ s: MachineState) -> Int? {
        let own = (skills + perks).filter { k in k.effects.contains { $0.raises == raises } && s.knows(k.item) }
        guard !own.isEmpty else { return nil }
        return own.reduce(0) { n, k in
            let mine = s.skills.first { $0.item == k.item }
            return zip(k.effects, mine?.bonuses ?? []).reduce(n) { $0 + ($1.0.raises == raises ? $1.1 * (mine?.level ?? 1) : 0) }
        }
    }
}
extension Digits {
    /// A count divided by a small number, rounded up.
    static func over(_ a: String, upBy n: Int) -> String {
        var rest = 0, out = ""
        for d in a.utf8 { rest = rest * 10 + Int(d) - 48; out.append(String(rest / n)); rest %= n }
        return rest == 0 ? trim(out) : plus(trim(out), "1")
    }
    /// The fewest parts to pay for that bring so many together with the free ones.
    // @spec CLI-NEW-001
    static func paid(for wanted: String, free bps: Int) -> String { bps == 0 ? wanted : over(times(wanted, 10_000), upBy: 10_000 + bps) }
}

/// Gifts that came while the app is open and that no message has told yet, or those of one absence.
struct Gifts: Sendable, Equatable {
    var count = 0, cycles = "0"
    /// What caused them, such as "Cores doubled". More than one cause needs no list.
    private var causes: Set<String> = []
    /// `done` are all effects of the same step, because a gift does not say which part it is for.
    mutating func add(_ e: Rules.Effect, among done: [Rules.Effect], _ rules: Rules) {
        let n = e.level ?? 1, raises = rules.catalog.growth?.skills.first { $0.item == e.targetId }?.effects.map(\.raises) ?? []
        count += n; cycles = Digits.plus(cycles, e.cyclesMilli ?? "0")
        if done.contains(where: { $0.kind == "learned" && $0.sourceId == e.sourceId }) { causes.insert(rules.catalog.name(e.targetId)) }
        else if raises.contains("climbPay") { causes.insert("An outpost climbed") }
        else {
            let parts = Set(done.filter { $0.kind == "purchase" && $0.sourceId == e.sourceId }.map(\.targetId)).filter { id in rules.catalog.goods?.parts.contains { $0.item == id } == true }
            causes.insert(parts.count == 1 ? Words.part(Item(parts.first!)) + " doubled" : "Parts doubled")
        }
    }
    private var earned: String { Amount(milli: Digits.subtract(cycles, Digits.under(cycles, 1000))).short }
    // @spec CLI-NEW-003
    var message: String { "\(causes.count == 1 ? causes.first! + (count > 1 ? " \(count) times" : "") : "\(count) gifts") · +\(earned) Cycles" }
    var text: String { "\(count == 1 ? "1 gift" : "\(count) gifts") · \(earned) Cycles" }
}
/// The key that places an order at once.
// @spec CLI-NEW-005
public struct OrderKey: Sendable, Equatable { public var ready: Bool, spoken: String }
extension OrderKey {
    init?(_ s: MachineState, _ rules: Rules) throws {
        guard let c = rules.catalog.growth, c.points("orderNow", s) != nil else { return nil }
        let q = try rules.quote(s, Move(kind: "placeOrder"))
        self.init(ready: q.reason == nil, spoken: q.reason == nil ? "Buy for me" : "Buy for me. There is nothing to buy now.")
    }
}
extension Words {
    /// What one order bought, such as "Bought 1.2 Qid parts · 4 upgrades · 1 design".
    // @spec CLI-NEW-005
    static func ordered(_ done: [Rules.Effect], _ c: Goods) -> String? {
        var parts = "0", levels = "0", designs = 0
        for e in done where e.kind == "purchase" {
            let n = e.bought ?? String(e.levels ?? 1)
            if c.parts.contains(where: { $0.item == e.targetId }) { parts = Digits.plus(Digits.plus(parts, n), e.free ?? "0") } else if c.designs.contains(where: { $0.item == e.targetId }) { designs += 1 } else { levels = Digits.plus(levels, n) }
        }
        let all = [parts == "0" ? nil : Amount(parts).short + (parts == "1" ? " part" : " parts"), levels == "0" ? nil : Amount(levels).short + (levels == "1" ? " upgrade" : " upgrades"), designs == 0 ? nil : designs == 1 ? "1 design" : "\(designs) designs"].compactMap { $0 }
        return all.isEmpty ? nil : "Bought " + all.joined(separator: " · ")
    }
}
/// The round of jobs after which one pays double.
// @spec CLI-NEW-007
public struct Stamps: Sendable, Equatable {
    public var of: Int, filled: Int
    public var next: Bool { filled == of - 1 }
    public var spoken: String { next ? "The next job pays double." : "\(filled) of \(of) jobs until one pays double." }
}
extension Desk {
    var growth: Growth { Growth(c) }
    func stamps() -> Stamps? {
        guard let of = growth.points("stampPay", s), of > 1 else { return nil }
        let own = Set(c.tasks.kinds.filter { $0.by != nil }.map(\.item))
        return Stamps(of: of, filled: n.tasks.finished.filter { !own.contains($0.item) }.reduce(0) { $0 + $1.count } % of)
    }
    /// The companion with the fewest lessons once the first one has learned, which is who learns along.
    // @spec CLI-NEW-009
    func second(after first: String, _ adds: Int) -> Face? {
        guard let m = c.companions, growth.points("alsoTrains", s) != nil else { return nil }
        let all = m.kinds.compactMap { k in lessons(k.item).map { (k.item, $0 + (k.item == first ? adds : 0)) } }
        guard let least = all.map(\.1).min() else { return nil }
        return all.first { $0.1 == least }.flatMap { face($0.0) }
    }
    /// The lessons of a job with this length.
    func lessons(of kind: NetworksCatalog.Kind?) -> Int {
        let plain = kind.flatMap { k in c.tasks.lengths.first { $0.length == k.length }?.lessons } ?? 0
        return plain * (10_000 + (growth.points("lessons", s) ?? 0)) / 10_000
    }
    /// The outpost that this companion would push ahead with a job: its own, or else the one furthest behind.
    func pushed(by companion: String) -> Face? {
        let all = s.outposts.filter { o in posts.contains { $0.item == o.item && $0.seconds != nil } }
        let one = all.first { $0.companion == companion } ?? all.first { o in o.climbed == all.map(\.climbed).min() }
        return c.outposts?.places.first { $0.item == one?.item }.map { Face(item: Item($0.item), name: $0.name) }
    }
}
extension Panel {
    /// How many parts come in all with a purchase of so many, if the row shows free ones with it.
    // @spec CLI-NEW-001
    func brings(_ item: Item, for count: String) -> String? { (upgrades + sections.flatMap(\.rows)).first { $0.item == item && $0.count == count }?.brings }
}
extension JobOffer {
    /// The same offer for another companion. One that was waiting with somebody else waits no more.
    // @spec CLI-NEW-008
    public func with(_ who: Item?) -> JobOffer {
        guard let who, who != training?.face.item, let one = others.first(where: { $0.training.face.item == who }) else { return self }
        var o = self
        o.training = one.training; o.pushes = one.pushes; o.also = one.also; o.next = false
        o.spoken = "\(name). At most \(Words.span(seconds)). Pays \(pays)" + (insights.map { " and \(Words.insights($0))" } ?? "") + ". \(one.training.text)." + (one.also.map { " \($0.name) learns along." } ?? "")
        return o
    }
}
