import CryptoKit
import Foundation

// What the server sends, as far as the app reads it. Unknown fields are ignored.
// @spec CLI-SYNC-015
struct Position: Codable, Sendable, Equatable {
    var generation: Int, revision: Int, checkpointId: String
    func isOlder(than other: Position) -> Bool { (generation, revision) < (other.generation, other.revision) }
}
struct CatalogRef: Codable, Sendable, Equatable { var catalogId: String, digest: String }
struct Checkpoint: Decodable, Sendable { var position: Position, catalog: CatalogRef, state: MachineState, anchor: String?, nextSequence: Int, streamId: String }
struct SyncAnswer: Decodable, Sendable { var head: Checkpoint, recoveredFrom: Position?, conflicts: [String] }
struct UploadAnswer: Decodable, Sendable { var uploadId: String, nextChunk: Int, status: String, retryReason: String?, head: Checkpoint?, trimmedSeconds: Int?, conflictId: String?, problem: ProblemAnswer? }
struct ProblemAnswer: Decodable, Sendable { var code: String, expectedSequence: Int? = nil, requiredBuild: Int? = nil, registeredAt: String? = nil }
struct BootstrapAnswer: Decodable, Sendable { var active: CatalogRef, migratesFrom: [String], minimumBuild: Int, syncSeconds: Int? }
struct SessionAnswer: Decodable, Sendable { var profileId: String, deviceId: String, sessionId: String, linked: Bool, accessToken: String, refreshToken: String }
struct WorkAnswer: Decodable, Sendable { var jobId: String, status: String }
struct Candidate: Codable, Sendable, Equatable { var candidateId: String, savedAt: String, state: MachineState }
struct RecoveryAnswer: Decodable, Sendable { var status: String, candidate: Candidate? }
struct BranchAnswer: Decodable, Sendable { var deviceName: String, state: MachineState, purchaseCount: Int }
struct ConflictAnswer: Decodable, Sendable {
    var conflictId: String, comparisonId: String, expected: Position, cloud: BranchAnswer, proposed: BranchAnswer, bounded: BranchAnswer?
    var choices: [String], claimedSeconds: Int, availableSeconds: Int?, lastSyncAt: String?, reason: String

    /// The offered save that is further along. Nothing while the server is still checking,
    /// or while time that only ran ahead will be confirmed by itself.
    // @spec CLI-REV-004, CLI-REV-005, CLI-REV-021
    var further: Choice? {
        if reason == "clock", !choices.contains(Choice.proposed.rawValue), claimedSeconds - (availableSeconds ?? claimedSeconds) <= 86_400 { return nil }
        let sides = [(Choice.cloud, cloud), (.proposed, proposed)] + (bounded.map { [(Choice.bounded, $0)] } ?? [])
        // Of two equal saves the first one stays. That is the cloud, which the other devices have already.
        return sides.filter { choices.contains($0.0.rawValue) }.max { $0.1.state.isBehind($1.1.state) }?.0
    }
}
extension MachineState {
    /// Operations only say something between two saves on the same rules, because newer rules raise them.
    func isBehind(_ other: MachineState) -> Bool {
        let (mine, theirs) = (MachineStage(of: self), MachineStage(of: other))
        if mine != theirs { return mine < theirs }
        if stateVersion != other.stateVersion { return stateVersion < other.stateVersion }
        return (operations.count, operations) < (other.operations.count, other.operations)
    }
}
struct ArchivesAnswer: Decodable, Sendable { struct Item: Decodable, Sendable { var archiveId: String, branch: BranchAnswer, expiresAt: String }; var items: [Item], nextCursor: String? }

func stamp(_ date: Date) -> String { date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) }
func instant(_ text: String?) -> Date? {
    guard let text else { return nil }
    return (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))) ?? (try? Date(text, strategy: .iso8601))
}
func newId() -> String { UUID().uuidString.lowercased() }
func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
