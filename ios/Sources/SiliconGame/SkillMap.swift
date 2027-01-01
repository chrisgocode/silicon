import Foundation

/// The whole tree on one board, from rule 10 on. Every place has a fixed point, measured from the middle of the processor, and nothing on the board moves when the machine changes.
struct SkillMap: Equatable, Sendable {
    /// Four kinds of skills have four shapes.
    // @spec CLI-TREE-035
    enum Shape: Sendable { case ordinary, big, choice, crown }
    /// How a skill or a line looks. The later one of two lies above the other.
    // @spec CLI-TREE-036
    enum Look: Int, Sendable, Comparable { case locked, shut, later, open, ready, learned
        static func < (a: Look, b: Look) -> Bool { a.rawValue < b.rawValue }
        /// Whether it can be asked for now.
        var near: Bool { self == .open || self == .ready }
    }
    struct Spot: Equatable, Sendable { var item: Item, branch: String, at: Point, shape: Shape, look: Look, icon: String, name: String
        /// The skills before it, and the other side of its choice.
        var needs: [Item], rival: Item? = nil
        /// For a crown: whether it has a level already.
        var begun = false
    }
    /// From one skill, or from the processor, to the next.
    struct Line: Equatable, Sendable { var from: Item?, to: Item, a: Point, b: Point, branch: String, look: Look
        /// Whether what it starts from is there.
        var fed: Bool
    }
    /// Both sides of a choice stand on one plate.
    struct Plate: Equatable, Sendable { var a: Item, b: Item, box: Box, locked: Bool, open: Bool }
    struct Name: Equatable, Sendable { var branch: String, text: String, at: Point }
    var spots: [Spot], lines: [Line], plates: [Plate], names: [Name]

    /// At this size the tree fills a board of 377 by 497 points, and two places stand at least 37 points apart.
    // @spec CLI-TREE-033
    static let width = 377.0, height = 497.0, most = 2.2, close = 2.0, names = 1.6
    private static let points: [String: [[(Double, Double)]]] = [
        "architecture": [[(-48, -48)], [(-88, -48)], [(-128, -88)], [(-88, -88)], [(-88, -128), (-128, -128)], [(-168, -128)], [(-168, -168)], [(-128, -168)], [(-88, -168)], [(-128, -208)], [(-168, -208)]],
        "efficiency": [[(48, -48)], [(48, -88)], [(88, -88)], [(88, -128)], [(125, -128), (125, -88)], [(88, -168)], [(128, -208)], [(88, -208)], [(168, -128)], [(168, -168)], [(168, -208)]],
        "intelligence": [[(-48, 48)], [(-48, 88)], [(-88, 128)], [(-88, 88)], [(-125, 128), (-125, 88)], [(-88, 168)], [(-128, 208)], [(-88, 208)], [(-168, 128)], [(-168, 168)], [(-168, 208)]],
        "automation": [[(48, 48)], [(88, 48)], [(88, 88)], [(128, 88)], [(88, 128), (128, 128)], [(168, 128)], [(168, 168)], [(128, 168)], [(88, 168)], [(128, 208)], [(168, 208)]],
        "networking": [[(0, -56)], [(-40, -96)], [(-40, -136)], [(0, -96)], [(40, -136), (0, -136)], [(-40, -176)], [(0, -176)], [(-76, -212)], [(40, -176)], [(40, -216)], [(0, -216)]],
        "singularity": [[(0, 56)], [(40, 96)], [(40, 136)], [(0, 96)], [(-40, 136), (0, 136)], [(40, 176)], [(0, 176)], [(76, 212)], [(-40, 176)], [(-40, 216)], [(0, 216)]],
        "companions": [[(-53, 0)], [(-92, 39)], [(-135, 39)], [(-92, 0)], [(-168, 6)], [(-168, 72)], [(-131, 0)], [(-130, -38)], [(-168, -37)]],
        "outposts": [[(53, 0)], [(92, -39)], [(135, -39)], [(92, 0)], [(168, -6)], [(168, -72)], [(131, 0)], [(130, 38)], [(168, 37)]]
    ]
    private static let big: Set = ["fullCrates", "slowBurn", "tripleTime", "thirdLab", "thirdJob", "threeWorlds", "thirdLaw", "duet", "bothWays", "homeTeam", "growthRings"]
    private static let titles: [String: (Double, Double)] = ["networking": (0, -241), "efficiency": (157, -236), "outposts": (159, 64), "automation": (153, 236), "singularity": (0, 241), "intelligence": (-151, 236), "companions": (-152, -64), "architecture": (-150, -236)]
    static func point(_ branch: String, _ place: Int, _ side: Int) -> Point? {
        guard let all = points[branch], all.indices.contains(place), all[place].indices.contains(side) else { return nil }
        return Point(x: all[place][side].0, y: all[place][side].1)
    }

    /// Missing if the tree has a place that this app does not know. The list of branches then takes over.
    // @spec CLI-TREE-034, CLI-TREE-037
    init?(_ tree: SkillTree) {
        guard tree.whole else { return nil }
        spots = []; lines = []; plates = []; names = []
        for b in tree.branches {
            guard let plan = Self.points[b.id], plan.count == b.places.count, zip(plan, b.places).allSatisfy({ $0.count == $1.skills.count }) else { return nil }
            let looks = b.places.map { $0.skills.map(Look.init) }, known = { (i: Int) in looks[i].contains(.learned) || b.places[i].skills.contains { ($0.level ?? 0) > 0 } }
            for (i, place) in b.places.enumerated() {
                let needs = b.needs.indices.contains(i) ? b.needs[i] : []
                for (k, row) in place.skills.enumerated() {
                    let shape: Shape = row.level != nil ? .crown : place.skills.count > 1 ? .choice : Self.big.contains(row.item.rawValue) ? .big : .ordinary
                    spots.append(.init(item: row.item, branch: b.id, at: Self.point(b.id, i, k)!, shape: shape, look: looks[i][k], icon: Art.skill(row.item.rawValue), name: row.name, needs: needs.flatMap { b.places[$0].skills.map(\.item) }, rival: place.skills.first { $0.item != row.item }?.item, begun: (row.level ?? 0) > 0))
                }
                // A plate holds both sides, so one line reaches it and one leaves it, each at the nearer side.
                for from in needs.isEmpty ? [nil] : needs.map(Optional.some) {
                    let starts = from.map { f in b.places[f].skills.indices.map { (Optional(b.places[f].skills[$0].item), Self.point(b.id, f, $0)!) } } ?? [(nil, Point(x: 0, y: 0))]
                    let ways = place.skills.indices.flatMap { k in starts.map { (from: $0.0, a: $0.1, to: place.skills[k].item, b: Self.point(b.id, i, k)!) } }, way = ways.min { Self.far($0.a, $0.b) < Self.far($1.a, $1.b) }!
                    let begun = place.skills.contains { ($0.level ?? 0) > 0 }
                    lines.append(.init(from: way.from, to: way.to, a: way.a, b: way.b, branch: b.id, look: begun || looks[i].contains(.learned) ? .learned : looks[i].max()!, fed: from.map(known) ?? true))
                }
                if place.skills.count == 2 {
                    let p = Self.point(b.id, i, 0)!, q = Self.point(b.id, i, 1)!
                    plates.append(.init(a: place.skills[0].item, b: place.skills[1].item, box: Box(x: min(p.x, q.x), y: min(p.y, q.y), width: abs(p.x - q.x), height: abs(p.y - q.y)), locked: looks[i].allSatisfy { $0 == .locked }, open: !looks[i].contains(.learned)))
                }
            }
            if let t = Self.titles[b.id] { names.append(.init(branch: b.id, text: b.name, at: Point(x: t.0, y: t.1))) }
        }
    }
    static func far(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }
    subscript(_ item: Item) -> Spot? { spots.first { $0.item == item } }

    // MARK: Finding a skill

    /// The nearest skill to a point of the tree within so many points.
    // @spec CLI-TREE-041
    func nearest(to p: Point, within reach: Double) -> Item? {
        spots.min { Self.far($0.at, p) < Self.far($1.at, p) }.flatMap { Self.far($0.at, p) <= reach ? $0.item : nil }
    }
    /// The nearest other skill that can be paid now.
    // @spec CLI-TREE-046
    func next(from item: Item?) -> Item? {
        let here = item.flatMap { self[$0]?.at } ?? Point(x: 0, y: 0)
        return spots.filter { $0.look == .ready && $0.item != item }.min { Self.far($0.at, here) < Self.far($1.at, here) }?.item
    }
    /// The nearest skill in a direction, for arrow keys.
    func neighbor(of item: Item, dx: Double, dy: Double) -> Item? {
        guard let here = self[item]?.at else { return nil }
        return spots.filter { let x = $0.at.x - here.x, y = $0.at.y - here.y; return x * dx + y * dy > abs(x * dy - y * dx) }.min { Self.far($0.at, here) < Self.far($1.at, here) }?.item
    }
    /// The skill to show when nothing was selected yet: the nearest one that can be paid, or else the cheapest that is open.
    // @spec CLI-TREE-048
    func first(_ rows: [SkillRow]) -> Item? {
        next(from: nil) ?? rows.filter { if case .missing = $0.standing { true } else { false } }.min { $0.cost < $1.cost }?.item ?? spots.first?.item
    }
}
extension SkillMap.Look {
    init(_ row: SkillRow) {
        self = switch row.standing {
        case .learned: .learned
        case .available: .ready
        case .missing: .open
        case .notChosen: .shut
        case .needsAbove: .later
        case .needsFirst: row.gated ? .locked : .later
        }
    }
}

/// What a finger has done to the board: its size, and how far its middle is from the middle of the page.
// @spec CLI-TREE-038, CLI-TREE-039, CLI-TREE-040
struct MapView: Equatable, Sendable {
    var zoom: Double, x = 0.0, y = 0.0
    let width: Double, height: Double
    /// The size at which the whole tree fits, and never more than the drawn one.
    var whole: Double { min(1, width / SkillMap.width, height / SkillMap.height) }
    var isWhole: Bool { zoom <= whole * 1.05 }
    init(width: Double, height: Double) { self.width = max(1, width); self.height = max(1, height); zoom = 1; zoom = whole }
    func place(_ p: Point) -> Point { Point(x: width / 2 + x + p.x * zoom, y: height / 2 + y + p.y * zoom) }
    func tree(_ p: Point) -> Point { Point(x: (p.x - width / 2 - x) / zoom, y: (p.y - height / 2 - y) / zoom) }
    /// It stops at the edge of the tree, and the whole tree stays in the middle.
    private func held() -> MapView {
        var v = self; let free = min(1, max(0, zoom / whole - 1) * 10), mx = max(0, 205 * zoom - width / 2) * free, my = max(0, 256 * zoom - height / 2) * free
        v.x = min(mx, max(-mx, x)); v.y = min(my, max(-my, y)); return v
    }
    func moved(by dx: Double, _ dy: Double) -> MapView { var v = self; v.x += dx; v.y += dy; return v.held() }
    /// Another size, with the point below the fingers staying where it is.
    func zoomed(to n: Double, around p: Point) -> MapView {
        var v = self; v.zoom = min(SkillMap.most, max(whole, n)); let k = v.zoom / zoom, px = p.x - width / 2, py = p.y - height / 2
        v.x = px - (px - x) * k; v.y = py - (py - y) * k; return v.held()
    }
    /// Twice the size around a place of the tree.
    func near(_ p: Point) -> MapView { var v = self; v.zoom = SkillMap.close; v.x = -p.x * v.zoom; v.y = -p.y * v.zoom; return v.held() }
    /// The same place on a page of another size.
    func resized(_ width: Double, _ height: Double) -> MapView { var v = MapView(width: width, height: height); if isWhole { return v }; v.zoom = max(v.whole, zoom); v.x = x; v.y = y; return v.held() }
    var all: MapView { MapView(width: width, height: height) }
    /// The same view after a change that selected a place. The whole tree never moves.
    func showing(_ p: Point) -> MapView { if isWhole { return self }; var v = self; v.x = -p.x * zoom; v.y = -p.y * zoom; return v.held() }
    /// Symbols are drawn in three sizes, so that their pixels stay whole.
    var scale: Double { zoom < 0.94 ? 0.75 : zoom < 1.45 ? 1 : 1.5 }
}
