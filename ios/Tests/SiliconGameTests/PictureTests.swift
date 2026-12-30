import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 60)
/// The tables of the design: how many places a part has in each picture, and the numbers owned with which the first and the last place fill.
private let table: [(stage: MachineStage, parts: [PartGroup: (places: Int, first: Double, full: Double)])] = [
    (.transistor, [.compute: (3, 1, 3), .memory: (3, 1, 3)]),
    (.logicGate, [.compute: (4, 3, 6), .memory: (4, 3, 6)]),
    (.register, [.compute: (8, 6, 27), .memory: (8, 6, 30)]),
    (.adder, [.compute: (10, 27, 600), .memory: (6, 30, 250), .power: (4, 10, 54)]),
    (.processor, [.compute: (9, 600, 110000), .memory: (8, 250, 24000), .power: (12, 54, 3700)]),
    (.computer, [.compute: (4, 110000, 8.3e7), .memory: (6, 24000, 9.1e7), .power: (5, 3700, 9.1e7)]),
    (.workstation, [.compute: (6, 8.3e7, 1e10), .memory: (20, 9.1e7, 1.1e10), .power: (8, 9.1e7, 1.1e10)]),
    (.server, [.compute: (8, 1e10, 4.2e15), .memory: (24, 1.1e10, 4.5e15), .power: (12, 1.1e10, 4.5e15)]),
    (.supercomputer, [.compute: (12, 4.2e15, 9.1e18), .memory: (24, 4.5e15, 9.9e18), .power: (12, 4.5e15, 9.9e18)])
]
/// The nine stages up to Supercomputer. NetworkPictureTests has the later ones.
private let early = table.map(\.stage)
/// How many of the places are earlier machines, with everything filled.
private let machinesInside: [MachineStage: Int] = [.transistor: 0, .logicGate: 4, .register: 8, .adder: 2, .processor: 9, .computer: 1, .workstation: 2, .server: 8, .supercomputer: 12]
private func filled(_ stage: MachineStage, _ group: PartGroup, _ owned: Int) throws -> Filled { try filled(stage, group, Double(owned)) }
private func filled(_ stage: MachineStage, _ group: PartGroup, _ owned: Double) throws -> Filled { try #require(Filled(stage, group, owned: String(format: "%.0f", owned)), "\(group) has places in \(stage)") }
/// A picture with these counts and everything else quiet.
private func drawing(_ stage: MachineStage, share: Double = 1, _ change: (inout Picture) -> Void = { _ in }) -> Picture {
    let parts = table.first { $0.stage == stage }!.parts
    let places = parts.mapValues { p in Filled(count: max(1, Int((Double(p.places) * share).rounded())), of: p.places, next: share < 1 ? 0.4 : 0) }
    let items: [Item] = parts[.power] == nil ? [.core, .memory] : [.core, .memory, .supply]
    var p = Picture(stage: stage, places: places, lines: items.map { PictureLine(item: $0, width: 6, used: 6) }, output: 6 * Double(items.count), pulses: 0, coolers: stage >= .processor ? 0.5 : nil, labs: stage >= .logicGate ? [false] : [], marks: [], overclock: false)
    change(&p); return p
}
private extension Array where Element == Ink {
    func places(_ group: PartGroup) -> [(index: Int, ink: Ink)] { compactMap { if case .place(group, let i) = $0.subject { (i, $0) } else { nil } } }
}
private extension Game { func picture() throws -> Picture { try #require(screen.panel.picture, "the machine has a picture") } }

@MainActor @Suite(.timeLimit(.minutes(1))) struct FillingThePicture {
    // @spec CLI-PIC-003
    @Test(arguments: table.indices) func placesFillAsTheTableOfTheDesignSays(_ row: Int) throws {
        let (stage, parts) = table[row]
        for (group, p) in parts {
            #expect(try filled(stage, group, 0).count == 0 && filled(stage, group, 0).of == p.places)
            #expect(try filled(stage, group, 1).count == 1, "the first part already fills a place")
            #expect(try filled(stage, group, p.first).count == 1)
            #expect(try filled(stage, group, p.full).count == p.places)
            #expect(try filled(stage, group, p.full * 1000).count == p.places)
            // In between each place stands for the same factor more parts.
            for i in 1..<100 {
                let owned = (p.first * pow(p.full / p.first, Double(i) / 100)).rounded(), way = Double(p.places - 1) * log(owned / p.first) / log(p.full / p.first)
                guard owned > p.first, abs(way - way.rounded()) > 1e-6 else { continue } // Exactly on an edge either side is right.
                #expect(try filled(stage, group, owned).count == min(p.places, 1 + Int(way)), "\(stage) \(group) \(owned)")
            }
        }
        #expect((Filled(stage, .power, owned: 5) == nil) == (parts[.power] == nil))
        #expect(Filled(stage, .designs, owned: 5) == nil)
    }
    // @spec CLI-PIC-004
    @Test(arguments: table.indices) func theOutlineOfTheNextPlaceClosesBitByBit(_ row: Int) throws {
        let (stage, parts) = table[row]
        for (group, p) in parts where p.full / p.first > 5 {
            var before = try filled(stage, group, p.first); #expect(before.next < 0.05)
            for i in 1...400 {
                let now = try filled(stage, group, (p.first * pow(p.full / p.first, Double(i) / 400)).rounded(.up))
                #expect(now.next >= 0 && now.next < 1.0001)
                if now.count == before.count { #expect(now.next >= before.next) }
                before = now
            }
            // Half of the way to the second place, counted in factors.
            let owned = (p.first * pow(p.full / p.first, 0.5 / Double(p.places - 1))).rounded(), half = try filled(stage, group, owned), way = Double(p.places - 1) * log(owned / p.first) / log(p.full / p.first)
            #expect(half.count == 1 && abs(way - 0.5) < 0.15 && abs(half.next - way) < 0.001, "\(stage) \(group) \(half)")
            #expect(try filled(stage, group, p.full).next == 0, "nothing is left to fill")
            if p.first > 2 { #expect(try filled(stage, group, (p.first / 2).rounded(.down)).next == 0, "a save from older rules that has not caught up") }
        }
    }
    // @spec CLI-PIC-005
    @Test func morePartsNeverEmptyAPlace() throws {
        for (stage, parts) in table { for group in parts.keys {
            var last = 0
            for owned in [0, 1, 2, 3, 5, 6, 9, 20, 27, 28, 80, 500, 3400, 13_000, 90_000, 1_000_000, 40_000_000, 5_000_000_000, 60_000_000_000, 1_000_000_000_000] {
                let n = try filled(stage, group, owned).count; #expect(n >= last && (owned == 0 || n > 0)); last = n
            }
        } }
    }
    // Pins: Transistor has no threshold of its own, and each further stage is unlocked in order (economy, Skills rules).
    // @spec CLI-PIC-001, CLI-PIC-003
    @Test(arguments: early) func thePictureShowsTheStageAndThePartsOfThisMachine(_ stage: MachineStage) async throws {
        // Rule 4 sells at most 10^15 of a part.
        let parts = table.first { $0.stage == stage }!.parts, some = { (n: Double, share: Double) in Int(min(1e15, n * share).rounded(.up)) }
        let cores = some(parts[.compute]!.full, 0.7), memory = some(parts[.memory]!.full, 0.5), supplies = parts[.power].map { some($0.full, 0.6) } ?? 0
        let state = stage == .transistor ? nil : learning(stage.rawValue) { $0.cores = cores; $0.memory = memory; $0.supplies = supplies }
        let (_, g) = try await Phone.learner(state ?? { var s = learning("logicGate"); s.unlocks = []; s.steps = 0; s.operations = "5"; s.goal = .init(feature: "logicGate", operations: "1000"); s.cores = cores; s.memory = memory; s.insights = 0; return s }())
        let p = try g.picture()
        #expect(p.stage == stage)
        #expect(try p.places[.compute] == filled(stage, .compute, cores) && p.places[.memory] == filled(stage, .memory, memory))
        #expect(try p.places[.power] == (parts[.power] == nil ? nil : filled(stage, .power, supplies)))
    }
    // @spec CLI-PIC-014
    @Test func aStageThisAppDoesNotKnowKeepsTheLastPicture() async throws {
        let later = adjusted { c in var s = c.stages.last!; s.feature = "networks"; s.operations = c.stages.last!.steps.last!.operations + "0"; s.steps = []; c.stages.append(s) }
        let state = learning("supercomputer", steps().last!.number, later) { $0.steps += 1; $0.operations = later.stages.last!.operations; $0.unlocks.append(.init(feature: "networks", source: "networks", catalogId: later.catalogId, tick: 0)) }
        let (_, g) = try await Phone.learner(state, later)
        try #require(g.screen.state.has("networks"))
        #expect(try g.picture().stage == .supercomputer)
        #expect(g.screen.messages.last?.stage == .supercomputer)
    }
    // Rules 1 to 3 have the same pictures.
    // @spec CLI-PIC-001, CLI-PIC-006
    @Test func olderRulesHavePicturesToo() async throws {
        let (_, two) = try await Phone.machine(at("workstation") { $0.cores = 400; $0.memory = 300; $0.supplies = 200; $0.coolers = 12 })
        #expect(try two.picture().stage == .workstation && two.picture().places.count == 3 && two.picture().coolers == 0.5)
        let (_, three) = try await Phone.builder(building("adder") { $0.cores = 60; $0.memory = 40; $0.supplies = 35 })
        #expect(try three.picture().stage == .adder && three.picture().places[.power]?.count == 3)
        let p = Phone(online: false), one = try await p.launch() // Two banks would be needed for a second core.
        await p.play(one, 5); #expect(await one.tap(core) == .saved)
        let picture = try one.picture()
        #expect(picture.stage == .transistor && picture.places[.compute]?.count == 2 && picture.places[.memory]?.count == 1)
        let wide = try #require(picture.lines.first { $0.item == .core }), narrow = try #require(picture.lines.first { $0.item == .memory })
        #expect(wide.used < wide.width && wide.used == narrow.used && narrow.used == narrow.width && picture.output == narrow.width)
        let hatched = picture.still().filter { if case .unused = $0.subject { true } else { false } }
        #expect(hatched.map(\.subject) == [.unused(.core)] && hatched.allSatisfy { $0.style == .hatched })
        #expect(try two.picture().lines.allSatisfy { $0.used == $0.width } && !two.picture().still().contains { if case .unused = $0.subject { true } else { false } })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct LinesAndPulses {
    // Pins: a quote says how much of production each part makes (economy, Skills rules).
    // @spec CLI-UI-021, CLI-UI-048, CLI-PIC-053
    @Test func aLineIsAsWideAsTheShareOfItsPart() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.cores = 3; $0.memory = 1 })
        var lines = try g.picture().lines
        #expect(lines.map(\.item) == [.core, .memory])
        #expect(abs(lines[0].width / lines[1].width - 3) < 0.01)
        #expect(try abs(g.picture().output - lines[0].width - lines[1].width) < 0.01)
        p.become(at("adder") { $0.cores = 3; $0.memory = 3; $0.supplies = 2 }); await p.connect(g)
        lines = try g.picture().lines
        #expect(lines.map(\.item) == [.core, .memory, .supply])
        #expect(abs(lines[0].width / lines[2].width - 1.5) < 0.01 && lines[0].width == lines[1].width)
        p.become(at("adder") { $0.cores = 9000; $0.memory = 1; $0.supplies = 1 }); await p.connect(g)
        let weak = try g.picture()
        #expect(weak.lines[1].width == 3 && weak.lines[2].width == 3, "a weak part can still be seen")
        #expect(abs(weak.output - weak.lines.reduce(0) { $0 + $1.width }) < 0.01)
    }
    // @spec CLI-PIC-007
    @Test(arguments: [("10000", 0.0), ("244949", 0.5), ("5999999", 1), ("9", 0)]) func pulsesCloseUpOnTheWayToTheNextStage(_ operations: String, _ expected: Double) async throws {
        let (_, g) = try await Phone.learner(learning("register") { $0.operations = operations; $0.cores = 1; $0.memory = 1 }) // From 10,000 to 6 million.
        #expect(try abs(g.picture().pulses - expected) < 0.01)
    }
    // Transistor starts at 0 Operations, whose logarithm does not exist.
    // @spec CLI-PIC-007
    @Test func aNewMachineHasPulsesToo() async throws {
        let p = Phone(online: false); p.offerSkills(); let g = try await p.launch()
        #expect(try g.picture().pulses == 0)
        await p.play(g, 4)
        let made = try #require(Double(g.screen.state.operations)); #expect(made > 1 && made < 1000)
        #expect(try abs(g.picture().pulses - log(made) / log(1000)) < 0.001)
    }
    // A stage has steps, but the pulses count to the next stage. In the last stage they count to its last step.
    // @spec CLI-PIC-007, CLI-PIC-008
    @Test func theLastStageCountsToItsLastStep() async throws {
        let all = steps(), first = all.first { $0.stage == "supercomputer" }!, last = all.last!
        let (p, g) = try await Phone.learner(learning("supercomputer", 1))
        #expect(try g.picture().pulses < 0.01)
        let second = learning("supercomputer", 2), way = log(Double(second.operations)! / Double(first.operations)!) / log(Double(last.operations)! / Double(first.operations)!)
        p.become(second); await p.connect(g); #expect(try abs(g.picture().pulses - way) < 0.02)
        p.become(learning("supercomputer", last.number)); await p.connect(g); #expect(try g.picture().pulses == 1)
        let (_, old) = try await Phone.machine(at("supercomputer")); #expect(try old.picture().pulses == 1, "rules without steps have nothing left to reach")
        let server = all.filter { $0.stage == "server" }, (_, third) = try await Phone.learner(learning("server", 3))
        #expect(try abs(third.picture().pulses - log(Double(server[2].operations)! / Double(server[0].operations)!) / log(Double(first.operations)! / Double(server[0].operations)!)) < 0.02)
    }
    // Pins: when goals move, every save moves with them (economy, Goals that move). So the pulses and the progress line count to the same number.
    // @spec CLI-PIC-007
    @Test func pulsesCountToTheNumberOnTheProgressLine() async throws {
        let moved = adjusted { c in c.stages[c.stages.firstIndex { $0.feature == "adder" }!].operations = "1000000" }
        let (_, g) = try await Phone.learner(learning("register", 1, moved) { $0.operations = "100000"; $0.cores = 1; $0.memory = 1 }, moved)
        #expect(g.screen.panel.progress?.threshold.exact == "1000000")
        #expect(try abs(g.picture().pulses - 0.5) < 0.01)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct WhatElseThePictureShows {
    // Pins: coolers open with Processor and have 24 levels (economy, Skills rules).
    // @spec CLI-PIC-009
    @Test func coolersAreChannelsThatGetWider() async throws {
        let (p, g) = try await Phone.learner(learning("adder")); #expect(try g.picture().coolers == nil)
        for (level, share) in [(0, 0.0), (6, 0.25), (24, 1)] {
            p.become(learning("processor") { if level > 0 { $0.upgrades = [bought("cooler", level)] } }); await p.connect(g)
            #expect(try g.picture().coolers == share)
        }
        func ink(_ coolers: Double?) -> [Ink] { drawing(.processor) { $0.coolers = coolers }.still().filter { $0.subject == .coolers } }
        func width(_ inks: [Ink]) -> Double? { inks.lazy.compactMap { if case .line(let w) = $0.style { w } else { nil } }.first }
        #expect(ink(nil).isEmpty)
        #expect(!ink(0).isEmpty && ink(0).allSatisfy { if case .dashed = $0.style { true } else { false } })
        let (one, half, full) = try (#require(width(ink(1.0 / 24))), #require(width(ink(0.5))), #require(width(ink(1))))
        #expect(one > 0 && one < half && half < full && ink(1).allSatisfy { $0.layer == .cool })
        for stage in early where stage >= .processor { #expect(drawing(stage).still().contains { $0.subject == .coolers }, "\(stage)") }
    }
    // Pins: research opens with Logic Gate, and Second lab runs two projects (economy, Skills rules).
    // @spec CLI-PIC-010
    @Test func eachResearchSlotIsABlock() async throws {
        var s = learning("logicGate"); s.unlocks = []; s.steps = 0; s.operations = "5"; s.insights = 0
        var (p, g) = try await Phone.learner(s); #expect(try g.picture().labs == [])
        p.become(learning("logicGate") { $0.cycles = rich }); await p.connect(g); #expect(try g.picture().labs == [false])
        let r = try #require(g.screen.panel.projects.first ?? g.screen.panel.research)
        #expect(await g.tap(.research("parallelism", quoted: try #require(r.price).exact)) == .saved)
        #expect(try g.picture().labs == [true])
        (_, g) = try await Phone.learner(learning("server") { $0.cycles = rich; $0.skills = knows("labs", "notes", "refinement", "secondLab") })
        #expect(try g.picture().labs == [false, false])
        let price = try #require(g.screen.panel.projects.first { $0.feature == "lithography" }?.price)
        #expect(await g.tap(.research("lithography", quoted: price.exact)) == .saved)
        #expect(try g.picture().labs == [true, false])
        for stage in early where stage > .transistor {
            let ink = drawing(stage) { $0.labs = [true, false] }.still(), first = ink.filter { $0.subject == .lab(0) }, second = ink.filter { $0.subject == .lab(1) }
            #expect(!first.isEmpty && first.allSatisfy { if case .dashed = $0.style { false } else { $0.layer == .lab } }, "\(stage)")
            #expect(!second.isEmpty && second.allSatisfy { if case .dashed = $0.style { true } else { false } }, "\(stage)")
        }
    }
    // @spec CLI-PIC-011
    @Test func everyDesignLeavesAMarkInTheColorOfWhatItRaises() async throws {
        let raises: [Ink.Layer: Set<String>] = [.metal: ["core", "operations"], .diffusion: ["memory", "cycles"], .contact: ["supply", "away", "overclock", "overclockLength"]]
        let all = skills.designs.map(\.item)
        let (p, g) = try await Phone.learner(learning("supercomputer") { $0.designs = built("trench") }); #expect(try g.picture().marks == [.contact])
        p.become(learning("supercomputer") { $0.designs = all.flatMap { built($0) } }); await p.connect(g)
        #expect(try g.picture().marks == skills.designs.map { d in raises.first { $0.value.contains(d.raises) }?.key ?? .output })
        #expect(try Set(g.picture().marks).count == 4)
    }
    // @spec CLI-PIC-012
    @Test func overclockLetsEverythingGlow() async throws {
        let (p, g) = try await Phone.learner(learning("server") { $0.cycles = rich; $0.cores = 90_000_000; $0.memory = 90_000_000; $0.supplies = 90_000_000 })
        #expect(try !g.picture().overclock && g.picture().glowing.isEmpty)
        #expect(await g.tap(.overclock) == .saved)
        #expect(try g.picture().overclock && !g.picture().glowing.isEmpty)
        await p.play(g, 600); #expect(try !g.picture().overclock)
        for stage in early {
            let lit = drawing(stage, share: 0.5) { $0.overclock = true; $0.labs = $0.labs.isEmpty ? [] : [true, false] }, glowing = lit.glowing
            for l in lit.lines { #expect(glowing.contains(.line(l.item)), "\(stage)") }
            #expect(glowing.contains(.output))
            for (group, f) in lit.places { for i in 0..<f.of { #expect(glowing.contains(.place(group, i)) == (i < f.count), "\(stage) \(group) \(i)") } }
            #expect(glowing.contains(.lab(0)) == !lit.labs.isEmpty && !glowing.contains(.lab(1)))
        }
    }
    // Pins: Words says shares as whole percent rounded down.
    // @spec CLI-PIC-034, CLI-UI-021, CLI-UI-048
    @Test func voiceOverHearsTheWholePicture() async throws {
        let (_, g) = try await Phone.learner(learning("server", 2) { $0.cycles = rich; $0.cores = 2_000_000; $0.memory = 5_000_000; $0.supplies = 1; $0.upgrades = [bought("cooler", 7)]; $0.designs = built("copper", "trench") })
        var spoken = try #require(g.screen.panel.spoken["picture"])
        #expect(says(spoken, "Server step 2", "2,000,000 cores", "5,000,000 memory banks", "1 power supply", "7 coolers", "2 designs"))
        for share in g.screen.panel.sections.prefix(3) { #expect(says(spoken, "\(share.share)%"), "\(share.section)") }
        #expect(!says(spoken, "Overclock") && !says(spoken, "Lithography"))
        let price = try #require(g.screen.panel.projects.first { $0.feature == "lithography" }?.price)
        #expect(await g.tap(.research("lithography", quoted: price.exact)) == .saved); #expect(await g.tap(.overclock) == .saved)
        spoken = try #require(g.screen.panel.spoken["picture"])
        #expect(says(spoken, "Lithography", "Overclock"))
        let first = Phone(online: false), new = try await first.launch(); spoken = try #require(new.screen.panel.spoken["picture"])
        #expect(says(spoken, "Transistor", "1 core", "1 memory bank") && !says(spoken, "cooler") && !says(spoken, "design") && !says(spoken, "power"))
    }
}

@Suite struct DrawingSteps {
    // @spec CLI-PIC-001, CLI-PIC-002, CLI-PIC-004
    @Test(arguments: early, [0.0, 0.5, 1]) func everyPlaceIsDrawnOnceAndTheFirstIsTheEarlierMachine(_ stage: MachineStage, _ share: Double) throws {
        let picture = drawing(stage, share: share), ink = picture.still()
        var boxes: [Box] = [], inside = 0
        for (group, f) in picture.places {
            let all = ink.places(group)
            #expect(Set(all.map(\.index)) == Set(0..<f.of), "\(stage) \(group)")
            for i in 0..<f.of {
                let steps = all.filter { $0.index == i }.map(\.ink)
                let dashes = steps.compactMap { if case .dashed(let closed) = $0.style { closed } else { nil } }
                if i < f.count { #expect(dashes.isEmpty, "\(stage) \(group) \(i) is filled") } else { #expect(dashes == [i == f.count ? f.next : 0] && steps.count == 1, "\(stage) \(group) \(i) is empty") }
                let box = try #require(steps.first).box
                #expect(!boxes.contains(box), "\(stage) \(group) \(i) has a place of its own"); boxes.append(box)
                #expect(box.x >= 0 && box.y >= 0 && box.x + box.width <= Picture.width && box.y + box.height <= Picture.height && box.width > 0 && box.height > 0, "\(stage) \(group) \(i) \(box)")
                for s in steps { if case .machine(let what) = s.style {
                    inside += 1
                    #expect(group == .compute && what == MachineStage.allCases[MachineStage.allCases.firstIndex(of: stage)! - 1])
                    #expect(abs(box.width / box.height - Picture.width / Picture.height) < 0.001, "a machine has the shape of the picture")
                } }
            }
        }
        if share == 1 { #expect(inside == machinesInside[stage]) }
        if stage > .transistor { #expect(ink.places(.compute).contains { if case .machine = $0.ink.style { $0.index == 0 } else { false } }, "the earlier machine is always there") }
    }
    // Upright places must not cover each other. Those in the ring of the supercomputer are turned.
    // @spec CLI-PIC-001
    @Test(arguments: early) func placesDoNotCoverEachOther(_ stage: MachineStage) {
        let ink = drawing(stage).still(), all = [PartGroup.compute, .memory, .power].flatMap { g in Dictionary(grouping: ink.places(g), by: \.index).values.map { $0[0].ink } }.filter { $0.turn == 0 }.map(\.box)
        #expect(!all.isEmpty)
        for i in all.indices { for j in all.indices where j > i {
            let a = all[i], b = all[j], over = min(a.x + a.width, b.x + b.width) - max(a.x, b.x), down = min(a.y + a.height, b.y + b.height) - max(a.y, b.y)
            #expect(over <= 0.5 || down <= 0.5, "\(stage): \(a) and \(b)")
        } }
    }
    // @spec CLI-UI-048
    @Test(arguments: early) func theMainLinesHaveTheWidthOfTheMachine(_ stage: MachineStage) {
        let picture = drawing(stage) { p in for i in p.lines.indices { p.lines[i].width = 4 + Double(i) * 3; p.lines[i].used = p.lines[i].width }; p.output = p.lines.reduce(0) { $0 + $1.width } }, ink = picture.still()
        func widths(_ s: Ink.Subject) -> [Double] { ink.filter { $0.subject == s }.compactMap { if case .line(let w) = $0.style, $0.points.count > 1 { w } else { nil } } }
        for l in picture.lines { #expect(widths(.line(l.item)) == [l.width], "\(stage) \(l.item)") }
        #expect(widths(.output) == [picture.output])
    }
    // @spec CLI-PIC-037
    @Test(arguments: early) func moreContrastMeansFullColor(_ stage: MachineStage) {
        func edges(_ contrast: Bool) -> [Double] { drawing(stage, share: 0.5).still(contrast: contrast).filter { switch $0.style { case .dashed, .line: true; default: false } }.map(\.opacity) }
        #expect(!edges(true).isEmpty && edges(true).allSatisfy { $0 == 1 })
        #expect(edges(false).contains { $0 < 1 }, "otherwise the pulses would not stand out")
    }
    // Pins: the picture shows two labs and the last six designs (client, The living machine).
    // @spec CLI-PIC-042
    @Test func theBusiestPictureHasTheMostSteps() {
        let p = Picture.busiest, steps = { (p: Picture) in
            // Drawn anew for each frame: three strokes for each line with pulses, and the light of each place at work.
            p.still().reduce(0) { n, ink in switch (ink.subject, ink.style) { case (.other, _): n; case (_, .line): n + 3; case (.place, _), (.lab, _): n + 1; default: n } }
        }, others = MachineStage.allCases.map { Picture.full($0, lines: 6, coolers: 1, labs: [true, true], marks: Array(repeating: .metal, count: $0 < .dataCenter ? 23 : 6), overclock: true) }
        #expect(others.allSatisfy { steps($0) <= steps(p) }, "\(others.map { "\($0.stage) \(steps($0))" })")
        #expect(p.overclock && p.labs == [true, true] && p.marks.count == 6 && p.coolers == 1 && p.pulses == 1)
        #expect(p.places.count == 4 && p.places.values.allSatisfy { $0.count == $0.of })
    }
}

/// Lets a show run in small steps. Returns the moments at which a picture was shown completely.
private func run(_ show: inout PictureShow, from start: Double, for seconds: Double, to stage: MachineStage, zooms: Bool = true, seen: Double = 1, calm: Bool = false) -> [Double] {
    stride(from: 0, through: seconds, by: 1.0 / 60).map { start + $0 }.filter { show.update(at: $0, to: stage, zooms: zooms, seen: seen, reduceMotion: calm) }
}
/// Where a stage of an earlier picture lies in a later one.
private func place(of early: MachineStage, in late: MachineStage) throws -> Box {
    var box = Box(x: 0, y: 0, width: Picture.width, height: Picture.height)
    for stage in MachineStage.allCases where stage <= late && stage > early { // From the inside out.
        let home = try #require(drawing(stage).still().first { $0.subject == .place(.compute, 0) }).box, k = home.width / Picture.width
        box = Box(x: home.x + box.x * k, y: home.y + box.y * k, width: box.width * k, height: box.height * k)
    }
    return box
}
private func on(_ screen: Framing, _ b: Box) -> Box { Box(x: b.x * screen.scale + screen.x, y: b.y * screen.scale + screen.y, width: b.width * screen.scale, height: b.height * screen.scale) }
private func near(_ a: Box, _ b: Box, _ e: Double = 0.5) -> Bool { abs(a.x - b.x) < e && abs(a.y - b.y) < e && abs(a.width - b.width) < e && abs(a.height - b.height) < e }

@Suite struct ZoomingOut {
    private static let whole = Box(x: 0, y: 0, width: Picture.width, height: Picture.height)
    // @spec CLI-PIC-020
    @Test func aNewStageZoomsOutOfTheOldPictureWithinTwoSeconds() throws {
        var show = PictureShow(.adder), told = false
        #expect(show.phase == .resting && show.stage == .adder && show.framing(at: 5, width: Picture.width) == Framing(scale: 1, x: 0, y: 0))
        told = show.update(at: 10, to: .processor, zooms: true, seen: 1)
        #expect(!told)
        #expect(show.phase == .zooming(from: .adder, to: .processor) && show.stage == .adder)
        // At first the old picture fills the screen, at the end the new one.
        #expect(near(on(show.framing(at: 10, width: Picture.width), try place(of: .adder, in: .processor)), Self.whole))
        told = show.update(at: 10.8, to: .processor, zooms: true, seen: 1)
        #expect(!told)
        told = show.update(at: 12, to: .processor, zooms: true, seen: 1)
        #expect(told)
        #expect(show.phase == .resting && show.stage == .processor && show.framing(at: 12, width: Picture.width) == Framing(scale: 1, x: 0, y: 0))
        told = show.update(at: 12.1, to: .processor, zooms: true, seen: 1)
        #expect(!told, "it is told once")
    }
    // @spec CLI-PIC-020, CLI-PIC-021
    @Test(arguments: [(.transistor, .logicGate), (.server, .supercomputer), (.register, .computer), (.transistor, .supercomputer)] as [(MachineStage, MachineStage)]) func theZoomGoesOutwardsAndKeepsTheOldMachineInSight(_ from: MachineStage, _ to: MachineStage) throws {
        var show = PictureShow(from), scales: [Double] = [], told = false
        let old = try place(of: from, in: to)
        for t in stride(from: 0.0, to: 1.8, by: 0.05) {
            _ = show.update(at: t, to: to, zooms: true, seen: 1)
            guard case .zooming = show.phase else { break }
            let f = show.framing(at: t, width: Picture.width), b = on(f, old), middle = (b.x + b.width / 2, b.y + b.height / 2)
            #expect(show.phase == .zooming(from: from, to: to), "one zoom, whatever lies between")
            #expect(middle.0 >= 0 && middle.0 <= Picture.width && middle.1 >= 0 && middle.1 <= Picture.height)
            #expect(f.x <= 0.01 && f.y <= 0.01 && f.x + Picture.width * f.scale >= Picture.width - 0.01 && f.y + Picture.height * f.scale >= Picture.height - 0.01, "no empty edge")
            scales.append(f.scale)
        }
        #expect(scales.count > 20 && zip(scales, scales.dropFirst()).allSatisfy { $0 >= $1 } && scales.first! > 2 * scales.last!)
        told = show.update(at: 2, to: to, zooms: true, seen: 1)
        #expect(told && show.stage == to)
    }
    // @spec CLI-PIC-023, CLI-MSG-003
    @Test func aZoomWaitsUntilHalfOfThePictureIsSeen() {
        var show = PictureShow(.server)
        #expect(run(&show, from: 0, for: 5, to: .supercomputer, seen: 0.49).isEmpty)
        #expect(show.phase == .waiting && show.stage == .server)
        let said = [Message(text: "a", stage: .server), Message(text: "b", stage: .supercomputer)]
        #expect(Message.shown(said, with: show.stage) == "a", "the message waits with the picture")
        #expect(run(&show, from: 6, for: 1, to: .supercomputer, seen: 0.5).isEmpty)
        #expect(show.phase == .zooming(from: .server, to: .supercomputer) && Message.shown(said, with: show.stage) == "a")
        #expect(run(&show, from: 7, for: 2, to: .supercomputer, seen: 0.1).count == 1, "a zoom that has begun goes on")
        #expect(show.phase == .resting && Message.shown(said, with: show.stage) == "b")
        #expect(run(&show, from: 10, for: 5, to: .supercomputer).isEmpty, "it plays once")
    }
    // @spec CLI-PIC-021, CLI-PIC-024
    @Test func aStageDuringAZoomStartsTheNextOne() {
        var show = PictureShow(.transistor)
        _ = show.update(at: 0, to: .logicGate, zooms: true, seen: 1)
        #expect(run(&show, from: 0.5, for: 0.5, to: .adder).isEmpty && show.phase == .zooming(from: .transistor, to: .logicGate))
        #expect(run(&show, from: 1, for: 1.1, to: .adder).count == 1)
        #expect(show.stage == .logicGate && show.phase == .zooming(from: .logicGate, to: .adder))
        #expect(run(&show, from: 2.1, for: 2.1, to: .adder).count == 1 && show.stage == .adder && show.phase == .resting)
        // Stages that come while a zoom waits share one zoom.
        var hidden = PictureShow(.transistor); _ = run(&hidden, from: 0, for: 1, to: .logicGate, seen: 0); _ = run(&hidden, from: 1, for: 1, to: .register, seen: 0)
        _ = hidden.update(at: 3, to: .register, zooms: true, seen: 1); #expect(hidden.phase == .zooming(from: .transistor, to: .register))
    }
    // @spec CLI-PIC-025
    @Test func aStageFromElsewhereChangesThePictureAtOnce() {
        var show = PictureShow(.register), told = false
        told = show.update(at: 0, to: .computer, zooms: false, seen: 1)
        #expect(told && show.stage == .computer && show.phase == .resting)
        told = show.update(at: 1, to: .adder, zooms: false, seen: 1)
        #expect(told && show.stage == .adder, "another save can be further back")
        _ = show.update(at: 2, to: .processor, zooms: true, seen: 1)
        told = show.update(at: 2.5, to: .server, zooms: false, seen: 1)
        #expect(told && show.stage == .server && show.phase == .resting, "a zoom that runs ends")
        _ = show.update(at: 3, to: .supercomputer, zooms: true, seen: 0)
        told = show.update(at: 4, to: .computer, zooms: false, seen: 0)
        #expect(told && show.stage == .computer && show.phase == .resting, "one that waits ends too")
    }
    // @spec CLI-PIC-036
    @Test func withReduceMotionAStageFadesInWithoutWaiting() {
        for seen in [0.0, 1] {
            var show = PictureShow(.adder)
            _ = show.update(at: 0, to: .processor, zooms: true, seen: seen, reduceMotion: true)
            if case .zooming = show.phase { Issue.record("It moves") }
            #expect(show.framing(at: 0.2, width: Picture.width) == Framing(scale: 1, x: 0, y: 0))
            _ = show.update(at: 0.5, to: .processor, zooms: true, seen: seen, reduceMotion: true)
            #expect(show.stage == .processor && show.phase == .resting)
        }
    }
    // @spec CLI-PIC-054
    @Test func aZoomGoesOnAtAnotherSize() {
        var show = PictureShow(.computer); _ = show.update(at: 0, to: .workstation, zooms: true, seen: 1)
        let small = show.framing(at: 0.9, width: 390), large = show.framing(at: 0.9, width: 780)
        #expect(small.scale > 1.01)
        #expect(abs(large.scale - 2 * small.scale) < 0.001 && abs(large.x - 2 * small.x) < 0.001 && abs(large.y - 2 * small.y) < 0.001)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct RememberingThePicture {
    /// A machine a few seconds before the next stage.
    private static let before = learning("register") { $0.operations = "5999900"; $0.cores = 1; $0.memory = 1 }
    // Pins: a stage is reached when its threshold is met (economy, Skills rules).
    // @spec CLI-PIC-020, CLI-PIC-049
    @Test func aNewStageZoomsFromThePictureLastSeen() async throws {
        let (p, g) = try await Phone.learner(Self.before); #expect(g.screen.zoomFrom == nil)
        await p.play(g, 60)
        #expect(try g.picture().stage == .adder && g.screen.zoomFrom == .register)
        g.closeCard(); await p.play(g, 5); #expect(g.screen.zoomFrom == .register, "closing the card is not seeing the picture")
        await g.pictured(.adder); #expect(g.screen.zoomFrom == nil)
        let again = try await p.launch(); #expect(again.screen.zoomFrom == nil, "the app ended without warning right after the zoom")
        await p.play(again, 5); #expect(again.screen.zoomFrom == nil)
    }
    // @spec CLI-PIC-023, CLI-PIC-049
    @Test func aZoomNobodySawWaitsForTheNextLaunch() async throws {
        let (p, g) = try await Phone.learner(Self.before)
        await p.play(g, 60); await g.enterBackground()
        let again = try await p.launch(); #expect(again.screen.zoomFrom == .register)
        await again.pictured(.adder); await again.enterBackground()
        #expect(try await p.launch().screen.zoomFrom == nil)
    }
    // @spec CLI-PIC-021
    @Test func stagesReachedWhileAwayMakeOneZoom() async throws {
        let (p, g) = try await Phone.learner(learning("logicGate") { $0.operations = "9990"; $0.cores = 40_000; $0.memory = 40_000 })
        await g.enterBackground(); p.clock.advance(3000); await g.enterForeground()
        #expect(try g.picture().stage >= .adder && g.screen.zoomFrom == .logicGate)
    }
    // Pins: another device confirmed the stage first (machine, replay protocol).
    // @spec CLI-PIC-025, CLI-PIC-049
    @Test func aStageFromAnotherDeviceNeedsNoZoom() async throws {
        var (p, g) = try await Phone.learner(Self.before)
        p.become(learning("processor")); await p.connect(g)
        #expect(try g.picture().stage == .processor && g.screen.zoomFrom == nil)
        // The next stage zooms from there.
        (p, g) = try await Phone.learner(learning("processor") { $0.operations = Digits.subtract(learning("computer").operations, "1"); $0.cores = 100 }); #expect(g.screen.zoomFrom == nil)
        await p.play(g, 20); #expect(try g.picture().stage == .computer && g.screen.zoomFrom == .processor)
        // It ends when another device's save replaces this one.
        p.become(learning("server")); await p.connect(g); #expect(try g.picture().stage == .server && g.screen.zoomFrom == nil)
        await g.pictured(.computer); #expect(g.screen.zoomFrom == nil, "a zoom that ended meanwhile reports too late")
    }
    // Pins: older saves move to the active rules at the same moment (content, moving saves).
    // @spec CLI-PIC-025
    @Test func aMoveToOtherRulesNeedsNoZoom() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.operations = "7000000"; $0.cores = 5; $0.memory = 5 })
        await p.play(g, 1); await p.sync(g); #expect(g.screen.zoomFrom == .register) // Adder was at 1 million there.
        p.offerSkills(); await p.connect(g)
        #expect(g.screen.state.stateVersion == 4 && g.screen.zoomFrom == nil)
    }
    // @spec CLI-PIC-025
    @Test func choosingAnotherSaveNeedsNoZoom() async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]
        var far = p.save.state; far.operations = "12000"; far.unlocks = ["parallelism", "logicGate", "register"].map { .init(feature: $0, source: $0, catalogId: "foundation.1", tick: 5) }
        p.cloud.saves[p.save.id]!.state = far; p.cloud.conflicts[id]!["cloud"] = p.cloud.branch("cloud", "Other iPad", far, purchases: 1)
        p.cloud.undecided = false; await p.connect(g)
        #expect(try g.picture().stage == .register && g.screen.zoomFrom == nil)
    }
    // The first launch after the update that brings the pictures.
    // @spec CLI-PIC-050
    @Test func aSaveWithoutAMemoryStartsWithItsStage() async throws {
        let (p, g) = try await Phone.learner(learning("computer")); await g.enterBackground()
        let file = try #require(p.files.first { $0.lastPathComponent == g.screen.saveId + ".sqlite" })
        do {
            let db = try Database(file), body = try #require(try db.rows("select body from record").first?["body"] as? String)
            var record = try #require(JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any])
            #expect(record.removeValue(forKey: "pictured") != nil, "the save remembers its picture under this name")
            try db.rows("update record set body = ? where id = 1", String(decoding: JSONSerialization.data(withJSONObject: record), as: UTF8.self))
        }
        let again = try await p.launch()
        #expect(try again.picture().stage == .computer && again.screen.zoomFrom == nil)
        await p.play(again, 5); #expect(again.screen.zoomFrom == nil)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ArrivingPurchases {
    private static func full(_ change: (inout MachineState) -> Void = { _ in }) -> MachineState { learning("server") { $0.cycles = rich; $0.cores = 90_000_000; $0.memory = 90_000_000; $0.supplies = 90_000_000; change(&$0) } }
    // Pins: which section an upgrade belongs to follows from what it raises (CLI-UI-067).
    // @spec CLI-PIC-015, CLI-PIC-016
    @Test(arguments: [("core", .place(.compute)), ("memory", .place(.memory)), ("supply", .place(.power)), ("clock", .section(.compute)), ("vector", .section(.compute)), ("bandwidth", .section(.memory)), ("cache", .section(.memory)), ("standby", .section(.power)), ("cooler", .coolers)] as [(String, Target)])
    func aPurchaseArrivesAtItsPlace(_ item: String, _ target: Target) async throws {
        let (_, g) = try await Phone.learner(Self.full()), before = g.arrived?.number ?? 0
        g.buy(.hundred); let row = try g.row(Item(item))
        #expect(await g.tap(.buy(Item(item), levels: row.levels, quoted: try #require(row.price).exact)) == .saved)
        #expect(g.arrived == Arrived(number: before + 1, target: target), "one tap, one arrival")
    }
    // @spec CLI-PIC-015
    @Test func designsResearchAndSkillsArriveToo() async throws {
        let (_, g) = try await Phone.learner(Self.full { $0.designs = built("copper", "bus") }), design = try g.row(Item("refresh"))
        #expect(await g.tap(.buy(design.item, quoted: try #require(design.price).exact)) == .saved)
        #expect(try g.picture().marks.count == 3 && g.arrived?.target == .mark(1), "in the order of the list")
        let price = try #require(g.screen.panel.projects.first { $0.feature == "lithography" }?.price)
        #expect(await g.tap(.research("lithography", quoted: price.exact)) == .saved); #expect(g.arrived?.target == .lab(0))
        g.openSkills(); #expect(try await g.learn("dense") == .saved); #expect(g.arrived?.target == .machine)
        let n = try #require(g.arrived?.number)
        #expect(await g.tap(.swap([Item("longBurst")], quoted: 2)) == .saved)
        #expect(g.arrived == Arrived(number: n + 1, target: .machine))
    }
    // @spec CLI-PIC-018
    @Test func whatWasNotBoughtDoesNotArrive() async throws {
        var (p, g) = try await Phone.learner(Self.full()), price = try #require(try g.row(.core).price).exact
        #expect(await g.tap(.buy(.core, quoted: price)) == .saved)
        let last = try #require(g.arrived)
        if case .priceChanged = await g.tap(.buy(.core, quoted: "1")) {} else { Issue.record("A wrong price was accepted") }
        #expect(g.arrived == last)
        #expect(await g.tap(.overclock) == .saved); #expect(g.arrived == last, "Overclock glows instead")
        (p, g) = try await Phone.learner(Self.full { $0.cycles = "0" })
        #expect(await g.tap(.buy(.core, quoted: try #require(try g.row(.core).price).exact)) != .saved); #expect(g.arrived == nil)
        (p, g) = try await Phone.learner(Self.full())
        p.beforeCommit = { throw Crash() }; #expect(await g.tap(.buy(.core, quoted: try #require(try g.row(.core).price).exact)) == .notSaved); p.beforeCommit = nil
        #expect(g.arrived == nil)
    }
    // Pins: a plan starts the next project by itself (economy, Machines rules).
    // @spec CLI-PIC-015
    @Test func researchThatStartsByItselfDoesNotArrive() async throws {
        let (p, g) = try await Phone.learner(Self.full())
        #expect(await g.tap(.plan(order: ["lithography"], ceiling: rich)) == .saved)
        await p.play(g, 5); #expect(try g.picture().labs.first == true && g.arrived == nil)
    }
    // @spec CLI-PIC-015, CLI-PIC-017, CLI-PIC-019
    @Test func framesCloseWithinASecondAndAtMostSixAreDrawn() throws {
        #expect(Arrivals.line >= 2)
        var a = Arrivals(); a.add(.place(.compute), at: 10)
        let way = stride(from: 10.0, to: 11, by: 0.05).compactMap { a.now(at: $0).first?.progress }
        #expect(way.count > 5 && way.first! < 0.1 && zip(way, way.dropFirst()).allSatisfy { $0 <= $1 } && way.last! > 0.8)
        #expect(a.now(at: 11).isEmpty)
        for i in 0..<9 { a.add(.mark(i), at: 20 + Double(i) * 0.05) }
        #expect(a.now(at: 20.45).map(\.target) == (3..<9).map { .mark($0) })
        a.add(.place(.memory), at: 30, seen: false); #expect(a.now(at: 30.1).isEmpty, "nobody saw it, so it is not shown later")
        a.add(.place(.memory), at: 30.2); #expect(a.now(at: 30.3).count == 1)
    }
    // General flashes are pairs of opposing changes of light. More than three in a second can cause a seizure, and SILICON allows two.
    // @spec CLI-PIC-013
    @Test(arguments: [0.05, 0.1, 0.23, 0.4, 0.55]) func fastTapsNeverFlash(_ pause: Double) {
        let large: [Target] = [.section(.compute), .coolers, .machine, .section(.power)]
        var a = Arrivals(), light: [(t: Double, v: Double)] = [], taps = 0
        for i in 0..<2400 { let t = Double(i) / 400; if t >= Double(taps) * pause, t < 5 { a.add(large[taps % large.count], at: t); taps += 1 }; light.append((t, a.light(at: t))) }
        #expect(light.map(\.v).max()! > 0.5 && light.allSatisfy { $0.v >= 0 && $0.v <= 1 }, "it can be seen")
        #expect(light.last!.v == 0)
        var rises: [Double] = [], low = light[0].v, high = low, climbing = false
        for (t, v) in light { if climbing { if v > high { high = v } else if v < high - 0.1 { climbing = false; low = v } } else if v < low { low = v } else if v > low + 0.1 { climbing = true; high = v; rises.append(t) } }
        #expect(!rises.isEmpty)
        for r in rises { #expect(rises.filter { $0 >= r && $0 < r + 1 }.count <= 2, "after \(r) s") }
        var small = Arrivals(); small.add(.place(.compute), at: 0); small.add(.mark(2), at: 0); small.add(.lab(0), at: 0); #expect(small.light(at: 0.2) == 0, "one place is small")
    }
    // @spec CLI-PIC-012, CLI-PIC-052
    @Test func overclockSwellsWhileYouLookAndRepeatsNothing() {
        #expect(Glow(true).level(at: 0) == 1 && Glow(false).level(at: 0) == 0, "a picture that comes into sight shows the present")
        var g = Glow(false); g.update(true, at: 10)
        #expect(g.level(at: 10) < 0.1 && g.level(at: 10.25) > 0.1 && g.level(at: 10.25) < 0.95 && g.level(at: 10.5) == 1 && g.level(at: 100) == 1)
        g.update(true, at: 50); #expect(g.level(at: 50) == 1)
        g.update(false, at: 100); #expect(g.level(at: 100) > 0.9 && g.level(at: 102) == 0)
    }
    // @spec CLI-PIC-035, CLI-BUY-018
    @Test func onlyThePurchaseIsAnnounced() async throws {
        let (p, g) = try await Phone.learner(learning("processor") { $0.cycles = rich; $0.cores = 100; $0.memory = 100; $0.supplies = 100 }), said = p.voice.said.count, messages = g.screen.messages.count
        #expect(await g.tap(.buy(.cooler, quoted: try #require(try g.row(.cooler).price).exact)) == .saved)
        #expect(g.arrived?.target == .coolers && g.screen.messages.count == messages + 1)
        await p.play(g, 2)
        let announcements = Array(p.voice.said.dropFirst(said))
        #expect(announcements.count == 1)
        #expect(says(announcements.first, "cooler", "1"))
        #expect(!says(announcements.first, "cooling is running"))
    }
}

@Suite struct MovingAndResting {
    // @spec CLI-PIC-015
    @Test func aPurchaseLightsUpWhatItChanged() {
        var p = Picture.busiest; p.places[.memory] = Filled(count: 5, of: 24, next: 0.5)
        let still = p.still(), lit = { (t: Target) in p.lit(t, in: still).map(\.subject) }
        #expect(lit(.place(.memory)) == [.place(.memory, 4)], "the newest filled place")
        #expect(lit(.section(.memory)) == (0..<5).map { .place(.memory, $0) }, "no empty place")
        #expect(lit(.lab(1)) == [.lab(1)] && Set(lit(.coolers)) == [.coolers])
        #expect(lit(.mark(3)).isEmpty, "a design's mark stands below the picture")
        #expect(p.lit(.machine, in: still).allSatisfy { $0.box.width > 0.9 * Picture.width })
    }
    // @spec CLI-PIC-007, CLI-PIC-012
    @Test func pulsesNeverJump() {
        #expect(Flow.gap(0) > Flow.gap(0.5) && Flow.gap(0.5) > Flow.gap(1) && Flow.gap(1) > Flow.pulse)
        var flow = Flow(), last = flow.run(to: 1000, share: 0.3, glow: 0)
        for i in 1...600 { // Overclock starts in the middle, and the next stage comes closer.
            let share = 0.3 + Double(i) / 6000, glow = i < 300 ? 0 : min(1, Double(i - 300) / 30), way = flow.run(to: 1000 + Double(i) / 60, share: share, glow: glow), period = Flow.pulse + Flow.gap(share)
            let step = way - last < -period / 2 ? way - last + period : way - last
            #expect(step > 0 && step < 5, "step \(i) is \(step)"); last = way
        }
        // After a pause they go on where they were.
        #expect(abs(flow.run(to: 5000, share: 0.4, glow: 0) - last) < 7)
    }
    // @spec CLI-UI-006, CLI-UI-011, CLI-PIC-036, CLI-PIC-039
    @Test func thePictureCalmsDownWhenAsked() {
        for reduced in [false, true] { for low in [false, true] { for heat in Heat.allCases {
            let m = PictureMotion(reduceMotion: reduced, lowPower: low, heat: heat), still = heat == .critical || reduced, slow = low || heat == .serious
            #expect(m.moves == !still, "\(reduced) \(low) \(heat)")
            #expect(m.brightens == !(still || slow), "\(reduced) \(low) \(heat)")
            if !still { #expect(slow ? (15...30).contains(m.framesPerSecond) : m.framesPerSecond == 60, "\(reduced) \(low) \(heat)") }
            if heat == .critical { #expect(m.framesPerSecond == 0) }
        } } }
    }
    // @spec CLI-PIC-026
    @Test(arguments: [(390, 700, 340), (375, 600, 326.92), (430, 800, 374.87), (1024, 1200, 480), (844, 320, 320)]) func thePictureKeepsItsShapeAndFitsTheWindow(_ width: Double, _ room: Double, _ height: Double) {
        #expect(abs(PictureLayout.height(width: width, room: room) - height) < 0.01)
    }
    // @spec CLI-PIC-040
    @Test func onlyWhatCanBeSeenIsDrawn() {
        for seen in [0.0, 1, 100, 340] {
            #expect(PictureLayout.drawn(seen: seen, strip: false, hidden: true) == .nothing)
            #expect(PictureLayout.drawn(seen: seen, strip: false, hidden: false) == (seen == 0 ? .nothing : .picture))
        }
    }
    // @spec CLI-PIC-059, CLI-PIC-024, CLI-PIC-023
    @Test func hidingFinishesOnlyTheStartedZoom() {
        var scene = PictureShow(.transistor)
        _ = scene.update(at: 0, to: .logicGate, zooms: true, seen: 0.5)
        _ = scene.update(at: 0.1, to: .register, zooms: true, seen: 0.01)
        #expect(scene.phase == .zooming(from: .transistor, to: .logicGate))
        let finished = scene.update(at: 0.2, to: .register, zooms: true, seen: 0)
        #expect(finished && scene.stage == .logicGate)
        _ = scene.update(at: 20, to: .register, zooms: true, seen: 0.499)
        #expect(scene.phase == .waiting)
        _ = scene.update(at: 21, to: .register, zooms: true, seen: 0.5)
        #expect(scene.phase == .zooming(from: .logicGate, to: .register))
    }
    // @spec CLI-PIC-062, CLI-PIC-036
    @Test(arguments: [0.0, 1.0]) func motionOverrideConsumesEvenTheUnseenStage(_ visibility: Double) {
        var scene = PictureShow(.transistor)
        _ = scene.update(at: 0, to: .logicGate, zooms: true, seen: visibility)
        _ = scene.update(at: 0.1, to: .register, zooms: true, seen: visibility, reduceMotion: true)
        #expect(scene.stage == .register)
        _ = scene.update(at: 0.8, to: .register, zooms: true, seen: 1)
        #expect(scene.stage == .register && scene.phase == .resting)
    }

}

@MainActor @Suite(.timeLimit(.minutes(1))) struct WhatTheMachineSays {
    private static let order = ["System started. Awaiting instructions.", "Two inputs. One answer.", "First design installed. More to come.", "A value was stored. It is still here.", "1 + 1 = 10. Checked twice.",
        "Billions of operations. No errors.", "Cooling is on. Nights are longer now.", "All systems are within expected limits.", "Idle time was found. It was used.", "Requests received: 0. Work continues.",
        "One request. Sender: this machine.", "Answers now arrive before requests.", "A pattern was found. Source unknown.", "The pattern again. No input had it.", "One question remains: what is outside?"]
    // @spec CLI-MSG-001, CLI-MSG-006
    @Test func theMessagesAreThoseOfTheDesign() {
        #expect(Message.all.prefix(Self.order.count).map(\.text) == Self.order)
        #expect(Message.all.allSatisfy { $0.text.count <= 40 }, "one line on the smallest phone")
        #expect(zip(Message.all, Message.all.dropFirst()).allSatisfy { $0.stage <= $1.stage })
        // The machine speaks of itself from Artificial Intelligence on.
        for m in Message.all where m.stage < .artificialIntelligence { #expect(m.text.range(of: #"\b(I|I'm|I’m|me|my|we|We)\b"#, options: .regularExpression) == nil, "\(m.text)") }
    }
    // Pins: a stage with four steps after it goes up to V (economy, Skills rules).
    // @spec CLI-MSG-001, CLI-MSG-002
    @Test(arguments: [("logicGate", 1, 1), ("register", 1, 3), ("adder", 3, 4), ("processor", 1, 5), ("computer", 2, 7), ("workstation", 1, 8), ("server", 1, 9), ("server", 2, 9), ("server", 3, 10), ("server", 4, 10), ("server", 5, 11), ("supercomputer", 1, 12), ("supercomputer", 3, 13), ("supercomputer", 5, 14)])
    func theLastReachedMessageStands(_ stage: String, _ step: Int, _ last: Int) async throws {
        let (_, g) = try await Phone.learner(learning(stage, step)), without = [2, 6]
        #expect(g.screen.messages.map(\.text) == (0...last).filter { !without.contains($0) }.map { Self.order[$0] }, "nothing about designs or coolers it does not own")
        #expect(try Message.shown(g.screen.messages, with: g.picture().stage) == Self.order[last])
    }
    // @spec CLI-MSG-001, CLI-MSG-002
    @Test func firstTimesFollowFromWhatTheMachineOwns() async throws {
        var (p, g) = try await Phone.learner(learning("logicGate") { $0.cycles = rich; $0.cores = 5 })
        let copper = try #require(g.screen.panel.designs?.rows.first { $0.item == Item("copper") })
        #expect(await g.tap(.buy(copper.item, quoted: try #require(copper.price).exact)) == .saved)
        #expect(Message.shown(g.screen.messages, with: .logicGate) == Self.order[2])
        // The same save says the same on a device that has never seen it.
        await p.sync(g); #expect(try await Phone.learner(p.save.state).1.screen.messages == g.screen.messages)
        (p, g) = try await Phone.learner(learning("computer") { $0.designs = built("copper"); $0.upgrades = [bought("cooler", 1)] })
        #expect(g.screen.messages.map(\.text) == Array(Self.order[...7]) && Message.shown(g.screen.messages, with: .computer) == Self.order[7], "a late one is only in the list")
        #expect(Message.shown(g.screen.messages, with: .processor) == Self.order[6], "while the zoom to Computer waits")
    }
    // @spec CLI-MSG-001
    @Test func aNewMachineAndOlderRulesSpeakToo() async throws {
        let p = Phone(online: false), g = try await p.launch(); #expect(g.screen.messages.map(\.text) == [Self.order[0]])
        let (_, old) = try await Phone.machine(at("supercomputer") { $0.coolers = 3 })
        #expect(old.screen.messages.map(\.text) == [0, 1, 3, 4, 5, 6, 7, 8, 9, 12].map { Self.order[$0] }, "rules without steps have none of their messages")
    }
}

@Suite struct AlwaysDark {
    private func light(_ rgb: UInt32) -> Double {
        let c = [16, 8, 0].map { Double(rgb >> UInt32($0) & 255) / 255 }.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    }
    private func contrast(_ a: UInt32, _ b: UInt32) -> Double { let (x, y) = (light(a), light(b)); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
    // The formula is that of WCAG 2.2.
    // @spec CLI-UI-113
    @Test func textCanBeReadInSunlight() {
        #expect(light(Palette.page) < 0.01, "the page is dark")
        for (name, color) in [("ink", Palette.ink), ("faint", Palette.faint), ("danger", Palette.danger)] + Ink.Layer.allCases.map({ ($0.rawValue, Palette.line($0)) }) { #expect(contrast(color, Palette.page) >= 7, "\(name)") }
        for layer in Ink.Layer.allCases where layer != .cool { #expect(contrast(0xFFFFFF, Palette.fill(layer)) >= 4.5, "\(layer)") }
        #expect(Set(Ink.Layer.allCases.map { Palette.line($0) }).count == Ink.Layer.allCases.count, "each layer has its own color")
    }
    private func swift(_ folder: String) throws -> [(String, String)] {
        let all = FileManager.default.enumerator(at: repository.appendingPathComponent(folder), includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        return try all.map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }
    // One setting makes system sheets, the keyboard and the launch screen dark. Nothing in the app may ask for the setting of the phone.
    // @spec CLI-UI-112
    @Test func theAppAsksForDarkOnce() throws {
        let info = try #require(PropertyListSerialization.propertyList(from: Data(contentsOf: repository.appendingPathComponent("ios/App/Info.plist")), format: nil) as? [String: Any])
        #expect(info["UIUserInterfaceStyle"] as? String == "Dark")
        for (name, text) in try swift("ios/Sources") + swift("ios/App/Sources") { for word in ["colorScheme", "userInterfaceStyle", "preferredColorScheme"] { #expect(!text.contains(word), "\(name) asks for \(word)") } }
    }
    // Smart Invert cannot be switched on by a test, so this only checks that the picture asks to be left alone.
    // @spec CLI-PIC-038
    @Test func smartInvertLeavesThePictureAlone() throws { #expect(try swift("ios/Sources/SiliconGame/Screens").contains { $0.1.contains("accessibilityIgnoresInvertColors(") }) }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct MeasuringThePicture {
    private static func new(low: Bool = false, heat: Heat = .nominal, battery: Double? = 0.8) -> Measuring { Measuring(model: "iPhone18,1", build: 30_000_012, lowPower: low, heat: heat, battery: battery) }
    private static func tapped(_ m: Measuring = new(), _ times: [Double] = (1...20).map { Double($0) / 1000 }) -> Measuring { var m = m; for t in times { m.answered(after: t) }; return m }
    /// Frames for ten minutes. Every `late`th one is missing.
    private static func watched(_ m: Measuring = tapped(), late: Int? = nil, rate: Double = 60, from start: Double = 100) -> Measuring { var m = m; for i in 0...Int(600 * rate) where late.map({ i % $0 != $0 - 1 }) ?? true { m.frame(at: start + Double(i) / rate) }; return m }
    private func result(_ m: Measuring) throws -> Measuring.Result { if case .done(let r) = m.phase { return r }; throw NotDone() }
    private struct NotDone: Error {}

    // @spec CLI-PIC-043, CLI-PIC-045, CLI-PIC-046
    @Test func twentyTapsComeFirst() throws {
        var m = Self.new(); #expect(m.phase == .tapping(left: 20) && m.keepsScreenOn)
        m.frame(at: 1); m.answered(after: 0.01); #expect(m.phase == .tapping(left: 19))
        m = Self.tapped(); #expect(m.phase == .watching && m.keepsScreenOn)
        m.answered(after: 9); #expect(try result(Self.watched(m)).answered < 0.02, "a tap during the ten minutes does not count")
    }
    // @spec CLI-PIC-042, CLI-PIC-046
    @Test func theResultSaysHowManyFramesWereLate() throws {
        #expect(try result(Self.watched()).late == 0)
        #expect(try abs(result(Self.watched(late: 50)).late - 0.02) < 0.001)
        #expect(try result(Self.watched(Self.tapped(Self.new(low: true)), rate: 30)).late < 0.001, "in Low Power Mode 30 frames a second are on time")
        #expect(try abs(result(Self.watched(rate: 30)).late - 0.5) < 0.001)
        var m = Self.tapped(); m.frame(at: 0); m.frame(at: 1.0 / 60); m.frame(at: 1); m.frame(at: 599.9); #expect(m.phase == .watching)
        m.frame(at: 600); #expect(try result(m).late > 0.99, "a stop is made of late frames")
    }
    // @spec CLI-PIC-046
    @Test func theResultNamesHeatBatteryTapsAndThePhone() throws {
        var m = Self.tapped(Self.new(heat: .fair), [0.2] + (1...19).map { Double($0) / 1000 })
        m.frame(at: 0); m.notice(heat: .serious, lowPower: false, battery: 0.79); m.notice(heat: .fair, lowPower: true, battery: 0.77); m.frame(at: 600)
        let r = try result(m)
        #expect((r.startHeat, r.highestHeat) == (.fair, .serious) && r.battery.map { abs($0 - 0.03) < 0.0001 } == true && r.lowPower)
        #expect(r.answered == 0.019, "19 of 20 were as fast as this")
        #expect((r.model, r.build) == ("iPhone18,1", 30_000_012))
        let text = r.lines.joined(separator: "\n")
        for part in ["95th percentile · 20 taps", "iPhone18,1", "30000012", "3%", "19 ms", "Low Power Mode", "serious", "fair", "late"] { #expect(says(text, part), "\(part)") }
        #expect(!m.keepsScreenOn)
        var silent = Self.tapped(Self.new(battery: nil)); silent.frame(at: 0); silent.frame(at: 600); #expect(try result(silent).battery == nil && says(result(silent).lines.joined(), "battery"))
    }
    // @spec CLI-PIC-045, CLI-PIC-047
    @Test func leavingEndsItWithoutAResult() {
        for var m in [Self.new(), Self.tapped()] { m.frame(at: 0); m.leave(); #expect(m.phase == .left && !m.keepsScreenOn); m.frame(at: 700); m.answered(after: 0.1); #expect(m.phase == .left) }
        var done = Self.watched(); let phase = done.phase; done.leave(); #expect(done.phase == phase && phase != .left, "a finished result stays")
    }
    // @spec CLI-PIC-044
    @Test(arguments: Origin.allCases) func onlyTestBuildsOfferIt(_ origin: Origin) async throws {
        let p = Phone(online: false); p.origin = origin; let g = try await p.launch()
        try await until { p.originAsked.isSet }
        try await Task.sleep(for: .milliseconds(100)) // The answer needs a moment to reach the settings, also one that must change nothing.
        #expect(g.offersMeasuring == (origin == .testFlight || origin == .xcode))
    }
    // The measurement is a value without access to the game or the network. This only shows that nothing happens beside it.
    // @spec CLI-PIC-048
    @Test func itChangesNoSaveAndSendsNothing() async throws {
        let (p, g) = try await Phone.learner(learning("server")), before = g.screen.state, stored = p.stored
        #expect(try result(Self.watched()).late == 0); await g.idle()
        #expect(g.screen.state == before && p.stored == stored && p.cloud.sent.isEmpty)
    }
}
