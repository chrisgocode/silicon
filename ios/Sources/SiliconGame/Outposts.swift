import Foundation

// The outposts as plain data. The engine gives the factors, the leader's points and the times, and the catalog the names and prices.

/// What a companion adds for each stage of the outpost that it leads, in points.
public struct Lead: Sendable, Equatable { public var face: Face, about: String, each: Int }
extension Lead {
    // @spec CLI-POST-010
    func adds(_ stages: Int) -> String { "\(about) +\(Words.percent(Words.tidy(each * stages)))" }
}
/// One of the five places. `opens` is the stage that opens it, and `cost` its price in Insights while it has no outpost.
public struct OutpostPlace: Sendable, Equatable {
    public enum Standing: Sendable, Equatable { case later, open, grows }
    /// `called` is the name within a sentence, such as "the Moon".
    public var item: Item, name: String, called: String, standing: Standing, opens: String, cost: Int, payable = false, spoken: String, post: Outpost? = nil
    var face: Face { Face(item: item, name: name) }
}
/// A copy of the machine that passes through every stage by itself. `climbed` counts its climbs in all layers.
public struct Outpost: Sendable, Equatable {
    public var leader: Face, climbed: Int, layer: Int, stage: MachineStage, stageName: String
    /// The stage that comes next, the longest time until then and the share of the way that is done. Missing once it has finished for now.
    public var next: String? = nil, seconds: Int? = nil, share = 1.0
    /// Its factor for production, what its leader adds, and its words.
    public var factor: String, adds: String, line: String
}
/// What sending a companion changes at one place.
public struct LeaderChange: Sendable, Equatable { public var place: Face, was: String, now: String }
/// A companion on the page that asks for a leader.
public struct LeaderCard: Sendable, Equatable {
    public var face: Face
    /// Where it leads already.
    public var leads: OutpostPlace?
    /// What it adds, for a new outpost now and with the last stage.
    public var now: String, later: String?
    public var changes: [LeaderChange] = [], tap: Tap? = nil, key: String? = nil, cost: Int? = nil, note: String, spoken: String
}
public struct LeaderPage: Sendable, Equatable { public var place: OutpostPlace, question: String, cards: [LeaderCard], first: Item? }
/// `closed` says in one sentence what outposts are and what opens them.
public struct OutpostsPage: Sendable, Equatable {
    public var closed: String? = nil, places: [OutpostPlace] = [], stages = 20
    /// Whether one leader can be changed, and what every companion that is here adds.
    public var change = false, leads: [Lead] = [], insights = 0
    /// From rule 10 on, with the skill for it: who leads nothing, and the share of a leader that each of them gives.
    public var home: [Face] = [], share = ""
}
extension OutpostsPage {
    /// The first place that can be opened and paid.
    // @spec CLI-HUB-008, CLI-HUB-014
    var ready: OutpostPlace? { places.first { $0.standing == .open && $0.payable } }
    /// The outpost that reaches its next stage first.
    var nearest: OutpostPlace? { places.filter { $0.post?.seconds != nil }.min { $0.post!.seconds! < $1.post!.seconds! } }
    /// The place to show when the page opens.
    public var first: Item? { (ready ?? nearest ?? places.last { $0.post != nil } ?? places.first)?.item }
    /// Whether it is finished for now.
    public func complete(_ p: OutpostPlace) -> Bool { p.post != nil && p.post?.seconds == nil }
    /// The marks of the first layer that are reached, and those of a later layer in a ring of their own.
    // @spec CLI-POST-001, CLI-POST-002
    public func marks(_ p: OutpostPlace) -> (first: Int, later: Int?) {
        guard let post = p.post else { return (0, nil) }
        return post.layer > 1 ? (stages, post.climbed % stages + 1) : (post.climbed + 1, nil)
    }
    // @spec CLI-POST-010, CLI-POST-011, CLI-POST-012
    public func leaders(for item: Item) -> LeaderPage? {
        guard let place = places.first(where: { $0.item == item }), place.standing == .open || place.post != nil && change else { return nil }
        let own = leads.first { $0.face == place.post?.leader }
        let cards = leads.map { lead -> LeaderCard in
            let home = places.first { $0.post?.leader == lead.face }
            guard let post = place.post, let own else {
                let last = lead.each * stages, name = lead.face.name, now = "\(lead.adds(1)) now", later = "+\(Words.percent(Words.tidy(last))) when finished"
                let note = home.map { "\(name) leads \($0.called)" } ?? (place.payable ? "Still helps at home" : "Needs \(Words.insights(place.cost - insights)) more")
                return LeaderCard(face: lead.face, leads: home, now: now, later: later, tap: home == nil && place.payable ? .openOutpost(place.item, leader: lead.face.item, quoted: place.cost) : nil, key: home == nil ? "Send \(name)" : nil, cost: home == nil ? place.cost : nil,
                    note: note, spoken: "\(name). \(now), \(later). \(note).")
            }
            let stages = post.climbed + 1, here = home?.item == place.item
            var changes: [LeaderChange] = []
            if !here {
                changes.append(.init(place: place.face, was: own.adds(stages), now: lead.adds(stages)))
                if let home, let there = home.post { changes.append(.init(place: home.face, was: lead.adds(there.climbed + 1), now: own.adds(there.climbed + 1))) }
            }
            let note = here ? "\(lead.face.name) leads \(place.called)" : home.map { "\(lead.face.name) leads \($0.called)" } ?? "Still helps at home"
            return LeaderCard(face: lead.face, leads: home, now: lead.adds(stages), later: nil, changes: changes, tap: here ? nil : .leadOutpost(place.item, leader: lead.face.item, instead: own.face.item, from: home?.item), key: here ? nil : home == nil ? "Send \(lead.face.name)" : "Swap",
                note: note, spoken: "\(lead.face.name). " + (changes.isEmpty ? "\(lead.adds(stages))." : changes.map { "\($0.place.name): \($0.was), then \($0.now)." }.joined(separator: " ")) + " \(note).")
        }
        // Whoever leads nothing yet and adds most to production, or else the first one who is free.
        let free = leads.filter { l in !places.contains { $0.post?.leader == l.face } }, first = free.filter { $0.about == Words.leads("production") }.max { $0.each < $1.each } ?? free.first
        return LeaderPage(place: place, question: "Who leads \(place.called)?", cards: cards, first: first?.face.item)
    }
}
extension Desk {
    // @spec CLI-POST-001, CLI-POST-004, CLI-POST-005, CLI-POST-009, CLI-POST-014, CLI-POST-018
    func outposts() -> OutpostsPage {
        guard let rules = c.outposts, let m = c.companions else { return OutpostsPage() }
        let ladder = Growth(c).ladder, layered = s.has(rules.layersFrom), all = MachineStage.allCases
        var page = OutpostsPage(stages: rules.stages, change: n.leaderChange == true && !s.outposts.isEmpty, insights: s.spendable)
        page.leads = m.kinds.compactMap { k in guard let e = k.leads?.first, let face = face(k.item), lessons(k.item) != nil else { return nil }; return Lead(face: face, about: Words.leads(e.raises), each: e.bonus) }
        page.places = rules.places.map { p in
            let stage = p.from.split(separator: "."), step = ladder.firstIndex { $0.stage == stage[0] && $0.number == Int(stage.last ?? "") } ?? .max, called = Words.called(p.name)
            var place = OutpostPlace(item: Item(p.item), name: p.name, called: called, standing: .later, opens: Words.name(p.stage), cost: p.cost, spoken: "\(p.name). Opens with \(Words.name(p.stage)).")
            guard let mine = s.outposts.first(where: { $0.item == p.item }) else {
                guard s.steps > step else { return place }
                place.standing = .open; place.payable = p.cost <= s.spendable
                place.spoken = "\(p.name). Can be opened for \(Words.insights(p.cost))."
                return place
            }
            let (layer, at) = rules.at(mine.climbed), now = posts.first { $0.item == p.item }, reached = all[min(at, all.count - 1)], leader = face(mine.companion) ?? Face(item: Item(mine.companion), name: Words.name(mine.companion))
            let lead = page.leads.first { $0.face == leader }, need = mine.climbed < rules.climbs.count ? rules.climbs[mine.climbed] : layered ? rules.layer[(mine.climbed - rules.climbs.count) % rules.layer.count] : nil
            var post = Outpost(leader: leader, climbed: mine.climbed, layer: layer, stage: reached, stageName: Words.name(reached.rawValue), factor: "×" + Words.factor(Words.tidy((now?.factor ?? 1_000_000) / 100 - 10_000) + 10_000),
                adds: lead.map { "\($0.about) +\(Words.percent(Words.tidy(now?.points.first ?? $0.each * (mine.climbed + 1))))" } ?? "", line: Words.outpost(mine.companion, reached, climbed: mine.climbed, stages: rules.stages))
            let faster = Growth(c).points("climbSpeed", s) ?? 0
            if let need = need.map({ ($0 * 10_000 + 9_999 + faster) / (10_000 + faster) }), let seconds = now?.seconds { post.next = Words.name(all[(at + 1) % rules.stages].rawValue) + (at + 1 == rules.stages ? " · layer \(layer + 1)" : ""); post.seconds = seconds; post.share = min(1, Double(mine.worked) / Double(need)) }
            place.standing = .grows; place.post = post
            place.spoken = "\(p.name). \(post.stageName), stage \(at + 1) of \(rules.stages)" + (layer > 1 ? " in layer \(layer)" : "") + ". \(leader.name) leads it. " + (post.next.map { "\($0.replacing(" ·", with: ",")) in \(Words.span(post.seconds!)) at most." } ?? "Complete.")
            return place
        }
        // @spec CLI-NEW-012
        if !s.outposts.isEmpty, let share = Growth(c).points("homeLeaders", s) {
            page.home = page.leads.map(\.face).filter { f in !s.outposts.contains { $0.companion == f.item.rawValue } }; page.share = Words.percent(share)
        }
        if s.outposts.isEmpty, !page.places.contains(where: { $0.standing != .later }) {
            page.closed = "Outposts are small copies of your machine that grow by themselves. The first one opens with \(page.places.first?.opens ?? "")."
        }
        return page
    }
    // @spec CLI-HUB-003, CLI-HUB-007, CLI-HUB-008
    func tile(_ page: OutpostsPage) -> HubTile {
        guard c.outposts != nil else { return closed(.outposts, "After next sync") }
        guard page.closed == nil else { return closed(.outposts, page.places.first?.opens ?? "") }
        let open = page.places.first { $0.standing == .open }
        let line = page.ready.map { "Open \($0.called)" } ?? page.nearest.map { "\($0.name) · \(span($0.post!.seconds!))" } ?? open.map { "Needs \(Words.insights($0.cost - page.insights))" } ?? "All complete"
        var tile = HubTile(system: .outposts, name: HubSystem.outposts.name, line: line, ready: page.ready != nil, spoken: "Outposts\(page.ready == nil ? "" : ", ready"). ")
        tile.places = page.places.map(\.item); tile.opened = page.places.filter { $0.post != nil }.map(\.item)
        tile.spoken += page.ready.map { "Open \($0.called)." } ?? page.nearest.map { "\($0.name) reaches \($0.post!.next!.replacing(" ·", with: ",")) in \(Words.span($0.post!.seconds!)) at most." } ?? line + "."
        return tile
    }
}
extension Words {
    /// How a place is called within a sentence.
    static func called(_ place: String) -> String { ["Moon", "Sun"].contains(place) ? "the " + place : place }
    /// What a leader raises, as a line that a share follows.
    static func leads(_ raises: String) -> String {
        ["production": "Production", "overclockLabs": "Labs during Overclock", "cycles": "Cycles", "ownTask": "Its own job pays", "refunds": "Cycles back", "taskPay": "Jobs pay"][raises] ?? name(raises)
    }
    /// The words of an outpost. The first and the last stage belong to its leader. In between it repeats what the machine once said.
    // @spec CLI-POST-014
    static func outpost(_ leader: String, _ stage: MachineStage, climbed: Int, stages: Int) -> String {
        guard let own = arrivals[leader] else { return Message.first(at: stage) }
        return climbed == 0 ? own.first : climbed + 1 >= stages ? own.last : Message.first(at: stage)
    }
    static let arrivals: [String: (first: String, last: String)] = [
        "dynamo": ("Same switch. Bigger hill.", "Full power. At both ends."), "frost": ("Cold out here. Good.", "Nothing left to melt."), "pulse": ("Go. Go. Already there.", "Done. Again?"),
        "hunch": ("Nine in ten that it lights up.", "Ten in ten. I counted."), "chorus": ("Half of us went. So all of us went.", "We built it. The vote was clear."), "quirk": ("I packed the ladder sideways.", "Finished. Do not look under it."),
        "atlas": ("Level ground. That helps.", "Every bolt was counted."), "echo": ("I know this part. This part.", "It ends as it began. As it began."), "void": ("More room than I had hoped.", "It is full now. Of room.")
    ]
    /// What outposts did meanwhile: how many new stages, and which of them finished.
    // @spec CLI-POST-015
    static func outposts(_ was: MachineState, _ now: MachineState, _ c: NetworksCatalog) -> (stages: String, complete: String?)? {
        guard let rules = c.outposts else { return nil }
        let before = Dictionary(uniqueKeysWithValues: was.outposts.map { ($0.item, $0.climbed) }), climbed = now.outposts.map { ($0, max(0, $0.climbed - (before[$0.item] ?? $0.climbed))) }.filter { $0.1 > 0 }, n = climbed.reduce(0) { $0 + $1.1 }
        guard n > 0 else { return nil }
        let done = climbed.filter { ($0.0.climbed + 1) / rules.stages > ($0.0.climbed - $0.1 + 1) / rules.stages }.compactMap { one in rules.places.first { $0.item == one.0.item }.map { called($0.name) } }, names = list(done)
        return ("Outposts · \(n == 1 ? "1 new stage" : "\(n) new stages")", done.isEmpty ? nil : names.prefix(1).uppercased() + names.dropFirst() + (done.count == 1 ? " is complete" : " are complete"))
    }
}
/// The small screens beside the machine in the scenes of the Expansion era, in pixels of the scene. Every place has its own from the start.
struct OutpostSpot: Equatable {
    var item: Item, screen: Box, face: Point
    // @spec CLI-PIC-076
    static let all: [OutpostSpot] = [("orbit", 30, 22), ("sun", 30, 44), ("proxima", 30, 66), ("moon", 146, 22), ("jupiter", 146, 44)].map { OutpostSpot(item: Item($0.0), screen: Box(x: $0.1, y: $0.2, width: 16, height: 14), face: Point(x: $0.1 < 96 ? 47 : 133, y: $0.2 + 1)) }
    /// The place of a world beside them.
    // @spec CLI-UNI-026
    static let world = Box(x: 146, y: 66, width: 16, height: 14)
}
extension Surroundings {
    /// Whether small screens of outposts have room here.
    var outposts: Bool { switch self { case .dock, .crater, .star, .shells, .gulf: true; default: worlds } }
    /// Whether the world of a running universe has its place here.
    // @spec CLI-UNI-026
    var worlds: Bool { switch self { case .arms, .hole, .bench, .worlds, .edge, .home: true; default: false } }
}
/// Whether the frame of a small screen lights up: once for every new stage, and never for what the scene finds when it appears.
// @spec CLI-PIC-077
struct StageLight: Equatable {
    static let seconds = 1.5
    private var seen: Int?
    mutating func lights(at stage: Int) -> Bool { defer { seen = stage }; return seen.map { $0 < stage } ?? false }
}
/// The picture of an outpost on its way from one stage to a later one. Every stage takes the same time, and none lies inside the first one of a new layer.
public struct Passage: Sendable, Equatable {
    public var from: Int, to: Int, began: Double, stages: Int
    /// Nothing to show if the stage is the same, the machine went back or the player wants things calm.
    // @spec CLI-POST-008
    public init?(from: Int, to: Int, began: Double, stages: Int, calm: Bool = false) { guard from < to, stages > 0, !calm else { return nil }; self.from = from; self.to = to; self.began = began; self.stages = stages }
    // @spec CLI-POST-006, CLI-POST-007
    public var seconds: Double { min(5, max(2, Double(to - from) * 0.4)) }
    public var ends: Double { began + seconds }
    /// `inner` was there before, and `outer` surrounds it. `scale` is how many times wider the outer one is than the picture, from as much as the old machine fills it down to 1.
    public struct Moment: Sendable, Equatable { public var inner: Int?; public var outer: Int, home: Box, scale: Double, share: Double }
    public func at(_ time: Double) -> Moment {
        let p = min(1, max(0, (time - began) / seconds)), eased = p < 0.5 ? 2 * p * p : 1 - (2 - 2 * p) * (2 - 2 * p) / 2, way = eased * Double(to - from), step = min(to - from - 1, Int(way)), share = way - Double(step), outer = from + step + 1
        let all = MachineStage.allCases, new = all[min(outer % stages, all.count - 1)], whole = Box(x: 0, y: 0, width: Picture.width, height: Picture.height)
        guard outer % stages > 0 else { return Moment(inner: nil, outer: outer, home: whole, scale: 1, share: share) }
        let home = Picture.place(of: all[outer % stages - 1], in: new)
        return Moment(inner: outer - 1, outer: outer, home: home, scale: pow(Picture.width / home.width, 1 - share), share: share)
    }
}
