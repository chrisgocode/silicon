import Foundation
import Testing
@testable import SiliconGame

private typealias Row = (places: Int, first: Double, full: Double)
/// The tables of the design for the stages from Data Center on, in the order Compute, Memory, Power, Network.
private let table: [(stage: String, parts: [Row])] = [
    ("dataCenter", [(10, 9.1e18, 1.7e21), (20, 9.9e18, 1.1e21), (12, 9.9e18, 1.1e21), (8, 1e19, 1.1e21)]),
    ("edgeNetwork", [(13, 1.7e21, 1.6e23), (16, 1.1e21, 3e23), (12, 1.1e21, 1.4e23), (12, 1.1e21, 1.4e23)]),
    ("computeGrid", [(12, 1.6e23, 1.2e26), (32, 3e23, 1.3e26), (12, 1.4e23, 1.3e26), (17, 1.4e23, 1.3e26)]),
    ("quantumComputer", [(17, 1.2e26, 4.9e29), (16, 1.3e26, 3.8e29), (9, 1.3e26, 3.7e29), (24, 1.3e26, 6.3e29)]),
    ("neuralNetwork", [(17, 4.9e29, 3.4e34), (14, 3.8e29, 3.8e34), (14, 3.7e29, 3.7e34), (20, 6.3e29, 4.1e34)]),
    ("artificialIntelligence", [(17, 7e34, 1.7e39), (16, 9.2e34, 1.1e39), (12, 7.3e34, 1.1e39), (12, 1.3e35, 1.1e39)]),
    ("generalIntelligence", [(13, 1.7e39, 4.3e42), (18, 1.1e39, 6.6e42), (12, 1.1e39, 4.2e42), (18, 1.1e39, 4.3e42)]),
    ("superintelligence", [(16, 4.3e42, 5e44), (16, 6.6e42, 6.8e44), (12, 4.2e42, 6.4e44), (14, 4.3e42, 5.5e44)]),
    ("autonomousFactory", [(11, 5e44, 3.5e48), (20, 6.8e44, 3.8e48), (12, 6.4e44, 4.2e48), (12, 5.5e44, 3.8e48)]),
    ("planetaryNetwork", [(15, 3.5e48, 3.7e51), (16, 3.8e48, 4.1e51), (12, 4.2e48, 4.4e51), (21, 3.8e48, 6.3e51)]),
    ("planetaryComputer", [(17, 3.7e51, 2.5e55), (24, 4.1e51, 2.8e55), (16, 4.4e51, 2.8e55), (16, 6.3e51, 3.2e55)]),
    ("orbitalComputer", [(13, 2.5e55, 3e60), (12, 2.8e55, 3.4e60), (12, 2.8e55, 5.2e60), (12, 5.2e55, 3.4e60)]),
    ("lunarGrid", [(11, 3e60, 2e65), (18, 3.4e60, 3.5e65), (12, 5.2e60, 2.2e65), (12, 3.4e60, 2.3e65)]),
    ("dysonSwarm", [(15, 2e65, 5.1e69), (14, 3.5e65, 5.6e69), (14, 2.2e65, 6.4e69), (14, 2.3e65, 5.6e69)]),
    ("matrioshkaBrain", [(17, 5.1e69, 3.2e75), (20, 5.6e69, 3.5e75), (12, 6.4e69, 3.5e75), (16, 5.6e69, 5.3e75)]),
    ("interstellarNetwork", [(17, 3.2e75, 3.3e82), (12, 3.5e75, 3.6e82), (12, 3.5e75, 3.6e82), (12, 5.3e75, 6e82)]),
    ("galacticIntelligence", [(15, 6.4e82, 1.3e90), (20, 7e82, 1.4e90), (12, 7e82, 1.5e90), (16, 1e83, 1.4e90)]),
    ("blackHoleComputer", [(17, 1.3e90, 3.4e95), (12, 1.4e90, 3.8e95), (12, 1.5e90, 3.7e95), (16, 1.4e90, 3.7e95)]),
    ("realitySimulator", [(15, 3.4e95, 6.3e99), (14, 3.8e95, 1.4e100), (12, 3.7e95, 7e99), (16, 3.7e95, 7e99)]),
    ("universeEngine", [(13, 6.3e99, 2.2e108), (18, 1.4e100, 4.5e108), (12, 7e99, 2.5e108), (12, 7e99, 2.5e108)]),
    ("digitalSingularity", [(13, 2.2e108, 1.1e115), (12, 4.5e108, 1.2e115), (12, 2.5e108, 1.2e115), (12, 2.5e108, 1.2e115)])
]
private let names = table.map(\.stage)
/// How many places of Compute are earlier machines.
private let machinesInside = ["dataCenter": 10, "edgeNetwork": 13, "computeGrid": 12, "quantumComputer": 1, "neuralNetwork": 1, "artificialIntelligence": 1, "generalIntelligence": 1, "superintelligence": 1, "autonomousFactory": 1, "planetaryNetwork": 1, "planetaryComputer": 1, "orbitalComputer": 1, "lunarGrid": 1, "dysonSwarm": 1, "matrioshkaBrain": 1, "interstellarNetwork": 1, "galacticIntelligence": 1, "blackHoleComputer": 1, "realitySimulator": 1, "universeEngine": 1, "digitalSingularity": 1]
/// The rules that a stage belongs to.
private func book(_ name: String) -> NetworksCatalog { networks.stages.contains { $0.feature == name } ? networks : awake.stages.contains { $0.feature == name } ? awake : wide.stages.contains { $0.feature == name } ? wide : endless }
private func stage(_ name: String) throws -> MachineStage { try #require(MachineStage(rawValue: name), "the app has a picture of \(name)") }
private func groups() throws -> [PartGroup] { [.compute, .memory, .power, try #require(PartGroup(rawValue: "network"), "Network is a section")] }
/// A count as the save holds it.
private func text(_ x: Double) -> String { x < 9e15 ? String(Int(x.rounded())) : { let zeros = Int(log10(x)) - 14; return String(Int((x / pow(10, Double(zeros))).rounded())) + String(repeating: "0", count: zeros) }() }
private func filled(_ s: MachineStage, _ g: PartGroup, _ owned: Double) throws -> Filled { try #require(Filled(s, g, owned: text(owned)), "\(g) has places in \(s)") }
private func drawing(_ name: String, share: Double = 1, _ change: (inout Picture) -> Void = { _ in }) throws -> Picture {
    let parts = try #require(table.first { $0.stage == name }).parts, places = Dictionary(uniqueKeysWithValues: zip(try groups(), parts).map { g, p in (g, Filled(count: max(1, Int((Double(p.places) * share).rounded())), of: p.places, next: share < 1 ? 0.4 : 0)) })
    var p = Picture(stage: try stage(name), places: places, lines: [Item.core, .memory, .supply, .link].map { PictureLine(item: $0, width: 6, used: 6) }, output: 24, pulses: 0, coolers: 0.5, labs: [false], marks: [], overclock: false)
    change(&p); return p
}
private func group(_ i: Ink) -> (PartGroup, Int)? { if case .place(let g, let n) = i.subject { (g, n) } else { nil } }
private func area(_ b: Box) -> Double { b.width * b.height }

@Suite struct PicturesOfNetworks {
    // @spec CLI-PIC-063, CLI-PIC-003
    @Test(arguments: table.indices) func placesFillAsTheTableOfTheDesignSays(_ row: Int) throws {
        let s = try stage(table[row].stage)
        for (g, p) in zip(try groups(), table[row].parts) {
            #expect(try filled(s, g, 0).count == 0 && filled(s, g, 0).of == p.places)
            #expect(try filled(s, g, 1).count == 1 && filled(s, g, p.first).count == 1 && filled(s, g, p.full).count == p.places && filled(s, g, p.full * 1e6).count == p.places)
            for i in 1..<40 {
                let owned = p.first * pow(p.full / p.first, Double(i) / 40), way = Double(p.places - 1) * log(owned / p.first) / log(p.full / p.first)
                guard abs(way - way.rounded()) > 1e-6 else { continue }
                #expect(try filled(s, g, owned).count == 1 + Int(way), "\(s) \(g) \(owned)")
            }
        }
    }
    // Pins: every stage of infinite.1 (economy, Stages).
    // @spec CLI-PIC-063
    @Test func everyStageHasAPictureAndAMessage() throws {
        for s in endless.stages {
            let known = try stage(s.feature)
            #expect(Message.all.contains { $0.stage == known }, "\(s.feature)")
        }
        #expect(Set(MachineStage.allCases.map(\.rawValue)).subtracting(endless.stages.map(\.feature)) == ["transistor"])
        #expect(MachineStage.allCases.suffix(names.count).map(\.rawValue) == names)
    }
    // @spec CLI-PIC-063, CLI-PIC-001, CLI-PIC-004
    @Test(arguments: names, [0.0, 0.5, 1]) func everyPlaceIsDrawnInsideThePicture(_ name: String, _ share: Double) throws {
        let picture = try drawing(name, share: share), ink = picture.still(); var seen: [Box] = [], inside = 0
        for (g, f) in picture.places { for i in 0..<f.of {
            let steps = ink.filter { group($0).map { $0 == (g, i) } == true }, box = try #require(steps.first, "\(name) \(g) \(i)").box
            let dashes = steps.compactMap { if case .dashed(let closed) = $0.style { closed } else { nil } }
            #expect(i < f.count ? dashes.isEmpty : dashes == [i == f.count ? f.next : 0], "\(name) \(g) \(i)")
            #expect(!seen.contains(box)); seen.append(box)
            #expect(box.x >= 0 && box.y >= 0 && box.x + box.width <= Picture.width && box.y + box.height <= Picture.height && box.width > 0 && box.height > 0, "\(name) \(g) \(i) \(box)")
            for step in steps { if case .machine(let what) = step.style { inside += 1; #expect(g == .compute && what == MachineStage.allCases.last { $0 < picture.stage }) } }
        } }
        if share == 1 { #expect(inside == machinesInside[name]) }
        #expect(ink.contains { if case .machine = $0.style, let (g, i) = group($0) { g == .compute && i == 0 } else { false } }, "the earlier machine is always there")
    }
    // @spec CLI-PIC-063, CLI-PIC-001
    @Test(arguments: names) func placesDoNotCoverEachOther(_ name: String) throws {
        let all = Dictionary(grouping: try drawing(name).still().filter { group($0) != nil }, by: \.subject).values.compactMap(\.first).filter { $0.turn == 0 }.map(\.box)
        #expect(!all.isEmpty)
        for (i, a) in all.enumerated() { for b in all.dropFirst(i + 1) {
            let over = min(a.x + a.width, b.x + b.width) - max(a.x, b.x), down = min(a.y + a.height, b.y + b.height) - max(a.y, b.y)
            #expect(over <= 0.5 || down <= 0.5, "\(name): \(a) and \(b)")
        } }
    }
    // @spec CLI-PIC-064, CLI-PIC-072
    @Test(arguments: ["logicGate", "register", "adder", "processor", "computer", "workstation", "server", "supercomputer"] + names) func everyMainLineIsLongEnough(_ name: String) throws {
        let s = try stage(name), late = names.contains(name), p = late ? try drawing(name) : Picture.full(s), ink = p.still()
        #expect(p.lines.count == (late ? 4 : p.places.count))
        for l in p.lines {
            let paths = ink.filter { $0.subject == .line(l.item) && $0.points.count > 1 }.map(\.points); #expect(paths.count == 1, "\(name) \(l.item)")
            let long = paths.first.map { zip($0, $0.dropFirst()).reduce(0) { $0 + hypot($1.0.x - $1.1.x, $1.0.y - $1.1.y) } } ?? 0
            #expect(long >= 60, "\(name) \(l.item) has \(long)")
        }
    }
    // Pins: the colors that Build gives its sections (client, The living machine).
    // @spec CLI-PIC-069, CLI-PIC-073
    @Test(arguments: ["transistor", "logicGate", "register", "adder", "processor", "computer", "workstation", "server", "supercomputer"] + names) func everySectionHasItsColorAndShape(_ name: String) throws {
        let sections = try groups(), colors = sections.map(Palette.section), shapes: [Ink.Shape] = [.box, .cell, .bars, .ring]
        #expect(Set(colors + [Palette.line(.output), Palette.ink]).count == 6 && !colors.contains(0), "no color stands for two things")
        let s = try stage(name), late = names.contains(name), full = late ? try drawing(name) { $0.labs = [true, false] } : { var p = Picture.full(s); if s > .transistor { p.labs = [true, false] }; return p }()
        for i in full.still() {
            if let (g, _) = group(i) {
                let at = try #require(sections.firstIndex(of: g))
                if case .machine = i.style { continue }
                #expect(Palette.line(i.layer) == colors[at] && i.shape == shapes[at], "\(name) \(g)")
            }
            if case .line(let item) = i.subject, let at = [Item.core, .memory, .supply, .link].firstIndex(of: item) { #expect(Palette.line(i.layer) == colors[at], "\(name) \(item)") }
            if case .lab = i.subject { #expect(Palette.line(i.layer) == Palette.ink, "research has the color of text") }
        }
    }
    /// Hue in degrees.
    private func hue(_ rgb: UInt32) -> Double {
        let c = [16, 8, 0].map { Double(rgb >> $0 & 255) / 255 }, top = c.max()!, d = top - c.min()!; guard d > 0 else { return -1 }
        let h = top == c[0] ? (c[1] - c[2]) / d : top == c[1] ? 2 + (c[2] - c[0]) / d : 4 + (c[0] - c[1]) / d; return (h * 60 + 360).truncatingRemainder(dividingBy: 360)
    }
    // Pins: light blue, violet, gold, orange and green (client, The living machine).
    // @spec CLI-PIC-069
    @Test func theColorsAreThoseOfTheDesign() throws {
        let hues = try groups().map { hue(Palette.section($0)) } + [hue(Palette.line(.output))], wanted = [190.0...230, 240...290, 40...56, 14...34, 90...165]
        for (h, range) in zip(hues, wanted) { #expect(range.contains(h), "\(hues)") }
    }
    // Pins: the list of the design and the conditions beside it (client, Messages).
    // @spec CLI-PIC-063, CLI-MSG-001, CLI-MSG-002, CLI-MSG-006
    @Test(arguments: [("dataCenter", 1, 0), ("dataCenter", 5, 1), ("edgeNetwork", 1, 2), ("computeGrid", 1, 4), ("computeGrid", 5, 5), ("quantumComputer", 1, 6), ("neuralNetwork", 1, 8), ("neuralNetwork", 3, 9), ("neuralNetwork", 5, 10)])
    @MainActor func theLastReachedMessageStands(_ name: String, _ step: Int, _ last: Int) async throws {
        let order = ["Outside found: more machines.", "The strangers answer as one.", "Listening from everywhere at once.", "Someone asked for help. It was given.", "Distance is no longer measured.", "Idle machines asked to join.",
            "The answer was yes and no.", "A thought finished. Nobody asked.", "It was not programmed. It learned.", "It knows you by your taps.", "It has a question of its own."]
        let from = Message.all.firstIndex { $0.stage == .dataCenter }!
        #expect(Message.all[from..<min(from + order.count, Message.all.count)].map(\.text) == order && order.allSatisfy { $0.count <= 40 })
        let (p, g) = try await Phone.networker(networked(name, step)), firsts = [3, 7] // The first job and the first Challenge are not done.
        #expect(g.screen.messages.map(\.text).filter(order.contains) == (0...last).filter { !firsts.contains($0) }.map { order[$0] })
        await p.show(networked(name, step) { $0.networks!.tasks.finished = [.init(item: "weather", count: 1)]; $0.networks!.challengesDone = ["firstThought"]; $0.networks!.challenge = nil }, g)
        for (i, from) in [(3, "edgeNetwork"), (7, "quantumComputer")] { #expect(g.screen.messages.map(\.text).contains(order[i]) == (names.firstIndex(of: name)! >= names.firstIndex(of: from)!), "\(order[i])") }
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ThePictureOfALinkedMachine {
    private func picture(_ g: Game) throws -> Picture { try #require(g.screen.panel.picture) }
    // @spec CLI-PIC-063, CLI-PIC-064
    @Test(arguments: names) func itShowsTheStageThePartsAndFourLines(_ name: String) async throws {
        let (_, g) = try await Phone.networker(networked(name, 1, book(name)), book(name)), p = try picture(g), s = try stage(name), n = try #require(g.screen.state.networks)
        #expect(p.stage == s && p.lines.map(\.item) == [.core, .memory, .supply, .link] && abs(p.output - p.lines.reduce(0) { $0 + $1.width }) < 0.01)
        for (g, owned) in zip(try groups(), [n.cores, n.memory, n.supplies, n.links]) { #expect(try p.places[g] == #require(Filled(s, g, owned: owned)), "\(g)") }
    }
    // @spec CLI-PIC-064
    @Test func voiceOverHearsTheLinks() async throws {
        let (p, g) = try await Phone.networker(networked("dataCenter")), spoken = try #require(g.screen.panel.spoken["picture"]), share = try #require(g.screen.panel.sections.first { $0.section == .network }).share
        #expect(says(spoken, "Data Center", "links, \(share)%") || says(spoken, "links", "\(share)%", Amount("2000000000000").spoken), "\(spoken)")
        await p.show(networked("supercomputer"), g)
        #expect(!says(g.screen.panel.spoken["picture"], "link")); #expect(try picture(g).lines.count == 3)
    }
    // Pins: Backbone raises links, Leasing prices and Cloud region production (economy, Designs).
    // @spec CLI-PIC-011
    @Test func theLastSixDesignsHaveALamp() async throws {
        let own = { (items: [String]) in networks.designs.filter { items.contains($0.item) }.map { d in MachineState.Networks.Given(item: d.item, bonuses: d.effects.map(\.bonus)) } }
        let group: (String) throws -> UInt32 = { raises in
            let g = try groups()
            return switch raises { case "core", "operations": Palette.section(g[0]); case "memory", "cycles": Palette.section(g[1]); case "supply", "away", "overclock", "overclockLength": Palette.section(g[2]); case "link": Palette.section(g[3]); default: Palette.line(.output) }
        }
        let all = networks.designs.filter { d in d.from.map { f in networks.stages.firstIndex { $0.feature == f }! <= networks.stages.firstIndex { $0.feature == "edgeNetwork" }! } ?? true }
        let (p, g) = try await Phone.networker(networked("edgeNetwork") { $0.networks!.designs = own(all.map(\.item)) })
        #expect(try picture(g).marks.map(Palette.line) == all.suffix(6).map { try group($0.effects[0].raises) })
        await p.show(networked("edgeNetwork") { $0.networks!.designs = own(["copper", "backbone"]) }, g)
        #expect(try picture(g).marks.map(Palette.line) == [group("core"), group("link")])
        await p.show(networked("supercomputer") { $0.networks!.designs = own(networks.designs.prefix(20).map(\.item)) }, g)
        #expect(try picture(g).marks.count == 20, "before Data Center every design has its mark")
    }
}

/// Numbers from the drawings of the design: where the screen with the picture hangs in each scene. Its height follows from the shape of the picture.
private let screens: [(Surroundings, x: Double, y: Double, width: Double)] = [(.hall, 69, 27, 54), (.road, 69, 30, 54), (.orbit, 69, 28, 54), (.cold, 46, 22, 54), (.mind, 69, 29, 54),
    (.books, 69, 30, 54), (.garden, 69, 30, 54), (.tower, 69, 29, 54), (.works, 69, 30, 54), (.sea, 69, 30, 54), (.globe, 69, 30, 54),
    (.dock, 69, 30, 54), (.crater, 69, 30, 54), (.star, 69, 30, 54), (.shells, 69, 30, 54), (.gulf, 69, 30, 54),
    (.arms, 69, 30, 54), (.hole, 69, 30, 54), (.bench, 69, 30, 54), (.worlds, 69, 30, 54), (.edge, 69, 30, 54)]

@Suite struct ScenesAroundTheMachine {
    // Pins: one scene for each stage from Data Center on (client, Scenes).
    // @spec CLI-PIC-065
    @Test func everyStageHasItsScene() {
        for s in endless.stages { let i = names.firstIndex(of: s.feature); #expect(Surroundings(of: networked(s.feature, 1, endless)) == (i.map { screens[$0].0 } ?? .room), "\(s.feature)") }
        #expect(Surroundings(of: MachineState()) == .room)
        #expect(Surroundings(of: networked("neuralNetwork") { $0.unlocks.append(.init(feature: "dream", source: "dream", catalogId: "later", tick: 0)) }) == .mind, "a stage this app does not know keeps the last scene")
    }
    // Pins: Machine and Build show the middle 145 pixels, and the screen hangs in the upper half (client, Scenes).
    // @spec CLI-PIC-065, CLI-PIC-067
    @Test func theScreenHangsWhereEveryViewShowsIt() {
        for (scene, x, y, width) in screens {
            let b = scene.screen
            #expect(b.x == x && b.y == y && b.width == width && abs(b.height - (width * Picture.height / Picture.width).rounded()) <= 1, "\(scene) \(b)")
        }
        for scene in Surroundings.allCases {
            let b = scene.screen, edge = Double(Surroundings.width - 145) / 2
            #expect(b.width >= 40 && b.height > 30 && b.x >= edge && b.x + b.width <= Double(Surroundings.width) - edge && b.y >= 0 && b.y + b.height <= Double(Surroundings.height) / 2, "\(scene) \(b)")
        }
    }
    // @spec CLI-PIC-068, CLI-PIC-070
    @Test func everySceneHasItsFrames() throws {
        let folder = repository.appendingPathComponent("ios/Sources/SiliconGame/Resources/Arcade"); var added = 0, all: Set<String> = []
        for scene in Surroundings.allCases { for over in [false, true] {
            let frames = scene.frames(overclock: over); let name = scene == .room ? (over ? "hot" : "room") : scene.rawValue + (over ? "Hot" : "")
            #expect(frames == (0..<8).map { "\(name)\($0)" }, "\(scene)"); all.formUnion(frames)
            for f in frames {
                let file = folder.appendingPathComponent("\(f).png"), data = try? Data(contentsOf: file); #expect(data != nil, "\(f).png")
                if let data, data.count > 24 {
                    #expect(data[16..<24].map { Int($0) } == [0, 0, 0, Surroundings.width, 0, 0, 0, Surroundings.height], "\(f) has whole pixels")
                    if scene != .room { added += data.count }
                }
            }
        } }
        #expect(all.count == Surroundings.allCases.count * 16, "no frame serves twice"); #expect(added > 0 && added <= 1_000_000)
    }
    // Pins: the change takes as long as the zoom and jumps at half of it (client, Scenes).
    // @spec CLI-PIC-066
    @Test func blocksCoverTheSceneWhileItChanges() {
        let change = SceneChange(from: .room, to: .hall), all = Set(0..<SceneChange.columns * SceneChange.rows); #expect(change.seconds == 2)
        #expect(change.at(0) == .init(covered: [], shown: .room, opacity: 0) && change.at(1) == .init(covered: [], shown: .hall, opacity: 0))
        #expect(change.at(0.5).covered == all, "the screen jumps while nothing of the scene is seen")
        var jumps = 0, before = change.at(0)
        for i in 1...240 {
            let now = change.at(Double(i) / 240); #expect(now.covered.isSubset(of: all) && now.opacity == 0)
            #expect(now.shown == (Double(i) / 240 < 0.5 ? .room : .hall))
            if now.shown != before.shown { jumps += 1; #expect(now.covered == all) }
            #expect(i <= 120 ? now.covered.isSuperset(of: before.covered) : now.covered.isSubset(of: before.covered), "blocks close and then open")
            #expect(now.covered.symmetricDifference(before.covered).count < all.count / 4, "it is no flash"); before = now
        }
        #expect(jumps == 1)
    }
    // @spec CLI-PIC-066
    @Test func withReduceMotionTheSceneFadesOnce() {
        let fade = SceneChange(from: .hall, to: .road, fades: true); #expect(fade.seconds > 0 && fade.seconds <= 0.5)
        var last = -1.0; for i in 0...30 { let now = fade.at(Double(i) / 30); #expect(now.covered.isEmpty && now.opacity >= last); last = now.opacity }
        #expect(fade.at(0).opacity == 0 && fade.at(0).shown == .hall && (last == 1 || fade.at(1).shown == .road))
    }
    // @spec CLI-PIC-071
    @Test @MainActor func aSaveFromElsewhereShowsItsSceneAtOnce() async throws {
        let (p, g) = try await Phone.networker(networked("dataCenter")); #expect(Surroundings(of: g.screen.state) == .hall)
        if let s = MachineStage(rawValue: "dataCenter") { await g.pictured(s) }
        await p.show(networked("quantumComputer"), g)
        #expect(Surroundings(of: g.screen.state) == .cold && g.screen.zoomFrom == nil, "nothing passes through the scenes between")
    }
}
