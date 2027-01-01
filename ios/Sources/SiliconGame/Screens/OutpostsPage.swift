#if os(iOS)
import SwiftUI

/// The map of the five places with a card for the chosen one, or the choice of a leader. The page fits every phone at default text size.
// @spec CLI-POST-001, CLI-POST-002, CLI-POST-003, CLI-POST-004, CLI-POST-005, CLI-POST-009, CLI-POST-010, CLI-POST-011, CLI-POST-012, CLI-POST-014, CLI-POST-017, CLI-POST-018
struct OutpostsView: View {
    let page: OutpostsPage, shown: [String: Int], saw: (Item, Int) -> Void
    /// The place whose leader is being chosen. The arrow of the Hub leads back from there first.
    @Binding var asking: Item?
    let tap: (Tap) async -> Bool
    @State private var chosen: Item?
    @State private var leader: Item?
    @State private var sending = false
    @State private var sent = 0
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    /// How much larger than by default the text stands, so that the card always keeps one height.
    @ScaledMetric(relativeTo: .body) private var grown: CGFloat = 100
    private var large: Bool { size.isAccessibilitySize }
    private var place: OutpostPlace? { page.places.first { $0.item == chosen ?? page.first } }
    var body: some View {
        if let closed = page.closed {
            VStack(spacing: 12) { Sprite("lock", 43); Text(closed).multilineTextAlignment(.center) }.padding(.vertical, 12).frame(maxWidth: .infinity).card()
                .accessibilityElement(children: .combine).accessibilityIdentifier("hub.closed").page().frame(maxHeight: .infinity, alignment: .top)
        } else {
            GeometryReader { area in
                ScrollView {
                    Group {
                        if let asking, let sheet = page.leaders(for: asking) { choice(sheet) } else { map(area.size.height - 16) }
                    }.page()
                }.scrollBounceBehavior(.basedOnSize)
            }
            // The place that waits is chosen when the page opens, and it stays while the player looks at it.
            .onAppear { if chosen == nil { chosen = page.first } }
            .onChange(of: page.leaders(for: asking ?? Item("")) == nil) { _, gone in if gone { asking = nil } }
        }
    }

    // MARK: The map

    private var cardHeight: CGFloat { 132 + 98 * max(1, grown / 100) }
    @ViewBuilder private func map(_ height: CGFloat) -> some View {
        VStack(spacing: 8) {
            if large { ForEach(page.places, id: \.item) { p in row(p) } } else {
                // Larger where there is room. A row of a small phone still leaves 44 points around every place.
                let tall = max(page.home.isEmpty ? 196 : 176, height - cardHeight - 8 - (page.home.isEmpty ? 0 : 28 * max(1, grown / 100))), k = min(1.35, max(1, tall / 200))
                GeometryReader { g in
                    ZStack {
                        Sky(page: page, k: k).accessibilityHidden(true)
                        ForEach(page.places.indices, id: \.self) { i in spot(page.places[i], k).position(Route.at(i, g.size, k)) }
                    }
                }.frame(height: tall).background(Color(hex: 0x0b0a1c)).border(Color.edge, width: 2)
            }
            // @spec CLI-NEW-012
            if !page.home.isEmpty {
                HStack(spacing: 4) {
                    Text("At home"); ForEach(page.home, id: \.item) { Sprite(Art.face($0.item, small: true), 16) }; Spacer(minLength: 4); Text("\(page.share) each").foregroundStyle(Color.faint)
                }.font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6).frame(minHeight: 20).padding(.horizontal, 4)
                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel("At home: \(Words.list(page.home.map(\.name))). Each gives \(page.share) of what a leader gives.").accessibilityIdentifier("outposts.home")
            }
            if let place { detail(place).burst(sent, .gold) }
        }
    }
    /// One place on the route. Its ring has a mark for every stage.
    private func spot(_ p: OutpostPlace, _ k: CGFloat) -> some View {
        let mine = p.item == place?.item
        return Button { chosen = p.item } label: {
            VStack(spacing: 0) {
                ZStack {
                    Ring(marks: page.marks(p), stages: page.stages, k: k)
                    Sprite(Art.place(p.item), 40 * k).saturation(p.standing == .later ? 0 : 1).opacity(p.standing == .later ? 0.35 : p.standing == .open ? 0.75 : 1)
                    if p.standing == .later { Sprite("lock", 16, tint: .faint) }
                }.frame(width: 76 * k, height: 76 * k)
                HStack(spacing: 3) {
                    if let who = p.post?.leader { Sprite(Art.face(who.item, small: true), 12) }
                    Text(p.name).font(.pixel(18)).foregroundStyle(p.standing == .later ? Color.dull : .ink).lineLimit(1).minimumScaleFactor(0.6)
                    if page.complete(p) { Sprite("check", 14) }
                }.frame(height: 20)
            }.frame(width: 76 * k + 6, height: 76 * k + 22).overlay { if mine { Rectangle().strokeBorder(Color.ink, lineWidth: 2) } }.contentShape(Rectangle())
        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton).accessibilityLabel(p.spoken)
            .accessibilitySortPriority(Double(page.places.count - (page.places.firstIndex(of: p) ?? 0))).accessibilityIdentifier("outpost.place." + p.item.rawValue)
    }
    /// At the largest text sizes the route is a list.
    private func row(_ p: OutpostPlace) -> some View {
        let mine = p.item == place?.item
        return Button { chosen = p.item } label: {
            HStack(spacing: 12) {
                Sprite(Art.place(p.item), 48).saturation(p.standing == .later ? 0 : 1).opacity(p.standing == .later ? 0.35 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.pixel(24))
                    Text(p.post.map { "\($0.stageName), \(page.marks(p).later ?? $0.climbed + 1) of \(page.stages)" } ?? (p.standing == .open ? "Can be opened" : p.opens)).font(.pixel(19)).foregroundStyle(Color.faint)
                }
                Spacer(minLength: 0)
            }.padding(8).frame(maxWidth: .infinity, alignment: .leading).background(mine ? Color.raised : .deck).border(mine ? Color.ink : .edge, width: 2).contentShape(Rectangle())
        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton).accessibilityLabel(p.spoken).accessibilityIdentifier("outpost.place." + p.item.rawValue)
    }

    // MARK: The card

    private func detail(_ p: OutpostPlace) -> some View {
        Group {
            if let post = p.post { growing(p, post) } else if p.standing == .open { open(p) } else {
                VStack(spacing: 10) { Sprite("lock", 32, tint: .faint); Text(p.name).font(.pixel(28)); Text("Opens with " + p.opens).font(.pixel(21)).foregroundStyle(Color.faint) }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .combine)
            }
        }.padding(10).frame(maxWidth: .infinity).frame(height: large ? nil : cardHeight).background(Color.deck).border(p.standing == .later ? Color.edge : .gold, width: 2)
            .accessibilityElement(children: .contain).accessibilityIdentifier("outpost.card")
    }
    private func open(_ p: OutpostPlace) -> some View {
        VStack(spacing: 8) {
            beside {
                StageImage(stage: .transistor, width: 132).opacity(0.45).overlay { Rectangle().strokeBorder(Color.dull, style: .init(lineWidth: 2, dash: [6, 4])) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(p.name).font(.pixel(28))
                    Text("A small copy of your machine. It grows by itself.").font(.pixel(21)).foregroundStyle(Color.faint).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            Button { ask(p) } label: { Text("Open " + p.called).lineLimit(1).minimumScaleFactor(0.6) }.buttonStyle(ArcadeKey(wide: true)).accessibilityIdentifier("outpost.open")
        }
    }
    private func growing(_ p: OutpostPlace, _ post: Outpost) -> some View {
        VStack(spacing: 6) {
            beside {
                LivingPicture(post: post, stages: page.stages, from: shown[p.item.rawValue]) { saw(p.item, $0) }.id(p.item)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Sprite(Art.face(post.leader.item), 24); Text(post.leader.name); Spacer(minLength: 0)
                        Text(post.layer > 1 ? "\(p.name) · Layer \(post.layer)" : p.name).foregroundStyle(Color.faint)
                    }.font(.pixel(19)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(post.stageName).font(.pixel(28)).lineLimit(large ? nil : 1).minimumScaleFactor(0.5)
                    // @spec CLI-POST-009
                    Text(post.next.map { "\($0) · \(span(post.seconds ?? 0)) at most" } ?? "Complete").font(.pixel(18)).foregroundStyle(post.next == nil ? Color.sea : .faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.5)
                    Meter(share: post.share).opacity(post.next == nil ? 0 : 1)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(p.spoken).accessibilityIdentifier("outpost.now")
            Spacer(minLength: 0)
            Ends {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) { Text("Production"); Text(post.factor).foregroundStyle(Color.sea).contentTransition(.identity).accessibilityIdentifier("outpost.factor") }
                    // What a leader adds to production stands beside the outpost's own factor.
                    Text(post.adds)
                }.font(.pixel(21)).lineLimit(1).minimumScaleFactor(0.6)
            } end: {
                if page.change { Button { ask(p) } label: { Text("Change leader").lineLimit(1).fixedSize() }.buttonStyle(ArcadeKey(filled: false)).accessibilityIdentifier("outpost.change") }
            }.frame(minHeight: 46)
            Text("“\(post.line)”").font(.pixel(19)).foregroundStyle(Color.mate(post.leader.item)).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).frame(maxWidth: .infinity).accessibilityIdentifier("outpost.line")
        }
    }
    private func beside<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))) { content() }
            // Text that may shrink would do so for a height that is not asked of it.
            .fixedSize(horizontal: false, vertical: true)
    }
    private func ask(_ p: OutpostPlace) { leader = page.leaders(for: p.item)?.first; asking = p.item }

    // MARK: The leader

    // @spec CLI-POST-010
    private func choice(_ sheet: LeaderPage) -> some View {
        let faces = Array(sheet.cards.enumerated()), half = (faces.count + 1) / 2, card = sheet.cards.first { $0.face.item == leader } ?? sheet.cards.first
        return VStack(spacing: 8) {
            Text(sheet.question).font(.pixel(27)).multilineTextAlignment(.center).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader).accessibilityIdentifier("leader.question")
            VStack(spacing: 4) {
                if large {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) { ForEach(faces, id: \.offset) { face($1, card) } }
                } else {
                    HStack(spacing: 4) { ForEach(faces.prefix(half), id: \.offset) { face($1, card) } }
                    HStack(spacing: 4) { ForEach(faces.dropFirst(half), id: \.offset) { face($1, card) } }.padding(.horizontal, 28)
                }
            }
            if let card { explain(card) }
        }
    }
    private func face(_ c: LeaderCard, _ now: LeaderCard?) -> some View {
        let mine = c.face == now?.face
        return Button { leader = c.face.item } label: {
            VStack(spacing: 1) { Sprite(Art.face(c.face.item), 48); Text(c.face.name).font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6) }
                .padding(4).frame(maxWidth: .infinity, minHeight: 76).background(mine ? Color.raised : .clear).border(mine ? Color.mate(c.face.item) : .clear, width: 2)
                .overlay(alignment: .topTrailing) { if let there = c.leads { Sprite(Art.place(there.item, small: true), 18).padding(2).background(Color.shade) } }
                .contentShape(Rectangle())
        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton).accessibilityLabel(c.spoken).accessibilityIdentifier("leader." + c.face.item.rawValue)
    }
    // @spec CLI-POST-011, CLI-POST-012
    private func explain(_ c: LeaderCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Sprite(Art.face(c.face.item), 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.face.name).font(.pixel(28))
                    Text(c.note).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
                }
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 4) {
                if c.changes.isEmpty {
                    Text(c.now).font(.pixel(23)); if let later = c.later { Text(later).font(.pixel(23)).foregroundStyle(Color.sea) }
                } else {
                    ForEach(c.changes, id: \.place.item) { x in
                        HStack(spacing: 6) { Sprite(Art.place(x.place.item, small: true), 18); Text(x.was).foregroundStyle(Color.faint); Sprite("arrow", 14); Text(x.now).foregroundStyle(Color.sea) }.font(.pixel(20)).lineLimit(1).minimumScaleFactor(0.5)
                    }
                }
            }.frame(maxWidth: .infinity, minHeight: 54 * max(1, grown / 100), alignment: .leading)
            // Its place stays, so nothing moves from one face to the next.
            if c.key == nil { key(c).hidden() } else { key(c) }
        }.card(.mate(c.face.item)).accessibilityElement(children: .contain).accessibilityIdentifier("leader.card")
    }
    private func key(_ c: LeaderCard) -> some View {
        Button { send(c) } label: {
            HStack(spacing: 6) { Text(c.key ?? "Send").lineLimit(1).minimumScaleFactor(0.6); if let cost = c.cost { Text("\(cost)"); Sprite("gem", 16) } }
        }.buttonStyle(ArcadeKey(wide: true)).disabled(c.tap == nil || sending)
            .accessibilityLabel((c.key ?? "") + (c.cost.map { " for " + Words.insights($0) } ?? "")).accessibilityIdentifier("leader.send")
    }
    private func send(_ c: LeaderCard) {
        guard let t = c.tap, !sending else { return }
        sending = true
        Task {
            if await tap(t) { chosen = asking ?? chosen; asking = nil; sent += 1; Knock.reward() }
            sending = false
        }
    }
}
/// Where the five places stand on the map.
// @spec CLI-POST-001
private enum Route {
    static func at(_ i: Int, _ size: CGSize, _ k: Double) -> CGPoint {
        let edge = 38 * k + 8, x = edge + (Double(size.width) - 2 * edge) * Double(i) / 4, y = 38 * k + 16
        return CGPoint(x: x, y: i % 2 == 0 ? y : Double(size.height) - y)
    }
}
/// The sky with the way between the places. It is solid as far as there are outposts, dashed to a place that can be opened, and faint after that.
private struct Sky: View {
    let page: OutpostsPage, k: Double
    var body: some View {
        Canvas { c, size in
            for i in 0..<60 {
                // The same few stars on every phone.
                let x = Double(i * 7919 % 997) / 997 * size.width, y = Double(i * 6101 % 991) / 991 * size.height, side = i % 9 == 0 ? 3.0 : 2
                c.fill(Path(CGRect(x: x.rounded(), y: y.rounded(), width: side, height: side)), with: .color(i % 4 == 0 ? .dull : .dim))
            }
            for i in page.places.indices.dropFirst() {
                let a = Route.at(i - 1, size, k), b = Route.at(i, size, k), next = page.places[i].standing
                // The way leaves an upper place below its name and a lower one above its ring.
                let above = i % 2 == 1 ? a : b, below = i % 2 == 1 ? b : a, top = above.y + 38 * k + 14, end = below.y - 38 * k - 14, long = below.y - above.y
                guard end > top, long > 0 else { continue }
                let n = max(1, Int(hypot((below.x - above.x) * (end - top) / long, end - top) / 4))
                for step in 0...n where next == .grows || step % 3 != 2 {
                    let y = top + (end - top) * Double(step) / Double(n), x = above.x + (below.x - above.x) * (y - above.y) / long
                    c.fill(Path(CGRect(x: (x / 2).rounded() * 2 - 2, y: (y / 2).rounded() * 2 - 2, width: 4, height: 4)), with: .color(next == .grows ? .faint : next == .open ? .gold : .dim))
                }
            }
        }
    }
}
/// One mark for every stage, and from the second layer on a second ring for the layer that grows.
// @spec CLI-POST-001, CLI-POST-002
private struct Ring: View {
    let marks: (first: Int, later: Int?), stages: Int, k: Double
    var body: some View {
        Canvas { c, size in
            func ring(_ radius: Double, _ side: Double, _ reached: Int, next: Bool) {
                for i in 0..<stages {
                    let a = Double(i) / Double(stages) * 2 * .pi - .pi / 2, x = size.width / 2 + radius * cos(a), y = size.height / 2 + radius * sin(a)
                    c.fill(Path(CGRect(x: (x - side / 2).rounded(), y: (y - side / 2).rounded(), width: side, height: side)), with: .color(i < reached ? .ink : i == reached && next ? .gold : .edge))
                }
            }
            ring(28 * k, 5, marks.first, next: marks.later == nil && marks.first > 0)
            if let later = marks.later { ring(35 * k, 4, later, next: true) }
        }.accessibilityHidden(true)
    }
}
/// A finished machine of one stage.
struct StageImage: View {
    let stage: MachineStage, width: CGFloat
    @SwiftUI.Environment(\.displayScale) private var scale
    var body: some View {
        Image(uiImage: Drawing.of(stage, width: width, scale: scale)).resizable().frame(width: width, height: width * Picture.height / Picture.width).accessibilityHidden(true).accessibilityIgnoresInvertColors()
    }
}
/// The picture of an outpost. Whatever it has reached since this device last showed it passes by once, and a touch ends that.
// @spec CLI-POST-005, CLI-POST-006, CLI-POST-007, CLI-POST-008, CLI-POST-019
private struct LivingPicture: View {
    let post: Outpost, stages: Int, from: Int?, saw: (Int) -> Void
    @State private var way: Passage?
    @SwiftUI.Environment(\.calm) private var calm
    @SwiftUI.Environment(\.displayScale) private var scale
    private let width = 132.0
    private static var now: Double { Date.now.timeIntervalSinceReferenceDate }
    var body: some View {
        ZStack {
            if let way {
                TimelineView(.animation) { t in moment(way.at(t.date.timeIntervalSinceReferenceDate)) }
            } else { StageImage(stage: post.stage, width: width) }
        }.frame(width: width, height: width * Picture.height / Picture.width).clipped().border(Color.edge, width: 2).contentShape(Rectangle())
            .onTapGesture { finish() }
            .onAppear { pass(from: from ?? post.climbed) }
            .onChange(of: post.climbed) { was, _ in pass(from: way.map { $0.at(Self.now).outer } ?? was) }
            .task(id: way) {
                guard let way else { return }
                try? await Task.sleep(for: .seconds(max(0, way.ends - Self.now)))
                if !Task.isCancelled { finish() }
            }
    }
    private func pass(from old: Int) {
        way = Passage(from: old, to: post.climbed, began: Self.now, stages: stages, calm: calm)
        if way == nil, from != post.climbed { saw(post.climbed) }
    }
    private func finish() { guard way != nil else { return }; way = nil; saw(post.climbed) }
    private func moment(_ m: Passage.Moment) -> some View {
        Canvas(opaque: true) { c, size in
            let unit = size.width / Picture.width, most = Picture.width / m.home.width, near = most > 1 ? (m.scale - 1) / (most - 1) : 0, x = -m.home.x * unit * m.scale * near, y = -m.home.y * unit * m.scale * near
            let all = MachineStage.allCases
            c.draw(Image(uiImage: Drawing.of(all[m.outer % stages], width: width, scale: scale)), in: CGRect(x: x, y: y, width: size.width * m.scale, height: size.height * m.scale))
            // The old machine stays sharp inside the new one.
            if let inner = m.inner {
                let f = unit * m.scale
                c.draw(Image(uiImage: Drawing.of(all[inner % stages], width: width, scale: scale)), in: CGRect(x: x + m.home.x * f, y: y + m.home.y * f, width: m.home.width * f, height: m.home.height * f))
            }
        }.accessibilityHidden(true).accessibilityIgnoresInvertColors()
    }
}
#endif
