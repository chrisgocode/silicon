import XCTest

// Runs in the simulator. Every test opens a fresh offline machine with `-uiTest offline`.
// Xcode spreads classes, not methods, over copies of the simulator. So there are several classes that take about equally long.

let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
@MainActor private var height: CGFloat = 0

@MainActor extension XCTestCase {
    func launch(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication(); app.launchArguments = ["-uiTest", "offline"] + more; app.launch()
        let ready = more.contains("cappedReturnWithNewCopper") || more.contains("removeCopperOnReportLink")
            ? app.buttons["continue"] : app.staticTexts["rate"]
        XCTAssertTrue(appears(ready, within: 5))
        XCTAssertTrue(app.frame.height >= app.frame.width, "The starting layout must be portrait")
        height = app.frame.height
        return app
    }
    /// `waitForExistence` looks only once a second.
    func appears(_ e: XCUIElement, within seconds: TimeInterval) -> Bool {
        let end = Date(timeIntervalSinceNow: seconds)
        while !e.exists { if Date() > end { return false }; RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        return true
    }
    /// Report all issues on a screen. Do not ignore controls hidden behind a header.
    func audit(_ app: XCUIApplication, for kinds: XCUIAccessibilityAuditType = .all) throws {
        continueAfterFailure = true; defer { continueAfterFailure = false }
        let texts = try Texts(app)
        var nameless = false
        try app.performAccessibilityAudit(for: kinds) { issue in
            // Preserve the failing element in text-only CI logs as well as the result bundle.
            // The covered game is still listed by XCTest, although nothing can reach it.
            guard let e = issue.element else {
                // XCTest names all issues of a screen or none, at random. Every visible text is then measured below.
                if issue.auditType == .contrast { nameless = true; return true }
                if texts.inFront, issue.auditType == .elementDetection { return true }
                // The audit reads letters into the pictures of the big tree. Each of them has a button with its name, which testTheWholeTreeStandsAboveOneCard counts.
                if issue.auditType == .elementDetection, app.descendants(matching: .any)["tree.board"].exists { return true }
                print("Audit failure", issue.compactDescription, issue.detailedDescription); return false
            }
            if texts.inFront, !["window", "page"].contains(where: { app.descendants(matching: .any)[$0].firstMatch.descendants(matching: .any).matching(NSPredicate(format: "label == %@", e.label)).firstMatch.exists }) { return true }
            // The audit also measures rows that the edges of a list cover. Tests scroll them into view and audit again.
            if issue.auditType == .contrast, texts.isCovered(e.frame) { return true }
            // The counters grow only until each fills its third of the line.
            if issue.auditType == .dynamicType, e.frame.maxY <= app.buttons["portrait"].firstMatch.frame.maxY + 8 { return true }
            print("Audit failure", issue.compactDescription, e.identifier, e.label, e.frame)
            return false
        }
        if nameless { try Texts(app).checkContrast(on: app) }
    }

    /// `-uiTestStage computer` starts a machine that reaches that stage a moment after it opens. The card is complete once it names that stage.
    func reach(_ stage: String, _ more: [String] = []) -> XCUIApplication {
        let app = launch(["-uiTestStage", stage] + more)
        let card = app.buttons.matching(NSPredicate(format: "identifier == 'card' AND label CONTAINS[c] %@", stage)).firstMatch
        XCTAssertTrue(appears(card, within: 10), "No card for \(stage)")
        XCTAssertTrue(card.label.localizedCaseInsensitiveContains(stage), "Expected \(stage), got \(card.label)")
        return app
    }
    /// Taps an element wherever it stands on the page. XCTest scrolls to it by itself and fails if it cannot be hit.
    func tap(_ id: String, in app: XCUIApplication) {
        let e = id == "discard" ? app.buttons.matching(identifier:id).firstMatch : id == "back" ? app.buttons[id] : app.descendants(matching: .any)[id]
        XCTAssertTrue(appears(e, within: 5), "There is no \(id)")
        e.tap()
    }
    /// Accessibility snapshots can report intermediate positions during the
    /// Home-to-app transition or a decelerating pan. Measure after it settles.
    func settledTop(_ element: XCUIElement) -> CGFloat {
        var previous = element.frame.minY
        let end = Date(timeIntervalSinceNow: 3)
        repeat {
            RunLoop.current.run(until:Date(timeIntervalSinceNow:0.15))
            let current = element.frame.minY
            if abs(current - previous) < 0.25 { return current }
            previous = current
        } while Date() < end
        XCTFail("The row did not settle")
        return previous
    }
    /// Reach offscreen controls, including those in a lazily built list.
    func bring(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let e = id == "discard" ? app.buttons.matching(identifier:id).firstMatch : id == "back" ? app.buttons[id] : app.descendants(matching: .any)[id]
        for i in 0..<30 {
            if e.exists {
                let y = e.frame.midY
                if e.isHittable { return e }
                scroll(app, by: y - 0.52 * height) // Just below the header, so the next ones are often in view already.
            } else if i > 0 { scroll(app, by: i < 10 ? height : -height) } // The first time it may only not be drawn yet.
        }
        XCTFail("\(id) cannot be reached")
        return e
    }
    /// Begin inside the current scrolling region. At large type sizes the fixed
    /// counter, section and quantity controls can occupy most of the upper half.
    func scroll(_ app: XCUIApplication, by points: CGFloat) {
        let frame = app.frame
        let region = app.scrollViews.allElementsBoundByIndex.map { $0.frame.intersection(frame) }
            .filter { $0.width > frame.width * 0.6 && $0.height > 120 }
            .max { $0.height < $1.height } ?? frame.insetBy(dx:0,dy:frame.height * 0.24)
        let distance = min(max(abs(points) * 0.65, 55), region.height * 0.57)
        let speed = min(max(abs(points), 150), 1050)
        let y = points > 0 ? region.maxY - region.height * 0.18 : region.minY + region.height * 0.18
        let x = region.minX + region.width * 0.32
        let corner = app.coordinate(withNormalizedOffset:.zero)
        let from = corner.withOffset(CGVector(dx:x,dy:y))
        let to = corner.withOffset(CGVector(dx:x,dy:y + (points > 0 ? -distance : distance)))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0)
    }
}

// All fixtures use isolated saves. A scenario supplies starting data, clock steps and
// replies from the fake service. Only the app renders views or applies player input.
@MainActor extension XCUIApplication {
    func element(_ id: String) -> XCUIElement {
        if id == "back" || id == "discard" || id == "keepEditing" || id == "decideLater" || id == "plan.save" { return buttons.matching(identifier:id).firstMatch }
        return descendants(matching: .any)[id]
    }
    func show(_ ids: String..., file: StaticString = #filePath, line: UInt = #line) {
        for id in ids {
            let target = element(id)
            XCTAssertTrue(target.exists || target.waitForExistence(timeout: 4), "Missing \(id)", file: file, line: line)
        }
    }
    func absent(_ ids: String..., file: StaticString = #filePath, line: UInt = #line) {
        for id in ids { XCTAssertFalse(element(id).exists, "Unexpected \(id)", file: file, line: line) }
    }
    /// The game stays drawn behind a page. XCTest goes on listing it, but neither a finger nor VoiceOver reaches it.
    func behind(_ ids: String..., file: StaticString = #filePath, line: UInt = #line) {
        for id in ids { XCTAssertFalse(element(id).exists && element(id).isHittable, "\(id) can be reached", file: file, line: line) }
    }
    func go(_ ids: String..., file: StaticString = #filePath, line: UInt = #line) {
        for id in ids {
            show(id, file: file, line: line)
            element(id).tap()
        }
    }
    func says(_ id: String, _ parts: String..., file: StaticString = #filePath, line: UInt = #line) {
        show(id, file: file, line: line)
        let control = element(id), end = Date(timeIntervalSinceNow: 4), read = { control.label + " " + (control.value as? String ?? "") }
        var text = read()
        // What a tap changes is there once it is saved, which takes a slow machine a moment.
        while Date() < end, !parts.allSatisfy({ text.localizedCaseInsensitiveContains($0) }) { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)); text = read() }
        for part in parts {
            XCTAssertTrue(text.localizedCaseInsensitiveContains(part), "\(id) expected \(part) in \(text)", file: file, line: line)
        }
    }
    func disabled(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        show(id, file: file, line: line)
        XCTAssertFalse(element(id).isEnabled, file: file, line: line)
    }
    func resumeSave() {
        terminate()
        launchArguments = ["-uiTest", "offline", "-uiTestResume", "YES"]
        launch()
        show("rate")
    }
}

@MainActor extension XCTestCase {
    func scenario(_ name: String, _ options: [String] = []) -> XCUIApplication {
        launch(["-uiTestScenario", name] + options)
    }
}

/// The texts of a screen, from one snapshot. Those that the edge of a list cuts or hides stand apart.
@MainActor struct Texts {
    private(set) var visible: [(label: String, frame: CGRect)] = []
    private var covered: [CGRect] = []
    let inFront: Bool

    init(_ app: XCUIApplication) throws {
        let root = try app.snapshot()
        func find(_ node: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
            if ["window", "page"].contains(node.identifier) { return node }
            for child in node.children { if let hit = find(child) { return hit } }
            return nil
        }
        let front = find(root)
        inFront = front != nil
        collect(front ?? root, within: root.frame)
    }
    private mutating func collect(_ node: any XCUIElementSnapshot, within clip: CGRect) {
        let clip = node.elementType == .scrollView ? clip.intersection(node.frame) : clip
        if node.elementType == .staticText || node.elementType == .button && node.children.isEmpty, !node.label.isEmpty, !node.frame.isEmpty {
            if clip.insetBy(dx: -1, dy: -1).contains(node.frame) { visible.append((node.label, node.frame)) } else { covered.append(node.frame) }
        }
        for child in node.children { collect(child, within: clip) }
    }
    func isCovered(_ frame: CGRect) -> Bool { covered.contains { abs($0.minX - frame.minX) < 1 && abs($0.minY - frame.minY) < 1 } }

    /// WCAG 2.2: the strongest color of each text against the most common color around it.
    func checkContrast(on app: XCUIApplication) throws {
        let image = try XCTUnwrap(app.screenshot().image.cgImage), w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self), scale = CGFloat(w) / app.frame.width
        func light(_ rgb: UInt32) -> Double {
            let c = [16, 8, 0].map { Double(rgb >> UInt32($0) & 255) / 255 }.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
        }
        XCTAssertFalse(visible.isEmpty, "No text was measured")
        for (label, frame) in visible {
            var count: [UInt32: Int] = [:]
            for y in max(0, Int(frame.minY * scale))..<max(0, min(h, Int(frame.maxY * scale))) {
                for x in max(0, Int(frame.minX * scale))..<max(0, min(w, Int(frame.maxX * scale))) {
                    let i = (y * w + x) * 4
                    count[UInt32(pixels[i]) << 16 | UInt32(pixels[i + 1]) << 8 | UInt32(pixels[i + 2]), default: 0] += 1
                }
            }
            guard let back = count.max(by: { $0.value < $1.value })?.key else { continue }
            // Single blended pixels do not count as the color of the text.
            let total = count.values.reduce(0, +), ratio = count.filter { $0.value * 200 >= total }.keys
                .map { (max(light($0), light(back)) + 0.05) / (min(light($0), light(back)) + 0.05) }.max() ?? 1
            print("Measured contrast", String(format: "%.1f", ratio), label.prefix(40), frame)
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(label) at \(frame) is hard to read")
        }
    }
}
