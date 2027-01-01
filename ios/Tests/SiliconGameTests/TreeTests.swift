import Foundation
import Testing
@testable import SiliconGame

/// The newest list with the big tree, tree.2, as the app ships it.
private let big: NetworksCatalog = { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().last!); c.minimumBuild = rising.minimumBuild; return c }()
private let engineRules = try! Rules(engine: shippedEngine(), catalog: canonical(big))
private func tree(_ s: MachineState) throws -> SkillTree { try Skills(s: s, c: #require(engineRules.catalog.growth), rules: engineRules).tree(TreeView()) }
private let every = big.tree.flatMap { b in b.places.enumerated().flatMap { i, place in place.map { (branch: b, place: i, skill: $0) } } }
private func known(_ items: [String], _ level: Int? = nil) -> [MachineState.Learned] {
    every.map(\.skill).filter { items.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus), level: $0.levelBps == nil ? nil : level ?? 1) }
}
/// Every skill but the crowns, with the first side of each choice.
private let allPlain = big.tree.flatMap { $0.places.filter { $0[0].levelBps == nil }.map { $0[0].item } }
/// The first five branches as they were before.
private let plainOfToday = big.tree.prefix(5).flatMap { $0.places.prefix(5).map { $0[0].item } }
/// With so many Insights to spend, or more if its skills cost less than its steps have paid.
private func machine(_ stage: String = "neuralNetwork", _ step: Int = 1, _ insights: Int = 0, _ items: [String] = ["dense"]) -> MachineState {
    networked(stage, step, big) {
        $0.skills = known(items); $0.insights = max($0.insights, $0.skills.reduce(0) { $0 + $1.cost } + insights)
    }
}
private func row(_ t: SkillTree, _ item: String) throws -> SkillRow { try #require(t.branches.flatMap(\.places).flatMap(\.skills).first { $0.item.rawValue == item }) }
private func apart(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }
private func along(_ a: Point, _ b: Point) -> [Point] { let n = max(1, Int(apart(a, b))); return (0...n).map { Point(x: a.x + (b.x - a.x) * Double($0) / Double(n), y: a.y + (b.y - a.y) * Double($0) / Double(n)) } }
private func cross(_ a: SkillMap.Line, _ b: SkillMap.Line) -> Bool {
    func side(_ p: Point, _ q: Point, _ r: Point) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
    return side(a.a, a.b, b.a) * side(a.a, a.b, b.b) < -1e-9 && side(b.a, b.b, a.a) * side(b.a, b.b, a.b) < -1e-9
}

@Suite(.timeLimit(.minutes(1))) struct TheBigTree {
    // Pins: 90 skills, 377 by 497 points, 37 points between two middles (client, The big tree).
    // @spec CLI-TREE-033
    @Test func everySkillHasItsOwnPoint() throws {
        let map = try #require(SkillMap(tree(machine())))
        #expect(map.spots.count == 90 && Set(map.spots.map(\.item)).count == 90)
        for (i, a) in map.spots.enumerated() {
            #expect(abs(a.at.x) + 15 <= SkillMap.width / 2 && abs(a.at.y) + 15 <= SkillMap.height / 2, "\(a.name)")
            #expect(apart(a.at, Point(x: 0, y: 0)) >= 37)
            for b in map.spots.dropFirst(i + 1) { #expect(apart(a.at, b.at) >= 37, "\(a.name) and \(b.name)") }
        }
        let later = try #require(SkillMap(tree(machine("digitalSingularity", 5, 5000, allPlain))))
        #expect(later.spots.map(\.at) == map.spots.map(\.at) && later.names == map.names, "nothing on the board ever moves")
    }
    // @spec CLI-TREE-034
    @Test func aPlaceWithoutAPointLeavesTheList() throws {
        var t = try tree(machine())
        #expect(SkillMap(t) != nil)
        t.branches[2].places.append(t.branches[2].places[0]); #expect(SkillMap(t) == nil)
        t = try tree(machine()); t.branches[0].id = "orbit"; #expect(SkillMap(t) == nil)
        t = try tree(machine()); t.whole = false; #expect(SkillMap(t) == nil)
    }
    // Pins: 8 crowns, 6 choices, a picture of its own for each (client, The big tree).
    // @spec CLI-TREE-035
    @Test func fourKindsHaveFourShapesAndEveryPictureIsItsOwn() throws {
        let map = try #require(SkillMap(tree(machine())))
        #expect(map.spots.filter { $0.shape == .crown }.count == 8 && map.spots.filter { $0.shape == .choice }.count == 12 && map.plates.count == 6)
        #expect(map.spots.contains { $0.shape == .big } && map.spots.contains { $0.shape == .ordinary })
        #expect(Set(map.spots.map(\.icon)).count == 90)
    }
    // @spec CLI-TREE-037
    @Test func linesAreStraightAndCrossNothing() throws {
        let map = try #require(SkillMap(tree(machine()))), needs = big.tree.flatMap { $0.needs! }.reduce(0) { $0 + max(1, $1.count) }
        #expect(map.lines.count == needs)
        for (i, l) in map.lines.enumerated() {
            let dx = abs(l.a.x - l.b.x), dy = abs(l.a.y - l.b.y)
            #expect(dx == 0 || dy == 0 || dx == dy, "\(l.to)")
            for other in map.lines.dropFirst(i + 1) { #expect(!cross(l, other), "\(l.to) crosses \(other.to)") }
            let ends = [l.from, l.to], rivals = ends.compactMap { $0.flatMap { map[$0]?.rival } }
            for s in map.spots where !ends.contains(s.item) && !rivals.contains(s.item) { #expect(along(l.a, l.b).allSatisfy { apart($0, s.at) > 12 }, "\(l.to) passes \(s.name)") }
        }
    }
    // @spec CLI-TREE-036
    @Test func everyStateHasALook() throws {
        let t = try tree(machine("neuralNetwork", 1, 60, ["dense", "longBurst", "labs", "orders"])), map = try #require(SkillMap(t))
        var seen: [SkillMap.Look: Int] = [:]; for s in map.spots { seen[s.look, default: 0] += 1 }
        #expect(seen[.learned, default: 0] > 0 && seen[.ready, default: 0] > 0 && seen[.later, default: 0] > 0 && seen[.locked, default: 0] > 0)
        for s in map.spots { let r = try row(t, s.item.rawValue); #expect((s.look == .ready) == (r.standing == .available), "\(s.name)"); #expect((s.look == .locked) == r.gated, "\(s.name)") }
        let shut = try #require(SkillMap(tree(machine("digitalSingularity", 5, 5, allPlain))))
        #expect(shut.spots.filter { $0.look == .shut }.count == 6 && shut.spots.filter { $0.look == .open }.count == 8)
    }
    // Pins: the whole tree, 1.6 and 2.2 times it, 24 points, 8 points (client, Moving).
    // @spec CLI-TREE-038, CLI-TREE-039, CLI-TREE-040, CLI-TREE-041
    @Test func twoFingersKeepThePointBetweenThem() throws {
        let map = try #require(SkillMap(tree(machine()))), v = MapView(width: 359, height: 351)
        #expect(v.isWhole && v.zoom < 1 && v.moved(by: 300, 300) == v, "the whole tree cannot be moved away")
        let finger = Point(x: 200, y: 180), wide = v.zoomed(to: 1.6, around: finger)
        #expect(abs(v.tree(finger).x - wide.tree(finger).x) < 0.01 && abs(v.tree(finger).y - wide.tree(finger).y) < 0.01)
        #expect(v.zoomed(to: 9, around: finger).zoom == SkillMap.most && wide.zoomed(to: 0, around: finger).zoom == v.whole)
        let far = wide.moved(by: 9999, 9999), edge = far.place(Point(x: -205, y: -256))
        #expect(abs(edge.x) < 0.01 && abs(edge.y) < 0.01, "a finger stops at the edge of the tree")
        for s in map.spots {
            let near = v.near(s.at), p = near.place(s.at)
            #expect(near.zoom == SkillMap.close && p.x >= 0 && p.x <= 359 && p.y >= 0 && p.y <= 351, "\(s.name) is in sight")
            for view in [v, near] { let q = view.place(s.at); #expect(map.nearest(to: view.tree(Point(x: q.x + 5, y: q.y - 5)), within: 24 / view.zoom) == s.item, "\(s.name)") }
        }
        #expect(map.nearest(to: Point(x: 0, y: 0), within: 24) == nil, "the processor is no skill")
    }
    // @spec CLI-TREE-048, CLI-TREE-046
    @Test func theNearestSkillThatCanBePaidComesNext() throws {
        let t = try tree(machine("neuralNetwork", 1, 60)), map = try #require(SkillMap(t)), rows = t.branches.flatMap(\.places).flatMap(\.skills), first = try #require(map.first(rows))
        #expect(try row(t, first.rawValue).standing == .available)
        let next = try #require(map.next(from: first))
        #expect(next != first && map[next]!.look == .ready)
        let poor = try tree(machine("neuralNetwork", 1, 0, plainOfToday + ["fullCrates", "slowBurn"])), none = try #require(SkillMap(poor)), cheapest = try #require(none.first(poor.branches.flatMap(\.places).flatMap(\.skills)))
        #expect(none.next(from: nil) == nil); if case .missing = try row(poor, cheapest.rawValue).standing {} else { Issue.record("\(cheapest)") }
    }
}

@Suite(.timeLimit(.minutes(1))) struct TheCardOfTheBigTree {
    // @spec CLI-TREE-043, CLI-TREE-044
    @Test func oneLineSaysWhereASkillStands() throws {
        let t = try tree(machine("neuralNetwork", 1, 60))
        for (_, _, skill) in every {
            let r = try row(t, skill.item)
            #expect(!r.line.isEmpty && !r.brief.isEmpty || r.standing == .available, "\(skill.item)")
            switch r.standing {
            case .available: #expect(r.line.hasPrefix("Leads to") || r.line.hasPrefix("Instead of") || r.line == "End of this path", "\(r.line)")
            case .missing(let n): #expect(r.line == "\(Words.insights(n)) to go")
            case .needsAbove: #expect(r.line == "\(r.way.count) skills, \(Words.insights(r.wayCost))" && r.toward == "Show way")
            case .needsFirst: if r.gated { #expect(r.line.hasPrefix("Opens with ")) }
            default: break
            }
        }
        #expect(try row(t, "fullCrates").line != "" && row(t, "headStart").line == "Opens with Orbital Computer I")
        #expect(try row(t, "perfectChip").line == "Opens with Digital Singularity V")
    }
    // Pins: a crown needs the ends of two ways (economy, A tree with two ways to a crown).
    // @spec CLI-TREE-045
    @Test func theWayToACrownHoldsBothOfItsWays() throws {
        let t = try tree(machine("digitalSingularity", 5))
        for b in big.tree {
            let crown = try #require(b.places.last?.first), r = try row(t, crown.item), way = Set(r.way.map(\.rawValue)), needs = b.needs!
            func places(_ i: Int) -> Set<Int> { needs[i].reduce(into: [i]) { $0.formUnion(places($1 - 1)) } }
            let all = places(b.places.count - 1)
            #expect(r.way.count == all.count - (b.branch == "architecture" ? 1 : 0) && r.way.last?.rawValue == crown.item && r.toward == "Show way", "\(b.branch)")
            for i in all where b.places[i][0].item != "dense" { let place = b.places[i]; #expect(place.contains { way.contains($0.item) }); if place.count == 2 { #expect(way.contains(place[1].cost < place[0].cost ? place[1].item : place[0].item)) } }
            #expect(r.wayCost == every.map(\.skill).filter { way.contains($0.item) }.reduce(0) { $0 + $1.cost })
            if case .needsAbove = try row(t, #require(r.way.first).rawValue).standing { Issue.record("the key must lead to a skill that nothing else opens") }
        }
    }
    // Pins: 1,000, 1,250, 1,560, 1,950, 2,440 (economy, Crowns).
    // @spec CLI-TREE-047
    @Test func aCrownShowsItsLevelAndTheNextPrice() throws {
        let crown = try #require(every.map(\.skill).first { $0.item == "deepThought" })
        #expect((0..<5).map { crown.price(after: $0) } == [1000, 1250, 1560, 1950, 2440])
        var s = machine("digitalSingularity", 5, 5000, allPlain); s.skills += known(["deepThought"], 3); s.insights += 1000
        let r = try row(tree(s), "deepThought")
        #expect(r.level == 3 && r.cost == 1950 && r.standing == .available && r.line.hasPrefix("Level 3, Operations ×"))
        #expect(try engineRules.quote(s, Move(kind: "learn", item: "deepThought")).insights == 1950, "the engine asks the same")
        for n in [7, 20, 41] { var m = s; m.insights = 1_000_000_000_000; m.skills = m.skills.map { $0.item == "deepThought" ? .init(item: $0.item, cost: $0.cost, bonuses: $0.bonuses, level: n) : $0 }
            #expect(try engineRules.quote(m, Move(kind: "learn", item: "deepThought")).insights == crown.price(after: n), "level \(n)") }
        let poor = try row(tree(machine("digitalSingularity", 5, 10, allPlain)), "deepThought")
        #expect(poor.level == 0 && poor.standing == .missing(insights: 990) && poor.line == "990 Insights to go")
        #expect(Words.power(20_000, 3) == "27" && Words.power(7_500, 3) == "5.36" && Words.power(7_500, 1) == "1.75")
    }
    // @spec CLI-TREE-051
    @Test func theHeaderCountsLearnedSkills() throws { #expect(try tree(machine("neuralNetwork", 1, 0, Array(allPlain.prefix(3)))).learned == 3) }
}
