import Foundation

// The living machine as plain values, without any drawing, so tests on any computer can check it. The shapes stand; phase 6 of the living machine fills them.

/// The stages that have a picture, in order.
public enum MachineStage: String, Sendable, CaseIterable, Comparable {
    case transistor, logicGate, register, adder, processor, computer, workstation, server, supercomputer
    public static func < (a: Self, b: Self) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
}
/// How many places of a part are filled, and how far the outline of the next one is closed, from 0 to 1.
public struct Filled: Sendable, Equatable { public var count: Int, of: Int, next: Double }
extension Filled {
    /// Missing where the picture of the stage has no places for the part.
    init?(_ stage: MachineStage, _ group: PartGroup, owned: Int) { nil } // Not built yet.
}
/// A main line in points of the picture. `used` is narrower than `width` only under rule 1.
public struct PictureLine: Sendable, Equatable { public var item: Item, width: Double, used: Double }
public struct Point: Sendable, Equatable { public var x: Double, y: Double }
public struct Box: Sendable, Equatable { public var x: Double, y: Double, width: Double, height: Double }

/// Everything the picture of a machine shows. Every picture is 390 wide and 340 high.
public struct Picture: Sendable, Equatable {
    public static let width = 390.0, height = 340.0
    public var stage: MachineStage, places: [PartGroup: Filled], lines: [PictureLine], output: Double
    /// How close together the pulses stand, from 0 for the widest spacing to 1 for the closest.
    public var pulses: Double
    /// Missing before coolers are open, 0 while the player owns none, and 1 at the highest level.
    public var coolers: Double?
    /// One for each research slot, and whether a project runs in it. Empty before research is open.
    public var labs: [Bool]
    /// One for each built design.
    public var marks: [Ink.Layer]
    public var overclock: Bool
    /// The fullest machine there is, for the measurement.
    public static let busiest = Picture(stage: .transistor, places: [:], lines: [], output: 0, pulses: 0, coolers: nil, labs: [], marks: [], overclock: false) // Not built yet.
    /// The drawing steps of everything that stands still. With `contrast`, outlines and lines have their full color.
    public func still(contrast: Bool = false) -> [Ink] { [] } // Not built yet.
    /// What glows during Overclock.
    public var glowing: Set<Ink.Subject> { [] } // Not built yet.
}
/// One drawing step.
public struct Ink: Sendable, Equatable {
    /// The colors of chip designers. Each has its own hatching.
    public enum Layer: String, Sendable, CaseIterable { case metal, diffusion, contact, gate, output, cool }
    /// What a step stands for. `other` is only there for the look.
    public enum Subject: Sendable, Hashable { case place(PartGroup, Int), line(Item), unused(Item), output, coolers, lab(Int), other }
    public enum Style: Sendable, Equatable {
        case solid, hatched, line(width: Double)
        /// An empty place. `closed` is the share of its outline that is already drawn through.
        case dashed(closed: Double)
        /// A whole earlier machine, drawn with the picture of its stage.
        case machine(MachineStage)
    }
    public var subject: Subject, style: Style, layer: Layer, box: Box, points: [Point] = [], turn = 0.0, opacity = 1.0
}

/// Where the picture is while it zooms: a point of the new picture times `scale`, plus `x` and `y`, is its place on the screen.
public struct Framing: Sendable, Equatable { public var scale: Double, x: Double, y: Double }
/// Decides which picture is on screen and when it zooms. The large picture and the strip have one each.
public struct PictureShow: Sendable, Equatable {
    public enum Phase: Sendable, Equatable { case resting, waiting, zooming(from: MachineStage, to: MachineStage), fading }
    /// The last picture shown completely.
    public private(set) var stage: MachineStage
    public private(set) var phase = Phase.resting
    public init(_ stage: MachineStage) { self.stage = stage }
    /// Takes in the machine at a moment. `zooms` is false when the stage came from elsewhere. `seen` is the share of the picture in sight. Returns true once a new picture is shown completely.
    public mutating func update(at time: Double, to stage: MachineStage, zooms: Bool, seen: Double, reduceMotion: Bool = false) -> Bool { false } // Not built yet.
    /// How a picture `width` points wide is framed at this moment.
    public func framing(at time: Double, width: Double) -> Framing { Framing(scale: 0, x: 0, y: 0) } // Not built yet.
}

/// What a decision of the player changes in the picture.
public enum Target: Sendable, Equatable {
    /// The newest filled place of a part, all places of a section, a design's mark, a research slot, the channels, or everything.
    case place(PartGroup), section(PartGroup), mark(Int), lab(Int), coolers, machine
}
/// The last decision saved on this device. The number goes up with each.
public struct Arrived: Sendable, Equatable { public var number: Int, target: Target }
/// The bright frames on screen.
public struct Arrivals: Sendable, Equatable {
    public struct One: Sendable, Equatable { public var target: Target, progress: Double }
    public static let line = 2.0
    public init() {}
    /// `seen` says whether the picture or the strip is in sight.
    public mutating func add(_ target: Target, at time: Double, seen: Bool = true) {} // Not built yet.
    /// Oldest first. `progress` goes from 0 to 1, when the frame has closed.
    public func now(at time: Double) -> [One] { [] } // Not built yet.
    /// How bright everything larger than one place is, from 0 to 1.
    public func light(at time: Double) -> Double { 0 } // Not built yet.
}
/// The glow of Overclock, from 0 to 1.
public struct Glow: Sendable, Equatable {
    public init(_ on: Bool) {}
    public mutating func update(_ on: Bool, at time: Double) {} // Not built yet.
    public func level(at time: Double) -> Double { 0.5 } // Not built yet.
}

public enum Heat: Int, Sendable, Comparable, CaseIterable { case nominal, fair, serious, critical
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}
/// How the picture may move on this phone at the moment. It never changes production.
public struct PictureMotion: Sendable, Equatable {
    /// Pulses, zooms and closing frames move. Places brighten slowly.
    public var moves: Bool, brightens: Bool, framesPerSecond: Int
    public init(reduceMotion: Bool, lowPower: Bool, heat: Heat) { moves = true; brightens = true; framesPerSecond = 0 } // Not built yet.
}
/// Sizes and what is drawn, in points.
public enum PictureLayout {
    public enum Drawn: Sendable { case nothing, picture, strip }
    public static let stripHeight = 120.0
    /// `room` is the height of the window below the top row.
    public static func height(width: Double, room: Double) -> Double { 0 } // Not built yet.
    /// `seen` is the height of the picture that is in sight. `assisted` is true while VoiceOver or Switch Control runs.
    public static func showsStrip(seen: Double, window: Double, largeText: Bool, assisted: Bool) -> Bool { false } // Not built yet.
    /// `hidden` is true below a sheet and in the background.
    public static func drawn(seen: Double, strip: Bool, hidden: Bool) -> Drawn { .nothing } // Not built yet.
}

/// Something the machine has said. It belongs to a stage, so it can wait for the picture of that stage.
public struct Message: Sendable, Equatable { public var text: String, stage: MachineStage }
extension Message {
    /// Every message of the game in order.
    static let all: [Message] = [] // Not built yet.
    /// What stands below a picture that shows this stage.
    public static func shown(_ reached: [Message], with stage: MachineStage) -> String { "" } // Not built yet.
}

/// Colors as 0xRRGGBB. The app is always dark, so there is one of each.
public enum Palette {
    public static let page: UInt32 = 0xFFFFFF, ink: UInt32 = 0xFFFFFF, faint: UInt32 = 0xFFFFFF, danger: UInt32 = 0xFFFFFF // Not built yet.
    /// For lines, symbols and links on the page.
    public static func line(_ layer: Ink.Layer) -> UInt32 { 0xFFFFFF } // Not built yet.
    /// For filled controls with white text.
    public static func fill(_ layer: Ink.Layer) -> UInt32 { 0xFFFFFF } // Not built yet.
}

/// Where the app was installed from.
public enum Origin: Sendable, CaseIterable { case appStore, testFlight, xcode, unknown }
/// The measurement of the busiest picture: 20 taps, then ten minutes.
public struct Measuring: Sendable, Equatable {
    public static let taps = 20, seconds = 600.0
    public enum Phase: Sendable, Equatable { case tapping(left: Int), watching, done(Result), left }
    public struct Result: Sendable, Equatable {
        /// `late` is the share of frames that came late. `answered` is the time in which 95 of 100 taps were answered.
        public var late: Double, startHeat: Heat, highestHeat: Heat, battery: Double?, answered: Double, model: String, build: Int, lowPower: Bool
        public var lines: [String] { [] } // Not built yet.
    }
    public private(set) var phase = Phase.left
    public var keepsScreenOn: Bool { false } // Not built yet.
    /// `battery` goes from 0 to 1 and is missing if the phone does not say.
    public init(model: String, build: Int, lowPower: Bool, heat: Heat, battery: Double?) {} // Not built yet.
    public mutating func answered(after seconds: Double) {} // Not built yet.
    /// A frame has appeared.
    public mutating func frame(at time: Double) {} // Not built yet.
    public mutating func notice(heat: Heat, lowPower: Bool, battery: Double?) {} // Not built yet.
    public mutating func leave() {} // Not built yet.
}

// Not built yet: phase 6 of the living machine.
extension Game {
    /// The large picture has shown this stage completely. The next zoom starts there.
    public func pictured(_ stage: MachineStage) async {}
}
