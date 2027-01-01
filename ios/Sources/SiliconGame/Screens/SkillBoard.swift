#if os(iOS)
import SwiftUI

/// The whole tree of rule 10: one row, the board and the card of the selected skill. Nothing here scrolls, and nothing changes its size.
struct WholeTree<Card: View, Goal: View>: View {
    let game: Game, tree: SkillTree, map: SkillMap, rows: [Item: SkillRow], pop: (item: Item, count: Int)?
    @Binding var selected: Item?
    @ViewBuilder let goal: Goal
    /// The card, and what its key does with the next skill.
    @ViewBuilder let card: (SkillRow) -> Card
    @ScaledMetric(relativeTo: .body) private var cardHeight = 108.0
    @SwiftUI.Environment(\.calm) private var calm
    @State private var view = MapView(width: SkillMap.width, height: SkillMap.height)
    /// The view when a finger came down, and when a second one joined it.
    @State private var held: MapView?
    @State private var pinched: MapView?
    @State private var start: CGPoint?
    @State private var moved = false
    @State private var lastTap: (at: Date, place: CGPoint)?
    @GestureState private var touching = false
    @State private var swell = 0.0

    var row: SkillRow? { selected.flatMap { rows[$0] } }
    // @spec CLI-TREE-033, CLI-TREE-043, CLI-TREE-051, CLI-TREE-052
    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Text("\(tree.learned) \(tree.learned == 1 ? "skill" : "skills")").font(.pixel(21)).lineLimit(1).fixedSize().accessibilityIdentifier("tree.learned")
                goal
                lens
            }.frame(height: 44)
            GeometryReader { area in
                board(area.size).onAppear { view = MapView(width: area.size.width, height: area.size.height); if selected == nil { selected = game.lastSkill.flatMap { rows[$0] == nil ? nil : $0 } ?? map.first(Array(rows.values)) } }
                    .onChange(of: area.size) { _, new in view = view.resized(new.width, new.height) }
            }
            if let row { card(row).frame(height: cardHeight) }
        }.padding(.horizontal, 8).padding(.bottom, 4)
            .onChange(of: selected) { old, new in
                guard let new, let spot = map[new] else { return }
                game.keep(skill: new)
                if old != nil, !tapped { go(view.showing(spot.at)) }
                tapped = false
            }
            .onChange(of: pop?.count) { _, _ in
                guard !calm else { return }
                swell = 1; withAnimation(.easeOut(duration: 0.22)) { swell = 0 }
            }
    }
    /// A tap on the board selects without moving it. Every other selection brings the skill into sight.
    @State private var tapped = false
    // @spec CLI-TREE-040, CLI-TREE-049
    private func go(_ next: MapView) { if calm { view = next } else { withAnimation(.easeOut(duration: 0.25)) { view = next } } }
    private var lens: some View {
        Button { go(view.isWhole ? view.near(selected.flatMap { map[$0]?.at } ?? Point(x: 0, y: 0)) : view.all) } label: { Sprite(view.isWhole ? "zoomIn" : "zoomOut", 24, tint: .ink).frame(width: 24) }
            .buttonStyle(ArcadeKey(color: .violet, filled: false)).accessibilityLabel(view.isWhole ? "Zoom in" : "Whole tree").accessibilityIdentifier("tree.zoom")
    }

    // MARK: The board

    private func board(_ size: CGSize) -> some View {
        let way = Set(row.map { $0.way.count > 1 ? $0.way : [] } ?? [])
        return MapCanvas(map: map, view: view, selected: selected, way: way, pop: pop.map { ($0.item, swell) })
            .frame(width: size.width, height: size.height).background(Color.closed).clipped().contentShape(Rectangle())
            .gesture(finger.simultaneously(with: fingers))
            .onChange(of: touching) { _, _ in if !touching { held = nil; pinched = nil; moved = false } } // A touch that the system ends reports nothing else.
            .focusable().focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                let way = switch press.key { case .leftArrow: (-1.0, 0.0); case .rightArrow: (1.0, 0.0); case .upArrow: (0.0, -1.0); default: (0.0, 1.0) }
                guard let here = selected, let next = map.neighbor(of: here, dx: way.0, dy: way.1) else { return .ignored }
                selected = next; return .handled
            }
            .accessibilityElement(children: .contain).accessibilityIdentifier("tree.board")
            .accessibilityChildren { spoken }
            .accessibilityRotor("Can be learned") { ForEach(map.spots.filter { $0.look == .ready }, id: \.item) { AccessibilityRotorEntry($0.name, id: $0.item) } }
    }
    // @spec CLI-TREE-039, CLI-TREE-041
    private var finger: some Gesture {
        DragGesture(minimumDistance: 0).updating($touching) { _, on, _ in on = true }
            .onChanged { g in
                // A new touch begins where the finger came down. It must not wait for the next picture, because a quick tap on a slow phone ends before that, and a pinch may report once more after its last finger has left.
                if held == nil || start != g.startLocation { held = view; start = g.startLocation; pinched = nil; moved = false }
                guard pinched == nil else { return }
                if hypot(g.translation.width, g.translation.height) >= 8 { moved = true }
                if moved, let held { view = held.moved(by: g.translation.width, g.translation.height) }
            }
            .onEnded { g in
                defer { held = nil; pinched = nil; moved = false }
                guard !moved, pinched == nil else { return }
                tap(g.location, at: g.time)
            }
    }
    // @spec CLI-TREE-038
    private var fingers: some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.01).onChanged { g in
            if pinched == nil { pinched = view; moved = true }
            if let pinched { view = pinched.zoomed(to: pinched.zoom * g.magnification, around: Point(x: g.startLocation.x, y: g.startLocation.y)) }
        }
    }
    private func tap(_ place: CGPoint, at time: Date) {
        let p = view.tree(Point(x: place.x, y: place.y))
        if let last = lastTap, time.timeIntervalSince(last.at) < 0.35, hypot(last.place.x - place.x, last.place.y - place.y) < 24 {
            lastTap = nil; go(view.isWhole ? view.near(p) : view.all); return
        }
        lastTap = (time, place)
        if let item = map.nearest(to: p, within: 24 / view.zoom), item != selected { tapped = true; selected = item }
    }
    /// What VoiceOver and the tests find: every skill at its place, branch by branch in the order in which they open.
    // @spec CLI-TREE-050
    private var spoken: some View {
        let names = Dictionary(grouping: map.spots, by: \.branch)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(tree.branches.enumerated()), id: \.element.id) { i, branch in
                ForEach(Array((names[branch.id] ?? []).enumerated()), id: \.element.item) { k, spot in
                    let at = view.place(spot.at), chosen = selected == spot.item
                    Button { tapped = true; selected = spot.item } label: { Color.clear }.frame(width: 34, height: 34).position(x: at.x, y: at.y)
                        .accessibilityLabel(rows[spot.item]?.spoken ?? spot.name).accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
                        .accessibilityIdentifier("skill." + spot.item.rawValue).accessibilitySortPriority(Double(1000 - i * 20 - k)).id(spot.item)
                }
            }
        }
    }
}

/// Draws the tree at one size and place. SwiftUI moves both between two values, so a zoom needs no clock of its own.
// @spec CLI-TREE-033, CLI-TREE-035, CLI-TREE-036, CLI-TREE-037, CLI-TREE-042, CLI-TREE-049
private struct MapCanvas: View, Animatable {
    let map: SkillMap
    var view: MapView
    let selected: Item?, way: Set<Item>
    var pop: (item: Item, swell: Double)?
    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { .init(.init(view.zoom, view.x), .init(view.y, pop?.swell ?? 0)) }
        set { view.zoom = newValue.first.first; view.x = newValue.first.second; view.y = newValue.second.first; pop?.swell = newValue.second.second }
    }
    @SwiftUI.Environment(\.displayScale) private var pixels
    var body: some View {
        Canvas(rendersAsynchronously: false) { c, size in
            var pen = Pen(c: c, k: view.scale, pixels: pixels, size: size)
            draw(&pen); c = pen.c
        }
    }
    static let hues: [String: Color] = ["architecture": .sky, "efficiency": .gold, "intelligence": .sea, "automation": .violet, "networking": .coral, "singularity": .pink, "companions": .lime, "outposts": Color(hex: 0x8fa8ff)]
    private func hue(_ branch: String) -> Color { Self.hues[branch] ?? .violet }
    private func draw(_ p: inout Pen) {
        let k = p.k, spots = Dictionary(uniqueKeysWithValues: map.spots.map { ($0.item, $0) })
        func at(_ q: Point) -> CGPoint { let v = view.place(q); return CGPoint(x: v.x, y: v.y) }
        // The ground of each branch keeps its lines apart from those of its neighbors.
        for (branch, lines) in Dictionary(grouping: map.lines, by: \.branch).sorted(by: { $0.key < $1.key }) {
            var path = Path(); for l in lines where l.from != nil { path.move(to: at(l.a)); path.addLine(to: at(l.b)) }
            p.c.drawLayer { layer in layer.opacity = 0.07; layer.stroke(path, with: .color(hue(branch)), style: .init(lineWidth: 35 * view.zoom, lineCap: .round, lineJoin: .round)) }
        }
        for l in map.lines.sorted(by: { $0.look < $1.look }) {
            let tone = hue(l.branch)
            switch l.look {
            case .learned: p.line(at(l.a), at(l.b), tone, 3 * k)
            case .ready, .open: p.line(at(l.a), at(l.b), l.fed ? tone : tone.opacity(0.35), 2 * k, dashed: l.fed)
            case .locked: p.line(at(l.a), at(l.b), .dim, 2 * k)
            case .later, .shut: p.line(at(l.a), at(l.b), tone.opacity(0.35), 2 * k)
            }
        }
        // The way to the selected skill, from the last one that is there.
        if !way.isEmpty {
            func holds(_ item: Item) -> Bool { way.contains(item) || spots[item]?.rival.map(way.contains) == true }
            func there(_ item: Item?) -> Bool { item.map { i in [i, spots[i]?.rival].compactMap { $0 }.contains { spots[$0]?.look == .learned || spots[$0]?.begun == true } || holds(i) } ?? true }
            for l in map.lines where holds(l.to) && there(l.from) { p.line(at(l.a), at(l.b), .white, 2 * k) }
        }
        for plate in map.plates {
            let a = at(Point(x: plate.box.x, y: plate.box.y)), h = 15 * k, box = CGRect(x: a.x - h, y: a.y - h, width: plate.box.width * view.zoom + 2 * h, height: plate.box.height * view.zoom + 2 * h)
            p.fill(box, plate.locked ? Color(hex: 0x4a4269) : Color(hex: 0x8c83ab)); p.fill(box.insetBy(dx: 2 * k, dy: 2 * k), Color(hex: 0x2d2848))
            if plate.open && !plate.locked { p.text("or", CGPoint(x: box.midX, y: box.midY), 14 * min(k, 1.25), .ink) }
        }
        let sight = CGRect(origin: .zero, size: p.size).insetBy(dx: -60, dy: -60)
        for s in map.spots { let q = at(s.at); if sight.contains(q) { skill(s, q, &p) } }
        for s in map.spots where s.look == .ready {
            let q = at(s.at), e = (s.shape == .crown ? 36 : s.shape == .big ? 30 : s.shape == .choice ? 26 : 28) * k / 2
            if s.shape == .crown { p.plus(CGPoint(x: q.x + (s.at.x > 20 ? -e : e), y: q.y + e - 5 * k), 10 * k) } else { p.plus(CGPoint(x: q.x + e, y: q.y - e + (s.shape == .choice ? 2 : 0)), 10 * k) }
        }
        let mid = at(Point(x: 0, y: 0))
        p.square(mid, 44 * k, .gold); p.square(mid, 38 * k, Color(hex: 0x2d2848)); p.picture("skillCpu", mid, 26 * k, .ink)
        if let s = selected.flatMap({ spots[$0] }) {
            let q = at(s.at), r = ((s.shape == .crown ? 36 : s.shape == .big ? 33 : 28) / 2 + 4) * k, t = 2 * k
            for side in [CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: t), CGRect(x: q.x - r, y: q.y + r - t, width: 2 * r, height: t), CGRect(x: q.x - r, y: q.y - r, width: t, height: 2 * r), CGRect(x: q.x + r - t, y: q.y - r, width: t, height: 2 * r)] { p.fill(side, .white) }
        }
        if view.zoom >= SkillMap.names {
            for s in map.spots {
                let q = at(s.at); guard sight.contains(q) else { continue }
                let low = (s.shape == .crown ? 17 : s.shape == .big ? 16 : s.shape == .choice ? 15 : 13) * k + (s.look == .locked && s.shape != .choice && s.shape != .crown ? -10 : 0) + (s.item == selected ? 9 : 0)
                for (i, line) in p.broken(s.name, 15, 38 * view.zoom).enumerated() { p.text(line, CGPoint(x: q.x, y: q.y + low + 8 + Double(i) * 13), 15, s.look == .learned || s.look.near ? .ink : Color(hex: 0x9a90b8), ground: .closed) }
            }
        } else {
            for n in map.names { p.text(n.text, at(n.at), view.zoom < 0.94 ? 14 : 16, hue(n.branch), ground: .closed, within: view.isWhole ? p.size.width : nil) }
        }
    }
    private func skill(_ s: SkillMap.Spot, _ q: CGPoint, _ p: inout Pen) {
        let k = p.k, tone = hue(s.branch), low = tone.opacity(0.55), far = Color(hex: 0x6b5f96), w = 64 / 3 * k, lit = s.look.near, up = s.look == .learned, grown = pop.map { $0.item == s.item ? 1 + 0.35 * $0.swell : 1 } ?? 1
        switch s.shape {
        case .crown:
            p.crown(q, 2 * k * grown, lit || s.begun ? .gold : Color(hex: 0x8d7543), inner: false); p.crown(q, 2 * k * grown, s.begun ? tone : .deck, inner: true)
            p.picture(s.icon, CGPoint(x: q.x, y: q.y + 2 * k), w * 0.875, s.begun ? .shade : lit ? .ink : s.look == .locked ? far : low)
        case .choice:
            if s.look == .locked { p.square(q, 8 * k, far); return }
            if up { p.square(q, 24 * k * grown, tone) }
            p.picture(s.icon, q, w, up ? .shade : lit ? .ink : s.look == .shut ? far : low)
        case .ordinary, .big:
            if s.look == .locked { let e = (s.shape == .big ? 14 : 10) * k; p.square(q, e, far); p.square(q, e - 4 * k, .closed); return }
            if s.shape == .big {
                let e = (lit ? 33 : 30) * k * grown
                p.disc(q, e, lit || up ? tone : low); if !up { p.disc(q, e - 4 * k, lit ? .deck : .closed) }
            } else if s.look == .later { p.square(q, 24 * k, .closed); p.square(q, 24 * k, tone.opacity(0.1)) } else { // The line ends at the picture and not behind it.
                let e = (up ? 24 : 28) * k * grown
                p.square(q, e, tone); if !up { p.square(q, e - 4 * k, .deck) }
            }
            p.picture(s.icon, q, w, up ? .shade : lit ? .ink : low)
        }
    }
    /// Draws on whole pixels of the screen.
    private struct Pen {
        var c: GraphicsContext
        let k: Double, pixels: Double, size: CGSize
        private func snap(_ v: Double) -> Double { (v * pixels).rounded() / pixels }
        mutating func fill(_ r: CGRect, _ color: Color) { let x = snap(r.minX), y = snap(r.minY); c.fill(Path(CGRect(x: x, y: y, width: snap(r.maxX) - x, height: snap(r.maxY) - y)), with: .color(color)) }
        mutating func square(_ q: CGPoint, _ side: Double, _ color: Color) { fill(CGRect(x: q.x - side / 2, y: q.y - side / 2, width: side, height: side), color) }
        mutating func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ width: Double, dashed: Bool = false) {
            var path = Path(); path.move(to: a); path.addLine(to: b)
            c.stroke(path, with: .color(color), style: .init(lineWidth: width, dash: dashed ? [4 * k, 3 * k] : []))
        }
        mutating func picture(_ key: String, _ q: CGPoint, _ side: Double, _ color: Color) {
            let art = Sprite.art(key); guard art.size.width > 0 else { return }
            var image = c.resolve(Image(uiImage: art).renderingMode(.template).interpolation(.none)); image.shading = .color(color)
            let h = side * art.size.height / art.size.width
            c.draw(image, in: CGRect(x: snap(q.x - side / 2), y: snap(q.y - h / 2), width: side, height: h))
        }
        mutating func disc(_ q: CGPoint, _ side: Double, _ color: Color) {
            let n = 15, u = side / Double(n); var path = Path()
            for i in 0..<n {
                let y = Double(i) + 0.5 - Double(n) / 2, a = max(0, (Double(n) / 2 - (Double(n * n) / 4 - y * y).squareRoot()).rounded())
                let top = snap(q.y - side / 2 + Double(i) * u), left = snap(q.x - side / 2 + a * u)
                path.addRect(CGRect(x: left, y: top, width: snap(q.x + side / 2 - a * u) - left, height: snap(q.y - side / 2 + Double(i + 1) * u) - top))
            }
            c.fill(path, with: .color(color))
        }
        static let crown: [[Bool]] = (["#.......##.......#", "##.....####.....##", "###...######...###", "####.########.####"] + Array(repeating: String(repeating: "#", count: 18), count: 12)).map { $0.map { $0 == "#" } }
        mutating func crown(_ q: CGPoint, _ u: Double, _ color: Color, inner: Bool) {
            let all = Self.crown; var path = Path()
            func full(_ y: Int, _ x: Int) -> Bool { all.indices.contains(y) && all[y].indices.contains(x) && all[y][x] }
            for (y, line) in all.enumerated() {
                let on = line.indices.filter { x in full(y, x) && (!inner || (-1...1).allSatisfy { a in (-1...1).allSatisfy { full(y + a, x + $0) } }) }
                var start: Int?
                for x in 0...line.count {
                    if on.contains(x) { start = start ?? x } else if let s = start {
                        let l = snap(q.x + Double(s - 9) * u), t = snap(q.y + Double(y - 9) * u)
                        path.addRect(CGRect(x: l, y: t, width: snap(q.x + Double(x - 9) * u) - l, height: snap(q.y + Double(y - 8) * u) - t)); start = nil
                    }
                }
            }
            c.fill(path, with: .color(color))
        }
        mutating func plus(_ q: CGPoint, _ side: Double) {
            square(q, side + 2, .closed); square(q, side, .sea); let u = side / 5
            fill(CGRect(x: q.x - 1.5 * u, y: q.y - u / 2, width: 3 * u, height: u), .shade); fill(CGRect(x: q.x - u / 2, y: q.y - 1.5 * u, width: u, height: 3 * u), .shade)
        }
        private func words(_ text: String, _ size: Double, _ color: Color) -> GraphicsContext.ResolvedText { c.resolve(Text(text).font(.custom("Jersey10-Regular", fixedSize: size)).foregroundStyle(color)) }
        mutating func text(_ text: String, _ q: CGPoint, _ size: Double, _ color: Color, ground: Color? = nil, within width: Double? = nil) {
            let t = words(text, size, color), m = t.measure(in: self.size); var q = q
            if let width { let half = m.width / 2 + 3; q.x = max(half, min(width - half, q.x)) }
            if let ground { fill(CGRect(x: q.x - m.width / 2 - 2, y: q.y - 7, width: m.width + 4, height: 14), ground) }
            c.draw(t, at: CGPoint(x: snap(q.x), y: snap(q.y)))
        }
        /// Two lines for a name that is wider than the room between two skills.
        func broken(_ name: String, _ size: Double, _ width: Double) -> [String] {
            let parts = name.split(separator: " ").map(String.init)
            guard parts.count > 1, words(name, size, .ink).measure(in: self.size).width > width else { return [name] }
            let half = (parts.count + 1) / 2
            return [parts[..<half].joined(separator: " "), parts[half...].joined(separator: " ")]
        }
    }
}
#endif
