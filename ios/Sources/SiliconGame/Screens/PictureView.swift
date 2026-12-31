#if os(iOS)
import SwiftUI

// Turns the drawing steps of a picture into colors. Everything about what is drawn, where and when is decided in Picture.swift, PictureDrawing.swift and PictureMotion.swift.

/// Draws pictures as finished images. An earlier machine inside a later one is drawn once and then stamped, turned where needed.
@MainActor private final class Painter {
    static let shared = Painter()
    private struct Key: Hashable { let stage: MachineStage, pixels: Int, contrast: Bool }
    private var small: [Key: UIImage] = [:]

    // @spec CLI-PIC-001, CLI-PIC-037
    func image(_ p: Picture, width: Double, scale: Double, contrast: Bool, inside: Bool = false) -> UIImage {
        draw(width, scale, opaque: true) { c, one in
            c.setFillColor(self.color(Palette.page)); c.fill(CGRect(x: 0, y: 0, width: Picture.width + 2, height: Picture.height + 2)) // The last row of pixels too.
            for ink in p.still(contrast: contrast) { self.draw(ink, c, one, scale, contrast, inside) }
        }
    }
    /// Only the light of Overclock, to lie over the picture.
    // @spec CLI-PIC-012
    func glow(_ p: Picture, width: Double, scale: Double) -> UIImage {
        let glowing = p.glowing
        return draw(width, scale, opaque: false) { c, one in
            for ink in p.still() where glowing.contains(ink.subject) {
                c.saveGState(); defer { c.restoreGState() }
                let tone = self.color(Palette.line(ink.layer))
                c.setShadow(offset: .zero, blur: 9 * scale / max(1, one), color: tone); c.setStrokeColor(tone); c.setFillColor(tone); self.turn(ink, c)
                if case .line(let w) = ink.style { self.trace(ink.points, c); c.setAlpha(0.75); c.setLineWidth(max(w, one)); c.strokePath() } else {
                    c.setAlpha(0.3); c.fill(ink.box.rect); c.setAlpha(0.9); c.stroke(ink.box.rect, width: 1.6 * one)
                }
            }
        }
    }
    /// `one` is one point of the screen, measured in the picture.
    private func draw(_ width: Double, _ scale: Double, opaque: Bool, _ steps: @escaping (CGContext, Double) -> Void) -> UIImage {
        let unit = max(1, width) / Picture.width, format = UIGraphicsImageRendererFormat(); format.opaque = opaque; format.scale = scale; format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: Picture.width * unit, height: Picture.height * unit), format: format).image { c in c.cgContext.scaleBy(x: unit, y: unit); steps(c.cgContext, 1 / unit) }
    }
    private func draw(_ ink: Ink, _ c: CGContext, _ one: Double, _ scale: Double, _ contrast: Bool, _ inside: Bool) {
        c.saveGState(); defer { c.restoreGState() }
        // Lines inside a small machine are thin, so they are brighter.
        let tone = color(Palette.line(ink.layer)), box = ink.box.rect, form = Contour(ink)
        var opacity = ink.opacity
        if case .line = ink.style, inside { opacity = max(0.6, opacity) }
        c.setStrokeColor(tone); c.setFillColor(tone); c.setAlpha(opacity); turn(ink, c)
        switch ink.style {
        case .solid: c.setAlpha(opacity * 0.92); fill(form, c); if form.drawn { c.setAlpha(opacity); stroke(form, 1.2 * one, c) }
        case .line(let width): trace(ink.points, c); c.setLineWidth(max(width, 0.8 * one)); c.strokePath()
        case .dashed(let closed):
            c.setLineWidth(one); c.setLineDash(phase: 0, lengths: [3 * one, 3 * one])
            if ink.points.isEmpty { stroke(form, one, c) } else { trace(ink.points, c); c.strokePath() }
            if closed > 0, closed < 1 { // The part of the outline that is already closed.
                c.setAlpha(1); c.setLineDash(phase: 0, lengths: [form.length * closed, 1e4]); stroke(form, 1.6 * one, c)
            }
        case .hatched where !ink.points.isEmpty: // A line whose width is not used.
            c.setAlpha(0.8); trace(ink.points, c); c.setLineWidth(10); c.replacePathWithStrokedPath(); let area = c.path!; c.clip(); hatch(area.boundingBox, ink.layer, c, one)
        case .hatched:
            c.setAlpha(opacity * (form.drawn ? 0.55 : 0.13)); fill(form, c)
            if box.width / one >= 7 { c.saveGState(); c.addPath(form.inner); c.clip(); c.setAlpha(opacity * 0.55); hatch(box, ink.layer, c, one); c.restoreGState() }
            c.setAlpha(opacity); stroke(form, 1.2 * one, c)
        case .machine(let stage):
            let width = box.width / one
            if width >= 13 { nested(stage, width, scale, contrast).draw(in: box) } else { c.setAlpha(0.35); c.fill(box) }
            c.setAlpha(contrast ? 1 : 0.8); c.stroke(box, width: 1.2 * one)
        }
    }
    private func fill(_ f: Contour, _ c: CGContext) { c.addPath(f.inner); c.fillPath() }
    private func stroke(_ f: Contour, _ width: Double, _ c: CGContext) { c.addPath(f.outline); c.setLineWidth(width); c.strokePath() }
    func nested(_ stage: MachineStage, _ width: Double, _ scale: Double, _ contrast: Bool) -> UIImage {
        let key = Key(stage: stage, pixels: Int((width * scale).rounded()), contrast: contrast)
        if let made = small[key] { return made }
        if small.count > 160 { small = [:] } // The window has changed its size several times.
        let made = image(.full(stage), width: width, scale: scale, contrast: contrast, inside: true)
        small[key] = made; return made
    }
    private func hatch(_ box: CGRect, _ layer: Layer, _ c: CGContext, _ one: Double) {
        let lean = box.height * layer.slope
        for x in stride(from: box.minX - abs(lean), to: box.maxX + abs(lean), by: max(6, 3.2 * one)) { c.move(to: CGPoint(x: x, y: box.maxY)); c.addLine(to: CGPoint(x: x + lean, y: box.minY)) }
        c.setLineWidth(1.1 * one); c.strokePath()
    }
    private func trace(_ points: [Point], _ c: CGContext) { c.beginPath(); c.addLines(between: points.map { CGPoint(x: $0.x, y: $0.y) }) }
    private func turn(_ ink: Ink, _ c: CGContext) {
        guard ink.turn != 0 else { return }
        let b = ink.box.rect; c.translateBy(x: b.midX, y: b.midY); c.rotate(by: ink.turn); c.translateBy(x: -b.midX, y: -b.midY)
    }
    private func color(_ hex: UInt32) -> CGColor { UIColor(Color(hex: hex)).cgColor }
}
/// The finished machine of a stage as a sharp image of this width.
@MainActor enum Drawing { static func of(_ stage: MachineStage, width: Double, scale: Double) -> UIImage { Painter.shared.nested(stage, width, scale, PhoneState.shared.contrast) } }
/// The outline of a place and the part of it that is filled. A box is whole, a cell half full, power two bars and a node a ring, so each can be told at four points without its color.
// @spec CLI-PIC-069
private struct Contour {
    let outline: CGPath, inner: CGPath, length: Double, drawn: Bool
    init(_ ink: Ink) {
        let b = ink.box.rect, whole = CGPath(rect: b, transform: nil)
        drawn = ink.shape != nil && ink.shape != .box
        switch ink.shape {
        case .cell:
            outline = whole; length = 2 * (b.width + b.height)
            inner = CGPath(rect: CGRect(x: b.minX, y: b.midY, width: b.width, height: b.height / 2), transform: nil)
        case .bars:
            // Beside each other along the longer side, with a gap that stays open when it is small.
            let bars = CGMutablePath(), wide = b.width >= b.height, w = wide ? b.width * 0.38 : b.width, h = wide ? b.height : b.height * 0.38
            bars.addRect(CGRect(x: b.minX, y: b.minY, width: w, height: h)); bars.addRect(CGRect(x: b.maxX - w, y: b.maxY - h, width: w, height: h))
            outline = bars; inner = bars; length = 2 * (w + h)
        case .ring:
            let hole = b.insetBy(dx: b.width * 0.3, dy: b.height * 0.3), band = CGMutablePath()
            outline = CGPath(ellipseIn: b, transform: nil); length = .pi * (b.width + b.height) / 2
            band.addEllipse(in: b); band.addPath(CGPath(ellipseIn: hole, transform: nil).reversed()); inner = band
        default: outline = whole; inner = whole; length = 2 * (b.width + b.height)
        }
    }
}
private extension CGPath {
    /// Turned around, so that the winding rule leaves the hole of a ring open.
    func reversed() -> CGPath { UIBezierPath(cgPath: self).reversing().cgPath }
}
private extension Box { var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) } }

/// The machine as one view shows it at the moment. The page, the strip and the machine alone have one each.
@MainActor @Observable final class LiveMachine {
    private(set) var show: PictureShow?
    private(set) var arrivals = Arrivals()
    private(set) var glow = Glow(false)
    /// True for a moment after something has changed, so that a picture without steady motion draws this and then rests.
    private(set) var awake = false
    @ObservationIgnored private var save = ""
    @ObservationIgnored private var ends: Task<Void, Never>?
    @ObservationIgnored private var rests: Task<Void, Never>?
    @ObservationIgnored fileprivate var flow = Flow()
    @ObservationIgnored private var made: [Kind: (from: Made, image: UIImage)] = [:]
    @ObservationIgnored private var steps: (of: Picture, still: [Ink])?
    fileprivate enum Kind: Hashable { case still, glow, stage(MachineStage) }
    fileprivate struct Made: Equatable { let picture: Picture, width: Double, scale: Double, contrast: Bool }
    static var now: Double { Date.now.timeIntervalSinceReferenceDate }

    /// `zoomFrom` is the stage the large picture last showed. A strip passes nothing for `shown` and starts with the present stage.
    // @spec CLI-PIC-020, CLI-PIC-023, CLI-PIC-025, CLI-PIC-052
    func update(_ screen: Screen, large: Bool, seen: Double, _ motion: PictureMotion, shown: @escaping @MainActor (MachineStage) -> Void = { _ in }) {
        guard let p = screen.panel.picture else { return }
        let now = Self.now, first = large ? screen.zoomFrom ?? p.stage : p.stage
        if save != screen.saveId { save = screen.saveId; show = PictureShow(first); glow = Glow(p.overclock); arrivals = Arrivals() }
        else if large, let from = screen.zoomFrom, from > show!.stage { show = PictureShow(from) } // Another device had already shown the stages before it.
        let lit = glow; glow.update(p.overclock, at: now)
        if show!.update(at: now, to: p.stage, zooms: screen.zoomFrom != nil && motion.framesPerSecond > 0, seen: seen, reduceMotion: !motion.moves) { shown(show!.stage) }
        if lit != glow || show!.ends != nil { wake() }
        ends?.cancel()
        if let end = show!.ends { ends = Task { [weak self] in try? await Task.sleep(for: .seconds(max(0, end - now) + 0.01)); if !Task.isCancelled { self?.update(screen, large: large, seen: seen, motion, shown: shown) } } }
    }
    /// For a picture that belongs to no save.
    func hold(_ p: Picture) { save = "-"; show = PictureShow(p.stage); glow = Glow(p.overclock) }
    func add(_ target: Target, seen: Bool) { arrivals.add(target, at: Self.now, seen: seen); if seen { wake() } }
    private func wake() {
        awake = true; rests?.cancel()
        rests = Task { [weak self] in try? await Task.sleep(for: .seconds(1.3)); if !Task.isCancelled { self?.awake = false } }
    }
    fileprivate func still(_ p: Picture) -> [Ink] {
        if let steps, steps.of == p { return steps.still }
        let still = p.still(); steps = (p, still); return still
    }
    /// The last image, unless something in it has changed. Pulses move over it, so their distance does not matter.
    // @spec CLI-PIC-040
    fileprivate func image(_ kind: Kind, _ picture: Picture, _ width: Double, _ scale: Double, _ contrast: Bool, drawn: Bool = true) -> UIImage {
        var p = picture; p.pulses = 0; p.overclock = kind == .glow // The light still fades when Overclock is over.
        let from = Made(picture: p, width: width, scale: scale, contrast: contrast)
        if let last = made[kind], last.from == from || !drawn { return last.image }
        let image = kind == .glow ? Painter.shared.glow(p, width: width, scale: scale) : Painter.shared.image(p, width: width, scale: scale, contrast: contrast)
        made[kind] = (from, image); return image
    }
    fileprivate func forgetStages() { made = made.filter { if case .stage = $0.key { false } else { true } } }
}

/// The machine without its marks. At rest it is one finished image. Only pulses, work, arrivals and a zoom are drawn for each frame.
// @spec CLI-UI-001, CLI-UI-004, CLI-UI-006, CLI-UI-011, CLI-UI-021, CLI-UI-048, CLI-PIC-022, CLI-PIC-035, CLI-PIC-038
struct MachineView: View {
    let live: LiveMachine, picture: Picture, width: Double, drawn: Bool, motion: PictureMotion
    @SwiftUI.Environment(\.displayScale) private var scale
    var body: some View {
        if let show = live.show, width > 0 {
            let size = CGSize(width: width, height: width * Picture.height / Picture.width), contrast = PhoneState.shared.contrast
            let still = drawn && motion.framesPerSecond > 0 && (motion.moves || live.awake), now = picture.at(show.stage)
            ZStack {
                Image(uiImage: live.image(.still, now, width, scale, contrast, drawn: drawn)).resizable()
                if drawn {
                    TimelineView(.animation(minimumInterval: 1 / Double(max(1, motion.framesPerSecond)), paused: !still)) { t in
                        // A picture at rest shows how everything ends.
                        ZStack { frame(show, still ? t.date.timeIntervalSinceReferenceDate : .infinity, contrast) }
                    }
                }
            }
            .frame(width: size.width, height: size.height).clipped().accessibilityHidden(true).accessibilityIgnoresInvertColors()
        }
    }
    @ViewBuilder private func frame(_ show: PictureShow, _ time: Double, _ contrast: Bool) -> some View {
        let glow = live.glow.level(at: time), next = picture.at(show.next), framing = show.framing(at: time, width: width)
        switch show.phase {
        case .zooming(let from, let to): zoom(show, from, to, framing, time, contrast)
        case .fading: Image(uiImage: live.image(.stage(show.next), next, width, scale, contrast)).resizable().opacity(show.done(at: time))
        case .resting, .waiting: Color.clear.onAppear { live.forgetStages() }
        }
        let resting = show.phase == .resting || show.phase == .waiting
        if resting, glow > 0 { Image(uiImage: live.image(.glow, next, width, scale, contrast)).resizable().opacity(glow).blendMode(.plusLighter) }
        Canvas { c, _ in
            c.blendMode = .plusLighter; c.translateBy(x: framing.x, y: framing.y); c.scaleBy(x: framing.scale, y: framing.scale)
            let one = 1 / framing.scale, ink = live.still(next)
            if motion.moves { pulses(&c, ink, next.pulses, time, one, glow) }
            // While it zooms, the work of the new machine begins gently.
            if motion.brightens { work(&c, ink, next, time, resting ? 1 : show.done(at: time)) }
            if resting { arrivals(&c, ink, next, time, one) }
        }
        .blendMode(.plusLighter)
    }
    /// Every picture between the two stages lies in the next one, each as a sharp image.
    // @spec CLI-PIC-020, CLI-PIC-021
    private func zoom(_ show: PictureShow, _ from: MachineStage, _ to: MachineStage, _ f: Framing, _ time: Double, _ contrast: Bool) -> some View {
        let stages = MachineStage.allCases.filter { $0 >= from && $0 <= to }.reversed()
        return Canvas(opaque: true) { c, _ in
            for stage in stages {
                let b = Picture.place(of: stage, in: to), box = CGRect(x: f.x + b.x * f.scale, y: f.y + b.y * f.scale, width: b.width * f.scale, height: b.height * f.scale)
                // At the end the finished machine of the new picture takes over.
                c.opacity = stage == to ? 1 : min(1, (1 - show.done(at: time)) * 5)
                c.draw(Image(uiImage: live.image(.stage(stage), picture.at(stage), width, scale, contrast)), in: box)
            }
        }
    }
    // @spec CLI-PIC-007, CLI-PIC-008
    private func pulses(_ c: inout GraphicsContext, _ still: [Ink], _ share: Double, _ time: Double, _ one: Double, _ glow: Double) {
        let way = live.flow.run(to: time, share: share, glow: glow)
        for (i, ink) in still.enumerated() {
            guard case .line(let width) = ink.style, ink.subject != .other else { continue }
            let cool = ink.subject == .coolers, tone = Color(hex: Palette.line(ink.layer)), dash: [CGFloat] = cool ? [40, 22] : [CGFloat(Flow.pulse), CGFloat(Flow.gap(share))]
            var path = Path(); path.addLines(ink.points.map { CGPoint(x: $0.x, y: $0.y) })
            // Cooling flows slowly and at the same speed at all times.
            let phase = cool ? -(time * 26).truncatingRemainder(dividingBy: 62) : -way - Double(i % 7) * 17
            func stroke(_ w: Double, _ color: Color, _ opacity: Double) { c.opacity = opacity; c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w, dash: dash, dashPhase: phase)) }
            stroke(width + 7 * one, tone, (cool ? 0.06 : 0.12) * (1 + glow))
            stroke(max(width * (cool ? 0.5 : 0.8), 1.2 * one), tone, cool ? 0.5 : 0.9)
            if glow > 0, !cool { stroke(max(width * 0.5, one), .white, glow * 0.8) }
        }
        c.opacity = 1
    }
    /// Filled places brighten and dim, each at its own pace.
    private func work(_ c: inout GraphicsContext, _ still: [Ink], _ p: Picture, _ time: Double, _ share: Double) {
        for (i, ink) in still.enumerated() {
            switch ink.subject {
            case .place(let group, let n) where n < p.places[group]!.count: break
            case .lab(let n) where p.labs[n]: break
            default: continue
            }
            let light = max(0, sin(time * (0.9 + Double(i * 7 % 5) * 0.18) + Double(i) * 2.4))
            c.opacity = light * light * light * 0.22 * share; draw(ink, &c) { c, _ in c.fill(Path(Contour(ink).inner), with: .color(Color(hex: Palette.line(ink.layer)))) }
        }
        c.opacity = 1
    }
    // @spec CLI-PIC-013, CLI-PIC-015, CLI-PIC-036
    private func arrivals(_ c: inout GraphicsContext, _ still: [Ink], _ p: Picture, _ time: Double, _ one: Double) {
        for a in live.arrivals.now(at: time) {
            let light = a.target.isLarge ? live.arrivals.light(at: time) : min(1, a.progress * 10, (1 - a.progress) * 3)
            // The frame starts outside and closes in. Without motion it stands on its place from the start.
            let open = motion.moves ? pow(1 - min(1, a.progress * 1.6), 2) * 22 * one : 0, line = Arrivals.line * one
            var targets = p.lit(a.target, in: still)
            if case .mark = a.target, width < 200 { targets = p.lit(.machine, in: still) } // The strip has no room for marks.
            for ink in targets {
                c.opacity = light
                if ink.points.isEmpty { draw(ink, &c) { c, box in
                    c.stroke(Path(box.insetBy(dx: -open, dy: -open)), with: .color(.white), lineWidth: line)
                    if a.target != .machine { c.opacity = light * 0.35; c.fill(Path(Contour(ink).inner), with: .color(Color(hex: Palette.line(ink.layer)))) }
                } } else {
                    var path = Path(); path.addLines(ink.points.map { CGPoint(x: $0.x, y: $0.y) }); c.stroke(path, with: .color(.white), lineWidth: line + open)
                }
            }
        }
        c.opacity = 1
    }
    private func draw(_ ink: Ink, _ c: inout GraphicsContext, _ steps: (inout GraphicsContext, CGRect) -> Void) {
        var turned = c; let b = ink.box.rect
        if ink.turn != 0 { turned.translateBy(x: b.midX, y: b.midY); turned.rotate(by: .radians(ink.turn)); turned.translateBy(x: -b.midX, y: -b.midY) }
        steps(&turned, b)
    }
}
/// One small square for each built design. The row belongs to the frame of the picture and stays in place during a zoom.
// @spec CLI-PIC-011
struct Marks: View {
    let live: LiveMachine, marks: [Layer], drawn: Bool
    var body: some View {
        if !marks.isEmpty {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !drawn || !live.awake)) { t in
                let time = drawn && live.awake ? t.date.timeIntervalSinceReferenceDate : .infinity, new = live.arrivals.now(at: time).compactMap { a in if case .mark(let i) = a.target { (i, a.progress) } else { nil } }
                Canvas { c, size in
                    let side = 9.0, step = min(side + 4, (size.width - side) / Double(max(1, marks.count - 1)))
                    for (i, layer) in marks.enumerated() {
                        let box = CGRect(x: Double(i) * step + 0.5, y: 2.5, width: side - 1, height: side - 1), tone = GraphicsContext.Shading.color(layer.line)
                        c.fill(Path(box), with: .color(layer.line.opacity(0.35)))
                        var lines = Path(); let lean = box.height * layer.slope
                        for x in stride(from: box.minX - abs(lean), to: box.maxX + abs(lean), by: 3) { lines.move(to: CGPoint(x: x, y: box.maxY)); lines.addLine(to: CGPoint(x: x + lean, y: box.minY)) }
                        var inner = c; inner.clip(to: Path(box)); inner.stroke(lines, with: tone, lineWidth: 1); c.stroke(Path(box), with: tone, lineWidth: 1)
                        if let (_, p) = new.last(where: { $0.0 == i }) { c.stroke(Path(box.insetBy(dx: -1, dy: -1)), with: .color(.white.opacity(min(1, (1 - p) * 3))), lineWidth: Arrivals.line) }
                    }
                }
            }
            .frame(height: 13).accessibilityHidden(true).accessibilityIgnoresInvertColors()
        }
    }
}
/// Six lamps in the lower edge of the screen, for the last designs.
// @spec CLI-PIC-011
struct Lamps: View {
    static let count = 6
    let live: LiveMachine, marks: [Layer], unit: Double, drawn: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !drawn || !live.awake)) { t in
            let time = drawn && live.awake ? t.date.timeIntervalSinceReferenceDate : .infinity, new = live.arrivals.now(at: time).compactMap { a in if case .mark(let i) = a.target { (i, a.progress) } else { nil } }
            Canvas { c, _ in
                for i in 0..<Self.count {
                    let box = CGRect(x: Double(i) * 6 * unit, y: 0, width: 4 * unit, height: 3 * unit)
                    c.fill(Path(box), with: .color(i < marks.count ? marks[i].line : .shade.opacity(0.75)))
                    if let (_, p) = new.last(where: { $0.0 == i }) { c.stroke(Path(box), with: .color(.white.opacity(min(1, (1 - p) * 3))), lineWidth: Arrivals.line) }
                }
            }
        }.frame(width: 34 * unit, height: 3 * unit).accessibilityHidden(true).accessibilityIgnoresInvertColors()
    }
}
/// The place around the machine with the machine's picture on its screen. While a zoom leads to another place, blocks close over the scene and open on the next one.
// @spec CLI-PIC-065, CLI-PIC-066, CLI-PIC-067, CLI-PIC-068, CLI-PIC-071
struct SceneView: View {
    let live: LiveMachine, present: Surroundings, picture: Picture?, guests: [Item], posts: [OutpostPlace], world: UniverseRow?, overclock: Bool, unit: Double, drawn: Bool, playing: Bool, motion: PictureMotion
    /// With less motion the machine changes at once and its place fades.
    @State private var fade: (change: SceneChange, began: Double)?
    private var change: SceneChange? {
        guard let show = live.show, case .zooming(let from, let to) = show.phase else { return nil }
        let change = SceneChange(from: Surroundings(from), to: Surroundings(to))
        return change.from == change.to ? nil : change
    }
    /// After the last step the machine stands in its first room again.
    // @spec CLI-UNI-030
    private var shown: Surroundings { present == .home ? .home : live.show.map { Surroundings($0.stage) } ?? present }
    var body: some View {
        ZStack {
            if let change, let show = live.show {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !drawn)) { t in moment(change.at(show.done(at: t.date.timeIntervalSinceReferenceDate)), change) }
            } else if let fade {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !drawn)) { t in moment(fade.change.at((t.date.timeIntervalSinceReferenceDate - fade.began) / fade.change.seconds), fade.change) }
            } else { place(shown) }
        }
        .frame(width: Double(Surroundings.width) * unit, height: Double(Surroundings.height) * unit)
        .onChange(of: shown) { old, new in
            guard !motion.moves else { return }
            fade = (SceneChange(from: old, to: new, fades: true), LiveMachine.now)
            Task { try? await Task.sleep(for: .seconds(0.4)); fade = nil }
        }
    }
    @ViewBuilder private func moment(_ m: SceneChange.Moment, _ change: SceneChange) -> some View {
        place(m.shown)
        if m.opacity > 0 { place(change.to).opacity(m.opacity) }
        if !m.covered.isEmpty {
            Canvas { c, _ in
                var blocks = Path()
                for n in m.covered { blocks.addRect(CGRect(x: Double(n % SceneChange.columns) * 8 * unit, y: Double(n / SceneChange.columns) * 8 * unit, width: 8 * unit, height: 8 * unit)) }
                c.fill(blocks, with: .color(.shade))
            }
        }
    }
    private func place(_ s: Surroundings) -> some View {
        let box = s.screen
        return LoopArt(key: s.loop(overclock: overclock), playing: playing)
            .frame(width: Double(Surroundings.width) * unit, height: Double(Surroundings.height) * unit)
            // Everything starts at the corner of the scene. Without a stack of its own the overlay would center the parts on each other.
            .overlay(alignment: .topLeading) { ZStack(alignment: .topLeading) {
                if s.seats, !guests.isEmpty { Guests(who: guests, unit: unit, playing: playing).offset(x: (box.x + 3) * unit, y: (box.y - 12) * unit) }
                // @spec CLI-PIC-076
                if s.outposts { ForEach(OutpostSpot.all.filter { spot in posts.contains { $0.item == spot.item } }, id: \.item) { spot in
                    if let post = posts.first(where: { $0.item == spot.item })?.post { SmallScreen(spot: spot, post: post, unit: unit) }
                } }
                if s.worlds, let world { SmallWorld(row: world, unit: unit, playing: playing && motion.moves).offset(x: OutpostSpot.world.x * unit, y: OutpostSpot.world.y * unit) }
                if let picture {
                    MachineView(live: live, picture: picture, width: box.width * unit, drawn: drawn, motion: motion)
                        .background(Color.shade)
                        .overlay { if s == .room { Rectangle().strokeBorder(Color.edge, lineWidth: unit) } }
                        .offset(x: box.x * unit, y: box.y * unit)
                    if s != .room { Lamps(live: live, marks: picture.marks, unit: unit, drawn: drawn).offset(x: (box.x + box.width - 34) * unit, y: (box.y + box.height + 3) * unit) }
                    else if !picture.marks.isEmpty { Marks(live: live, marks: picture.marks, drawn: drawn).frame(width: 42 * unit).offset(x: (box.x + 1) * unit, y: (box.y + box.height + 1) * unit) }
                }
            } }
    }
}
/// The outpost of one place in the scene, with the small face of its leader. Its frame lights up once after each new stage.
// @spec CLI-PIC-076, CLI-PIC-077
private struct SmallScreen: View {
    let spot: OutpostSpot, post: Outpost, unit: Double
    @State private var lit = false
    @State private var light = StageLight()
    var body: some View {
        ZStack(alignment: .topLeading) {
            StageImage(stage: post.stage, width: spot.screen.width * unit)
                .border(lit ? Color.gold : Color.edge, width: unit)
                .offset(x: spot.screen.x * unit, y: spot.screen.y * unit)
            Image(uiImage: Sprite.art(Art.face(post.leader.item, small: true))).resizable().interpolation(.none).frame(width: 12 * unit, height: 12 * unit).offset(x: spot.face.x * unit, y: spot.face.y * unit)
        }.accessibilityHidden(true)
            .task(id: post.climbed) {
                lit = light.lights(at: post.climbed)
                guard lit else { return }
                try? await Task.sleep(for: .seconds(StageLight.seconds)); if !Task.isCancelled { lit = false }
            }
    }
}
/// The world of the universe that reaches its next age first. Its frame is the way through the present age, clockwise from the top.
// @spec CLI-UNI-026
private struct SmallWorld: View {
    let row: UniverseRow, unit: Double, playing: Bool
    var body: some View {
        let w = Int(OutpostSpot.world.width), h = Int(OutpostSpot.world.height)
        let ring = (0..<w).map { ($0, 0) } + (1..<h).map { (w - 1, $0) } + (1..<w).map { (w - 1 - $0, h - 1) } + (1..<h - 1).map { (0, h - 1 - $0) }
        ZStack {
            Color(hex: 0x0b0918)
            WorldPicture(globe: row.globe, cell: unit, turns: playing, small: true)
            Canvas { c, _ in
                for (i, at) in ring.enumerated() { c.fill(Path(CGRect(x: Double(at.0) * unit, y: Double(at.1) * unit, width: unit, height: unit)), with: .color(Double(i) < row.share * Double(ring.count) ? .lime : .edge)) }
            }
        }.frame(width: Double(w) * unit, height: Double(h) * unit).accessibilityHidden(true)
    }
}
/// Small companions on the upper edge of the screen. One after the other nods by a pixel with the loop.
// @spec CLI-PIC-074
private struct Guests: View {
    let who: [Item], unit: Double, playing: Bool
    var body: some View {
        TimelineView(.periodic(from: .distantPast, by: 0.25)) { t in
            let beat = playing ? Int(t.date.timeIntervalSinceReferenceDate * 4) % 16 : 1
            HStack(spacing: 6 * unit) {
                ForEach(Array(who.enumerated()), id: \.element) { i, one in
                    Image(uiImage: Sprite.art(Art.face(one, small: true))).resizable().interpolation(.none).frame(width: 12 * unit, height: 12 * unit).offset(y: beat == i * 4 ? -unit : 0)
                }
            }
        }.frame(width: 48 * unit, height: 12 * unit, alignment: .leading).accessibilityHidden(true)
    }
}
/// Everything after which a machine on screen has to look again.
struct Watched: Equatable {
    let save: String, picture: Picture?, from: MachineStage?, motion: PictureMotion, seen: Double
    init(_ s: Screen, _ motion: PictureMotion, _ seen: Double) { save = s.saveId; picture = s.panel.picture; from = s.zoomFrom; self.motion = motion; self.seen = seen }
}
/// What the phone says about itself and the pictures depend on.
@MainActor @Observable final class PhoneState {
    static let shared = PhoneState()
    private(set) var lowPower = false
    private(set) var heat = Heat.nominal
    private(set) var contrast = false
    private init() {
        read()
        for name in [Notification.Name.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification, UIAccessibility.darkerSystemColorsStatusDidChangeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated { PhoneState.shared.read() } }
        }
    }
    private func read() {
        let i = ProcessInfo.processInfo
        lowPower = i.isLowPowerModeEnabled; contrast = UIAccessibility.isDarkerSystemColorsEnabled
        heat = switch i.thermalState { case .nominal: .nominal; case .fair: .fair; case .serious: .serious; case .critical: .critical; @unknown default: .fair }
    }
    // @spec CLI-UI-006, CLI-UI-011, CLI-PIC-039
    func motion(reduceMotion: Bool) -> PictureMotion { PictureMotion(reduceMotion: reduceMotion, lowPower: lowPower, heat: heat) }
}
#endif
