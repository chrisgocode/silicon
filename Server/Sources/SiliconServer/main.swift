import Foundation
import Hummingbird
import SiliconCore
import PostgresNIO

// Development-only adapter. Never expose this listener or its shared identity to a network.
let env = ProcessInfo.processInfo.environment
guard env["SILICON_LOCAL"] == "1" else {
    fatalError("Only loopback development is supported. See README.md.")
}
let database = PostgresClient(configuration: .init(
    host: "127.0.0.1", port: Int(env["PGPORT"] ?? "5432") ?? 5432,
    username: env["PGUSER"] ?? "silicon", password: env["PGPASSWORD"],
    database: env["PGDATABASE"] ?? "silicon", tls: .disable
))

struct Store: Sendable {
    let db: PostgresClient

    func process(_ command: Command?, player: UUID, context: BasicRequestContext) async throws -> Reply {
        let log = context.logger
        return try await db.withTransaction(logger: log) { connection in
            func now() async throws -> Int64 {
                let rows = try await connection.query(
                    "SELECT floor(extract(epoch FROM clock_timestamp()))::bigint", logger: log)
                for try await second in rows.decode(Int64.self) { return second }
                throw HTTPError(.internalServerError)
            }
            func json(_ state: Machine) throws -> String {
                String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
            }

            let rows = try await connection.query(
                "SELECT state::text FROM machines WHERE player_id = \(player) FOR UPDATE", logger: log)
            var encoded: String?
            for try await data in rows.decode(String.self) { encoded = data }
            if encoded == nil {
                let initial = try json(Machine(now: try await now()))
                try await connection.query("""
                    INSERT INTO machines(player_id, state) VALUES (\(player), \(initial)::jsonb)
                    ON CONFLICT DO NOTHING
                    """, logger: log)
                let created = try await connection.query(
                    "SELECT state::text FROM machines WHERE player_id = \(player) FOR UPDATE", logger: log)
                for try await data in created.decode(String.self) { encoded = data }
            }
            guard let encoded else { throw HTTPError(.internalServerError) }
            let saved = try JSONDecoder().decode(Machine.self, from: Data(encoded.utf8))
            guard saved.ruleset == 1 else { throw HTTPError(.serviceUnavailable) }
            let current = saved.advanced(to: try await now())

            func decide(_ request: Command) async throws -> Reply {
                let receipts = try await connection.query("""
                    SELECT action, expected_revision, outcome FROM command_receipts
                    WHERE player_id = \(player) AND command_id = \(request.id)
                    """, logger: log)
                for try await (action, revision, outcome) in receipts.decode((String, Int64, String).self) {
                    guard action == request.action.rawValue, revision == request.expectedRevision else {
                        return Reply(.reusedID, current)
                    }
                    guard let original = Outcome(rawValue: outcome) else { throw HTTPError(.internalServerError) }
                    return Reply(original == .applied ? .duplicate : original, current)
                }
                let result = current.applying(request)
                try await connection.query("""
                    INSERT INTO command_receipts
                    (player_id, command_id, action, expected_revision, outcome, resulting_revision, processed_at)
                    VALUES (\(player), \(request.id), \(request.action.rawValue), \(request.expectedRevision),
                            \(result.outcome.rawValue), \(result.machine.revision), \(current.asOf))
                    """, logger: log)
                return result
            }

            let reply: Reply
            if let command { reply = try await decide(command) }
            else { reply = Reply(.synced, current) }
            if reply.machine != saved {
                let payload = try json(reply.machine)
                try await connection.query(
                    "UPDATE machines SET state = \(payload)::jsonb WHERE player_id = \(player)", logger: log)
            }
            return reply
        }
    }
}

let store = Store(db: database)
@Sendable func handle(_ request: Request, _ context: BasicRequestContext, write: Bool) async throws -> Response {
    guard request.headers[.authorization] == "Bearer local-demo" else { throw HTTPError(.unauthorized) }
    let player = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
    let command: Command? = write ? try await request.decode(as: Command.self, context: context) : nil
    let reply = try await store.process(command, player: player, context: context)
    var response = try JSONEncoder().encode(reply, from: request, context: context)
    response.headers[.cacheControl] = "no-store"
    switch reply.outcome {
    case .stale, .reusedID: response.status = .conflict
    case .cooling, .maxLevel, .insufficientCycles: response.status = .unprocessableContent
    default: break
    }
    return response
}

let router = Router()
router.post("/v1/sync") { request, context in try await handle(request, context, write: false) }
router.post("/v1/commands") { request, context in try await handle(request, context, write: true) }
var app = Application(router: router, configuration: .init(address: .hostname("127.0.0.1", port: 8181)))
app.addServices(database)
try await app.runService()
