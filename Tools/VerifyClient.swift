import Foundation
import SiliconCore

// Compile alongside the app's GameSession.swift on macOS after the HTTP checks.
@main struct VerifyClient {
    @MainActor static func main() async throws {
        let game = GameSession()
        await game.submit()
        guard let state = game.projection(), game.connected else { throw TestFailure.connection }
        guard state.revision == 3 && state.cores == 2 && state.memory == 2 else { throw TestFailure.state }
        print("PASS   GameSession restored revision 3 through URLSession.")
    }
    enum TestFailure: Error { case connection, state }
}
