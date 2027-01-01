#if os(iOS)
import SwiftUI

/// The star of the six points with the world in its middle, and a card for what runs, what comes next or a full star. The page fits every phone at default text size.
// @spec CLI-UNI-001, CLI-UNI-002, CLI-UNI-003, CLI-UNI-004, CLI-UNI-005, CLI-UNI-008, CLI-UNI-009, CLI-UNI-010, CLI-UNI-011, CLI-UNI-014, CLI-UNI-015, CLI-UNI-016, CLI-UNI-017, CLI-UNI-018, CLI-UNI-019, CLI-UNI-020, CLI-UNI-021
struct UniversesView: View {
    let page: UniversesPage, lighted: Int?, saw: (Int) -> Void, tap: (Tap) async -> Bool
    /// The pair that was touched, until the save shows it. Before the first universe it is only kept here.
    @State private var picked: [Item]?
    @State private var last: Item?
    @State private var says: String?
    /// The number of the universe in the middle.
    @State private var shown: Int?
    @State private var heart: Item?
    @State private var asked = false
    @State private var sending = false
    @State private var places = Places()
    @State private var lighting: Lighting?
    @State private var cheers = 0
    @SwiftUI.Environment(\.calm) private var calm
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .body) private var grown: CGFloat = 100
    private static var now: Double { Date.now.timeIntervalSinceReferenceDate }
    private var large: Bool { size.isAccessibilitySize }
    private var scale: CGFloat { max(1, grown / 100) }
    // @spec CLI-NEW-013
    private var cardHeight: CGFloat { 20 + (page.places > 2 ? 216 : 168) * scale }
    private var pair: [Item] { picked ?? page.next?.laws ?? [] }
    private var row: UniverseRow? { page.rows.first { $0.number == shown } ?? page.nearest }
    var body: some View {
        if let closed = page.closed {
            VStack(spacing: 12) { Sprite("lock", 43); Text(closed).multilineTextAlignment(.center) }.padding(.vertical, 12).frame(maxWidth: .infinity).card()
                .accessibilityElement(children: .combine).accessibilityIdentifier("hub.closed").page().frame(maxHeight: .infinity, alignment: .top)
        } else {
            GeometryReader { area in
                ScrollView {
                    VStack(spacing: 8) {
                        if large { ForEach(page.points, id: \.item) { p in line(p) } } else { star(max(page.places > 2 ? 148 : 196, area.size.height - 24 - cardHeight)) }
                        card.burst(cheers, .gold)
                    }.page()
                }.scrollBounceBehavior(.basedOnSize)
            }
            .onAppear {
                shown = page.nearest?.number; places.update(page.rows, at: Self.now)
                lighting = Lighting(lines: page.news(since: lighted), began: Self.now, calm: calm)
                if lighting == nil { saw(page.done) }
            }
            .onChange(of: page.rows) { places.update(page.rows, at: Self.now) }
            .onChange(of: page.done) { _, done in if lighting == nil { cheers += 1; saw(done) } }
            .onChange(of: page.next) { if page.begun { picked = nil } }
            .onChange(of: page.full?.number) { heart = nil; asked = false; says = nil }
            .task(id: places.ends) {
                guard let ends = places.ends else { return }
                try? await Task.sleep(for: .seconds(max(0, ends - Self.now)))
                if !Task.isCancelled { places.update(page.rows, at: Self.now) }
            }
            .task(id: lighting) {
                guard let lighting else { return }
                try? await Task.sleep(for: .seconds(max(0, lighting.began + lighting.seconds - Self.now)))
                if !Task.isCancelled { finish() }
            }
            .ask(chosen.map { "Choose \($0.name)?" } ?? "", $asked, detail: chosen.map { "\($0.gift) \($0.was) to \($0.now). It stays for good." }, detailID: "universe.question", [
                Answer("Choose", "universe.confirm") { choose() }, Answer("Cancel", "universe.cancel", .other)
            ])
        }
    }
    private func finish() { guard lighting != nil else { return }; lighting = nil; saw(page.done) }

    // MARK: The star

    private func star(_ height: CGFloat) -> some View {
        GeometryReader { g in
            let low = g.size.height < 250, label = (low ? 20 : 35) * scale, plan = StarPlan(width: g.size.width, height: g.size.height, label: label), cell = plan.cell
            ZStack {
                TimelineView(.animation(minimumInterval: 0.1, paused: lighting == nil)) { t in
                    StarLines(page: page, plan: plan, pair: page.next?.star == false && page.full == nil ? pair : [], heart: heart, dark: Set(page.late.suffix(lighting?.dark(at: t.date.timeIntervalSinceReferenceDate) ?? 0)))
                }.accessibilityHidden(true)
                middle(cell).position(x: Double(plan.columns / 2) * cell, y: Double(plan.rows / 2) * cell).allowsHitTesting(false)
                ForEach(page.points.indices, id: \.self) { i in
                    let at = plan.at(i), above = i == 0 || i == 1 || i == 5
                    if low, i % 3 != 0 {
                        // With little height the four points at the sides have their words beside them.
                        let room = g.size.width / 2 - abs((Double(at.x) + 0.5) * cell - g.size.width / 2) - Double(StarPlan.point) * cell - 8, right = i < 3
                        point(page.points[i], cell, 35 * scale, beside: right ? .trailing : .leading, room: room).position(x: (Double(at.x) + 0.5) * cell + (right ? 1 : -1) * (room + 4) / 2, y: (Double(at.y) + 0.5) * cell)
                    } else {
                        point(page.points[i], cell, label, above: above, line: low, room: plan.words).position(x: (Double(at.x) + 0.5) * cell, y: (Double(at.y) + 0.5) * cell + (above ? -label : label) / 2)
                    }
                }
            }
        }.frame(height: height).clipped().border(Color.edge, width: 2).contentShape(Rectangle()).simultaneousGesture(TapGesture().onEnded { finish() })
    }
    @ViewBuilder private func middle(_ cell: Double) -> some View {
        if page.full != nil {
            Sprite(heart.map(Art.law) ?? "star", 16 * cell, tint: heart == nil ? Color.dull : .gold)
        } else {
            WorldPicture(globe: row?.globe ?? Globe(laws: pair.map(\.rawValue), age: .dust, land: nil), cell: cell, turns: !calm)
        }
    }
    /// The point itself is drawn with the lines. Here are its symbol and its words, and they are one key.
    private func point(_ p: LawPoint, _ cell: Double, _ label: CGFloat, above: Bool = false, line: Bool = false, beside: HorizontalAlignment? = nil, room: Double = 116) -> some View {
        let side = Double(StarPlan.point * 2) * cell, dim = p.opens != nil && page.full == nil, on = p.full && page.full == nil
        let words = (line ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(alignment: beside == .trailing ? .leading : beside == .leading ? .trailing : .center, spacing: 0))) {
            Text(p.name).font(.pixel(19)).foregroundStyle(dim ? Color.dull : .ink)
            Text(p.opens.map { page.full == nil ? $0 : p.gift } ?? p.gift).font(.pixel(16)).foregroundStyle(dim ? Color.dull : .faint)
        }.lineLimit(1).minimumScaleFactor(0.6).frame(width: beside != nil ? max(44, room) : line ? 190 : max(side, room), height: label, alignment: beside == .trailing ? .leading : beside == .leading ? .trailing : .center)
        return Button { touch(p) } label: {
            (beside == nil ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 4))) {
                if above || beside == .leading { words }
                Sprite(dim ? "lock" : Art.law(p.item), 11 * cell, tint: dim ? Color.dull : on ? .shade : mark(p) ?? .ink)
                    .frame(width: side, height: side)
                    .overlay(alignment: .bottomTrailing) { if on { Text("×2").tag() } }
                    .overlay(alignment: .topTrailing) { if p.hearts > 0 { HStack(spacing: 1) { Sprite("star", 16); Text("\(p.hearts)").font(.pixel(16)).foregroundStyle(Color.gold) }.offset(x: 10, y: -2) } }
                if !above, beside != .leading { words }
            }.frame(width: line ? side : nil).contentShape(Rectangle())
        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(selected(p) ? [.isButton, .isSelected] : .isButton).accessibilityLabel(p.spoken)
            .accessibilitySortPriority(Double(page.points.count - (page.points.firstIndex(of: p) ?? 0))).accessibilityIdentifier("universe.point." + p.item.rawValue)
    }
    private func selected(_ p: LawPoint) -> Bool { page.full != nil ? heart == p.item : page.next?.star == false && pair.contains(p.item) }
    private func mark(_ p: LawPoint) -> Color? { selected(p) ? .gold : p.runs && page.full == nil ? .sea : nil }
    /// At the largest text sizes the star is a list.
    private func line(_ p: LawPoint) -> some View {
        let dim = p.opens != nil && page.full == nil, one = page.full?.hearts.first { $0.item == p.item }
        return Button { touch(p) } label: {
            HStack(spacing: 12) {
                Sprite(dim ? "lock" : Art.law(p.item), 32, tint: dim ? Color.dull : mark(p) ?? .ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.pixel(24))
                    Text(one.map { "\($0.gift) \($0.was) to \($0.now)" } ?? p.opens.map { "Opens with " + $0 } ?? "\(p.gift) · \(p.done) of \(NetworksCatalog.Universes.own)").font(.pixel(19)).foregroundStyle(Color.faint)
                }
                Spacer(minLength: 0)
            }.padding(8).frame(maxWidth: .infinity, alignment: .leading).background(selected(p) ? Color.raised : .deck).border(selected(p) ? Color.gold : .edge, width: 2).contentShape(Rectangle())
        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(selected(p) ? [.isButton, .isSelected] : .isButton).accessibilityLabel(p.spoken).accessibilityIdentifier("universe.point." + p.item.rawValue)
    }
    // @spec CLI-UNI-008, CLI-UNI-009
    private func touch(_ p: LawPoint) {
        finish()
        if page.full != nil { heart = p.item; return }
        let t = page.touch(p.item, after: last, pair: pair)
        last = p.item; says = t.text
        guard let new = t.pair, let next = page.next else { return }
        picked = new
        if page.begun { Task { if !(await tap(.universe(new, number: next.number))) { picked = nil } } }
    }

    // MARK: The card

    private var card: some View {
        VStack(spacing: 4) {
            if let full = page.full { choice(full) } else if !page.begun { first } else {
                ForEach(places.spots, id: \.row.number) { running($0) }
                if let more = page.more { waiting("Opens with " + more) }
                if let next = page.next { following(next) }
                Spacer(minLength: 0)
                Text(says ?? row.map { "“\($0.words)”" } ?? "").font(.pixel(19)).foregroundStyle(says == nil ? Color.sea : .faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, minHeight: 22 * scale).accessibilityIdentifier("universe.line")
            }
        }.padding(10).frame(maxWidth: .infinity).frame(height: large ? nil : cardHeight).background(Color.deck).border(page.full != nil || !page.begun ? Color.gold : .edge, width: 2)
            .accessibilityElement(children: .contain).accessibilityIdentifier("universe.card")
    }
    /// Two lines beside a small picture. Every row of the card has this form, so nothing moves when one follows another.
    private func entry<V: View>(_ name: String, _ text: String, _ hue: Color = .faint, @ViewBuilder _ picture: () -> V) -> some View {
        HStack(spacing: 8) {
            picture().frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 0) { Text(name).font(.pixel(21)); Text(text).font(.pixel(18)).foregroundStyle(hue) }.lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }.padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 44 * scale, maxHeight: large ? nil : 44 * scale)
    }
    private func running(_ spot: Places.Spot) -> some View {
        let r = spot.row, over = spot.ended != nil, mine = r.number == row?.number
        return Button { shown = r.number; says = nil } label: {
            entry(r.name, over ? r.factor : r.text, over ? .gold : .ink) { WorldPicture(globe: r.globe, cell: 3, turns: false, small: true) }
                // The row is its own bar for the present age.
                // @spec CLI-UNI-005
                .background(alignment: .leading) { GeometryReader { g in ZStack(alignment: .leading) { Color.raised; Color(hex: 0x1f5f58).frame(width: g.size.width * (over ? 1 : r.share)) } } }
                .border(mine && !over ? Color.ink : over ? .gold : .shade, width: 2).contentShape(Rectangle())
        }.buttonStyle(Quiet()).disabled(over).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton)
            .accessibilityLabel(over ? "\(Words.list(r.laws.map(\.name))). Complete. \(r.factor)" : r.spoken).accessibilityIdentifier("universe.row.\(places.spots.firstIndex(of: spot) ?? 0)")
    }
    private func waiting(_ text: String) -> some View {
        HStack(spacing: 8) { Sprite("lock", 21, tint: .dull).frame(width: 36); Text(text).font(.pixel(20)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6); Spacer(minLength: 0) }
            .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 44 * scale, maxHeight: large ? nil : 44 * scale).background(Color.closed).border(Color.dim, width: 2)
            .accessibilityElement(children: .combine).accessibilityIdentifier("universe.place")
    }
    private func following(_ n: NextUniverse) -> some View {
        Group {
            if n.star { entry("Next star", "Begins when this one is full") { Sprite("star", 26, tint: .gold) } } else {
                entry(pair.compactMap { i in page.points.first { $0.item == i }?.name }.joined(separator: " + "), "Up next · " + n.factor, .gold) { HStack(spacing: 2) { ForEach(pair, id: \.self) { Sprite(Art.law($0), 16, tint: .gold) } } }
            }
        }.overlay { Rectangle().strokeBorder(n.star ? Color.edge : .gold, style: .init(lineWidth: 2, dash: [6, 4])) }
            .accessibilityElement(children: .combine).accessibilityIdentifier("universe.next")
    }
    // @spec CLI-UNI-010
    private var first: some View {
        VStack(spacing: 6) {
            Text("A small world with its own people. Your Operations make it grow.").font(.pixel(21)).multilineTextAlignment(.center).lineLimit(large ? nil : 2).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Text(pair.compactMap { i in page.points.first { $0.item == i }?.name }.joined(separator: " + ") + " · " + (page.next?.factor ?? "")).font(.pixel(20)).foregroundStyle(Color.gold).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).accessibilityIdentifier("universe.next")
            Button { begin() } label: { Text("Start universe").lineLimit(1) }.buttonStyle(ArcadeKey(wide: true)).disabled(sending || page.next == nil).accessibilityIdentifier("universe.start")
            Text(says ?? "“\(Words.world(pair.map(\.rawValue), .dust))”").font(.pixel(19)).foregroundStyle(says == nil ? Color.sea : .faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).accessibilityIdentifier("universe.line")
        }
    }
    private func begin() {
        guard !sending, let next = page.next else { return }
        let chosen = pair
        sending = true
        Task { if await tap(.universe(chosen, number: next.number)) { cheers += 1; says = nil; Knock.reward() }; sending = false }
    }

    // MARK: A full star

    private var chosen: Heart? { page.full?.hearts.first { $0.item == heart } }
    // @spec CLI-UNI-014
    private func choice(_ full: FullStar) -> some View {
        VStack(spacing: 6) {
            Ends { Text("Star \(full.number) is full").font(.pixel(27)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader) } end: { Text(full.factor).foregroundStyle(Color.sea) }
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(chosen.map { "\($0.name) · \($0.gift) \($0.was) to \($0.now)" } ?? "Touch one to make it stronger for good").font(.pixel(21)).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(chosen?.spoken ?? "Touch one to make it stronger for good").accessibilityIdentifier("universe.gift")
            Spacer(minLength: 0)
            Button { asked = true } label: { Text(chosen.map { "Choose " + $0.name } ?? "Choose one").lineLimit(1).minimumScaleFactor(0.6) }.buttonStyle(ArcadeKey(wide: true)).disabled(chosen == nil || sending).accessibilityIdentifier("universe.choose")
            Text(row.map { "\($0.name) · \($0.text)" } ?? "").font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).frame(minHeight: 20 * scale).accessibilityIdentifier("universe.meanwhile")
        }
    }
    // @spec CLI-UNI-015, CLI-UNI-016
    private func choose() {
        guard !sending, let full = page.full, let one = chosen else { return }
        sending = true
        Task { if await tap(.heart(one.item, star: full.number)) { cheers += 1; Knock.reward() }; sending = false }
    }
}
/// The sky, the lines and the points, drawn in whole cells. Each kind of line has its own thickness and pattern.
// @spec CLI-UNI-002, CLI-UNI-003
struct StarLines: View {
    let page: UniversesPage, plan: StarPlan, pair: [Item], heart: Item?, dark: Set<Int>
    var body: some View {
        Canvas { c, size in
            let cell = plan.cell, sky = Color(hex: Globe.colors(page.land?.rawValue).sky)
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(sky))
            func fill(_ cells: [(Int, Int)], _ side: Int, _ color: Color) {
                var path = Path(); for (x, y) in cells { path.addRect(CGRect(x: Double(x) * cell, y: Double(y) * cell, width: Double(side) * cell, height: Double(side) * cell)) }
                c.fill(path, with: .color(color))
            }
            for shade in [Color.dim, .dull] { fill((0..<70).filter { ($0 % 5 == 0) == (shade == .dull) }.map { ($0 * 7919 % 997 * plan.columns / 997, $0 * 6101 % 991 * plan.rows / 991) }, 1, shade) }
            func way(_ line: StarLine) -> [(Int, Int)] {
                let a = plan.at(line.from), b = plan.at(line.to), n = max(1, abs(b.x - a.x), abs(b.y - a.y))
                return (0...n).map { (a.x + Int((Double((b.x - a.x) * $0) / Double(n)).rounded()), a.y + Int((Double((b.y - a.y) * $0) / Double(n)).rounded())) }
            }
            let next = pair.compactMap { item in page.points.firstIndex { $0.item == item } }.sorted()
            for (i, line) in page.lines.enumerated() where [line.from, line.to] != next || line.look != .open {
                let cells = way(line)
                switch line.look {
                case .complete where !dark.contains(i): fill(cells.map { ($0.0 + 1, $0.1) }, 1, Color(hex: 0xa99fd0)); fill(cells, 1, .ink)
                case .open, .complete: fill(cells.enumerated().filter { $0.offset % 4 == 0 }.map(\.element), 1, Color(hex: 0x7d74a0))
                case .runs(let share):
                    fill(cells.enumerated().filter { $0.offset % 2 == 0 }.map(\.element), 1, Color(hex: 0x2f7a68)); fill(Array(cells.prefix(Int(Double(cells.count) * share))), 2, .sea)
                }
            }
            if next.count == 2 { fill(way(StarLine(from: next[0], to: next[1], look: .open)).enumerated().filter { $0.offset % 6 < 3 }.map(\.element), 2, .gold) }
            func disc(_ x: Int, _ y: Int, _ r: Int, _ color: Color) {
                var path = Path()
                for j in -r...r { let half = Int((Double(r * r - j * j) + Double(r) * 0.6).squareRoot()); path.addRect(CGRect(x: Double(x - half) * cell, y: Double(y + j) * cell, width: Double(half * 2 + 1) * cell, height: cell)) }
                c.fill(path, with: .color(color))
            }
            let x = plan.columns / 2, y = plan.rows / 2
            disc(x, y, page.full == nil ? 19 : 21, page.full == nil ? sky : .gold); if page.full != nil { disc(x, y, 19, sky) }
            for (i, p) in page.points.enumerated() {
                let at = plan.at(i), closed = p.opens != nil && page.full == nil, on = p.full && page.full == nil, marked = page.full != nil ? heart == p.item : pair.contains(p.item)
                let hue: Color = marked ? .gold : p.runs && page.full == nil ? .sea : closed ? .dull : .ink
                disc(at.x, at.y, StarPlan.point, sky)
                if closed {
                    fill((0..<44).filter { $0 % 4 < 2 }.map { k in let a = Double(k) / 44 * 2 * .pi; return (at.x + Int((cos(a) * 10).rounded()), at.y + Int((sin(a) * 10).rounded())) }, 1, hue)
                } else {
                    disc(at.x, at.y, 10, hue); disc(at.x, at.y, marked || p.runs ? 8 : 9, sky)
                    if on { disc(at.x, at.y, 7, .ink) }
                }
            }
        }.accessibilityIgnoresInvertColors()
    }
}
/// A world in whole pixels. It turns slowly, one column of its land at a time.
// @spec CLI-UNI-012, CLI-UNI-019
struct WorldPicture: View {
    let globe: Globe, cell: Double, turns: Bool
    var small = false
    var body: some View {
        let side = Double(small ? Globe.side / 4 : Globe.side) * cell
        TimelineView(.periodic(from: .distantPast, by: turns ? 0.5 : 3600)) { t in
            Image(uiImage: Self.image(globe, turns ? Int(t.date.timeIntervalSinceReferenceDate * 2) % Globe.turns : 0, small)).resizable().interpolation(.none).frame(width: side, height: side)
        }.accessibilityHidden(true).accessibilityIgnoresInvertColors()
    }
    private struct Key: Hashable { let globe: Globe, turn: Int, small: Bool }
    @MainActor private static var made: [Key: UIImage] = [:]
    @MainActor static func image(_ globe: Globe, _ turn: Int, _ small: Bool) -> UIImage {
        let key = Key(globe: globe, turn: turn, small: small)
        if let image = made[key] { return image }
        if made.count > 400 { made = [:] }
        let pixels = small ? globe.small(turn: turn) : globe.pixels(turn: turn), side = small ? Globe.side / 4 : Globe.side
        let data = pixels.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
                                  // Each pixel is one number with its opacity in the highest byte, which stands last in memory.
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return UIImage() }
        let out = UIImage(cgImage: image); made[key] = out; return out
    }
}
#endif
