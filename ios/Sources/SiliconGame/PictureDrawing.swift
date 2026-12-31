import Foundation

// Where everything stands in the pictures. A painter turns these steps into colors, see PictureView.swift.

public struct Point: Sendable, Equatable { public var x: Double, y: Double }
public struct Box: Sendable, Equatable { public var x: Double, y: Double, width: Double, height: Double }
/// One drawing step.
public struct Ink: Sendable, Equatable {
    /// What a color stands for: Compute, Memory, Power, Network, parts of a gate, the output, cooling and research. Each has its own hatching.
    public enum Layer: String, Sendable, CaseIterable { case metal, diffusion, contact, link, gate, output, cool, lab }
    /// What a step stands for. `other` is only there for the look.
    public enum Subject: Sendable, Hashable { case place(PartGroup, Int), line(Item), unused(Item), output, coolers, lab(Int), other }
    public enum Style: Sendable, Equatable {
        case solid, hatched, line(width: Double)
        /// An empty place. `closed` is the share of its outline that is already drawn through.
        case dashed(closed: Double)
        /// A whole earlier machine, drawn with the picture of its stage.
        case machine(MachineStage)
    }
    /// The form of a place, which tells the sections apart without color.
    public enum Shape: String, Sendable { case box, cell, bars, ring }
    public var shape: Shape? = nil
    public var subject: Subject, style: Style, layer: Layer, box: Box, points: [Point] = [], turn = 0.0, opacity = 1.0
}

extension Picture {
    /// The drawing steps of everything that stands still. With `contrast`, outlines and lines have their full color.
    // @spec CLI-PIC-001, CLI-PIC-002, CLI-PIC-004, CLI-PIC-006, CLI-PIC-009, CLI-PIC-010, CLI-PIC-037, CLI-UI-021, CLI-UI-048
    public func still(contrast: Bool = false) -> [Ink] {
        let plan = Plan.of(stage), pale = contrast ? 1.0 : 0.4, base = contrast ? 1.0 : 0.32
        var ink = plan.ground
        if contrast { for i in ink.indices { ink[i].opacity = 1 } }
        func line(_ subject: Ink.Subject, _ layer: Ink.Layer, _ width: Double, _ points: [Point], _ opacity: Double? = nil) { ink.append(Ink(subject: subject, style: .line(width: width), layer: layer, box: Box(around: points), points: points, opacity: contrast ? 1 : opacity ?? base)) }
        for w in plan.wires { line(.other, w.layer, w.width, w.points, w.opacity) }
        if let coolers {
            for path in plan.channels {
                if coolers > 0 { line(.coolers, .cool, 2 + 6 * coolers, path) } else { ink.append(Ink(subject: .coolers, style: .dashed(closed: 0), layer: .cool, box: Box(around: path), points: path, opacity: pale)) }
            }
        }
        for l in lines {
            let (layer, path) = l.item == .core ? (Ink.Layer.metal, plan.core) : l.item == .memory ? (.diffusion, plan.memory) : l.item == .link ? (.link, plan.link) : (.contact, plan.supply)
            guard path.count > 1 else { continue }
            line(.line(l.item), layer, l.width, path)
            if l.used < l.width { ink.append(Ink(subject: .unused(l.item), style: .hatched, layer: layer, box: Box(around: path), points: path)) }
        }
        line(.output, .output, output, plan.output)
        for (group, spots) in [(PartGroup.compute, plan.compute), (.memory, plan.cells), (.power, plan.power), (.network, plan.links)] {
            // @spec CLI-PIC-069
            guard let f = places[group] else { continue }
            let shape: Ink.Shape = switch group { case .memory: .cell; case .power: .bars; case .network: .ring; default: .box }
            for (i, spot) in spots.enumerated() {
                let filled = i < f.count, style: Ink.Style = filled ? spot.machine ? .machine(stage.earlier!) : spot.solid ? .solid : .hatched : .dashed(closed: i == f.count ? f.next : 0)
                ink.append(Ink(shape: shape, subject: .place(group, i), style: style, layer: spot.layer, box: spot.box, turn: spot.turn, opacity: filled ? 1 : pale))
            }
        }
        for (i, busy) in labs.enumerated() where i < plan.labs.count { ink.append(Ink(subject: .lab(i), style: busy ? .solid : .dashed(closed: 0), layer: .lab, box: plan.labs[i], opacity: busy ? 1 : pale)) }
        return ink
    }
    /// What lights up when a decision changes something. A design's mark stands below the picture and is not part of it.
    // @spec CLI-PIC-015
    func lit(_ target: Target, in still: [Ink]) -> [Ink] {
        func places(_ part: PartGroup) -> [Ink] { still.filter { ink in if case .place(let group, let i) = ink.subject { return group == part && i < self.places[group]!.count }; return false } }
        return switch target {
        case .place(let group): places(group).suffix(1)
        case .section(let group): places(group)
        case .lab(let i): still.filter { $0.subject == .lab(i) }
        case .coolers: still.filter { $0.subject == .coolers }
        case .mark: []
        case .machine: [Ink(subject: .other, style: .solid, layer: .output, box: Box(x: 4, y: 4, width: Self.width - 8, height: Self.height - 8))]
        }
    }
    /// Where an earlier machine lies in a later picture. The zoom between them starts there.
    static func place(of early: MachineStage, in late: MachineStage) -> Box {
        MachineStage.allCases.filter { $0 > early && $0 <= late }.reduce(Box(x: 0, y: 0, width: width, height: height)) { box, stage in // From the inside out.
            let home = Plan.of(stage).compute[0].box, k = home.width / width
            return Box(x: home.x + box.x * k, y: home.y + box.y * k, width: box.width * k, height: box.height * k)
        }
    }
}
private extension Box {
    init(around p: [Point]) { let x = p.map(\.x), y = p.map(\.y); self.init(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!) }
}

/// The fixed positions of one picture.
private struct Plan {
    struct Spot { var box: Box, layer: Ink.Layer, solid = false, machine = false, turn = 0.0 }
    struct Wire { var layer: Ink.Layer, width: Double, points: [Point], opacity: Double? = nil }
    /// Shapes and wires that are only there for the look.
    var ground: [Ink] = [], wires: [Wire] = []
    var core: [Point], memory: [Point], supply: [Point] = [], link: [Point] = [], output: [Point], channels: [[Point]] = []
    /// The first spot of `compute` is the whole earlier machine.
    var compute: [Spot], cells: [Spot], power: [Spot] = [], links: [Spot] = [], labs: [Box] = []

    static func of(_ stage: MachineStage) -> Plan { all[stage]! }
    private static let all: [MachineStage: Plan] = [.transistor: transistor, .logicGate: logicGate, .register: register, .adder: adder, .processor: processor, .computer: computer, .workstation: workstation, .server: server, .supercomputer: supercomputer,
        .dataCenter: dataCenter, .edgeNetwork: edgeNetwork, .computeGrid: computeGrid, .quantumComputer: quantumComputer, .neuralNetwork: neuralNetwork,
        .artificialIntelligence: artificialIntelligence, .generalIntelligence: generalIntelligence, .superintelligence: superintelligence, .autonomousFactory: autonomousFactory, .planetaryNetwork: planetaryNetwork, .planetaryComputer: planetaryComputer,
        .orbitalComputer: orbitalComputer, .lunarGrid: lunarGrid, .dysonSwarm: dysonSwarm, .matrioshkaBrain: matrioshkaBrain, .interstellarNetwork: interstellarNetwork,
        .galacticIntelligence: galacticIntelligence, .blackHoleComputer: blackHoleComputer, .realitySimulator: realitySimulator, .universeEngine: universeEngine, .digitalSingularity: digitalSingularity]

    private static func path(_ numbers: Double...) -> [Point] { stride(from: 0, to: numbers.count, by: 2).map { Point(x: numbers[$0], y: numbers[$0 + 1]) } }
    private static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Box { Box(x: x, y: y, width: w, height: h) }
    /// Every machine has the shape of the picture, so it can become the whole picture.
    private static func machine(_ x: Double, _ y: Double, _ w: Double, turn: Double = 0) -> Spot { Spot(box: box(x, y, w, w * Picture.height / Picture.width), layer: .metal, machine: true, turn: turn) }
    private static func part(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ layer: Ink.Layer, solid: Bool = false, turn: Double = 0) -> Spot { Spot(box: box(x, y, w, h), layer: layer, solid: solid, turn: turn) }
    private static func shape(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ layer: Ink.Layer, _ style: Ink.Style = .hatched, _ opacity: Double = 1) -> Ink { Ink(subject: .other, style: style, layer: layer, box: box(x, y, w, h), opacity: opacity) }
    private static func row<T>(_ n: Int, _ make: (Double) -> T) -> [T] { (0..<n).map { make(Double($0)) } }

    /// A gate crosses a strip of silicon between two terminals.
    private static let transistor = Plan(
        ground: [shape(145, 34, 100, 256, .diffusion), shape(159, 48, 72, 62, .metal, .hatched, 0.55), shape(159, 214, 72, 62, .metal, .hatched, 0.55), shape(62, 148, 266, 44, .gate, .solid)],
        wires: [Wire(layer: .gate, width: 16, points: path(0, 170, 62, 170))],
        core: path(195, 0, 195, 48), memory: path(0, 308, 180, 308, 180, 276), output: path(210, 276, 210, 308, 390, 308),
        compute: row(3) { part(165 + $0 * 22, 71, 16, 16, .metal, solid: true) }, cells: row(3) { part(165 + $0 * 22, 237, 16, 16, .diffusion, solid: true) })
    /// Four transistors, joined by contacts.
    private static let logicGate = Plan(
        wires: [Wire(layer: .metal, width: 6, points: path(108, 14, 108, 34)), Wire(layer: .gate, width: 7, points: path(0, 90, 195, 90, 195, 242, 218, 242)), Wire(layer: .diffusion, width: 6, points: path(108, 146, 108, 186)), Wire(layer: .output, width: 6, points: path(282, 298, 282, 322))],
        core: path(0, 14, 282, 14, 282, 34), memory: path(0, 166, 282, 166, 282, 186), output: path(108, 298, 108, 324, 390, 324),
        compute: [machine(44, 34, 128), machine(218, 34, 128), machine(44, 186, 128), machine(218, 186, 128)],
        cells: [(108, 166), (282, 166), (195, 90), (195, 242)].map { part($0.0 - 9, $0.1 - 9, 18, 18, .diffusion, solid: true) }, labs: [box(354, 44, 26, 52), box(354, 106, 26, 52)])
    /// Eight gates, each with a cell that keeps its value.
    private static let register = Plan(
        wires: row(4) { Wire(layer: .metal, width: 5, points: path(57 + $0 * 92, 14, 57 + $0 * 92, 186)) } + row(4) { Wire(layer: .diffusion, width: 5, points: path(57 + $0 * 92, 300, 57 + $0 * 92, 320)) },
        core: path(0, 14, 333, 14), memory: path(0, 320, 336, 320), output: path(57, 196, 390, 196),
        compute: row(8) { machine(16 + $0.truncatingRemainder(dividingBy: 4) * 92, 24 + ($0 / 4).rounded(.down) * 84, 82) },
        cells: row(8) { part(16 + $0 * 46, 212, 36, 88, .diffusion) }, labs: [box(346, 308, 16, 26), box(368, 308, 16, 26)])
    /// Two registers, and a carry that runs down the diagonal. Power arrives as rails at the sides.
    private static let adder = Plan(
        wires: [Wire(layer: .contact, width: 8, points: path(377, 0, 377, 340)), Wire(layer: .metal, width: 6, points: path(273, 142, 273, 260))] + row(5) { Wire(layer: .diffusion, width: 3, points: path(91 + $0 * 34, 288, 91 + $0 * 34, 236 + $0 * 13)) },
        core: path(117, 136, 117, 200), memory: path(57, 288, 57, 202), supply: path(14, 0, 14, 340), output: row(8) { path(64 + $0 * 38, 186 + $0 * 15, 88 + $0 * 38, 186 + $0 * 15) }.flatMap { $0 } + path(390, 291),
        compute: [machine(44, 14, 146), machine(200, 14, 146)] + row(8) { part(50 + $0 * 38, 172 + $0 * 15, 28, 28, .metal) },
        cells: row(6) { part(44 + $0 * 34, 290, 26, 38, .diffusion) }, power: [(24, 52), (350, 52), (24, 232), (350, 232)].map { part($0.0, $0.1, 18, 16, .contact, solid: true) }, labs: [box(252, 298, 26, 34), box(284, 298, 26, 34)])
    /// A die with groups of contacts around its edge.
    private static let processor = Plan(
        ground: [shape(52, 26, 286, 288, .metal, .dashed(closed: 1), 0.5), shape(78, 270, 146, 34, .gate)],
        wires: [Wire(layer: .metal, width: 4, points: path(72, 174, 252, 174))] + row(4) { Wire(layer: .diffusion, width: 3, points: path(297, 82 + $0 * 48, 297, 88 + $0 * 48)) },
        core: path(72, 106, 252, 106), memory: path(260, 240, 338, 240), supply: path(44, 255, 236, 255), output: path(224, 300, 390, 300), channels: [path(64, 38, 254, 38, 254, 240, 64, 240, 64, 38)],
        compute: row(9) { machine(72 + $0.truncatingRemainder(dividingBy: 3) * 60, 48 + ($0 / 3).rounded(.down) * 68, 54) },
        cells: row(8) { part(266 + $0.truncatingRemainder(dividingBy: 2) * 34, 38 + ($0 / 2).rounded(.down) * 48, 28, 42, .diffusion) },
        power: row(3) { k in [part(80 + k * 88, 4, 64, 14, .contact, solid: true), part(346, 46 + k * 88, 14, 64, .contact, solid: true), part(80 + k * 88, 322, 64, 14, .contact, solid: true), part(30, 46 + k * 88, 14, 64, .contact, solid: true)] }.flatMap { $0 },
        labs: [box(246, 256, 38, 30), box(292, 256, 38, 30)])
    /// The processor on a board, with memory sticks, a power supply and cards.
    private static let computer = Plan(
        ground: [shape(8, 8, 374, 324, .metal, .dashed(closed: 1), 0.4), shape(28, 262, 132, 54, .contact, .dashed(closed: 1), 0.8)],
        wires: row(4) { Wire(layer: .diffusion, width: 3, points: path(204, 92 + $0 * 9, 236 - $0 * 4, 92 + $0 * 9, 236 - $0 * 4, 112 + $0 * 28, 252, 112 + $0 * 28)) } + row(3) { Wire(layer: .contact, width: 3, points: path(62 + $0 * 56 - $0 * 10, 262, 62 + $0 * 46, 196)) },
        core: path(204, 156, 214, 156, 214, 258, 244, 258), memory: path(204, 66, 366, 66), supply: path(130, 262, 130, 196), output: path(180, 196, 180, 304, 228, 304, 228, 326, 390, 326), channels: [path(28, 40, 212, 40, 212, 202, 28, 202, 28, 40)],
        compute: [machine(36, 48, 168)] + row(3) { part(244, 250 + $0 * 23, 124, 14, .metal) },
        cells: row(6) { part(252 + $0 * 20, 34, 13, 190, .diffusion) }, power: row(5) { part(38 + $0 * 24, 272, 15, 34, .contact, solid: true) }, labs: [box(28, 212, 34, 40), box(70, 212, 34, 40)])
    /// Two computers around one power column.
    private static let workstation = Plan(
        wires: [Wire(layer: .metal, width: 4, points: path(178, 262, 222, 262, 222, 133))],
        core: path(178, 133, 376, 133), memory: path(178, 236, 376, 236), supply: path(202, 0, 202, 340), output: path(178, 178, 390, 178), channels: [path(0, 166, 184, 166, 184, 8, 10, 8, 10, 332, 184, 332, 184, 176, 0, 176)],
        compute: [machine(20, 18, 158), machine(20, 184, 158)] + row(4) { part(232 + $0 * 38, 112, 30, 42, .metal) },
        cells: row(20) { i in let r = (i / 5).rounded(.down); return part(232 + i.truncatingRemainder(dividingBy: 5) * 30, 16 + r * 36 + (r > 1 ? 114 : 0), 23, 29, .diffusion) },
        power: row(8) { part(194, 5 + $0 * 42, 16, 36, .contact, solid: true) }, labs: [box(232, 288, 44, 30), box(288, 288, 44, 30)])
    /// A rack of workstations between two bus bars.
    private static let server = Plan(
        wires: [Wire(layer: .contact, width: 8, points: path(328, 0, 328, 340)), Wire(layer: .diffusion, width: 5, points: path(363, 0, 363, 282))],
        core: path(185, 340, 185, 0), memory: path(27, 0, 27, 282), supply: path(62, 0, 62, 340), output: path(202, 340, 202, 0), channels: [path(79, 0, 79, 340), path(309, 340, 309, 0)],
        compute: row(8) { machine($0.truncatingRemainder(dividingBy: 2) == 0 ? 88 : 210, 11 + ($0 / 2).rounded(.down) * 82, 88) },
        cells: row(24) { part([8, 29, 344, 365][Int($0) % 4], 10 + ($0 / 4).rounded(.down) * 46, 17, 40, .diffusion) },
        power: row(12) { part(Int($0) % 2 == 0 ? 55 : 321, 7 + ($0 / 2).rounded(.down) * 55, 14, 49, .contact, solid: true) }, labs: [box(10, 296, 34, 26), box(346, 296, 34, 26)])
    /// Twelve servers in a ring, all answering to one center.
    private static let supercomputer = Plan(
        wires: [Wire(layer: .gate, width: 5, points: ring(30)), Wire(layer: .output, width: 5, points: ring(19))] + row(11) { let a = 0.25 + ($0 + 1) / 12; return Wire(layer: .metal, width: 4, points: [on(106, a), on(84, a)]) },
        core: path(195, 276, 195, 200), memory: ring(62), supply: ring(47), output: path(225, 170, 390, 170), channels: [ring(94)],
        // Neighbors fill far from each other, so the ring closes evenly.
        compute: row(12) { let turn = ($0 * 5).truncatingRemainder(dividingBy: 12) / 12, p = on(133, 0.25 + turn); return machine(p.x - 31, p.y - 27, 62, turn: turn * 2 * .pi) },
        cells: row(24) { let p = on(75, ($0 + 0.5) / 24); return part(p.x - 5, p.y - 5, 10, 10, .diffusion) },
        power: row(12) { let p = on(47, ($0 + 0.5) / 12); return part(p.x - 6, p.y - 6, 12, 12, .contact, solid: true) }, labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    /// Two rows of supercomputers that face each other. Everything between them runs along one spine.
    // @spec CLI-PIC-063
    private static let dataCenter = Plan(
        wires: row(5) { Wire(layer: .metal, width: 4, points: path(45 + $0 * 74, 12, 45 + $0 * 74, 24)) } + row(5) { Wire(layer: .metal, width: 4, points: path(45 + $0 * 74, 316, 45 + $0 * 74, 328)) } + row(8) { Wire(layer: .link, width: 3, points: path(90 + $0 * 32, 136, 90 + $0 * 32, 204), opacity: 0.35) },
        core: path(376, 12, 5, 12, 5, 328, 376, 328), memory: path(14, 141, 382, 141, 382, 199, 14, 199), supply: path(0, 87, 388, 87, 388, 253, 0, 253), link: path(72, 170, 330, 170), output: path(330, 170, 390, 170), channels: [path(14, 98, 376, 98), path(14, 242, 376, 242)],
        compute: [2, 2, 1, 3, 0, 4, 3, 1, 4, 0].enumerated().map { machine(14 + $1 * 74, $0 % 2 == 1 ? 262 : 24, 62) },
        cells: (0..<20).map { part(14 + Double($0 / 2) * 36.6, $0 % 2 == 1 ? 207 : 104, 29, 30, .diffusion) }, power: (0..<12).map { part(14 + Double($0 / 2) * 61, $0 % 2 == 1 ? 247 : 81, 54, 12, .contact, solid: true) },
        links: [3, 4, 2, 5, 1, 6, 0, 7].map { part(80 + $0 * 32, 160, 20, 20, .link, solid: true) }, labs: [box(12, 157, 24, 26), box(41, 157, 24, 26)])
    /// The old hall stays in the middle. Twelve small ones stand where the people are.
    private static let edgeNetwork = Plan(
        wires: row(12) { Wire(layer: .link, width: 3, points: [on(58, ($0 + 0.5) / 12, 52), on(150, ($0 + 0.5) / 12, 126)], opacity: 0.4) },
        core: path(0, 170, 140, 170), memory: path(195, 0, 195, 122), supply: path(195, 340, 195, 218), link: ring(112, 97), output: path(250, 170, 390, 170), channels: [ring(70, 62)],
        compute: [machine(140, 122, 110)] + (0..<12).map { let p = on(166, (Double($0 * 5 % 12) + 0.5) / 12, 141); return machine(p.x - 20, p.y - 17.5, 40) },
        cells: (0..<16).map { let a = [1.0, 2, 4, 5, 7, 8, 10, 11][$0 * 3 % 8] / 12, p = $0 < 8 ? on(142, a, 122) : on(172, a, 148); return part(p.x - 7, p.y - 8, 14, 16, .diffusion) },
        power: (0..<12).map { let p = on(85, (Double($0 * 5 % 12) + 0.5) / 12, 75); return part(p.x - 5, p.y - 5, 10, 10, .contact, solid: true) },
        links: (0..<12).map { let p = on(112, (Double($0 * 7 % 12) + 0.5) / 12, 97); return part(p.x - 8, p.y - 8, 16, 16, .link, solid: true) }, labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    /// No middle any more. Every place is joined to its neighbors.
    private static let computeGrid = Plan(
        wires: row(4) { Wire(layer: .link, width: 4, points: path(54 + $0 * 94, 48, 54 + $0 * 94, 272), opacity: 0.4) },
        core: path(374, 84, 8, 84, 8, 196, 374, 196), memory: path(16, 125, 380, 125, 380, 237, 16, 237), supply: path(0, 324, 300, 324), link: path(54, 48, 336, 48, 336, 160, 54, 160, 54, 272, 336, 272),
        output: path(336, 300, 336, 302, 384, 302, 384, 272, 390, 272), channels: [101.0, 195, 289].map { path($0, 10, $0, 302) },
        compute: [5, 6, 1, 10, 4, 7, 2, 9, 0, 11, 3, 8].map { machine(22 + Double($0 % 4) * 94, 20 + Double($0 / 4) * 112, 64) },
        cells: (0..<32).map { let k = $0 * 5 % 16; return part(54 + Double(k / 4) * 94 + [-36.0, -22, 10, 24][k % 4], $0 < 16 ? 92 : 204, 12, 25, .diffusion) }, power: row(12) { part(24 + $0 * 23, 306, 16, 12, .contact, solid: true) },
        links: (0..<17).map { let k = $0 * 5 % 17, n = k - 9; return k < 9 ? part(94 + Double(k % 3) * 94, 41 + Double(k / 3) * 112, 14, 14, .link, solid: true) : part(47 + Double(n % 4) * 94, 97 + Double(n / 4) * 112, 14, 14, .link, solid: true) },
        labs: [box(308, 308, 28, 24), box(342, 308, 28, 24)])
    /// The grid steers a cold lattice that stands on its tip. Every point is joined to the ones beside it.
    private static let quantumComputer: Plan = {
        let rim = diamond(130), eighth = Double.pi / 4
        let lattice = row(4) { Wire(layer: .link, width: 3, points: path(252 + $0 * 32, 74 + $0 * 32, 156 + $0 * 32, 170 + $0 * 32), opacity: 0.45) } + row(4) { Wire(layer: .link, width: 3, points: path(252 - $0 * 32, 74 + $0 * 32, 348 - $0 * 32, 170 + $0 * 32), opacity: 0.45) }
        func point(_ u: Double, _ v: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false) -> Spot { part(252 + (u - v) * 32 - size / 2, 170 + (u + v - 3) * 32 - size / 2, size, size, layer, solid: solid, turn: eighth) }
        let bits = [5, 10, 6, 9, 1, 14, 4, 11, 2, 13, 7, 8, 0, 15, 3, 12].map { point(Double($0 % 4), Double($0 / 4), 24, .metal) }
        let cells = (0..<16).map { i -> Spot in let a = rim[i % 4], b = rim[i % 4 + 1], t = Double(i / 4 + 1) / 5; return part(a.x + (b.x - a.x) * t - 8, a.y + (b.y - a.y) * t - 8, 16, 16, .diffusion, turn: eighth) }
        let links = (0..<24).map { i -> Spot in let k = i * 7 % 24, b = k % 12, s = Double(b / 3), t = Double(b % 3) + 0.5; return k >= 12 ? point(s, t, 10, .link, solid: true) : point(t, s, 10, .link, solid: true) }
        return Plan(wires: lattice + [Wire(layer: .metal, width: 6, points: path(112, 170, 122, 170))], core: path(0, 250, 59, 250, 59, 216), memory: rim, supply: path(0, 20, 252, 20, 252, 40), link: diamond(64), output: path(348, 170, 390, 170), channels: [diamond(113)],
            compute: [machine(6, 124, 106)] + bits, cells: cells, power: row(9) { part(10 + $0 * 24, 8, 16, 24, .contact, solid: true) }, links: links, labs: [box(10, 290, 36, 34), box(54, 290, 36, 34)])
    }()
    /// Layers of cells. Every one is joined to every one of the next layer.
    private static let neuralNetwork: Plan = {
        let layers = [(158.0, 5), (226.0, 6), (294.0, 5)].map { x, n in (0..<n).map { Point(x: x, y: 170 + (Double($0) - Double(n - 1) / 2) * 50) } }, all = layers.flatMap { $0 }, way = Point(x: 106, y: 170), out = Point(x: 362, y: 170)
        func between(_ a: Point, _ b: Point, _ t: Double = 0.5) -> Point { Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        let joined = layers[0].map { [way, $0] } + (0..<2).flatMap { c in layers[c].flatMap { a in layers[c + 1].map { [a, $0] } } } + layers[2].map { [$0, out] }
        let knots = (0..<5).map { between(way, layers[0][$0], 0.52) } + (0..<5).map { between(layers[0][$0], layers[1][$0]) } + (0..<5).map { between(layers[1][$0 + 1], layers[2][$0]) } + (0..<5).map { between(layers[2][$0], out) }
        return Plan(wires: joined.map { Wire(layer: .link, width: 1.6, points: $0, opacity: 0.34) }, core: path(0, 100, 58, 100, 58, 125), memory: path(0, 14, 352, 14, 352, 150), supply: path(0, 328, 352, 328, 352, 190), link: [way, layers[0][1], layers[1][4], layers[2][1], out], output: path(362, 170, 390, 170),
            channels: [path(4, 118, 112, 118, 112, 222, 4, 222, 4, 118)], compute: [machine(10, 125, 96)] + [2, 8, 12, 7, 1, 13, 3, 9, 11, 6, 14, 0, 10, 4, 15, 5].map { part(all[$0].x - 13, all[$0].y - 13, 26, 26, .metal) },
            cells: row(14) { part(116 + $0 * 16.4, 4, 11, 20, .diffusion) }, power: row(14) { part(116 + $0 * 16.4, 320, 11, 16, .contact, solid: true) }, links: (0..<20).map { let p = knots[$0 * 7 % 20]; return part(p.x - 5, p.y - 5, 10, 10, .link, solid: true) }, labs: [box(14, 252, 36, 32), box(60, 252, 36, 32)])
    }()
    /// Measured from the middle of the picture.
    private static func spot(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ layer: Ink.Layer, solid: Bool = false) -> Spot { part(195 + x - w / 2, 170 + y - h / 2, w, h, layer, solid: solid) }
    /// Every place of a list once, in steps of `by`, so that neighbors fill far from each other.
    private static func apart<T>(_ all: [T], by: Int) -> [T] { all.indices.map { all[$0 * by % all.count] } }
    /// Two halves of a mind with the old one between them. Bridges join them above and below it.
    // @spec CLI-PIC-063
    private static let artificialIntelligence: Plan = {
        let sides = { (all: [(Double, Double)]) in all.flatMap { [(-$0.0, $0.1), ($0.0, -$0.1)] } }
        let half: [(Double, Double)] = [(125, -74), (161, 34), (89, 0), (125, 74), (89, -110), (161, -34), (125, 0), (89, 110)]
        let joined = [(1, 0), (1, 6), (5, 3), (5, 6), (0, 4), (0, 2), (3, 2), (3, 7)]
        let at = { (side: Double, i: Int) in Point(x: 195 + side * half[i].0, y: 170 - side * half[i].1) }
        var wires = [100.0, 240, 280].map { Wire(layer: .link, width: 3, points: path(106, $0, 284, $0), opacity: 0.4) }
        for (a, b) in joined { for side in [-1.0, 1] { wires.append(Wire(layer: .metal, width: 2, points: [at(side, a), at(side, b)], opacity: 0.4)) } }
        let bridges: [Spot] = [60.0, 100, 240, 280].flatMap { y in [155.0, 195, 235].map { part($0 - 8, y - 8, 16, 16, .link, solid: true) } }
        return Plan(wires: wires,
            core: path(0, 170, 147, 170), memory: path(88, 306, 88, 34, 302, 34, 302, 306), supply: path(20, 312, 370, 312), link: path(106, 60, 284, 60), output: path(243, 170, 390, 170), channels: [ring(66, 58)],
            compute: [machine(147, 128, 96)] + sides(half).map { spot($0.0, $0.1, 26, 26, .metal) },
            cells: sides([(161, 0), (125, -37), (89, 74), (161, 66), (89, -37), (125, 37), (89, -74), (161, -66)]).map { spot($0.0, $0.1, 14, 18, .diffusion) }, power: apart(row(12) { part(23 + $0 * 30, 319, 14, 14, .contact, solid: true) }, by: 5),
            links: apart(bridges, by: 5), labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    }()
    /// A flower of six petals. The gaps between them carry the lines.
    private static let generalIntelligence: Plan = {
        func petal(_ k: Int, _ out: Double, _ aside: Double) -> (Double, Double) { let a = (Double(k) + 0.5) * .pi / 3; return (1.15 * (out * cos(a) - aside * sin(a)), out * sin(a) + aside * cos(a)) }
        func all(_ spots: [(Double, Double)], _ make: ((Double, Double)) -> Spot) -> [Spot] { spots.flatMap { at in [0, 3, 1, 4, 2, 5].map { make(petal($0, at.0, at.1)) } } }
        func gap(_ k: Double) -> [Point] { [66.0, 176].map { Point(x: 195 + 1.15 * $0 * cos(k * .pi / 3), y: 170 + $0 * sin(k * .pi / 3)) } }
        let rose = (0...144).map { i -> Point in let a = Double(i) / 144 * 2 * .pi, r = 74 + 91 * pow(abs(sin(3 * a)), 0.55); return Point(x: 195 + 1.15 * r * cos(a), y: 170 + r * sin(a)) }
        return Plan(wires: (0..<6).map { k in Wire(layer: .metal, width: 3, points: [72.0, 152].map { let p = petal(k, $0, 0); return Point(x: 195 + p.0, y: 170 + p.1) }, opacity: 0.4) },
            core: path(0, 170, 149, 170), memory: ring(68, 58), supply: path(84, 340, 160, 208), link: rose, output: path(241, 170, 390, 170), channels: [gap(1), gap(4), gap(5)],
            compute: [machine(149, 130, 92)] + all([(98, 0), (134, 0)]) { spot($0.0, $0.1, 22, 22, .metal) }, cells: all([(116, -19), (116, 19), (152, 0)]) { spot($0.0, $0.1, 12, 14, .diffusion) },
            power: all([(94, -21), (94, 21)]) { spot($0.0, $0.1, 11, 11, .contact, solid: true) }, links: all([(76, 0), (137, -20), (137, 20)]) { spot($0.0, $0.1, 10, 10, .link, solid: true) }, labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    }()
    /// Steps that lead up to a point, where the old machine stands.
    private static let superintelligence: Plan = {
        let steps = [(-64.0, 1), (0, 2), (64, 3)], edge = [(-84.0, -66.0), (-84, -42), (-115, -18), (-130, -2), (-130, 24), (-153, 44), (-176, 64)]
        let blocks = steps.flatMap { y, n in (-n...n).map { spot(Double($0) * 46, y, 34, 26, .metal) } }, cells = [(-26.0, 2), (38, 3), (96, 3)].flatMap { y, n in (0..<2 * n).map { spot(Double($0 - n) * 46 + 23, y, 12, 14, .diffusion) } }
        func across(_ y: Double, _ half: Double, _ layer: Ink.Layer) -> Wire { Wire(layer: layer, width: 3, points: path(195 - half, 170 + y, 195 + half, 170 + y), opacity: 0.4) }
        return Plan(wires: steps.map { across($0, Double($1) * 46, .metal) } + [across(-26, 69, .diffusion), across(96, 115, .diffusion)],
            core: path(0, 52, 150, 52), memory: path(60, 208, 330, 208), supply: path(20, 312, 370, 312), link: path(19, 288, 19, 214, 65, 214, 65, 152, 111, 152, 111, 94, 279, 94, 279, 152, 325, 152, 325, 214, 371, 214, 371, 288), output: path(240, 52, 390, 52), channels: [path(172, 96, 172, 296), path(218, 96, 218, 296)],
            compute: [machine(150, 8, 90)] + apart(blocks, by: 7), cells: apart(cells, by: 7), power: apart(row(12) { part(23 + $0 * 30, 305, 14, 14, .contact, solid: true) }, by: 5), links: apart(edge + edge.map { (-$0.0, $0.1) }, by: 5).map { spot($0.0, $0.1, 12, 12, .link, solid: true) }, labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    }()
    /// A belt that carries what the stations on both sides build.
    private static let autonomousFactory: Plan = {
        var wires = (0..<5).map { k in Wire(layer: .metal, width: 4, points: path(140 + Double(k) * 52, 112, 140 + Double(k) * 52, 228), opacity: 0.4) }
        wires.append(Wire(layer: .metal, width: 4, points: path(80, 213, 80, 228, 364, 228), opacity: 0.4))
        wires.append(Wire(layer: .diffusion, width: 4, points: path(60, 213, 60, 274, 364, 274), opacity: 0.4))
        wires.append(Wire(layer: .contact, width: 4, points: path(20, 126, 20, 24, 364, 24), opacity: 0.4))
        let stations = [0, 7, 4, 1, 8, 5, 2, 9, 6, 3].map { k in part(121 + Double(k / 2) * 52, k % 2 == 1 ? 213 : 97, 38, 30, .metal) }
        let cells = (0..<20).map { i -> Spot in let k = i / 2, x = 122 + Double(k / 2) * 52 + (k % 2 == 1 ? 22 : 0); return part(x, i % 2 == 1 ? 262 : 54, 14, 24, .diffusion) }
        let power = (0..<12).map { i -> Spot in part(128 + Double(i / 2) * 42, i % 2 == 1 ? 309 : 17, 24, 14, .contact, solid: true) }
        let links = row(12) { part(124 + $0 * 20, 163, 14, 14, .link, solid: true) }
        return Plan(wires: wires, core: path(80, 126, 80, 112, 364, 112), memory: path(40, 126, 40, 66, 364, 66), supply: path(20, 213, 20, 316, 364, 316), link: path(110, 170, 366, 170), output: path(366, 170, 390, 170),
            channels: [path(114, 142, 384, 142), path(114, 198, 384, 198)], compute: [machine(10, 126, 100)] + stations, cells: apart(cells, by: 7), power: apart(power, by: 5), links: apart(links, by: 5), labs: [box(66, 34, 22, 22), box(96, 34, 22, 22)])
    }()
    /// A globe with its lines. A place stands in every field and a node where two lines cross.
    private static let planetaryNetwork: Plan = {
        let corners = { (x: Double, y: Double) in [(-x, -y), (x, y), (x, -y), (-x, y)] }, wide = { (y: Double) in 2 * (22_500 - y * y).squareRoot() }
        var lines = [ring(95, 150), path(195, 20, 195, 128)]
        for y in [-90.0, -45, 45, 90] { lines.append(path(195 - wide(y) / 2, 170 + y, 195 + wide(y) / 2, 170 + y)) }
        let fields: [(Double, Double)] = corners(42, 67) + [(0, -118), (0, 118)] + corners(113, 67) + corners(122, 22)
        let bars: [(Double, Double)] = corners(60, 10) + corners(60, 28) + corners(77, 19)
        let nodes: [(Double, Double)] = corners(90.6, 45) + corners(76, 90) + corners(143, 45) + [(0, -45), (0, 45), (0, -90), (0, 90), (-95, 0), (95, 0), (-150, 0), (150, 0), (0, -150)]
        return Plan(wires: lines.map { Wire(layer: .link, width: 3, points: $0, opacity: 0.4) }, core: path(0, 170, 153, 170), memory: ring(163), supply: path(195, 340, 195, 207), link: ring(150), output: path(237, 170, 390, 170), channels: [ring(51, 42)],
            compute: [machine(153, 133.4, 84)] + fields.map { spot($0.0, $0.1, 20, 20, .metal) },
            cells: apart(row(16) { let p = on(163, ($0 + 0.5) / 16); return part(p.x - 6, p.y - 6.5, 12, 13, .diffusion) }, by: 7), power: bars.map { spot($0.0, $0.1, 12, 12, .contact, solid: true) },
            links: apart(nodes, by: 5).map { spot($0.0, $0.1, 11, 11, .link, solid: true) }, labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    }()
    /// Shells around a core. Each one feeds the next.
    private static let planetaryComputer: Plan = {
        let shell = { (n: Int, r: Double, shift: Double, size: Double, layer: Ink.Layer, solid: Bool) in apart(row(n) { let p = on(r * 1.1, ($0 + shift) / Double(n), r); return part(p.x - size / 2, p.y - size / 2, size, size, layer, solid: solid) }, by: 7) }
        return Plan(wires: row(16) { let a = ($0 + 0.5) / 16; return Wire(layer: .metal, width: 2, points: [on(58 * 1.1, a, 58), on(156 * 1.1, a, 156)], opacity: 0.4) }, core: ring(125 * 1.1, 125), memory: ring(157 * 1.1, 157), supply: ring(66 * 1.1, 66), link: ring(95 * 1.1, 95), output: path(233, 170, 390, 170), channels: [ring(142 * 1.1, 142), ring(80 * 1.1, 80)],
            compute: [machine(157, 136.9, 76)] + shell(16, 125, 0.5, 24, .metal, false), cells: shell(24, 157, 0.5, 13, .diffusion, false), power: shell(16, 66, 0, 11, .contact, true), links: shell(16, 95, 0, 13, .link, true), labs: [box(10, 10, 34, 26), box(346, 10, 34, 26)])
    }()
    private static let corners = [box(10, 10, 34, 26), box(346, 10, 34, 26)]
    /// Three orbits that cross around the old machine, one for each kind of satellite.
    private static let orbitalComputer: Plan = {
        func orbit(_ k: Double, _ p: Double) -> (Double, Double) { let a: Double = k * .pi / 3, x: Double = 152 * cos(p), y: Double = 62 * sin(p); return (x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)) }
        func way(_ k: Double) -> [Point] { row(73) { let p = orbit(k, $0 / 36 * .pi); return Point(x: 195 + p.0, y: 170 + p.1) } }
        func ride(_ k: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false) -> [Spot] {
            let degrees: [Double] = [0, 180, 18, 198, -18, 162, 36, 216, -36, 144, 90, 270], places: [(Double, Double)] = degrees.map { orbit(k, $0 / 180 * .pi) }
            return apart(places, by: 5).map { spot($0.0, $0.1, size, size, layer, solid: solid) }
        }
        return Plan(core: way(0), memory: way(1), supply: path(20, 318, 370, 318), link: way(2), output: path(237, 170, 390, 170), channels: [ring(62, 50)],
            compute: [machine(153, 133.4, 84)] + ride(0, 16, .metal), cells: ride(1, 15, .diffusion), power: apart(row(12) { part(23 + $0 * 30, 321, 14, 14, .contact, solid: true) }, by: 5), links: ride(2, 14, .link, solid: true), labs: corners)
    }()
    /// A crescent of domes, with the old machine in its arms.
    private static let lunarGrid: Plan = {
        func arc(_ r: Double, _ t: Double) -> Point { Point(x: 238 - r * sin(t * .pi), y: 170 - 150 * cos(t * .pi)) }
        func bow(_ r: Double, _ open: Double = 0.06) -> [Point] { row(49) { arc(r, open + (1 - 2 * open) * $0 / 48) } }
        func domes(_ n: Int, _ r: Double, _ open: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false, by: Int) -> [Spot] {
            apart(row(n) { let p = arc(r, open + (1 - 2 * open) * $0 / Double(n - 1)); return part(p.x - size / 2, p.y - size / 2, size, size, layer, solid: solid) }, by: by)
        }
        // The earth stands in the corner.
        let earth = Wire(layer: .output, width: 3, points: row(25) { Point(x: 350 + 20 * cos($0 / 12 * .pi), y: 276 + 20 * sin($0 / 12 * .pi)) }, opacity: 0.4)
        return Plan(wires: row(7) { Wire(layer: .metal, width: 2, points: [arc(90, 0.2 + $0 * 0.1), arc(208, 0.2 + $0 * 0.1)], opacity: 0.4) } + [earth],
            core: bow(162), memory: bow(208), supply: bow(84, 0.1), link: bow(122), output: path(300, 170, 390, 170), channels: [path(186, 112, 308, 112, 308, 228, 186, 228, 186, 112)],
            compute: [machine(194, 124.6, 104)] + domes(10, 162, 0.26, 20, .metal, by: 3), cells: domes(18, 208, 0.1, 14, .diffusion, by: 7), power: domes(12, 84, 0.21, 12, .contact, solid: true, by: 5), links: domes(12, 122, 0.22, 13, .link, solid: true, by: 5), labs: corners)
    }()
    /// A swarm in a spiral around the old machine. Four arms of light carry what it catches.
    private static let dysonSwarm: Plan = {
        let golden = Double.pi * (3 - 5.0.squareRoot())
        let seeds: [(Double, Double)] = (8..<64).map { n in let r: Double = 20.4 * Double(n).squareRoot(), a: Double = Double(n) * golden; return (1.12 * r * cos(a), r * sin(a)) }
        // The old machine, the research slots and the edge stay free.
        let all = seeds.filter { x, y in (abs(x) > 54 || abs(y) > 48) && !(y < -120 && abs(x) > 140) && abs(y) < 160 }
        func arm(_ k: Double) -> [Point] { row(37) { let t = $0 / 36, r = 52 + t * 108; return on(1.12 * r, k / 4 + t * 0.62, r) } }
        func every(_ k: Int, _ size: Double, _ layer: Ink.Layer, solid: Bool = false) -> [Spot] { all.indices.filter { $0 % 4 == k }.map { spot(all[$0].0, all[$0].1, size, size, layer, solid: solid) } }
        return Plan(core: arm(2), memory: arm(3), supply: arm(1), link: arm(0), output: path(237, 170, 390, 170), channels: [ring(62, 50)],
            compute: [machine(153, 133.4, 84)] + every(0, 22, .metal), cells: every(1, 16, .diffusion), power: every(2, 14, .contact, solid: true), links: every(3, 14, .link, solid: true), labs: corners)
    }()
    /// Frames within frames. Each one works with what the one inside it leaves over.
    private static let matrioshkaBrain: Plan = {
        func frame(_ x: Double, _ y: Double) -> [Point] { path(195 - x, 170 - y, 195 + x, 170 - y, 195 + x, 170 + y, 195 - x, 170 + y, 195 - x, 170 - y) }
        func round(_ n: Int, _ x: Double, _ y: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false, by: Int) -> [Spot] {
            let ends = frame(x, y), side = n / 4
            return apart((0..<n).map { i in let a = ends[i / side], b = ends[i / side + 1], t: Double = Double(i % side) / Double(side), x: Double = a.x + (b.x - a.x) * t, y: Double = a.y + (b.y - a.y) * t; return part(x - size / 2, y - size / 2, size, size, layer, solid: solid) }, by: by)
        }
        let spokes = [(0.0, -1.0), (0, 1), (-1, 0)].map { x, y in Wire(layer: .metal, width: 2, points: path(195 + x * 62, 170 + y * 52, 195 + x * 142, 170 + y * 138), opacity: 0.4) }
        return Plan(wires: spokes, core: frame(114, 108), memory: frame(142, 137), supply: frame(60, 51), link: frame(86, 79), output: path(234, 170, 390, 170), channels: [frame(72, 64), frame(100, 94)],
            compute: [machine(156, 136, 78)] + round(16, 114, 108, 24, .metal, by: 5), cells: round(20, 142, 137, 14, .diffusion, by: 7), power: round(12, 60, 51, 11, .contact, solid: true, by: 5), links: round(16, 86, 79, 13, .link, solid: true, by: 5), labs: corners)
    }()
    /// Four constellations, joined across the empty space between them.
    private static let interstellarNetwork: Plan = {
        let sides: [(Double, Double)] = [(-1, -1), (1, 1), (1, -1), (-1, 1)]
        let c: [(Double, Double)] = [(92.0, 62.0), (140, 96), (78, 126), (164, 44)], m: [(Double, Double)] = [(116.0, 84.0), (104, 146), (168, 120)], p: [(Double, Double)] = [(60.0, 52.0), (62, 92), (128, 40)], l: [(Double, Double)] = [(118.0, 120.0), (40, 112), (172, 78)]
        func stars(_ all: [(Double, Double)], _ size: Double, _ layer: Ink.Layer, solid: Bool = false) -> [Spot] { all.flatMap { at in sides.map { spot($0.0 * at.0, $0.1 * at.1, size, size, layer, solid: solid) } } }
        let joined = [(c[0], c[1]), (c[1], c[2]), (c[0], c[3]), (c[0], p[0]), (c[1], m[2]), (c[2], m[1]), (c[3], l[2]), (c[2], l[1]), (c[0], p[1])]
        var wires: [Wire] = []
        for (a, b) in joined { for (x, y) in sides { let from = Point(x: 195 + x * a.0, y: 170 + y * a.1), to = Point(x: 195 + x * b.0, y: 170 + y * b.1); wires.append(Wire(layer: .metal, width: 2, points: [from, to], opacity: 0.45)) } }
        return Plan(wires: wires,
            core: path(0, 170, 153, 170), memory: path(27, 290, 27, 50, 363, 50, 363, 290), supply: path(195, 340, 195, 207), link: path(155, 58, 235, 58, 367, 92, 367, 248, 235, 282, 155, 282, 23, 248, 23, 92, 155, 58), output: path(237, 170, 390, 170), channels: [ring(60, 48)],
            compute: [machine(153, 133.4, 84)] + stars(c, 22, .metal), cells: stars(m, 14, .diffusion), power: stars(p, 12, .contact, solid: true), links: stars(l, 13, .link, solid: true), labs: corners)
    }()
    /// `n` places on a circle around `middle`, turned by `shift` places.
    private static func circle(_ n: Int, _ r: Double, _ shift: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false, middle: Point = Point(x: 195, y: 170), by: Int) -> [Spot] {
        apart(row(n) { let a: Double = ($0 + shift) / Double(n) * 2 * .pi, x: Double = middle.x + r * cos(a), y: Double = middle.y + r * sin(a); return part(x - size / 2, y - size / 2, size, size, layer, solid: solid) }, by: by)
    }
    /// A galaxy from the side, a long flat lens. The old machine is its bright middle.
    private static let galacticIntelligence: Plan = {
        let tilt = -12 * Double.pi / 180
        func lens(_ a: Double, _ b: Double, _ turn: Double) -> Point { let x: Double = a * cos(turn), y: Double = b * sin(turn), c: Double = cos(tilt), s: Double = sin(tilt), across: Double = x * c - y * s, down: Double = x * s + y * c; return Point(x: 195 + across, y: 170 + down) }
        func way(_ a: Double, _ b: Double) -> [Point] { row(73) { lens(a, b, $0 / 36 * .pi) } }
        func ride(_ n: Int, _ a: Double, _ b: Double, _ shift: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false, by: Int) -> [Spot] {
            apart(row(n) { let p = lens(a, b, ($0 + shift) / Double(n) * 2 * .pi); return part(p.x - size / 2, p.y - size / 2, size, size, layer, solid: solid) }, by: by)
        }
        let arms = [0, Double.pi].map { from in Wire(layer: .metal, width: 2, points: row(40) { let t: Double = $0 / 39; return lens(62 + t * 112, 32 + t * 56, from + t * 2.6) }, opacity: 0.45) }
        return Plan(wires: arms, core: way(114, 58), memory: way(178, 92), supply: way(72, 40), link: way(146, 75), output: path(226, 170, 390, 170), channels: [way(92, 48)],
            compute: [machine(164, 143, 62)] + ride(14, 114, 58, 0.5, 18, .metal, by: 5), cells: ride(20, 178, 92, 0.5, 14, .diffusion, by: 7), power: ride(12, 72, 40, 0, 11, .contact, solid: true, by: 5), links: ride(16, 146, 75, 0, 13, .link, solid: true, by: 5), labs: corners)
    }()
    /// A black middle with the old machine, and a disc that bends over and under it.
    private static let blackHoleComputer: Plan = {
        let wing: [(Double, Double)] = [(126, 0), (146, -14), (146, 14), (166, -9), (166, 9), (184, 0)], left: [(Double, Double)] = wing.map { (-$0.0, $0.1) }, tips: [(Double, Double)] = left + wing
        func bow(_ side: Double) -> Wire { Wire(layer: .diffusion, width: 3, points: row(25) { let a: Double = $0 / 24 * .pi, y: Double = 20 + 34 * sin(a); return Point(x: 195 - 186 * cos(a), y: 170 + side * y) }, opacity: 0.4) }
        let bows = [bow(-1), bow(1)]
        return Plan(wires: bows, core: ring(104), memory: path(3, 170, 69, 152, 69, 188, 3, 170, 3, 170, 69, 188, 195, 236, 321, 188, 387, 170, 321, 152, 321, 188), supply: ring(58), link: ring(80), output: path(226, 170, 390, 170), channels: [ring(92), ring(69)],
            compute: [machine(164, 143, 62)] + circle(16, 104, 0.5, 20, .metal, by: 5), cells: apart(tips, by: 5).map { spot($0.0, $0.1, 13, 14, .diffusion) },
            power: circle(12, 58, 0.5, 11, .contact, solid: true, by: 5), links: circle(16, 80, 0, 13, .link, solid: true, by: 5), labs: corners)
    }()
    /// The old machine throws a cone of light, and in it floats a small world.
    private static let realitySimulator: Plan = {
        let world = Point(x: 195, y: 102)
        func round(_ x: Double, _ y: Double) -> [Point] { row(49) { let a: Double = $0 / 24 * .pi, across: Double = world.x + x * cos(a), down: Double = world.y + y * sin(a); return Point(x: across, y: down) } }
        func parallel(_ y: Double) -> Wire { let x: Double = (1600 - y * y).squareRoot(); return Wire(layer: .metal, width: 2, points: path(195 - x, 102 + y, 195 + x, 102 + y), opacity: 0.4) }
        let across: [Wire] = [parallel(-26), parallel(0), parallel(26)], meridians: [Wire] = [Wire(layer: .metal, width: 2, points: round(16, 40), opacity: 0.4), Wire(layer: .metal, width: 2, points: round(40, 40), opacity: 0.4)]
        let beams: [Wire] = [path(170, 246, 116, 150), path(220, 246, 274, 150)].map { Wire(layer: .contact, width: 3, points: $0, opacity: 0.5) }
        let right: [(Double, Double)] = (0..<7).map { (i: Int) -> (Double, Double) in (Double(66 + i * 19), Double(82 - i * 13)) }, left: [(Double, Double)] = right.map { (-$0.0, $0.1) }, rays: [(Double, Double)] = left + right
        let cells: [Spot] = apart(rays, by: 5).map { spot($0.0, $0.1, 14, 16, .diffusion) }, power: [Spot] = apart(row(12) { part(23 + $0 * 30, 322.5, 14, 13, .contact, solid: true) }, by: 5)
        return Plan(wires: beams + across + meridians,
            core: round(62, 62), memory: path(18, 166, 146, 254, 146, 264, 244, 264, 244, 254, 372, 166), supply: path(18, 329, 372, 329), link: round(88, 88), output: path(237, 284, 390, 284), channels: [round(75, 75)],
            compute: [machine(153, 246, 84)] + circle(14, 62, 0.5, 20, .metal, middle: world, by: 5), cells: cells,
            power: power, links: circle(16, 88, 0, 13, .link, solid: true, middle: world, by: 5), labs: corners)
    }()
    /// Six branches fork twice, and every end carries a bubble.
    private static let universeEngine: Plan = {
        func limb(_ k: Int, _ out: Double, _ aside: Double) -> (Double, Double) { let a: Double = (Double(k) + 0.5) * .pi / 3, c: Double = cos(a), s: Double = sin(a), across: Double = out * c - aside * s, down: Double = out * s + aside * c; return (1.14 * across, down) }
        func at(_ k: Int, _ out: Double, _ aside: Double) -> Point { let p = limb(k, out, aside); return Point(x: 195 + p.0, y: 170 + p.1) }
        func all(_ spots: [(Double, Double)], _ size: Double, _ high: Double, _ layer: Ink.Layer, solid: Bool = false) -> [Spot] { spots.flatMap { one in [0, 3, 1, 4, 2, 5].map { let p = limb($0, one.0, one.1); return spot(p.0, p.1, size, high, layer, solid: solid) } } }
        var wires: [Wire] = [], core: [Point] = []
        for k in 0..<6 {
            wires.append(Wire(layer: .metal, width: 3, points: [at(k, 44, 0), at(k, 104, 0)], opacity: 0.45))
            let sides: [Double] = [-1, 1], ends: [Double] = [13, 40]
            for side in sides { for end in ends { wires.append(Wire(layer: .metal, width: 2, points: [at(k, 122, side * 25), at(k, 148, side * end)], opacity: 0.45)) } }
            core += [at(k, 104, 0), at(k, 122, -25), at(k, 104, 0), at(k, 122, 25), at(k, 104, 0), at(k, 46, 0)]
        }
        return Plan(wires: wires, core: core, memory: ring(171, 150), supply: ring(105, 92), link: ring(74, 63), output: path(231, 170, 390, 170), channels: [ring(127, 111)],
            compute: [machine(159, 138.6, 72)] + all([(122, -25), (122, 25)], 22, 22, .metal), cells: all([(150, 0), (148, -40), (148, 40)], 14, 15, .diffusion),
            power: all([(88, -27), (88, 27)], 11, 11, .contact, solid: true), links: all([(63, 0), (96, 0)], 13, 13, .link, solid: true), labs: corners)
    }()
    /// The outline of the first transistor. The old machine stands where the gate crosses, and each arm is one section.
    private static let digitalSingularity: Plan = {
        func grid(_ x: Double, _ y: Double, _ down: Double, _ size: Double, _ layer: Ink.Layer, solid: Bool = false) -> [Spot] { apart((0..<12).map { spot(x + Double($0 % 4) * 28, y + Double($0 / 4) * down, size, size, layer, solid: solid) }, by: 5) }
        return Plan(ground: [shape(133, 14, 124, 312, .diffusion, .dashed(closed: 0), 0.45), shape(16, 124, 358, 92, .gate, .dashed(closed: 0), 0.45)],
            core: path(133, 124, 133, 14, 257, 14, 257, 124), memory: path(133, 216, 133, 326, 257, 326, 257, 216), supply: path(133, 124, 16, 124, 16, 216, 133, 216), link: path(257, 124, 374, 124, 374, 216, 257, 216), output: path(257, 304, 390, 304),
            channels: [path(148, 128, 242, 128), path(148, 212, 242, 212)],
            compute: [machine(153, 133.4, 84)] + grid(-42, -133, 28, 20, .metal), cells: grid(-42, 77, 28, 15, .diffusion), power: grid(-161, -26, 26, 13, .contact, solid: true), links: grid(77, -26, 26, 14, .link, solid: true), labs: corners)
    }()
    private static func diamond(_ r: Double) -> [Point] { path(252, 170 - r, 252 + r, 170, 252, 170 + r, 252 - r, 170, 252, 170 - r) }
    /// `turn` goes from 0 on the right to 1, clockwise. `flat` is there for an ellipse.
    private static func on(_ radius: Double, _ turn: Double, _ flat: Double? = nil) -> Point { Point(x: 195 + radius * cos(turn * 2 * .pi), y: 170 + (flat ?? radius) * sin(turn * 2 * .pi)) }
    private static func ring(_ radius: Double, _ flat: Double? = nil) -> [Point] { row(49) { on(radius, $0 / 48, flat) } }
}
