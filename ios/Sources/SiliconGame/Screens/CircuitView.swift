#if os(iOS)
import SwiftUI

/// The machine as a chip layout. Every line is as wide as what its part makes, and at the gate they join into one output as wide as all of them.
/// Under rule 1 only the width of the narrowest line gets through, and the unused width of the others is hatched. Drawing never changes production.
// @spec CLI-UI-001, CLI-UI-004, CLI-UI-006, CLI-UI-011, CLI-UI-021, CLI-UI-048
struct CircuitView: View {
    let panel: Panel, state: MachineState, motion: CircuitMotion
    /// Goes up when a stage is reached. The circuit then swells once.
    var pulse = 0
    @SwiftUI.Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Canvas { c, size in Layout(size, panel, state, scheme == .dark).draw(&c) }
            if motion.movesSignals {
                TimelineView(.animation(minimumInterval: 1 / Double(motion.framesPerSecond))) { t in
                    Canvas { c, size in Layout(size, panel, state, scheme == .dark).signals(&c, at: t.date.timeIntervalSinceReferenceDate, fast: panel.overclock.active) }
                }
            }
        }
        .phaseAnimator([1, 1.05, 1], trigger: motion.movesSignals ? pulse : 0) { view, size in view.scaleEffect(size) } animation: { _ in .easeInOut(duration: 0.3) }
        .accessibilityElement()
        .accessibilityIdentifier("circuit")
        .accessibilityLabel("Circuit. \(Words.list(panel.circuit.map { counted($0.item) })). \(panel.limitingText ?? panel.spoken["circuit"] ?? "").")
        .accessibilityValue(motion.movesSignals ? "moving" : "still")
    }

    private func counted(_ item: Item) -> String {
        let n = state.level(item), one = [.core: "core", .memory: "memory bank", .supply: "power supply"][item] ?? item.rawValue
        return "\(n) \(n == 1 ? one : item == .supply ? "power supplies" : one + "s")"
    }

    private struct Layout {
        struct Line { let item: Item, count: Int, layer: Layer, y: CGFloat, width: CGFloat, used: CGFloat }
        let size: CGSize, dark: Bool, lines: [Line], output: CGFloat, gate: CGRect, gateX: CGFloat, blockWidth: CGFloat, blockHeight: CGFloat, middle: CGFloat

        init(_ size: CGSize, _ p: Panel, _ s: MachineState, _ dark: Bool) {
            self.size = size; self.dark = dark
            let row = size.height / CGFloat(max(2, p.circuit.count)), adds = p.limiting == nil, most = row * (adds ? 0.6 : 0.4)
            blockHeight = row * 0.8; blockWidth = size.width * 0.3; gateX = size.width * 0.62; middle = size.height / 2
            // Power joins straight from the middle, so Core stays above and Memory below.
            let order = p.circuit.count == 3 ? [p.circuit[0], p.circuit[2], p.circuit[1]] : p.circuit
            let widths = order.map { max(4, most * $0.width) }, least = widths.min() ?? 0, through = adds ? most : least
            lines = order.enumerated().map { i, l in Line(item: l.item, count: s.level(l.item), layer: Layer(l.item), y: row * (CGFloat(i) + 0.5), width: widths[i], used: adds ? widths[i] : least) }
            let box = adds ? CGSize(width: most * 1.15, height: most * 1.25) : CGSize(width: most * 1.5, height: most * 0.64)
            output = through; gate = CGRect(x: gateX - box.width / 2, y: middle - box.height / 2, width: box.width, height: box.height)
        }
        /// A line from its block to the gate, `width` thick.
        private func path(_ y: CGFloat, _ width: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: blockWidth, y: y)); p.addLine(to: CGPoint(x: gateX, y: y)); if y != middle { p.addLine(to: CGPoint(x: gateX, y: middle)) }
            return p.strokedPath(StrokeStyle(lineWidth: width, lineJoin: .miter))
        }
        private func hatch(_ c: inout GraphicsContext, _ area: Path, _ layer: Layer, spacing: CGFloat = 6, opacity: Double = 1) {
            let box = area.boundingRect, lean = box.height * layer.slope; var lines = Path()
            for x in stride(from: box.minX - box.height, to: box.maxX + box.height, by: spacing) {
                lines.move(to: CGPoint(x: x, y: box.maxY)); lines.addLine(to: CGPoint(x: x + lean, y: box.minY))
            }
            var inner = c; inner.clip(to: area); inner.stroke(lines, with: .color(layer.line(dark).opacity(opacity)), lineWidth: 1.5)
        }
        func draw(_ c: inout GraphicsContext) {
            for l in lines {
                if l.used < l.width {
                    hatch(&c, path(l.y, l.width), l.layer, opacity: 0.8)
                    c.stroke(path(l.y, l.width), with: .color(l.layer.line(dark)), lineWidth: 1)
                }
                c.fill(path(l.y, l.used), with: .color(l.layer.line(dark))) // The part that is used.
            }
            c.fill(Path(CGRect(x: gateX, y: middle - output / 2, width: size.width - gateX, height: output)), with: .color(Layer.output.line(dark)))
            c.fill(Path(gate), with: .color(Layer.gate.line(dark)))
            for l in lines { block(&c, at: l.y, count: l.count, l.layer) }
        }
        /// One cell for each part. Above 40 parts the block is full.
        private func block(_ c: inout GraphicsContext, at y: CGFloat, count: Int, _ layer: Layer) {
            let n = min(count, 40), columns = max(1, min(8, n, Int((Double(n) * 1.6).squareRoot().rounded(.up)))), rows = (n + columns - 1) / columns
            let area = CGRect(x: 0, y: y - blockHeight / 2, width: blockWidth, height: blockHeight), gap: CGFloat = n > 12 ? 2 : 4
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
            let speed: CGFloat = fast ? 190 : 70, gap: CGFloat = fast ? 26 : 44
            let toGate = gateX - blockWidth, down = middle - lines[0].y, total = toGate + down + (size.width - gateX)
            var d = CGFloat(time.truncatingRemainder(dividingBy: 1000)) * speed
            d = d.truncatingRemainder(dividingBy: gap)
            for s in stride(from: d, to: total, by: gap) {
                for l in lines where l.y != middle || s < toGate {
                    let y = l.y, mark = min(6, max(2, (s < toGate + down ? l.used : output) * 0.28))
                    let at: CGPoint = s < toGate ? CGPoint(x: blockWidth + s, y: y) : s < toGate + down ? CGPoint(x: gateX, y: y + (y < middle ? 1 : -1) * (s - toGate)) : CGPoint(x: gateX + s - toGate - down, y: middle)
                    c.fill(Path(ellipseIn: CGRect(x: at.x - mark, y: at.y - mark, width: mark * 2, height: mark * 2)), with: .color(dark ? .black.opacity(0.75) : .white.opacity(0.95)))
                    if s >= toGate + down { break }
                }
            }
        }
    }
}
#endif
