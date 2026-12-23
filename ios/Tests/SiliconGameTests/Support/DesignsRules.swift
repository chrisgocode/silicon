import Foundation
@testable import SiliconGame

extension DesignsCatalog: Published {}

/// The rules with designs come from the engine that ships in the app. The shared corpus checks that engine, so app tests need no third calculator.
enum DesignsRules {
    struct Quote: Decodable {
        struct Away: Decodable { var rates: TestEngine.Rates, seconds: Int }
        struct Overclock: Decodable { var seconds: Int, cyclesBps: Int, opsBps: Int }
        struct Grown: Decodable { var item: String, bonus: Int }
        struct Output: Decodable { var rates: TestEngine.Rates, away: Away, overclock: Overclock, partPrices: Int, researchTime: Int, growing: [Grown] }
        var reason: String?, price: String?, most: Int?, seconds: Int?, present: Output?, after: Output?
        private enum Key: String, CodingKey { case reason, price, most, seconds, present, rates }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            reason = try c.decodeIfPresent(String.self, forKey: .reason); price = try c.decodeIfPresent(String.self, forKey: .price); most = try c.decodeIfPresent(Int.self, forKey: .most)
            seconds = try c.decodeIfPresent(Int.self, forKey: .seconds); present = try c.decodeIfPresent(Output.self, forKey: .present)
            after = c.contains(.rates) ? try Output(from: decoder) : nil
        }
    }
    private struct QuoteInput: Encodable { var catalog: DesignsCatalog, state: MachineState, action: TestEngine.Move }
    private struct RunInput: Encodable { var context: TestEngine.Context, catalog: DesignsCatalog, state: MachineState?, events: [TestEngine.Event] }
    private struct Answer: Decodable { var result: String?, cause: String?, state: MachineState?, effects: [TestEngine.Effect]?, index: Int?, reason: String? }
    struct Fault: Error { var cause: String }

    static func quote(_ s: MachineState, _ m: TestEngine.Move, _ c: DesignsCatalog = designs) throws -> Quote {
        let out = try shippedEngine().quote(canonical(QuoteInput(catalog: c, state: s, action: m))), a = try JSONDecoder().decode(Answer.self, from: out)
        if a.result == "fault" { throw Fault(cause: a.cause ?? "") }
        return try JSONDecoder().decode(Quote.self, from: out)
    }
    static func run(_ events: [TestEngine.Event], from s: MachineState?, catalog c: DesignsCatalog = designs) throws -> (MachineState, [TestEngine.Effect]) {
        let start = s?.tick ?? 0, end = start + events.reduce(0) { $0 + $1.deltaSeconds }
        let out = try shippedEngine().evaluate(canonical(RunInput(context: .init(initialTick: start, targetTick: end), catalog: c, state: s, events: events))), a = try JSONDecoder().decode(Answer.self, from: out)
        if a.result == "reject" { throw TestEngine.Refused(index: a.index!, reason: a.reason!) }
        guard a.result == "complete" else { throw Fault(cause: a.cause ?? a.result ?? "") }
        return (a.state!, a.effects!)
    }
}

let designCorpus: [CorpusCase] = try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: repository.appendingPathComponent("engine/corpus/machines-2.json")))
/// The rules with designs, taken from the shared corpus.
let designs: DesignsCatalog = { struct Input: Decodable { var catalog: DesignsCatalog }; return try! JSONDecoder().decode(Input.self, from: Data(designCorpus[0].input.utf8)).catalog }()
func edited(_ change: (inout DesignsCatalog) -> Void) -> DesignsCatalog { var c = designs; change(&c); return c }

/// A machine of rule 3 that has reached every stage up to the named one, with speed and price level to match.
func building(_ stage: String?, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    var s = at(stage), passed: [MachinesCatalog.Stage] = []
    if let stage { passed = Array(designs.stages[...designs.stages.firstIndex { $0.feature == stage }!]) }
    s.stateVersion = 3; s.operations = passed.last?.operations ?? "0"
    s.speed = MachinesEngine.text(passed.reduce(1) { $0 * Decimal($1.speed) }); s.priceLevel = MachinesEngine.text(passed.reduce(1) { $0 * Decimal($1.prices) })
    s.unlocks = passed.map { .init(feature: $0.feature, source: $0.feature, catalogId: "machines.2", tick: 0) }
    change(&s)
    return s
}
/// Levels of an upgrade or project and a design, as this catalog would have granted them.
func bought(_ item: String, _ level: Int) -> MachineState.Installed { .init(item: item, level: level, bonus: level * designs.upgrades.first { $0.item == item }!.bonus) }
func studied(_ project: String, _ level: Int) -> MachineState.Studied { .init(feature: project, level: level, bonusBps: level * designs.research.first { $0.feature == project }!.bonusBps) }
func built(_ items: String...) -> [MachineState.Built] { designs.designs.filter { items.contains($0.item) }.map { .init(item: $0.item, bonus: $0.bonus) } }
