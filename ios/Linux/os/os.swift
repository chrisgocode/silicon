import Foundation

/// The one part of Apple's `os` module that the app uses.
public final class OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private let lock = NSLock()
    private var state: State
    public init(initialState: State) { state = initialState }
    public func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R { lock.lock(); defer { lock.unlock() }; return try body(&state) }
}
