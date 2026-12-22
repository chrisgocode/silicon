import Foundation

public enum Item: String, Sendable { case core, memory }
/// What the player taps, with the price shown on the button at that moment.
public enum Tap: Sendable, Equatable { case buy(Item, quoted: String), overclock, research(quoted: String), repeatOn(ceiling: String), repeatOff }
public enum TapOutcome: Sendable, Equatable { case saved, priceChanged(to: String), refused(String), notSaved }
public enum SaveStatus: String, Sendable { case onDevice = "Saved on this device", synced = "Synced", review = "Review two saves", recovering = "Cloud recovery in progress" }
/// Something the player can choose. Nothing here happens until `accept` is called.
public enum Offer: String, Sendable, CaseIterable {
    case linkApple, signInWithApple, loadCloudSave, playSeparately, restoreRecovered, retrySaving, retryAppCheck, replaceDamagedSave, eraseLocalSave, confirmDeletionAgain
}
public enum Notice: Sendable, Equatable { case timeRemoved(seconds: Int), rulesChanged([String]), connectToRestoreAwayTime, cannotSync, updateRequired(build: Int) }
public struct ReturnSummary: Sendable, Equatable { public var activeSeconds: Int, activeOperations: String, awaySeconds: Int, awayOperations: String, cappedSeconds: Int, completed: [String] }
public struct Amount: Sendable, Equatable { public var short: String, exact: String }
public struct Upgrade: Sendable, Equatable { public var item: Item, price: Amount, rateAfter: Amount, change: Amount, available: Bool, spoken: String }
public struct UnlockRow: Sendable, Equatable { public var feature: String, source: String }
/// The main screen as data. SwiftUI draws it and VoiceOver reads the spoken text.
public struct Panel: Sendable, Equatable {
    public var cycles: Amount, operations: Amount, rate: Amount
    public var limiting: Item, limitingText: String, limitingShape: String
    public var nextMilestone: String?, upgrades: [Upgrade], unlocks: [UnlockRow]
    /// One spoken description for every control and status on the main screen.
    public var spoken: [String: String]
}
public struct Screen: Sendable, Equatable {
    /// Names the local store on screen. Each cloud profile and unlinked guest has its own.
    public var saveId: String, state: MachineState, panel: Panel, status: SaveStatus, summary: ReturnSummary?
    public var notices: [Notice], offers: Set<Offer>, recovery: RecoveredSave?
}
public enum Choice: String, Sendable { case cloud, proposed, bounded, recheck }
public struct SaveVersion: Sendable, Equatable { public var choice: Choice, deviceName: String, operations: String, cycles: String, purchases: Int, jobs: [String] }
public struct Review: Sendable, Equatable {
    public var comparisonId: String, versions: [SaveVersion], choices: Set<Choice>, lastSharedSync: Date?, timeAdjustment: Int
    public var recommended: Choice?, why: String?
    /// Fields that differ from the comparison the player saw before.
    public var changed: Set<String>
}
public enum ChoiceOutcome: Sendable, Equatable { case accepted, chooseAgain, alreadyResolved }
public struct RecoveredSave: Sendable, Equatable { public var date: Date, operations: String, cycles: String, upgrades: Int, warning: String }
public struct RecoverableSave: Sendable, Equatable { public var id: String, deviceName: String, operations: String, cycles: String, expires: Date?, onThisDevice: Bool }
public enum Guarded: Sendable, Equatable { case done, needsConfirmation(losing: String) }

@MainActor public final class Game {
    /// Opens the selected save. It never waits for a server.
    public static func launch(_ environment: Environment) async throws -> Game { throw NotBuilt() }
    private init() {}
    public var screen: Screen { fatalError("not built") }
    /// Settles elapsed time. The app calls it while visible, at any rate.
    public func refresh() async {}
    public func tap(_ tap: Tap) async -> TapOutcome { .notSaved }
    public func enterBackground() async {}
    public func enterForeground() async {}
    public func connectionChanged() async {}
    public var wifiOnly: Bool { get { false } set {} }
    /// Returns when all sync work has finished or waits for the clock, the network or the player.
    public func idle() async {}

    public func accept(_ offer: Offer) async throws { throw NotBuilt() }
    public func dismiss(_ offer: Offer) {}
    public func openReview() async throws -> Review { throw NotBuilt() }
    public func choose(_ choice: Choice) async throws -> ChoiceOutcome { throw NotBuilt() }
    public func postponeReview() {}
    public func recoverableSaves() async throws -> [RecoverableSave] { throw NotBuilt() }
    public func restore(_ id: String, confirmed: Bool) async throws -> Guarded { throw NotBuilt() }

    public func signInWithApple() async throws { throw NotBuilt() }
    /// What account settings offers this player.
    public var accountOffers: Set<Offer> { [] }
    /// Local saves on this device, by `saveId`.
    public func savesOnDevice() throws -> [String] { throw NotBuilt() }
    public func open(save: String) async throws { throw NotBuilt() }
    public func signOut(confirmed: Bool) async throws -> Guarded { throw NotBuilt() }
    public func eraseLocalSave(confirmed: Bool) async throws -> Guarded { throw NotBuilt() }
    public func deleteAccount(confirmed: Bool) async throws -> Guarded { throw NotBuilt() }
}
/// How the circuit moves. It only draws and never changes production.
public struct CircuitMotion: Sendable, Equatable {
    public var movesSignals: Bool, framesPerSecond: Int, showsStatus: Bool
    public init(reduceMotion: Bool, lowPower: Bool) throws { throw NotBuilt() }
}
public enum SaveStore {
    /// Changes the local format. Keeps a recoverable copy until `rebuild` has succeeded.
    public static func upgrade(_ save: URL, rebuild: (URL) throws -> Void) throws { throw NotBuilt() }
    /// Where the recoverable copy of a save is kept during an upgrade.
    public static func recoverableCopy(of save: URL) -> URL { save.appendingPathExtension("before-upgrade") }
}
/// The real Keychain store. Tests check what it asks iOS for, because items can only be verified on a device.
public enum KeychainItem { public static func attributes(name: String) throws -> [String: String] { throw NotBuilt() } }
