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
        .dataCenter: dataCenter, .edgeNetwork: edgeNetwork, .computeGrid: computeGrid, .quantumComputer: quantumComputer, .neuralNetwork: neuralNetwork]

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
    private static func diamond(_ r: Double) -> [Point] { path(252, 170 - r, 252 + r, 170, 252, 170 + r, 252 - r, 170, 252, 170 - r) }
    /// `turn` goes from 0 on the right to 1, clockwise. `flat` is there for an ellipse.
    private static func on(_ radius: Double, _ turn: Double, _ flat: Double? = nil) -> Point { Point(x: 195 + radius * cos(turn * 2 * .pi), y: 170 + (flat ?? radius) * sin(turn * 2 * .pi)) }
    private static func ring(_ radius: Double, _ flat: Double? = nil) -> [Point] { row(49) { on(radius, $0 / 48, flat) } }
}
