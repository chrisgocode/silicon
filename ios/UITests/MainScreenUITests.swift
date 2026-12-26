import XCTest

// Runs in the simulator. Every test opens a fresh offline machine with `-uiTest offline`.
// Xcode spreads classes, not methods, over copies of the simulator. So there are several classes that take about equally long.

private let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
@MainActor private var height: CGFloat = 0

@MainActor private extension XCTestCase {
    func launch(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launchArguments = ["-uiTest", "offline"] + more; app.launch()
        XCTAssertTrue(appears(app.staticTexts["rate"], within: 5))
        height = app.frame.height
        return app
    }
    /// `waitForExistence` looks only once a second.
    func appears(_ e: XCUIElement, within seconds: TimeInterval) -> Bool {
        let end = Date(timeIntervalSinceNow: seconds)
        while !e.exists { if Date() > end { return false }; RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        return true
    }
    /// Says which element an issue belongs to, because Apple's own message leaves it out. One run reports every issue of a screen.
    func audit(_ app: XCUIApplication, for kinds: XCUIAccessibilityAuditType = .all) throws {
        continueAfterFailure = true; defer { continueAfterFailure = false }
        try app.performAccessibilityAudit(for: kinds) { issue in print("AUDIT error \(issue.compactDescription): \(issue.element.map { "\($0.identifier) \($0.label) \($0.frame)" } ?? "no element")"); return false }
    }
    /// `-uiTestStage computer` starts a machine that reaches that stage a moment after it opens. The card is complete once it names that stage.
    func reach(_ stage: String, _ more: [String] = []) -> XCUIApplication {
        let app = launch(["-uiTestStage", stage] + more)
        let last = app.descendants(matching: .any)["card"].descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] %@", stage)).firstMatch
        XCTAssertTrue(appears(last, within: 10), "No card for \(stage)")
        return app
    }
    /// Taps an element wherever it stands on the page. XCTest scrolls to it by itself and fails if it cannot be hit.
    func tap(_ id: String, in app: XCUIApplication) {
        let e = app.descendants(matching: .any)[id]
        XCTAssertTrue(appears(e, within: 5), "There is no \(id)")
        e.tap()
    }
    /// Scrolls straight to an element. Its place is known while it is off screen, and asking for anything takes up to half a second at the largest text size.
    func bring(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let e = app.descendants(matching: .any)[id]
        for i in 0..<30 {
            if let y = (try? e.snapshot())?.frame.midY {
                if y > 0, y < height, e.isHittable { return e }
                scroll(app, by: y - 0.36 * height) // Just below the header, so the next ones are often in view already.
            } else if i > 0 { scroll(app, by: i < 10 ? height : -height) } // The first time it may only not be drawn yet.
        }
        XCTFail("\(id) cannot be reached")
        return e
    }
    /// One drag, then the page rolls on by half its speed per second, as iOS scrolls. Holding still at the end does not stop that, so it counts.
    /// The top fifth is the header, which does not scroll. A shorter way than 60 points could count as a tap.
    func scroll(_ app: XCUIApplication, by points: CGFloat) {
        let far = abs(points), way = min(max(far / 2, 60), 0.65 * height), speed = min(max(2 * (far - way), 100), 2500)
        let start: CGFloat = points > 0 ? 0.87 : 0.28, share = (points > 0 ? way : -way) / height
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start)), to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start - share))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0)
    }
}

@MainActor final class AuditUITests: XCTestCase {
    // @spec CLI-UI-005
    func testTheMainScreenPassesAppleAccessibilityAudit() throws { try audit(launch()) }
    // @spec CLI-UI-005
    func testTheFullMachinePassesAppleAccessibilityAudit() throws {
        let app = reach("workstation")
        sleep(1) // The circuit swells for 0.9 s when a stage is reached.
        try audit(app)
        app.buttons["card.close"].tap()
        for section in ["compute", "memory", "power"] {
            tap("section.\(section)", in: app)
            sleep(1) // While a finger is on a button it fades, and the audit would measure that color.
            try audit(app)
        }
    }
    // @spec CLI-UI-005, CLI-UI-052
    func testTheDesignsSectionPassesAppleAccessibilityAudit() throws {
        let app = reach("server")
        app.buttons["card.close"].tap()
        tap("section.designs", in: app)
        _ = bring("closed.copper", in: app)
        sleep(1)
        try audit(app)
    }
}

@MainActor final class MachineTextUITests: XCTestCase {
    // @spec CLI-UI-005
    func testTheFullMachineWorksAtTheLargestTextSize() throws {
        let app = reach("workstation", largestText)
        tap("card.close", in: app)
        for id in ["section.power", "batch.max", "buy.supply", "buy.regulator", "buy.cooler", "buy.capacitor", "overclock", "research.lowPower", "plan.edit"] { // From top to bottom.
            let e = bring(id, in: app)
            XCTAssertFalse(e.label.isEmpty, "\(id) says nothing")
            if id == "section.power" { e.tap() }
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
}

@MainActor final class DesignTextUITests: XCTestCase {
    // @spec CLI-UI-005
    func testEveryControlWorksAtTheLargestTextSize() throws {
        let app = launch(largestText)
        for id in ["buy.core", "buy.memory", "overclock", "status"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-005, CLI-UI-059
    func testDesignsWorkAtTheLargestTextSize() throws {
        // Workstation, because Server is the last stage with designs and has nothing more to announce.
        let app = reach("workstation", largestText)
        tap("card.close", in: app)
        for id in ["section.designs", "batch.next", "closed.copper", "closed.bus", "designs.more", "overclock"] {
            let e = bring(id, in: app)
            XCTAssertFalse(e.label.isEmpty, "\(id) says nothing")
            if id == "section.designs" { e.tap() }
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
}

@MainActor final class MainScreenUITests: XCTestCase {
    // @spec CLI-UI-006
    func testReducedMotionKeepsTheStatus() {
        let app = launch(["-uiTestReduceMotion", "YES"])
        XCTAssertEqual(app.otherElements["circuit"].value as? String, "still")
        XCTAssertTrue(app.descendants(matching: .any)["status"].exists)
    }
    // @spec CLI-UI-029
    func testAnOpenCardLeavesTheControlsUsable() {
        let app = reach("adder")
        for id in ["buy.core", "overclock"] { XCTAssertTrue(bring(id, in: app).isEnabled) }
        tap("section.power", in: app)
        _ = bring("buy.supply", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["card"].exists, "Only the player closes the card")
    }
    // @spec CLI-UI-024
    func testThePlanIsReorderedWithButtons() {
        let app = reach("computer")
        tap("plan.edit", in: app)
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'plan.row.'"))
        XCTAssertTrue(appears(app.descendants(matching: .any)["plan.row.lowPower"], within: 5))
        let order = { rows.allElementsBoundByIndex.map(\.identifier) }, before = order()
        XCTAssertEqual(before, ["plan.row.parallelism", "plan.row.lithography", "plan.row.lowPower"])
        app.buttons["plan.earlier.lowPower"].tap()
        XCTAssertEqual(order(), ["plan.row.parallelism", "plan.row.lowPower", "plan.row.lithography"])
    }
    // The newest rules in the app have designs.
    // @spec CLI-UI-053
    func testTheFirstDesignStandsBelowTheParts() {
        let app = launch()
        XCTAssertFalse(bring("closed.copper", in: app).label.isEmpty)
    }
}

/// The skill tree. Server pays enough Insights to learn several skills.
@MainActor final class SkillTreeUITests: XCTestCase {
    private func openTree(_ more: [String] = []) -> XCUIApplication {
        let app = reach("server", more)
        tap("card.close", in: app)
        bring("skills", in: app).tap()
        XCTAssertTrue(appears(app.descendants(matching: .any)["tree.insights"], within: 5), "The tree did not open")
        return app
    }
    // @spec CLI-UI-005, CLI-UI-107
    func testTheSkillTreePassesAppleAccessibilityAudit() throws {
        let app = openTree()
        sleep(1)
        try audit(app)
        tap("branch.automation", in: app)
        bring("learn.orders", in: app).tap()
        _ = bring("orders.reserve", in: app)
        sleep(1)
        try audit(app)
    }
    // @spec CLI-UI-107, CLI-UI-098
    func testTheSkillTreeWorksAtTheLargestTextSize() throws {
        let app = openTree(largestText)
        for id in ["tree.next", "branch.automation", "learn.orders", "orders.parts", "orders.upgrades", "orders.designs", "orders.reserve", "skill.autoclock", "skill.teamwork", "rearrange"] {
            let e = bring(id, in: app)
            XCTAssertFalse(e.label.isEmpty, "\(id) says nothing")
            if id == "branch.automation" || id == "learn.orders" { e.tap() }
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-107, CLI-UI-086
    func testThePlacesReadFromTopToBottom() {
        let app = openTree()
        tap("branch.efficiency", in: app)
        XCTAssertTrue(appears(app.descendants(matching: .any)["skill.longBurst"], within: 5))
        let ids = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'skill.'")).allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(ids, ["longBurst", "hotBurst", "nightMode", "recovery", "deepSleep", "redline"].map { "skill.\($0)" })
    }
    // @spec CLI-UI-092, CLI-UI-094, CLI-UI-095
    func testSkillsAreRearrangedOnTheSameTree() {
        let app = openTree()
        tap("learn.dense", in: app)
        tap("rearrange", in: app)
        let confirm = app.buttons["rebuild.confirm"]
        XCTAssertTrue(appears(confirm, within: 5) && !confirm.isEnabled, "Nothing has changed yet")
        tap("mark.dense", in: app)
        tap("branch.efficiency", in: app)
        tap("mark.longBurst", in: app)
        XCTAssertTrue(confirm.isEnabled)
        tap("rebuild.cancel", in: app)
        XCTAssertTrue(appears(app.buttons["learn.longBurst"], within: 5), "Leaving without confirming changes nothing")
    }
}
