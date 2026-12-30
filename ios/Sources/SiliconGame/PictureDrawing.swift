import Foundation

// Where everything stands in the nine pictures. A painter turns these steps into colors, see PictureView.swift.

public struct Point: Sendable, Equatable { public var x: Double, y: Double }
public struct Box: Sendable, Equatable { public var x: Double, y: Double, width: Double, height: Double }
/// One drawing step.
public struct Ink: Sendable, Equatable {
    /// The colors of chip designers. Each has its own hatching.
    public enum Layer: String, Sendable, CaseIterable { case metal, diffusion, contact, gate, output, cool }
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
        func line(_ subject: Ink.Subject, _ layer: Ink.Layer, _ width: Double, _ points: [Point]) { ink.append(Ink(subject: subject, style: .line(width: width), layer: layer, box: Box(around: points), points: points, opacity: base)) }
        for w in plan.wires { line(.other, w.layer, w.width, w.points) }
        if let coolers {
            for path in plan.channels {
                if coolers > 0 { line(.coolers, .cool, 2 + 6 * coolers, path) } else { ink.append(Ink(subject: .coolers, style: .dashed(closed: 0), layer: .cool, box: Box(around: path), points: path, opacity: pale)) }
            }
        }
        for l in lines {
            let (layer, path) = l.item == .core ? (Ink.Layer.metal, plan.core) : l.item == .memory ? (.diffusion, plan.memory) : (.contact, plan.supply)
            line(.line(l.item), layer, l.width, path)
            if l.used < l.width { ink.append(Ink(subject: .unused(l.item), style: .hatched, layer: layer, box: Box(around: path), points: path)) }
        }
        line(.output, .output, output, plan.output)
        for (group, spots) in [(PartGroup.compute, plan.compute), (.memory, plan.cells), (.power, plan.power)] {
            guard let f = places[group] else { continue }
            for (i, spot) in spots.enumerated() {
                let filled = i < f.count, style: Ink.Style = filled ? spot.machine ? .machine(stage.earlier!) : spot.solid ? .solid : .hatched : .dashed(closed: i == f.count ? f.next : 0)
                ink.append(Ink(subject: .place(group, i), style: style, layer: spot.layer, box: spot.box, turn: spot.turn, opacity: filled ? 1 : pale))
            }
        }
        for (i, busy) in labs.enumerated() where i < plan.labs.count { ink.append(Ink(subject: .lab(i), style: busy ? .solid : .dashed(closed: 0), layer: .output, box: plan.labs[i], opacity: busy ? 1 : pale)) }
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
    struct Wire { var layer: Ink.Layer, width: Double, points: [Point] }
    /// Shapes and wires that are only there for the look.
    var ground: [Ink] = [], wires: [Wire] = []
    var core: [Point], memory: [Point], supply: [Point] = [], output: [Point], channels: [[Point]] = []
    /// The first spot of `compute` is the whole earlier machine.
    var compute: [Spot], cells: [Spot], power: [Spot] = [], labs: [Box] = []

    static func of(_ stage: MachineStage) -> Plan { all[stage]! }
    private static let all: [MachineStage: Plan] = [.transistor: transistor, .logicGate: logicGate, .register: register, .adder: adder, .processor: processor, .computer: computer, .workstation: workstation, .server: server, .supercomputer: supercomputer]

    private static func path(_ numbers: Double...) -> [Point] { stride(from: 0, to: numbers.count, by: 2).map { Point(x: numbers[$0], y: numbers[$0 + 1]) } }
    private static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Box { Box(x: x, y: y, width: w, height: h) }
    /// Every machine has the shape of the picture, so it can become the whole picture.
    private static func machine(_ x: Double, _ y: Double, _ w: Double, turn: Double = 0) -> Spot { Spot(box: box(x, y, w, w * Picture.height / Picture.width), layer: .metal, machine: true, turn: turn) }
    private static func part(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ layer: Ink.Layer, solid: Bool = false) -> Spot { Spot(box: box(x, y, w, h), layer: layer, solid: solid) }
    private static func shape(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ layer: Ink.Layer, _ style: Ink.Style = .hatched, _ opacity: Double = 1) -> Ink { Ink(subject: .other, style: style, layer: layer, box: box(x, y, w, h), opacity: opacity) }
    private static func row<T>(_ n: Int, _ make: (Double) -> T) -> [T] { (0..<n).map { make(Double($0)) } }

    /// A gate crosses a strip of silicon between two terminals.
    private static let transistor = Plan(
        ground: [shape(145, 34, 100, 256, .diffusion), shape(159, 48, 72, 62, .metal, .hatched, 0.55), shape(159, 214, 72, 62, .metal, .hatched, 0.55), shape(62, 148, 266, 44, .gate, .solid)],
        wires: [Wire(layer: .gate, width: 16, points: path(0, 170, 62, 170))],
        core: path(195, 0, 195, 48), memory: path(0, 308, 180, 308, 180, 276), output: path(210, 276, 210, 308, 390, 308),
        compute: row(3) { part(165 + $0 * 22, 71, 16, 16, .contact, solid: true) }, cells: row(3) { part(165 + $0 * 22, 237, 16, 16, .contact, solid: true) })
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
        core: path(117, 142, 117, 200), memory: path(57, 288, 57, 202), supply: path(14, 0, 14, 340), output: row(8) { path(64 + $0 * 38, 186 + $0 * 15, 88 + $0 * 38, 186 + $0 * 15) }.flatMap { $0 } + path(390, 291),
        compute: [machine(44, 14, 146), machine(200, 14, 146)] + row(8) { part(50 + $0 * 38, 172 + $0 * 15, 28, 28, .gate, solid: true) },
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
        compute: [machine(36, 48, 168)] + row(3) { part(244, 250 + $0 * 23, 124, 14, .output) },
        cells: row(6) { part(252 + $0 * 20, 34, 13, 190, .diffusion) }, power: row(5) { part(38 + $0 * 24, 272, 15, 34, .contact, solid: true) }, labs: [box(28, 212, 34, 40), box(70, 212, 34, 40)])
    /// Two computers around one power column.
    private static let workstation = Plan(
        wires: [Wire(layer: .contact, width: 5, points: path(202, 60, 178, 60)), Wire(layer: .contact, width: 5, points: path(202, 296, 178, 296)), Wire(layer: .metal, width: 4, points: path(178, 262, 222, 262, 222, 133)), Wire(layer: .diffusion, width: 4, points: path(226, 48, 376, 48))],
        core: path(178, 133, 376, 133), memory: path(178, 236, 376, 236), supply: path(202, 0, 202, 340), output: path(178, 178, 390, 178), channels: [path(0, 166, 184, 166, 184, 8, 10, 8, 10, 332, 184, 332, 184, 176, 0, 176)],
        compute: [machine(20, 18, 158), machine(20, 184, 158)] + row(4) { part(232 + $0 * 38, 112, 30, 42, .gate) },
        cells: row(20) { i in let r = (i / 5).rounded(.down); return part(232 + i.truncatingRemainder(dividingBy: 5) * 30, 16 + r * 36 + (r > 1 ? 114 : 0), 23, 29, .diffusion) },
        power: row(8) { part(194, 5 + $0 * 42, 16, 36, .contact, solid: true) }, labs: [box(232, 288, 44, 30), box(288, 288, 44, 30)])
    /// A rack of workstations between two bus bars.
    private static let server = Plan(
        wires: [Wire(layer: .contact, width: 8, points: path(328, 0, 328, 340)), Wire(layer: .diffusion, width: 5, points: path(363, 0, 363, 282))] + row(4) { Wire(layer: .contact, width: 4, points: path(62, 46 + $0 * 82, 88, 46 + $0 * 82)) } + row(4) { Wire(layer: .contact, width: 4, points: path(328, 46 + $0 * 82, 298, 46 + $0 * 82)) }
            + row(4) { Wire(layer: .metal, width: 4, points: path(176, 54 + $0 * 82, 210, 54 + $0 * 82)) },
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
    /// `turn` goes from 0 on the right to 1, clockwise.
    private static func on(_ radius: Double, _ turn: Double) -> Point { Point(x: 195 + radius * cos(turn * 2 * .pi), y: 170 + radius * sin(turn * 2 * .pi)) }
    private static func ring(_ radius: Double) -> [Point] { row(49) { on(radius, $0 / 48) } }
}
