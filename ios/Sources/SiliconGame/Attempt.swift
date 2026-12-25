#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
import Observation

/// One thing the player asked for that takes time. A second tap does nothing until the first has ended.
// @spec CLI-UI-012
@MainActor @Observable final class Attempt {
    private(set) var working = false
    private(set) var problem: String?
    @discardableResult func start(_ work: @escaping () async throws -> Void) -> Task<Void, Never>? {
        if working { return nil }
        working = true; problem = nil
        return Task { do { try await work() } catch { problem = Self.words(error) }; working = false }
    }
    static func words(_ e: any Error) -> String? {
        #if canImport(AuthenticationServices)
        if (e as? ASAuthorizationError)?.code == .canceled { return nil }
        #endif
        return (e as? NotNow)?.errorDescription ?? "This did not work. Your save is safe. Please try again."
    }
}
