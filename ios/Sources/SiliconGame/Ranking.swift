import Foundation

// What the server says about the ranking, and what the screens show of it. Every place comes from the server.

struct RankingAnswer: Decodable, Sendable {
    struct Entry: Decodable, Sendable { var place: Int, name: String, portrait: Int, stage: String, step: Int, digits: String, length: Int, own: Bool }
    struct Own: Decodable, Sendable { var status: String, name: String?, portrait: Int?, place: Int?, from: String? }
    var players: Int, entries: [Entry], own: Own
}
struct RankingTopAnswer: Decodable, Sendable { var entries: [RankingAnswer.Entry] }
struct RankingChange: Encodable, Sendable { var anotherThan: String? = nil, portrait: Int? = nil, hidden: Bool? = nil }

/// One player in the list. `gap` is on where places are left out above it.
public struct RankRow: Sendable, Equatable, Identifiable {
    public var id: Int { number }
    public var number: Int, place: String, name: String, portrait: Int, stage: String, operations: Amount, own: Bool, gap: Bool, spoken: String

    // @spec CLI-RANK-004
    static func rows(_ entries: [RankingAnswer.Entry]) -> [RankRow] {
        entries.enumerated().map { i, e in
            let amount = Amount(e.digits + String(repeating: "0", count: max(0, e.length - e.digits.count))), stage = Words.name(e.stage) + (e.step > 1 ? " " + Words.roman(e.step) : ""), place = Words.grouped(String(e.place))
            return RankRow(number: e.place, place: place, name: e.name, portrait: Appearance.portraits.indices.contains(e.portrait) ? e.portrait : 0, stage: stage, operations: amount, own: e.own,
                           gap: i > 0 && e.place > entries[i - 1].place + 1, spoken: "\(place). \(e.name)\(e.own ? ", you" : ""), \(stage), \(amount.short) Operations")
        }
    }
}
/// What this device knows of the ranking since the open save was opened.
public struct Ranking: Sendable, Equatable {
    /// `none` before the first confirmed save. `waiting` has the day on which the place comes.
    public enum Standing: Sendable, Equatable { case shown(Int), hidden, waiting(Date?), none }
    public internal(set) var standing: Standing?, players = 0, name: String?, portrait: Int?, rows: [RankRow] = [], top: [RankRow]?
    /// Why there is no newer answer, for the page.
    public internal(set) var trouble: String?
    /// When the answers arrived, on the clock that never goes back.
    var at: Double?, topAt: Double?

    // @spec CLI-RANK-004, CLI-RANK-005, CLI-RANK-006
    mutating func take(_ a: RankingAnswer, at time: Double) {
        players = a.players; rows = RankRow.rows(a.entries); at = time; trouble = nil
        take(a.own)
    }
    mutating func take(_ own: RankingAnswer.Own) {
        standing = switch own.status { case "shown": own.place.map { .shown($0) } ?? Standing.none; case "hidden": .hidden; case "waiting": .waiting(instant(own.from)); default: Standing.none }
        name = own.name; portrait = own.portrait
    }
    public var hidden: Bool { standing == .hidden }

    // MARK: Words

    /// The line of the key in the Hub.
    // @spec CLI-RANK-001
    public var line: String {
        switch standing {
        case nil: "All players"
        case .shown(let place): "#\(place)"
        case .hidden: "You are hidden"
        case .waiting?, Standing.none?: Self.count(players)
        }
    }
    /// The same for VoiceOver, with the number of players.
    // @spec CLI-RANK-001
    public var spoken: String { if case .shown(let place)? = standing { "Place \(Words.grouped(String(place))) of \(Words.grouped(String(max(players, place))))" } else { line } }
    public static func count(_ players: Int) -> String { players == 1 ? "1 player" : "\(Words.grouped(String(players))) players" }
    /// The large line of the card, and the two small ones beside or below it.
    // @spec CLI-RANK-005, CLI-RANK-006
    public var card: (title: String, lines: [String]) {
        switch standing {
        case .shown(let place)?:
            let all = max(players, place), behind = (all - place) * 100 / all
            let next = place == 1 ? "Nobody is ahead of you" : rows.first { $0.number == place - 1 }.map { "Next: " + $0.name }
            return (Words.grouped(String(place)), ["of " + Self.count(all), behind > 0 ? "Ahead of \(behind)%" : nil, next].compactMap { $0 })
        case .hidden?: return ("You are hidden", [Self.count(players)])
        case .waiting(let day)?: return (day.map { "Your place comes on " + Words.plain($0.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")))) } ?? "Your place comes later", [Self.count(players)])
        case Standing.none?, nil: return ("Your place comes with the next sync", players > 0 ? [Self.count(players)] : [])
        }
    }
    /// What others see, in one sentence for the page Your name.
    // @spec CLI-RANK-013
    public static let seen = "Others see this name, your portrait, your stage and your Operations. Nothing else."
}

extension NotNow {
    static let busy = NotNow(errorDescription: "The server is busy. Try again later.")
    static let wifi = NotNow(errorDescription: "Wi-Fi only is on in your profile.")
    static let signIn = NotNow(errorDescription: "Sign in to see the ranking")
    static let alone = NotNow(errorDescription: "This save no longer syncs, so it has no place.")
}
extension Courier {
    /// A failure stays with the ranking. It never changes when the save is synced next.
    // @spec CLI-RANK-008
    private func ranked<T: Decodable & Sendable>(_ method: String, _ path: String, _ change: RankingChange? = nil) async throws -> T {
        do {
            let body = try change.map { Data(try compact($0).utf8) }
            return try await authorized(method, path, key: change == nil ? nil : newId(), body: body).read()
        } catch Stop.retry(let after) { throw after == nil ? NotNow.offline : .busy }
    }
    func ranking() async throws -> RankingAnswer { try await ranked("GET", "/v1/ranking") }
    func rankingTop() async throws -> RankingTopAnswer { try await ranked("GET", "/v1/ranking/top") }
    func ranking(_ change: RankingChange) async throws -> RankingAnswer.Own { try await ranked("POST", "/v1/ranking/entry", change) }
}
extension Game {
    /// Asks the server something about the ranking. An answer for a save that is no longer open is dropped.
    // @spec CLI-RANK-014, CLI-RANK-016
    private func ranked<T: Sendable>(_ work: @escaping @Sendable (isolated Courier) async throws -> T) async throws -> T {
        let endpoint = courier, r = await store.record
        guard !r.closed, !r.cannotSync else { throw NotNow.alone }
        guard !(r.linked && (r.signedOut || r.needsApple)) else { throw NotNow.signIn }
        guard environment.connection() != .none else { throw NotNow.offline }
        guard environment.connection() == .wifi || !wifiOnly else { throw NotNow.wifi }
        let answer = try await endpoint.alone(within: 10, work)
        guard endpoint === courier else { throw NotNow.gone }
        return answer
    }
    /// Asks for the page unless the last answer is younger than this. `quietly` leaves out why it failed.
    // @spec CLI-RANK-002, CLI-RANK-003, CLI-RANK-007
    public func lookAtRanking(after seconds: Double = 10, quietly: Bool = false) async {
        let origin = courier, now = environment.clock.continuous
        if let at = ranking.at, now - at < seconds { return }
        do {
            let answer = try await ranked { try await $0.ranking() }
            ranking.take(answer, at: environment.clock.continuous)
        } catch { if origin === courier, !quietly { ranking.trouble = (error as? NotNow)?.errorDescription ?? NotNow.offline.errorDescription }; return }
        if !quietly { await sendPortrait() }
    }
    // @spec CLI-RANK-012
    private func sendPortrait() async {
        guard let shown = ranking.portrait, let mine = profile?.value.portrait, mine != shown, Appearance.portraits.indices.contains(mine) else { return }
        _ = try? await change(RankingChange(portrait: mine))
    }
    private func change(_ change: RankingChange) async throws {
        let own = try await ranked { try await $0.ranking(change) }
        ranking.take(own)
        for i in ranking.rows.indices where ranking.rows[i].own { ranking.rows[i].rename(own) }
        for i in (ranking.top ?? []).indices where ranking.top![i].own { ranking.top![i].rename(own) }
    }
    // @spec CLI-RANK-009, CLI-RANK-007
    public func lookAtTop() async {
        let origin = courier
        if let at = ranking.topAt, environment.clock.continuous - at < 10 { return }
        do {
            let answer = try await ranked { try await $0.rankingTop() }
            ranking.top = RankRow.rows(answer.entries); ranking.topAt = environment.clock.continuous; ranking.trouble = nil
        } catch { if origin === courier { ranking.trouble = (error as? NotNow)?.errorDescription ?? NotNow.offline.errorDescription } }
    }
    // @spec CLI-RANK-010
    public func anotherName() async throws {
        guard let name = ranking.name else { return }
        try await change(RankingChange(anotherThan: name))
    }
    /// Hides the player or lists them again, and then shows the page as it is now.
    // @spec CLI-RANK-011
    public func showInRanking(_ on: Bool) async throws {
        try await change(RankingChange(hidden: !on))
        ranking.at = nil; ranking.topAt = nil
        await lookAtRanking(quietly: true)
    }
}
private extension RankRow {
    mutating func rename(_ own: RankingAnswer.Own) {
        if let new = own.name { spoken = spoken.replacing(name, with: new); name = new }
        if let new = own.portrait, Appearance.portraits.indices.contains(new) { portrait = new }
    }
}
