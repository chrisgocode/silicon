import Foundation
import Testing
@testable import SiliconGame

/// The skill that opens each skill, from the catalog. Nil stands for the processor.
private func openers(_ c: NetworksCatalog) -> [String: String?] {
    var out: [String: String?] = [:]
    for b in c.tree { for (i, place) in b.places.enumerated() { let k = b.after?[i] ?? i; for s in place { out[s.item] = .some(k == 0 ? nil : b.places[k - 1][0].item) } } }
    return out
}
private func middle(_ b: Box) -> Point { Point(x: b.x + b.width / 2, y: b.y + b.height / 2) }
private func apart(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }
private func holds(_ b: Box, _ p: Point, _ slack: Double = 0) -> Bool { p.x > b.x - slack && p.x < b.x + b.width + slack && p.y > b.y - slack && p.y < b.y + b.height + slack }
private func meet(_ a: Box, _ b: Box) -> Bool { a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height }
/// Points along a line, one for each point of its length.
private func along(_ points: [Point]) -> [Point] {
    zip(points, points.dropFirst()).flatMap { a, b in let n = max(1, Int(apart(a, b))); return (0...n).map { Point(x: a.x + (b.x - a.x) * Double($0) / Double(n), y: a.y + (b.y - a.y) * Double($0) / Double(n)) } }
}
/// The board on a phone 393 points wide, and the lower one of a phone with 375 by 667 points.
private let sizes = [(377.0, 474.0, 54.0), (359.0, 351.0, 50.0)]

@MainActor @Suite(.timeLimit(.minutes(1))) struct TheTreeOnTheBoard {
    private func open(_ state: MachineState = networked("edgeNetwork") { $0.insights = 200 }, _ c: NetworksCatalog = networks) async throws -> SkillTree {
        let (_, g) = try await Phone.networker(state, c); g.openSkills(); await g.refresh(); return try g.tree()
    }
    // Pins: every skill has one opener in the catalog (economy, Skills).
    // @spec CLI-TREE-022
    @Test(arguments: sizes) func everySkillHasOneLineFromWhatOpensIt(_ width: Double, _ height: Double, _: Double) async throws {
        let board = try #require(try await open().board(width: width, height: height)), opener = openers(networks), boxes = Dictionary(uniqueKeysWithValues: board.spots.map { ($0.item.rawValue, $0.box) })
        #expect(board.spots.count == everyNetworkSkill.count && Set(boxes.keys) == Set(opener.keys))
        #expect(board.lines.map(\.item.rawValue).sorted() == opener.keys.sorted(), "one line for each skill")
        for line in board.lines {
            let item = line.item.rawValue, from = try #require(opener[item]), own = try #require(boxes[item]), start = from.flatMap { boxes[$0] } ?? board.processor
            #expect(line.from?.rawValue == from, "\(item)")
            let first = try #require(line.points.first), last = try #require(line.points.last)
            #expect(line.points.count > 1 && holds(start, first, 1) && holds(own, last, 1), "\(item) joins what it opens")
            let behind = boxes.filter { $0.key != item && $0.key != from }.filter { b in along(line.points).contains { holds(b.value, $0) } }.map(\.key)
            #expect(behind.isEmpty, "\(item) passes behind \(behind)")
            if from != nil { #expect(!along(line.points).contains { holds(board.processor, $0) }, "\(item) passes behind the processor") }
        }
    }
    // Pins: distances and sizes of the two boards (client, The skill tree).
    // @spec CLI-TREE-032, CLI-TREE-029
    @Test(arguments: sizes) func thePlacesKeepTheirDistance(_ width: Double, _ height: Double, _ least: Double) async throws {
        let board = try #require(try await open().board(width: width, height: height)), whole = Box(x: 0, y: 0, width: width, height: height)
        #expect(board.width <= width && board.height <= height)
        let boxes = board.spots.map(\.box) + [board.processor] + board.names.map(\.box)
        for (i, a) in boxes.enumerated() {
            #expect(a.x >= 0 && a.y >= 0 && a.x + a.width <= whole.width && a.y + a.height <= whole.height)
            for b in boxes.dropFirst(i + 1) { #expect(!meet(a, b), "\(a) covers \(b)") }
        }
        let middles = board.spots.map { middle($0.box) }
        var nearest = Double.infinity; for (i, a) in middles.enumerated() { for b in middles.dropFirst(i + 1) { nearest = min(nearest, apart(a, b)) } }
        #expect(nearest >= least, "\(nearest)")
        #expect(board.names.count == 5 && board.stubs == 1)
        for name in board.names { let top = name.box.y, bottom = height - name.box.y - name.box.height; #expect(min(top, bottom) < 30, "\(name.text) stands at an edge") }
    }
    // Pins: below 44 points the list takes over (client, The skill tree).
    // @spec CLI-TREE-032
    @Test func aBoardWithoutRoomGivesWayToTheList() async throws {
        let tree = try await open()
        #expect(tree.board(width: 377, height: 474) != nil)
        #expect(tree.board(width: 200, height: 220) == nil && tree.board(width: 377, height: 474, largeText: true) == nil)
        let many = reworked { c in for i in 1...2 { c.tree.append(.init(branch: "more\(i)", name: "More \(i)", from: nil, after: nil, places: [[.init(item: "extra\(i)", name: "Extra \(i)", cost: 5, effects: [.init(raises: "production", bonus: 5000, grows: nil)])]])) } }
        #expect(try await open(networked("edgeNetwork", 1, many), many).board(width: 377, height: 474) == nil, "seven branches have no place in six directions")
    }
    // @spec CLI-TREE-023
    @Test(arguments: sizes) func onlyAChoiceHasAFrameAndAnOr(_ width: Double, _ height: Double, _: Double) async throws {
        let board = try #require(try await open().board(width: width, height: height)), pairs = networks.tree.flatMap(\.places).filter { $0.count == 2 }.map { $0.map(\.item) }
        #expect(Set(board.spots.filter(\.framed).map(\.item.rawValue)) == Set(pairs.flatMap { $0 }))
        let small = board.spots.filter { !$0.framed }.map { $0.box.width * $0.box.height }.max() ?? .infinity, large = board.spots.filter(\.framed).map { $0.box.width * $0.box.height }.min() ?? 0
        #expect(large > small)
        #expect(board.ors.count == pairs.count)
        for pair in pairs {
            let two = pair.compactMap { p in board.spots.first { $0.item.rawValue == p }.map { middle($0.box) } }; try #require(two.count == 2)
            let between = Point(x: (two[0].x + two[1].x) / 2, y: (two[0].y + two[1].y) / 2)
            #expect(board.ors.contains { apart($0, between) < 12 }, "\(pair)")
        }
    }
    // Pins: a branch keeps its place up to the last era (client, The skill tree).
    // @spec CLI-TREE-028, CLI-TREE-029
    @Test(arguments: sizes) func aNewBranchMovesNoOther(_ width: Double, _ height: Double, _: Double) async throws {
        let four = reworked { $0.tree.removeLast() }, six = reworked { c in
            var own = c.tree[4]; own.branch = "orbit"; own.name = "Orbit"; own.from = nil
            for i in own.places.indices { for j in own.places[i].indices { own.places[i][j].item += "2" } }; c.tree.append(own)
        }
        var boards: [TreeBoard] = []; for c in [four, networks, six] { boards.append(try #require(try await open(networked("dataCenter", 1, c), c).board(width: width, height: height))) }
        #expect(boards.map(\.stubs) == [2, 1, 0] && boards.map(\.names.count) == [4, 5, 6])
        for (less, more) in zip(boards, boards.dropFirst()) {
            #expect(less.processor == more.processor && less.width == more.width && less.height == more.height)
            for spot in less.spots { #expect(more.spots.contains(spot), "\(spot.item)") }
            for line in less.lines { #expect(more.lines.contains(line), "\(line.item)") }
            for name in less.names { #expect(more.names.contains(name), "\(name.text)") }
        }
    }
    // Pins: More lanes 11, Automatic jobs 22 and Priority lanes 26 Insights (economy, Skills).
    // @spec CLI-TREE-024, CLI-TREE-025
    @Test func theCardCountsTheWayToASkill() async throws {
        let tree = try await open(), rows = tree.branches.flatMap(\.places).flatMap(\.skills), far = try #require(rows.first { $0.item == Item("priority") })
        #expect(far.way.map(\.rawValue) == ["lanes", "autoJobs", "priority"] && far.wayCost == 59)
        #expect(says(far.status, "3 skills", "59 Insights") && says(far.spoken, "3 skills", "59 Insights") && says(far.toward, "More lanes"))
        #expect(rows.first { $0.item == far.way.first }?.standing == .available, "the key leads to a skill that nothing else opens")
        let near = try await open(networked("edgeNetwork") { $0.insights = 200; $0.skills = masters("lanes") }).branches.flatMap(\.places).flatMap(\.skills)
        let row = try #require(near.first { $0.item == Item("priority") })
        #expect(row.way.map(\.rawValue) == ["autoJobs", "priority"] && row.wayCost == 48 && says(row.toward, "Automatic jobs"))
        for item in ["lanes", "autoJobs", "secondJob"] { #expect(near.first { $0.item == Item(item) }?.toward == nil, "\(item) needs nothing first") }
    }
    // @spec CLI-TREE-026
    @Test func theCardSaysWhatASkillOpens() async throws {
        let rows = try await open().branches.flatMap(\.places).flatMap(\.skills), opener = openers(networks)
        for row in rows {
            let next = everyNetworkSkill.filter { opener[$0.item] == .some(row.item.rawValue) }.map(\.name), text = row.opens.joined(separator: ", ")
            #expect(row.ends == next.isEmpty && row.opens.isEmpty == next.isEmpty, "\(row.name)")
            for name in next { #expect(says(text, name), "\(row.name) opens \(name)") }
        }
        #expect(says(rows.first { $0.item == Item("autoJobs") }?.opens.joined(), "Link bundles or Priority lanes"))
        #expect(says(rows.first { $0.item == Item("lanes") }?.opens.joined(separator: ", "), "Second job", "Automatic jobs") && !says(rows.first { $0.item == Item("lanes") }?.opens.joined(), " or "))
    }
    // Pins: Networking opens with the second step of Data Center (economy, Skills).
    // @spec CLI-TREE-027
    @Test func aClosedBranchNamesTheStepThatOpensIt() async throws {
        let before = try await open(networked("dataCenter") { $0.insights = 200 }), branch = try #require(before.branches.last)
        #expect(branch.id == "networking" && branch.closed == "Data Center II" && before.branches.dropLast().allSatisfy { $0.closed == nil })
        for row in branch.places.flatMap(\.skills) { #expect(says(row.status, "Data Center II") && row.standing != .available && row.toward == nil, "\(row.name): \(row.status)") }
        let name = try #require(before.board(width: 377, height: 474)?.names.first { $0.branch == "networking" })
        #expect(name.locked && name.text == "Data Center II")
        let after = try await open(networked("dataCenter", 2) { $0.insights = 200 }), open = try #require(after.board(width: 377, height: 474)?.names.first { $0.branch == "networking" })
        #expect(after.branches.last?.closed == nil && !open.locked && open.text == "Networking")
    }
    // @spec CLI-TREE-030
    @Test func rulesWithoutASplitKeepTheirBoard() async throws {
        #expect(try await open().splits)
        let (_, g) = try await Phone.learner(learning("server")); g.openSkills(); await g.refresh()
        let tree = try g.tree(); #expect(!tree.splits && tree.branches.allSatisfy { $0.closed == nil } && tree.branches.flatMap(\.places).flatMap(\.skills).allSatisfy { $0.toward == nil })
    }
    // Pins: Dense layout changes production, Second job also the number of slots, which no value shows (economy, Skills).
    // @spec CLI-TREE-031
    @Test func valuesTakeThePlaceOfTheWords() async throws {
        let rows = try await open(networked("edgeNetwork") { $0.insights = 200; $0.skills = masters("lanes"); $0.networks!.cores = "1" + String(repeating: "0", count: 22) }).branches.flatMap(\.places).flatMap(\.skills)
        let dense = try #require(rows.first { $0.item == Item("dense") }), second = try #require(rows.first { $0.item == Item("secondJob") }), far = try #require(rows.first { $0.item == Item("scaling") })
        #expect(!dense.changes.isEmpty && dense.brief.isEmpty && !dense.about.isEmpty)
        #expect(!second.changes.isEmpty && second.brief == "2 jobs at once")
        #expect(far.changes.isEmpty && !far.brief.isEmpty)
        // One core among great links: three times as much of it changes no number that anyone can read.
        let lost = try await open(networked("edgeNetwork") { $0.insights = 200; $0.skills = masters("lanes"); $0.networks!.cores = "1" }).branches.flatMap(\.places).flatMap(\.skills)
        for row in lost { #expect(row.changes.allSatisfy { $0.was != $0.now }, "\(row.item)") }
        let small = try #require(lost.first { $0.item == Item("dense") })
        #expect(small.changes.isEmpty && !small.brief.isEmpty)
    }
}
