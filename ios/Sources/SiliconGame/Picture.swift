import Foundation

// The living machine as plain values, without any drawing, so tests on any computer can check it.

/// The stages that have a picture, in order.
public enum MachineStage: String, Sendable, CaseIterable, Comparable {
    case transistor, logicGate, register, adder, processor, computer, workstation, server, supercomputer, dataCenter, edgeNetwork, computeGrid, quantumComputer, neuralNetwork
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
        guard let number = Double(owned), number > 0 else { self.init(count: 0, of: places, next: 0); return }
        // The tiny addition keeps a number that lies exactly on an edge from being rounded below it.
        let way = Double(places - 1) * log(number / first) / log(full / first) + 1e-9, count = min(places, max(1, 1 + Int(way.rounded(.down))))
        self.init(count: count, of: places, next: count == places ? 0 : max(0, way - Double(count - 1)))
    }
    /// The places of each part, and the numbers owned with which the first and the last one fill. They come from simulated players and are only for drawing.
    private static let table: [MachineStage: [PartGroup: (places: Int, first: Double, full: Double)]] = [
        .transistor: [.compute: (3, 1, 3), .memory: (3, 1, 3)],
        .logicGate: [.compute: (4, 3, 6), .memory: (4, 3, 6)],
        .register: [.compute: (8, 6, 27), .memory: (8, 6, 30)],
        .adder: [.compute: (10, 27, 80), .memory: (6, 30, 50), .power: (4, 1, 27)],
        .processor: [.compute: (9, 30, 13_000), .memory: (8, 30, 3400), .power: (12, 27, 680)],
        .computer: [.compute: (4, 13_000, 80_000), .memory: (6, 3400, 90_000), .power: (5, 680, 60_000)],
        .workstation: [.compute: (6, 90_000, 2e6), .memory: (20, 100_000, 2.2e6), .power: (8, 80_000, 1.6e6)],
        .server: [.compute: (8, 2.5e6, 4.6e9), .memory: (24, 2.8e6, 5.2e9), .power: (12, 2.5e6, 5.4e9)],
        .supercomputer: [.compute: (12, 4.7e9, 38e9), .memory: (24, 5.4e9, 44e9), .power: (12, 5.5e9, 45e9)],
        // @spec CLI-PIC-063
        .dataCenter: [.compute: (10, 6.6e11, 1e13), .memory: (20, 8.8e11, 6e12), .power: (12, 7.6e11, 6e12), .network: (8, 6.6e11, 6e12)],
        .edgeNetwork: [.compute: (13, 1e13, 4e14), .memory: (16, 6e12, 9e14), .power: (12, 6e12, 4.5e14), .network: (12, 6e12, 4.5e14)],
        .computeGrid: [.compute: (12, 4e14, 6e16), .memory: (32, 9e14, 8e16), .power: (12, 4.5e14, 1e17), .network: (17, 4.5e14, 6e16)],
        .quantumComputer: [.compute: (17, 6e16, 1.7e20), .memory: (16, 8e16, 1.9e20), .power: (9, 1e17, 1.8e20), .network: (24, 6e16, 4e20)],
        .neuralNetwork: [.compute: (17, 1.8e20, 2e24), .memory: (14, 1.9e20, 2e24), .power: (14, 1.8e20, 2e24), .network: (20, 4e20, 4e24)]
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
        PartGroup.allCases.reduce(into: [:]) { all, group in all[group] = Filled(stage, group, owned: owned[group] ?? "1" + String(repeating: "0", count: 40)) }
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
        let size = { (operations: String?) in log(max(1, operations.flatMap(Double.init) ?? 1)) }, start = size(rules.goals.first { $0.feature == stage.rawValue }?.operations)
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
        if p.places[.network] != nil { parts.append(count(s.owned(.link), "link", "links")) } // @spec CLI-PIC-064
        let coolers = s.level(.cooler); if coolers > 0 { parts.append(count(coolers, "cooler", "coolers")) }
        if !s.built.isEmpty { parts.append(count(s.built.count, "design", "designs")) }
        let running = s.running.map { rules.name($0.feature ?? rules.projects[0]) }
        return ([panel.stage.map { $0.spoken.replacing("Stage: ", with: "") } ?? name(p.stage.rawValue), list(parts), panel.limitingText ?? panel.spoken["circuit"]].compactMap { $0 }
            + (running.isEmpty ? [] : ["Research runs on " + list(running)]) + (p.overclock ? ["Overclock runs"] : [])).joined(separator: ". ") + "."
    }
}
