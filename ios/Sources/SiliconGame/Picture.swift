import Foundation

// The living machine as plain values, without any drawing, so tests on any computer can check it.

/// The stages that have a picture, in order.
public enum MachineStage: String, Sendable, CaseIterable, Comparable {
    case transistor, logicGate, register, adder, processor, computer, workstation, server, supercomputer, dataCenter, edgeNetwork, computeGrid, quantumComputer, neuralNetwork, artificialIntelligence, generalIntelligence, superintelligence, autonomousFactory, planetaryNetwork, planetaryComputer, orbitalComputer, lunarGrid, dysonSwarm, matrioshkaBrain, interstellarNetwork, galacticIntelligence, blackHoleComputer, realitySimulator, universeEngine, digitalSingularity
    public static func < (a: Self, b: Self) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
    /// The last stage of a machine that this app has a picture for.
    // @spec CLI-PIC-001, CLI-PIC-014
    init(of s: MachineState) { self = Self.allCases.last { s.has($0.rawValue) } ?? .transistor }
    var earlier: MachineStage? { Self.allCases.last { $0 < self } }
}
/// How many places of a part are filled, and how far the outline of the next one is closed, from 0 to 1.
public struct Filled: Sendable, Equatable { public var count: Int, of: Int, next: Double }
extension Filled {
    init?(_ stage: MachineStage, _ group: PartGroup, owned: Int) { self.init(stage, group, owned: String(max(0, owned))) }
    /// Each place stands for the same factor more parts. Missing where the picture of the stage has no places for the part.
    // @spec CLI-PIC-003, CLI-PIC-004, CLI-PIC-005
    init?(_ stage: MachineStage, _ group: PartGroup, owned: String) {
        guard let (places, first, full) = Self.table[stage]?[group] else { return nil }
        guard owned.contains(where: { $0 != "0" }) else { self.init(count: 0, of: places, next: 0); return }
        // The tiny addition keeps a number that lies exactly on an edge from being rounded below it.
        let way = Double(places - 1) * (Digits.log(owned) - log(first)) / log(full / first) + 1e-9, count = min(places, max(1, 1 + Int(way.rounded(.down))))
        self.init(count: count, of: places, next: count == places ? 0 : max(0, way - Double(count - 1)))
    }
    /// The places of each part, and the numbers owned with which the first and the last one fill. They come from simulated players and are only for drawing.
    private static let table: [MachineStage: [PartGroup: (places: Int, first: Double, full: Double)]] = [
        .transistor: [.compute: (3, 1, 3), .memory: (3, 1, 3)],
        .logicGate: [.compute: (4, 3, 6), .memory: (4, 3, 6)],
        .register: [.compute: (8, 6, 27), .memory: (8, 6, 30)],
        .adder: [.compute: (10, 27, 600), .memory: (6, 30, 250), .power: (4, 10, 54)],
        // @spec CLI-PIC-075
        .processor: [.compute: (9, 600, 1.1e5), .memory: (8, 250, 2.4e4), .power: (12, 54, 3700)],
        .computer: [.compute: (4, 1.1e5, 8.3e7), .memory: (6, 2.4e4, 9.1e7), .power: (5, 3700, 9.1e7)],
        .workstation: [.compute: (6, 8.3e7, 1e10), .memory: (20, 9.1e7, 1.1e10), .power: (8, 9.1e7, 1.1e10)],
        .server: [.compute: (8, 1e10, 2.4e14), .memory: (24, 1.1e10, 2.6e14), .power: (12, 1.1e10, 2.5e14)],
        .supercomputer: [.compute: (12, 2.4e14, 2.6e18), .memory: (24, 2.6e14, 2.6e18), .power: (12, 2.5e14, 2.4e18)],
        // @spec CLI-PIC-063
        .dataCenter: [.compute: (10, 2.6e18, 1.7e21), .memory: (20, 2.6e18, 1.1e21), .power: (12, 2.4e18, 1.1e21), .network: (8, 2.6e18, 1.1e21)],
        .edgeNetwork: [.compute: (13, 1.7e21, 1.6e23), .memory: (16, 1.1e21, 3e23), .power: (12, 1.1e21, 1.4e23), .network: (12, 1.1e21, 1.4e23)],
        .computeGrid: [.compute: (12, 1.6e23, 1.2e26), .memory: (32, 3e23, 1.3e26), .power: (12, 1.4e23, 1.3e26), .network: (17, 1.4e23, 1.3e26)],
        .quantumComputer: [.compute: (17, 1.2e26, 4.9e29), .memory: (16, 1.3e26, 3.8e29), .power: (9, 1.3e26, 3.7e29), .network: (24, 1.3e26, 6.3e29)],
        .neuralNetwork: [.compute: (17, 4.9e29, 3.4e34), .memory: (14, 3.8e29, 3.8e34), .power: (14, 3.7e29, 3.7e34), .network: (20, 6.3e29, 4.1e34)],
        .artificialIntelligence: [.compute: (17, 7e34, 1.7e39), .memory: (16, 9.2e34, 1.1e39), .power: (12, 7.3e34, 1.1e39), .network: (12, 1.3e35, 1.1e39)],
        .generalIntelligence: [.compute: (13, 1.7e39, 4.3e42), .memory: (18, 1.1e39, 6.6e42), .power: (12, 1.1e39, 4.2e42), .network: (18, 1.1e39, 4.3e42)],
        .superintelligence: [.compute: (16, 4.3e42, 5e44), .memory: (16, 6.6e42, 6.8e44), .power: (12, 4.2e42, 6.4e44), .network: (14, 4.3e42, 5.5e44)],
        .autonomousFactory: [.compute: (11, 5e44, 3.5e48), .memory: (20, 6.8e44, 3.8e48), .power: (12, 6.4e44, 4.2e48), .network: (12, 5.5e44, 3.8e48)],
        .planetaryNetwork: [.compute: (15, 3.5e48, 3.7e51), .memory: (16, 3.8e48, 4.1e51), .power: (12, 4.2e48, 4.4e51), .network: (21, 3.8e48, 6.3e51)],
        .planetaryComputer: [.compute: (17, 3.7e51, 2.5e55), .memory: (24, 4.1e51, 2.8e55), .power: (16, 4.4e51, 2.8e55), .network: (16, 6.3e51, 3.2e55)],
        .orbitalComputer: [.compute: (13, 2.5e55, 3e60), .memory: (12, 2.8e55, 3.4e60), .power: (12, 2.8e55, 5.2e60), .network: (12, 5.2e55, 3.4e60)],
        .lunarGrid: [.compute: (11, 3e60, 2e65), .memory: (18, 3.4e60, 3.5e65), .power: (12, 5.2e60, 2.2e65), .network: (12, 3.4e60, 2.3e65)],
        .dysonSwarm: [.compute: (15, 2e65, 5.1e69), .memory: (14, 3.5e65, 5.6e69), .power: (14, 2.2e65, 6.4e69), .network: (14, 2.3e65, 5.6e69)],
        .matrioshkaBrain: [.compute: (17, 5.1e69, 3.2e75), .memory: (20, 5.6e69, 3.5e75), .power: (12, 6.4e69, 3.5e75), .network: (16, 5.6e69, 5.3e75)],
        .interstellarNetwork: [.compute: (17, 3.2e75, 3.3e82), .memory: (12, 3.5e75, 3.6e82), .power: (12, 3.5e75, 3.6e82), .network: (12, 5.3e75, 6e82)],
        .galacticIntelligence: [.compute: (15, 6.4e82, 1.3e90), .memory: (20, 7e82, 1.4e90), .power: (12, 7e82, 1.5e90), .network: (16, 1e83, 1.4e90)],
        .blackHoleComputer: [.compute: (17, 1.3e90, 3.4e95), .memory: (12, 1.4e90, 3.8e95), .power: (12, 1.5e90, 3.7e95), .network: (16, 1.4e90, 3.7e95)],
        .realitySimulator: [.compute: (15, 3.4e95, 6.3e99), .memory: (14, 3.8e95, 1.4e100), .power: (12, 3.7e95, 7e99), .network: (16, 3.7e95, 7e99)],
        .universeEngine: [.compute: (13, 6.3e99, 2.2e108), .memory: (18, 1.4e100, 4.5e108), .power: (12, 7e99, 2.5e108), .network: (12, 7e99, 2.5e108)],
        .digitalSingularity: [.compute: (13, 2.2e108, 1.1e115), .memory: (12, 4.5e108, 1.2e115), .power: (12, 2.5e108, 1.2e115), .network: (12, 2.5e108, 1.2e115)]
    ]
}
/// A main line in points of the picture. `used` is narrower than `width` only under rule 1.
public struct PictureLine: Sendable, Equatable { public var item: Item, width: Double, used: Double }

/// Everything the picture of a machine shows. Every picture is 390 wide and 340 high.
public struct Picture: Sendable, Equatable {
    public static let width = 390.0, height = 340.0
    public var stage: MachineStage, places: [PartGroup: Filled], lines: [PictureLine], output: Double
    /// How close together the pulses stand, from 0 for the widest spacing to 1 for the closest.
    public var pulses: Double
    /// Missing before coolers are open, 0 while the player owns none, and 1 at the highest level.
    public var coolers: Double?
    /// One for each research slot, and whether a project runs in it. Empty before research is open.
    public var labs: [Bool]
    /// One for each built design.
    public var marks: [Ink.Layer]
    public var overclock: Bool
    /// The parts of the machine, so that an earlier picture can be filled with them too.
    var owned: [PartGroup: String] = [:]

    /// The fullest machine there is, for the measurement.
    // @spec CLI-PIC-042
    public static let busiest = full(.computeGrid, lines: 6, coolers: 1, labs: [true, true], marks: [.metal, .diffusion, .contact, .link, .output, .metal], overclock: true)
    /// A finished machine, as it stands inside the later ones.
    static func full(_ stage: MachineStage, lines width: Double = 6, coolers: Double = 0.5, labs: [Bool] = [], marks: [Ink.Layer] = [], overclock: Bool = false) -> Picture {
        let places = filled(stage, [:]), items: [Item] = [.core, .memory] + (places[.power] == nil ? [] : [.supply]) + (places[.network] == nil ? [] : [.link])
        return Picture(stage: stage, places: places, lines: items.map { PictureLine(item: $0, width: width, used: width) }, output: width * Double(items.count), pulses: 1, coolers: stage >= .processor ? coolers : nil, labs: labs, marks: marks, overclock: overclock)
    }
    /// The same machine in the picture of an earlier stage, while the zoom out of it waits.
    func at(_ earlier: MachineStage) -> Picture {
        guard earlier != stage else { return self }
        var p = self; p.stage = earlier; p.places = Self.filled(earlier, owned); p.lines.removeAll { $0.item == .supply && p.places[.power] == nil || $0.item == .link && p.places[.network] == nil }
        if earlier < .processor { p.coolers = nil }
        if earlier == .transistor { p.labs = [] }
        return p
    }
    private static func filled(_ stage: MachineStage, _ owned: [PartGroup: String]) -> [PartGroup: Filled] {
        PartGroup.allCases.reduce(into: [:]) { all, group in all[group] = Filled(stage, group, owned: owned[group] ?? "1" + String(repeating: "0", count: 130)) }
    }
    /// What glows during Overclock.
    // @spec CLI-PIC-012
    public var glowing: Set<Ink.Subject> {
        guard overclock else { return [] }
        let filled = places.flatMap { group, f in (0..<f.count).map { Ink.Subject.place(group, $0) } }, busy = labs.indices.filter { labs[$0] }.map { Ink.Subject.lab($0) }
        return Set(lines.map { .line($0.item) } + filled + busy + [.output])
    }
}
extension Picture {
    /// All lines together are this wide.
    private static let whole = 18.0, least = 3.0
    // @spec CLI-UI-021, CLI-UI-048, CLI-PIC-006, CLI-PIC-009, CLI-PIC-010, CLI-PIC-011, CLI-PIC-053
    init(_ s: MachineState, _ rules: Rulebook, _ panel: Panel) {
        let stage = MachineStage(of: s), owned: [PartGroup: String] = [.compute: s.owned(.core), .memory: s.owned(.memory), .power: s.owned(.supply), .network: s.owned(.link)]
        var lines = panel.circuit.map { l in let w = max(Self.least, Self.whole * l.width); return PictureLine(item: l.item, width: w, used: w) }, output = lines.reduce(0) { $0 + $1.width }
        if case .foundation = rules, let narrow = lines.map(\.width).min() {
            // The scarcest part decides how much gets through.
            for i in lines.indices { lines[i].used = narrow }
            output = narrow
        }
        self.init(stage: stage, places: Self.filled(stage, owned), lines: lines, output: output, pulses: Self.way(s, rules, stage), coolers: rules.cooling(s),
            labs: rules.researches(s) ? (0..<max(panel.labs, s.running.count)).map { $0 < s.running.count } : [], marks: rules.shown(s).map { Ink.Layer(raising: $0.effects[0].raises) }, overclock: panel.overclock.active, owned: owned)
    }
    /// How much of the way to the next stage is done, counted in factors. In the last stage its last step takes the place of the next stage.
    // @spec CLI-PIC-007, CLI-PIC-008
    private static func way(_ s: MachineState, _ rules: Rulebook, _ stage: MachineStage) -> Double {
        let next: String? = if let c = rules.growth { c.ladder.dropFirst(s.steps).first { $0.number == 1 }?.operations ?? (s.steps < c.ladder.count ? c.ladder.last?.operations : nil) } else { rules.next(s)?.operations }
        guard let next else { return 1 }
        let size = { (operations: String?) in Digits.log(operations ?? "1") }, start = size(rules.goals.first { $0.feature == stage.rawValue }?.operations)
        return min(1, max(0, (size(s.operations) - start) / (size(next) - start)))
    }
}
extension Rulebook {
    /// The share of all cooler levels. Nil before coolers are open.
    fileprivate func cooling(_ s: MachineState) -> Double? {
        switch self {
        case .foundation: nil
        case .machines(let c): s.has(c.cooler.from) ? Double(s.coolers) / Double(c.cooler.limit) : nil
        case .designs, .skills, .networks: goods!.upgrades.first { $0.raises == "awaySeconds" && s.has($0.from) }.map { Double(s.level(Item($0.item))) / Double($0.limit) }
        }
    }
    fileprivate func researches(_ s: MachineState) -> Bool {
        switch self {
        case .foundation(let c): s.has(c.research.feature)
        case .machines(let c): c.research.contains { s.has($0.from) }
        case .designs, .skills, .networks: goods!.research.contains { s.has($0.from) }
        }
    }
    /// The designs a machine has, in the order of the list.
    func built(_ s: MachineState) -> [Goods.Design] { let mine = Set(s.built.map(\.item)); return goods?.designs.filter { mine.contains($0.item) } ?? [] }
    /// Those with a mark on the picture. From Data Center on only the newest six have one.
    // @spec CLI-PIC-011
    func shown(_ s: MachineState) -> [Goods.Design] { let all = built(s); return s.has(MachineStage.dataCenter.rawValue) ? all.suffix(6) : all }
}
extension Ink.Layer {
    init(raising: String) {
        self = switch raising { case "core", "operations": .metal; case "memory", "cycles": .diffusion; case "supply", "away", "overclock", "overclockLength": .contact; case "link": .link; default: .output }
    }
}
extension Words {
    /// The whole picture in one sentence for VoiceOver.
    // @spec CLI-PIC-034, CLI-UI-021, CLI-UI-048
    static func picture(_ p: Picture, _ s: MachineState, _ panel: Panel, _ rules: Rulebook) -> String {
        func count(_ n: String, _ one: String, _ many: String) -> String { "\(grouped(n)) \(n == "1" ? one : many)" }
        func count(_ n: Int, _ one: String, _ many: String) -> String { count(String(n), one, many) }
        var parts = [count(s.owned(.core), "core", "cores"), count(s.owned(.memory), "memory bank", "memory banks")]
        if p.places[.power] != nil { parts.append(count(s.owned(.supply), "power supply", "power supplies")) }
       
        if p.places[.network] != nil { parts.append(count(s.owned(.link), "link", "links")) }
        let coolers = s.level(.cooler); if coolers > 0 { parts.append(count(coolers, "cooler", "coolers")) }
        if !s.built.isEmpty { parts.append(count(s.built.count, "design", "designs")) }
        let running = s.running.map { rules.name($0.feature ?? rules.projects[0]) }
        return ([panel.stage.map { $0.spoken.replacing("Stage: ", with: "") } ?? name(p.stage.rawValue), list(parts), panel.limitingText ?? panel.spoken["circuit"]].compactMap { $0 }
            + (running.isEmpty ? [] : ["Research runs on " + list(running)]) + (p.overclock ? ["Overclock runs"] : [])).joined(separator: ". ") + "."
    }
}
