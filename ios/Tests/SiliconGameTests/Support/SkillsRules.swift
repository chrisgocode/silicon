import Foundation
import Testing
@testable import SiliconGame

extension SkillsCatalog: Published {}

/// The rules with skills come from the engine that ships in the app, like those with designs.
enum SkillsRules {
    struct Quote: Decodable {
        struct Grown: Decodable { var item: String, bonuses: [Int] }
        struct Output: Decodable { var rates: TestEngine.Rates, away: DesignsRules.Quote.Away, overclock: DesignsRules.Quote.Overclock, partPrices: Int, researchTime: Int, labs: Int, growingSkills: [Grown] }
        var reason: String?, price: String?, insights: Int?, seconds: Int?, present: Output?, after: Output?
        private enum Key: String, CodingKey { case reason, price, insights, seconds, present, rates }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            reason = try c.decodeIfPresent(String.self, forKey: .reason); price = try c.decodeIfPresent(String.self, forKey: .price); insights = try c.decodeIfPresent(Int.self, forKey: .insights)
            seconds = try c.decodeIfPresent(Int.self, forKey: .seconds); present = try c.decodeIfPresent(Output.self, forKey: .present)
            after = c.contains(.rates) ? try Output(from: decoder) : nil
        }
    }
    struct Effect: Decodable { var kind: String, sourceId: String, targetId: String, level: Int?, levels: Int?, insights: Int? }
    private struct QuoteInput: Encodable { var catalog: SkillsCatalog, state: MachineState, action: TestEngine.Move }
    private struct RunInput: Encodable { var context: TestEngine.Context, catalog: SkillsCatalog, state: MachineState?, events: [TestEngine.Event] }
    private struct Answer<E: Decodable>: Decodable { var result: String?, cause: String?, state: MachineState?, effects: [E]?, index: Int?, reason: String? }

    static func quote(_ s: MachineState, _ m: TestEngine.Move, _ c: SkillsCatalog = skills) throws -> Quote {
        let out = try shippedEngine().quote(canonical(QuoteInput(catalog: c, state: s, action: m))), a = try JSONDecoder().decode(Answer<Effect>.self, from: out)
        if a.result == "fault" { throw DesignsRules.Fault(cause: a.cause ?? "") }
        return try JSONDecoder().decode(Quote.self, from: out)
    }
    static func run(_ events: [TestEngine.Event], from s: MachineState?, catalog c: SkillsCatalog = skills) throws -> (MachineState, [Effect]) { try run(events, from: s, catalog: c, effects: Effect.self) }
    static func run<E: Decodable>(_ events: [TestEngine.Event], from s: MachineState?, catalog c: SkillsCatalog, effects: E.Type) throws -> (MachineState, [E]) {
        let start = s?.tick ?? 0, end = start + events.reduce(0) { $0 + $1.deltaSeconds }
        let out = try shippedEngine().evaluate(canonical(RunInput(context: .init(initialTick: start, targetTick: end), catalog: c, state: s, events: events))), a = try JSONDecoder().decode(Answer<E>.self, from: out)
        if a.result == "reject" { throw TestEngine.Refused(index: a.index!, reason: a.reason!) }
        guard a.result == "complete" else { throw DesignsRules.Fault(cause: a.cause ?? a.result ?? "") }
        return (a.state!, a.effects!)
    }
}

let skillCorpus: [CorpusCase] = try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: repository.appendingPathComponent("engine/corpus/machines-3.json")))
/// The rules with skills, taken from the shared corpus.
let skills: SkillsCatalog = { struct Input: Decodable { var catalog: SkillsCatalog }; return try! JSONDecoder().decode(Input.self, from: Data(skillCorpus[0].input.utf8)).catalog }()
func adjusted(_ change: (inout SkillsCatalog) -> Void) -> SkillsCatalog { var c = skills; change(&c); return c }

/// Every step in one list, as the state counts them.
struct StepOf: Equatable { var stage: String, number: Int, operations: String, insights: Int }
func steps(_ c: SkillsCatalog = skills) -> [StepOf] { c.stages.flatMap { s in [StepOf(stage: s.feature, number: 1, operations: s.operations, insights: s.insights)] + s.steps.enumerated().map { StepOf(stage: s.feature, number: $0 + 2, operations: $1.operations, insights: $1.insights) } } }
/// A machine of rule 4 that has just reached this step and everything before it.
func learning(_ stage: String, _ step: Int = 1, _ c: SkillsCatalog = skills, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    var s = building(stage); let all = steps(c), count = all.firstIndex { $0.stage == stage && $0.number == step }! + 1, i = c.stages.firstIndex { $0.feature == stage }!, next = c.stages[min(i + 1, c.stages.count - 1)]
    s.stateVersion = 4; s.operations = all[count - 1].operations; s.steps = count; s.insights = all.prefix(count).reduce(0) { $0 + $1.insights }
    s.unlocks = s.unlocks.map { .init(feature: $0.feature, source: $0.source, catalogId: c.catalogId, tick: 0) }
    s.rebuild = i >= 2; s.goal = .init(feature: next.feature, operations: next.operations)
    change(&s)
    return s
}
let everySkill = skills.tree.flatMap { $0.places.flatMap { $0 } }
/// Learned skills as the catalog gives them, in catalog order.
func knows(_ items: String...) -> [MachineState.Learned] { everySkill.filter { items.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }
func proposal(_ kind: String, _ item: String? = nil, skills: [String]? = nil) -> TestEngine.Move { .init(kind: kind, item: item, quotedCost: nil, ceiling: nil, skills: skills) }

extension Phone {
    /// A phone with an app that knows all four rule versions, and a synced machine with skills in this state.
    static func learner(_ state: MachineState, _ catalog: SkillsCatalog = skills) async throws -> (Phone, Game) {
        let p = Phone(); p.offerSkills(catalog)
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = catalog; p.become(state)
        await p.connect(g)
        try #require(g.screen.state.stateVersion == 4, "the app reads a save on the rules with skills")
        try #require(g.screen.status == .synced)
        p.cloud.forget()
        return (p, g)
    }
    /// The server's active rules are those with skills, and older saves can move to them.
    func offerSkills(_ catalog: SkillsCatalog = skills, from: [String] = ["foundation.1", "machines.1", "machines.2"]) {
        ships = [foundation, machines, designs, catalog]
        for c in ships { cloud.catalogs[c.catalogId] = c }
        cloud.bootstrap = ["active": cloud.reference(catalog), "migratesFrom": from]
    }
    /// Every decision the server has received, in order.
    var decided: [JSON] { cloud.uploadsSent.flatMap(\.actions) }
}
extension Game {
    func tree() throws -> SkillTree { try #require(screen.tree, "the skill tree is open") }
    func branch(_ id: String) throws -> SkillBranch { try #require(try tree().branches.first { $0.id == id }, "\(id) is in the tree") }
    func skill(_ item: String) throws -> SkillRow { try #require(try tree().branches.flatMap(\.places).flatMap(\.skills).first { $0.item.rawValue == item }, "\(item) is in the tree") }
    /// Learns a skill at the cost on screen, as a tap on it does.
    func learn(_ item: String) async throws -> TapOutcome { await tap(.learn(Item(item), quoted: try skill(item).cost)) }
    var stepsTold: [String] { screen.notices.compactMap { if case .stepReached(let what) = $0 { what } else { nil } } }
}
