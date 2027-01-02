import Foundation

// The page beside the skill tree: skills with levels that cost a few Insights each. Names, prices and limits come from the catalog, and the engine says what can be bought.

/// One perk as its card shows it.
public struct PerkCard: Sendable, Equatable {
    public enum Standing: Sendable, Equatable { case open, short, most
        /// What comes first, such as the next stage. `title` stands above it.
        case waits(title: String, for: String)
    }
    public var item: Item, name: String, icon: String, level: Int, most: Int?, price: Int, standing: Standing
    /// What all levels give together, now and with the next one. Nil stands for nothing yet and for no further level.
    public var now: String?, next: String?
    /// What it raises, in words, where the picture is not one of its own.
    public var about: String?
    /// Whether its step is still to come.
    public var closed = false
    public var spoken: String
    /// Such as "Lv 5/15".
    public var levels: String { "Lv \(level)" + (most.map { "/\($0)" } ?? "") }
}
extension SkillTree {
    /// How many perks can be paid now.
    // @spec CLI-PERK-002
    public var payable: Int { perks.filter { $0.standing == .open }.count }
}
extension Skills {
    /// Every perk in the order of the catalog, also while all of them are still to come.
    // @spec CLI-PERK-001, CLI-PERK-003
    func perks() throws -> [PerkCard] { try c.perks.map(perk) }
    // @spec CLI-PERK-001
    var waiting: String? { c.perks.contains { !closed($0) } ? nil : c.perks.first?.from.map(opener) }
    /// A step by the name of its stage, and with its number unless it is the first.
    private func opener(_ step: String) -> String { step.hasSuffix(".1") ? Words.name(String(step.dropLast(2))) : c.gate(step, s)?.name ?? "" }
    private func closed(_ perk: Skill) -> Bool { perk.from.flatMap { c.gate($0, s) }?.closed == true }
    // @spec CLI-PERK-003, CLI-PERK-004, CLI-PERK-009, CLI-PERK-012
    func perk(_ perk: Skill) throws -> PerkCard {
        let mine = s.skills.first { $0.item == perk.item }, level = mine?.level ?? 0, price = perk.price(after: level, tens: false), closed = closed(perk), last = perk.most.map { level >= $0 } == true
        let bonus = max(mine?.bonuses.first ?? 0, perk.effects[0].bonus), raises = perk.effects[0].raises, gain = { (n: Int) in Words.gain(raises, bonus, n) }
        let standing: PerkCard.Standing = if closed { .waits(title: "Opens with", for: opener(perk.from!)) } else if last { .most } else if let stage = stage(after: level, perk) { .waits(title: "Next level with", for: stage) } else if price > s.spendable { .short } else {
            try rules.quote(s, Move(kind: "learn", item: perk.item)).after != nil ? .open : .waits(title: "Needs first", for: Words.needs(perk, c).replacing("Needs ", with: ""))
        }
        let art = Art.perk(perk.item), about = Words.perk(raises)
        var card = PerkCard(item: Item(perk.item), name: perk.name, icon: art ?? "gem", level: level, most: perk.most, price: price, standing: standing, now: level == 0 ? nil : gain(level), next: last ? nil : gain(level + 1), about: art == nil ? about : nil, closed: closed, spoken: "")
        let can = switch standing { case .open: "Costs \(Words.insights(price))"; case .short: "Costs \(Words.insights(price)), \(Words.insights(price - s.spendable)) missing"; case .most: "Last level"; case .waits(let title, let what): "\(title) \(what)" }
        card.spoken = ["\(perk.name). Level \(level)" + (perk.most.map { " of \($0)" } ?? ""), "\(about)" + (card.now.map { " \(Words.heard($0))" } ?? "") + (card.next.map { (level == 0 ? " " : ", next ") + Words.heard($0) } ?? ""), can].map { $0 + "." }.joined(separator: " ")
        return card
    }
    /// The stage that opens the next level, or nil if it is open.
    private func stage(after level: Int, _ perk: Skill) -> String? {
        guard let rules = c.networks?.perks, let from = perk.from, let first = c.stages.firstIndex(where: { from.hasPrefix($0.feature + ".") }), c.gate(rules.free, s)?.closed != false else { return nil }
        let opens = first + level / rules.each
        return opens < c.stages.count ? s.has(c.stages[opens].feature) ? nil : Words.name(c.stages[opens].feature) : opener(rules.free)
    }
}
extension Words {
    /// What so many levels of a perk give together: a share while that is easy to read, then a factor.
    static func gain(_ raises: String, _ bonus: Int, _ levels: Int) -> String {
        if raises == "climbSpeed" { return "+\(percent(bonus * levels))" } // Its levels add up.
        let times = pow(1 + Double(bonus) / 10_000, Double(levels))
        return times < 10 ? "+\(grouped(String(Int(((times - 1) * 100).rounded()))))%" : "×\(power(bonus, levels))"
    }
    static func heard(_ gain: String) -> String { gain.replacing("×", with: "times ").replacing("+", with: "plus ") }
    /// What a perk raises.
    static func perk(_ raises: String) -> String {
        ["operations": "Operations", "cycles": "Cycles", "production": "Production of all parts", "overclock": "Strength of Overclock", "away": "Income while away", "projects": "Bonus of every project", "taskPay": "Pay of jobs", "companions": "Strength of companions", "climbSpeed": "Speed of outposts", "laws": "All laws of universes"][raises] ?? "The machine"
    }
}
