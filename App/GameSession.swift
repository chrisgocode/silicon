import Foundation
import Observation
import SiliconCore

struct GameAPI {
    func send(_ command: Command?) async throws -> Reply {
        let path = command == nil ? "sync" : "commands"
        let url = URL(string: "http://127.0.0.1:8181/v1/" + path)!
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("Bearer local-demo", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try command.map { try JSONEncoder().encode($0) } ?? Data("{}".utf8)
        let (body, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, [200,409,422].contains(http.statusCode)
        else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Reply.self, from: body)
    }
}

@MainActor @Observable
final class GameSession {
    private let api = GameAPI()
    private let pendingKey = "local-demo.pending.v1"
    private var confirmed: Machine?
    private var anchor = ContinuousClock.now
    private(set) var busy = false
    private(set) var connected = false
    private(set) var status = "Connecting to local server…"

    var canBuy: Bool { connected && !busy }

    func projection() -> Machine? {
        guard let confirmed else { return nil }
        let seconds = anchor.duration(to: .now).components.seconds
        return confirmed.advanced(to: confirmed.asOf + seconds)
    }

    func submit(_ action: Action? = nil) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let cache = UserDefaults.standard
            var pending = try cache.data(forKey: pendingKey).map {
                try JSONDecoder().decode(Command.self, from: $0)
            }
            if let action, let confirmed, connected, pending == nil {
                let command = Command(expectedRevision: confirmed.revision, action: action)
                cache.set(try JSONEncoder().encode(command), forKey: pendingKey)
                pending = command
            }
            let reply = try await api.send(pending)
            guard reply.machine.ruleset == 1 else {
                connected = false
                status = "This machine requires a newer app."
                return
            }
            cache.removeObject(forKey: pendingKey)
            confirmed = reply.machine
            anchor = .now
            connected = true
            status = switch reply.outcome {
            case .synced: "Connected · counters estimated between syncs"
            case .applied, .duplicate: "Upgrade confirmed"
            case .stale: "Machine changed elsewhere. Review and tap again."
            case .reusedID: "Request conflict. Review and tap again."
            case .insufficientCycles: "Keep computing to earn more cycles."
            case .cooling: "Overclock is cooling down."
            case .maxLevel: "Maximum prototype level reached."
            }
        } catch {
            connected = false
            status = "Disconnected · progress is estimated. Reconnect to confirm."
        }
    }
}
