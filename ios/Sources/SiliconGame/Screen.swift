import Foundation

public enum Item: String, Sendable { case core, memory }
/// What the player taps, with the price shown on the button at that moment.
public enum Tap: Sendable, Equatable { case buy(Item, quoted: String), overclock, research(quoted: String), repeatOn(ceiling: String), repeatOff }
public enum TapOutcome: Sendable, Equatable { case saved, priceChanged(to: String), refused(String), notSaved }
public enum SaveStatus: String, Sendable { case onDevice = "Saved on this device", synced = "Synced", review = "Review two saves", recovering = "Cloud recovery in progress" }
/// Something the player can choose. Nothing here happens until `accept` is called.
public enum Offer: String, Sendable, CaseIterable {
    case linkApple, signInWithApple, loadCloudSave, playSeparately, restoreRecovered, retrySaving, retryAppCheck, syncWithoutAppCheck, replaceDamagedSave, eraseLocalSave, confirmDeletionAgain
}
public enum Notice: Sendable, Equatable { case timeRemoved(seconds: Int), rulesChanged([String]), connectToRestoreAwayTime, cannotSync, updateRequired(build: Int) }
public struct ReturnSummary: Sendable, Equatable { public var activeSeconds: Int, activeOperations: String, awaySeconds: Int, awayOperations: String, cappedSeconds: Int, completed: [String] }
public struct Amount: Sendable, Equatable { public var short: String, exact: String }
public struct Upgrade: Sendable, Equatable { public var item: Item, level: Int, price: Amount, rateAfter: Amount, change: Amount, available: Bool, spoken: String }
/// `seconds` counts down the boost while it is active and the cooldown afterwards.
public struct Overclock: Sendable, Equatable { public var active: Bool, ready: Bool, seconds: Int, text: String }
/// `running` is the time left on the current level. `price` is missing at the highest level.
public struct Research: Sendable, Equatable { public var name: String, level: Int, price: Amount?, running: Int?, bonus: String, available: Bool, repeating: String? }
public struct UnlockRow: Sendable, Equatable { public var feature: String, source: String }
/// The main screen as data. SwiftUI draws it and VoiceOver reads the spoken text.
public struct Panel: Sendable, Equatable {
    public var cycles: Amount, operations: Amount, rate: Amount
    public var limiting: Item, limitingText: String, limitingShape: String
    /// Core capacity divided by memory capacity. Only for drawing.
    public var balance: Double
    public var nextMilestone: String?, upgrades: [Upgrade], unlocks: [UnlockRow], overclock: Overclock, research: Research?
    /// One spoken description for every control and status on the main screen.
    public var spoken: [String: String]
}
public struct Screen: Sendable, Equatable {
    /// Names the local store on screen. Each cloud profile and unlinked guest has its own.
    public var saveId: String, state: MachineState, panel: Panel, status: SaveStatus, summary: ReturnSummary?
    public var notices: [Notice], offers: Set<Offer>, recovery: RecoveredSave?
}
extension Screen {
    /// Before the first save is read. The app never draws it.
    init(saveId: String) {
        self.init(saveId: saveId, state: MachineState(), panel: Panel(cycles: Amount("0"), operations: Amount("0"), rate: Amount("0"), limiting: .core, limitingText: "", limitingShape: "", balance: 1, nextMilestone: nil, upgrades: [], unlocks: [], overclock: Overclock(active: false, ready: false, seconds: 0, text: ""), research: nil, spoken: [:]), status: .onDevice, summary: nil, notices: [], offers: [], recovery: nil)
    }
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

/// How the circuit moves. It only draws and never changes production.
public struct CircuitMotion: Sendable, Equatable { public var movesSignals: Bool, framesPerSecond: Int, showsStatus: Bool }
