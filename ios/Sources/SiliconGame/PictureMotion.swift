import Foundation

// When the picture zooms, brightens and rests. Every value is worked out from a time, so nothing here runs by itself.

/// Where the picture is while it zooms: a point of the new picture times `scale`, plus `x` and `y`, is its place on the screen.
public struct Framing: Sendable, Equatable { public var scale: Double, x: Double, y: Double }
/// Decides which picture is on screen and when it zooms. The large picture and the strip have one each.
public struct PictureShow: Sendable, Equatable {
    public enum Phase: Sendable, Equatable { case resting, waiting, zooming(from: MachineStage, to: MachineStage), fading }
    static let zoom = 1.9, fade = 0.4
    /// The last picture shown completely.
    public private(set) var stage: MachineStage
    public private(set) var phase = Phase.resting
    /// When the present zoom or fade began, and where a fade leads.
    private var began = 0.0
    private(set) var next: MachineStage
    public init(_ stage: MachineStage) { self.stage = stage; next = stage }

    /// Takes in the machine at a moment. `zooms` is false when the stage came from elsewhere. `seen` is the share of the picture in sight. Returns true once a new picture is shown completely.
    // @spec CLI-PIC-020, CLI-PIC-021, CLI-PIC-023, CLI-PIC-024, CLI-PIC-025, CLI-PIC-036
    public mutating func update(at time: Double, to stage: MachineStage, zooms: Bool, seen: Double, reduceMotion: Bool = false) -> Bool {
        if !zooms || stage < self.stage { defer { self.stage = stage; next = stage; phase = .resting }; return self.stage != stage }
        var finished = false
        if let ends, time >= ends { self.stage = next; phase = .resting; finished = true }
        guard ends == nil else { return finished }
        if stage == self.stage { phase = .resting }
        else if reduceMotion { phase = .fading; began = time; next = stage }
        else if seen >= 0.5 { phase = .zooming(from: self.stage, to: stage); began = time; next = stage }
        else { phase = .waiting }
        return finished
    }
    /// When the present zoom or fade is over.
    var ends: Double? { switch phase { case .zooming: began + Self.zoom; case .fading: began + Self.fade; default: nil } }
    /// How much of the present zoom or fade is done.
    func done(at time: Double) -> Double { ends.map { min(1, max(0, (time - began) / ($0 - began))) } ?? 1 }
    /// How a picture `width` points wide is framed at this moment.
    // @spec CLI-PIC-020, CLI-PIC-021, CLI-PIC-054
    public func framing(at time: Double, width: Double) -> Framing {
        let unit = width / Picture.width
        guard case .zooming(let from, let to) = phase else { return Framing(scale: unit, x: 0, y: 0) }
        // The old machine first fills the screen. One point of the picture stays where it is, so no edge ever shows.
        let p = done(at: time), eased = p < 0.5 ? 4 * p * p * p : 1 - pow(2 - 2 * p, 3) / 2, old = Picture.place(of: from, in: to), most = Picture.width / old.width, scale = pow(most, 1 - eased)
        let still = { (edge: Double) in edge * most / (most - 1) * (1 - scale) }
        return Framing(scale: unit * scale, x: unit * still(old.x), y: unit * still(old.y))
    }
}

/// What a decision of the player changes in the picture.
public enum Target: Sendable, Equatable {
    /// The newest filled place of a part, all places of a section, a design's mark, a research slot, the channels, or everything.
    case place(PartGroup), section(PartGroup), mark(Int), lab(Int), coolers, machine
    var isLarge: Bool { switch self { case .place, .mark, .lab: false; case .section, .coolers, .machine: true } }
}
/// The last decision saved on this device. The number goes up with each.
public struct Arrived: Sendable, Equatable { public var number: Int, target: Target }
/// The bright frames on screen.
public struct Arrivals: Sendable, Equatable {
    public struct One: Sendable, Equatable { public var target: Target, progress: Double }
    /// The least thickness of a frame in points on the screen, and how long one takes.
    public static let line = 2.0
    static let seconds = 0.9
    private struct Began: Sendable, Equatable { var target: Target, at: Double }
    private var all: [Began] = []
    /// The light on everything larger than one place: when it was last renewed, and how bright it was then.
    private var renewed = -Double.infinity, before = 0.0
    public init() {}
    /// `seen` says whether the picture or the strip is in sight.
    // @spec CLI-PIC-013, CLI-PIC-015, CLI-PIC-017, CLI-PIC-019
    public mutating func add(_ target: Target, at time: Double, seen: Bool = true) {
        guard seen else { return }
        all = (all.filter { time - $0.at < Self.seconds } + [Began(target: target, at: time)]).suffix(6)
        if target.isLarge { before = light(at: time); renewed = time }
    }
    /// Oldest first. `progress` goes from 0 to 1, when the frame has closed.
    public func now(at time: Double) -> [One] { all.map { One(target: $0.target, progress: (time - $0.at) / Self.seconds) }.filter { (0..<1).contains($0.progress) } }
    /// How bright everything larger than one place is, from 0 to 1. A renewed light stays on for more than half a second, so fast taps cannot make it flash.
    // @spec CLI-PIC-013
    public func light(at time: Double) -> Double {
        let t = time - renewed, rise = 0.1, stay = 0.55
        return t < 0 || t >= Self.seconds ? 0 : t < rise ? before + (1 - before) * t / rise : t < stay ? 1 : (Self.seconds - t) / (Self.seconds - stay)
    }
}
/// The glow of Overclock, from 0 to 1.
// @spec CLI-PIC-012, CLI-PIC-052
public struct Glow: Sendable, Equatable {
    static let swell = 0.5, fade = 1.0
    private var on: Bool, before: Double, since = -Double.infinity
    public init(_ on: Bool) { self.on = on; before = on ? 1 : 0 }
    public mutating func update(_ on: Bool, at time: Double) { if on != self.on { before = level(at: time); self.on = on; since = time } }
    public func level(at time: Double) -> Double { before + ((on ? 1 : 0) - before) * min(1, max(0, (time - since) / (on ? Self.swell : Self.fade))) }
}

/// How far the pulses have run along their lines. It keeps counting when Overclock changes their speed, so they never jump.
struct Flow {
    private var way = 0.0, last: Double?
    static let pulse = 14.0
    /// The space between two pulses, for the share of the way to the next stage.
    static func gap(_ share: Double) -> Double { 62 - 44 * share }
    /// `glow` goes from 0 to 1 with Overclock.
    mutating func run(to time: Double, share: Double, glow: Double) -> Double {
        way = (way + min(0.1, max(0, time - (last ?? time))) * (62 + 190 * glow)).truncatingRemainder(dividingBy: Self.pulse + Self.gap(share)); last = time
        return way
    }
}

public enum Heat: Int, Sendable, Comparable, CaseIterable { case nominal, fair, serious, critical
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}
/// How the picture may move on this phone at the moment. It never changes production.
public struct PictureMotion: Sendable, Equatable {
    /// Pulses, zooms and closing frames move. Places brighten slowly.
    public var moves: Bool, brightens: Bool, framesPerSecond: Int
    // @spec CLI-UI-006, CLI-UI-011, CLI-PIC-036, CLI-PIC-039
    public init(reduceMotion: Bool, lowPower: Bool, heat: Heat) {
        let saving = lowPower || heat == .serious
        moves = !reduceMotion && heat != .critical; brightens = moves && !saving; framesPerSecond = heat == .critical ? 0 : saving ? 30 : 60
    }
}
/// Sizes and what is drawn, in points.
public enum PictureLayout {
    public enum Drawn: Sendable { case nothing, picture, strip }
    public static let stripHeight = 120.0
    /// `room` is the height of the window below the top row.
    // @spec CLI-PIC-026
    public static func height(width: Double, room: Double) -> Double { min(width * Picture.height / Picture.width, 480, room) }
    /// `seen` is how much of the picture's height is still below the top row. `assisted` is true while VoiceOver or Switch Control runs.
    // @spec CLI-PIC-027, CLI-PIC-031
    public static func showsStrip(seen: Double, window: Double, largeText: Bool, assisted: Bool) -> Bool { seen <= stripHeight && window >= 600 && !largeText && !assisted }
    /// `hidden` is true below a sheet and in the background.
    // @spec CLI-PIC-040, CLI-PIC-041
    public static func drawn(seen: Double, strip: Bool, hidden: Bool) -> Drawn { hidden ? .nothing : strip ? .strip : seen > 0 ? .picture : .nothing }
}
