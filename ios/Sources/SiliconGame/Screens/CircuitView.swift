#if os(iOS)
import SwiftUI

/// The machine as a chip layout. Both supplies run into the gate, and only the narrower one gets through.
/// The unused width of the other supply is hatched. Drawing never changes production.
// @spec CLI-UI-001, CLI-UI-004, CLI-UI-006, CLI-UI-011
struct CircuitView: View {
    let panel: Panel, cores: Int, memory: Int, motion: CircuitMotion
    @SwiftUI.Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Canvas { c, size in Layout(size, panel, cores, memory, scheme == .dark).draw(&c) }
            if motion.movesSignals {
                TimelineView(.animation(minimumInterval: 1 / Double(motion.framesPerSecond))) { t in
                    Canvas { c, size in Layout(size, panel, cores, memory, scheme == .dark).signals(&c, at: t.date.timeIntervalSinceReferenceDate, fast: panel.overclock.active) }
                }
            }
        }
        .accessibilityElement()
        .accessibilityIdentifier("circuit")
        .accessibilityLabel("Circuit. \(cores) \(cores == 1 ? "core" : "cores") and \(memory) memory \(memory == 1 ? "bank" : "banks"). \(panel.limitingText).")
        .accessibilityValue(motion.movesSignals ? "moving" : "still")
    }

    private struct Layout {
        let size: CGSize, dark: Bool, cores: Int, memory: Int
        let most: CGFloat, core: CGFloat, bank: CGFloat, gateX: CGFloat, blockWidth: CGFloat, topY: CGFloat, bottomY: CGFloat, middle: CGFloat
        var least: CGFloat { min(core, bank) }

        init(_ size: CGSize, _ p: Panel, _ cores: Int, _ memory: Int, _ dark: Bool) {
            self.size = size; self.dark = dark; self.cores = cores; self.memory = memory
            most = size.height * 0.2
            core = max(4, most * min(1, p.balance)); bank = max(4, most * min(1, 1 / p.balance))
            blockWidth = size.width * 0.3; gateX = size.width * 0.62
            topY = size.height * 0.25; bottomY = size.height * 0.75; middle = size.height / 2
        }
        /// A supply line from its block to the gate, `width` thick.
        private func supply(_ y: CGFloat, _ width: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: blockWidth, y: y)); p.addLine(to: CGPoint(x: gateX, y: y)); p.addLine(to: CGPoint(x: gateX, y: middle))
            return p.strokedPath(StrokeStyle(lineWidth: width, lineJoin: .miter))
        }
        private func hatch(_ c: inout GraphicsContext, _ area: Path, _ layer: Layer, spacing: CGFloat = 6, opacity: Double = 1) {
            let box = area.boundingRect; var lines = Path()
            for x in stride(from: box.minX - box.height, to: box.maxX + box.height, by: spacing) {
                let up = layer.slope > 0
                lines.move(to: CGPoint(x: x, y: up ? box.maxY : box.minY)); lines.addLine(to: CGPoint(x: x + box.height, y: up ? box.minY : box.maxY))
            }
            var inner = c; inner.clip(to: area); inner.stroke(lines, with: .color(layer.line(dark).opacity(opacity)), lineWidth: 1.5)
        }
        func draw(_ c: inout GraphicsContext) {
            for (y, width, layer) in [(topY, core, Layer.metal), (bottomY, bank, .diffusion)] {
                hatch(&c, supply(y, width), layer, opacity: 0.8)
                c.stroke(supply(y, width), with: .color(layer.line(dark)), lineWidth: 1)
                c.fill(supply(y, least), with: .color(layer.line(dark))) // The part that is used.
            }
            c.fill(Path(CGRect(x: gateX, y: middle - least / 2, width: size.width - gateX, height: least)), with: .color(Layer.output.line(dark)))
            let gate = CGRect(x: gateX - most * 0.75, y: middle - most * 0.32, width: most * 1.5, height: most * 0.64)
            c.fill(Path(gate), with: .color(Layer.gate.line(dark)))
            block(&c, at: topY, count: cores, .metal); block(&c, at: bottomY, count: memory, .diffusion)
        }
        /// One cell for each part. Above 40 parts the block is full.
        private func block(_ c: inout GraphicsContext, at y: CGFloat, count: Int, _ layer: Layer) {
            let n = min(count, 40), columns = max(1, min(8, n, Int((Double(n) * 1.6).squareRoot().rounded(.up)))), rows = (n + columns - 1) / columns
            let area = CGRect(x: 0, y: y - size.height * 0.2, width: blockWidth, height: size.height * 0.4), gap: CGFloat = n > 12 ? 2 : 4
            let w = (area.width - gap * CGFloat(columns - 1)) / CGFloat(columns), h = (area.height - gap * CGFloat(rows - 1)) / CGFloat(rows)
            for i in 0..<n {
                let cell = Path(CGRect(x: area.minX + CGFloat(i % columns) * (w + gap), y: area.minY + CGFloat(i / columns) * (h + gap), width: w, height: h))
                c.fill(cell, with: .color(layer.line(dark).opacity(dark ? 0.22 : 0.16)))
                hatch(&c, cell, layer, spacing: 5, opacity: 0.65)
                c.stroke(cell, with: .color(layer.line(dark)), lineWidth: 1.5)
            }
        }
        /// Pulses run along the used width of each line at a steady speed.
        func signals(_ c: inout GraphicsContext, at time: Double, fast: Bool) {
            let speed: CGFloat = fast ? 190 : 70, gap: CGFloat = fast ? 26 : 44, mark = max(2, least * 0.28)
            let toGate = gateX - blockWidth, down = middle - topY, total = toGate + down + (size.width - gateX)
            var d = CGFloat(time.truncatingRemainder(dividingBy: 1000)) * speed
            d = d.truncatingRemainder(dividingBy: gap)
            for s in stride(from: d, to: total, by: gap) {
                for y in [topY, bottomY] {
                    let at: CGPoint = s < toGate ? CGPoint(x: blockWidth + s, y: y) : s < toGate + down ? CGPoint(x: gateX, y: y + (y < middle ? 1 : -1) * (s - toGate)) : CGPoint(x: gateX + s - toGate - down, y: middle)
                    c.fill(Path(ellipseIn: CGRect(x: at.x - mark, y: at.y - mark, width: mark * 2, height: mark * 2)), with: .color(dark ? .black.opacity(0.75) : .white.opacity(0.95)))
                    if s >= toGate + down { break }
                }
            }
        }
    }
}
#endif
