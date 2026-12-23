import XCTest

/// Runs in the simulator once the app target exists. It opens a fresh offline machine with `-uiTest offline`.
@MainActor final class MainScreenUITests: XCTestCase {
    private func launch(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launchArguments = ["-uiTest", "offline"] + more; app.launch()
        XCTAssertTrue(app.staticTexts["rate"].waitForExistence(timeout: 5))
        return app
    }
    /// Says which element an issue belongs to. Apple's own message leaves it out.
    private func audit(_ app: XCUIApplication, for kinds: XCUIAccessibilityAuditType = .all) throws {
        try app.performAccessibilityAudit(for: kinds) { issue in print("AUDIT error \(issue.compactDescription): \(issue.element.map { "\($0.identifier) \($0.label) \($0.frame)" } ?? "no element")"); return false }
    }
    // @spec CLI-UI-005
    func testTheMainScreenPassesAppleAccessibilityAudit() throws { try audit(launch()) }
    // @spec CLI-UI-005
    func testEveryControlWorksAtTheLargestTextSize() throws {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for id in ["buy.core", "buy.memory", "overclock", "status"] {
            let e = app.descendants(matching: .any)[id]
            for _ in 0..<6 where !e.isHittable { app.swipeUp() }
            XCTAssertTrue(e.isHittable, "\(id) cannot be reached")
            XCTAssertFalse(e.label.isEmpty)
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-006
    func testReducedMotionKeepsTheStatus() {
        let app = launch(["-uiTestReduceMotion", "YES"])
        XCTAssertEqual(app.otherElements["circuit"].value as? String, "still")
        XCTAssertTrue(app.descendants(matching: .any)["status"].exists)
    }

    // MARK: Machines. `-uiTestStage computer` starts a rule 2 machine that reaches that stage a moment after it opens.

    private func reach(_ stage: String, _ more: [String] = []) -> XCUIApplication {
        let app = launch(["-uiTestStage", stage] + more)
        XCTAssertTrue(app.descendants(matching: .any)["card"].waitForExistence(timeout: 10), "No card for \(stage)")
        return app
    }
    private func bring(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let e = app.descendants(matching: .any)[id]
        for _ in 0..<10 where !e.isHittable { app.swipeUp() }
        for _ in 0..<20 where !e.isHittable { app.swipeDown() } // It can also stand above what is on screen.
        XCTAssertTrue(e.isHittable, "\(id) cannot be reached")
        return e
    }
    // @spec CLI-UI-005
    func testTheFullMachinePassesAppleAccessibilityAudit() throws {
        let app = reach("workstation")
        try audit(app)
        app.buttons["card.close"].tap()
        for section in ["compute", "memory", "power"] {
            bring("section.\(section)", in: app).tap()
            sleep(1) // While a finger is on a button it fades, and the audit would measure that color.
            try audit(app)
        }
    }
    // @spec CLI-UI-005
    func testTheFullMachineWorksAtTheLargestTextSize() throws {
        let app = reach("workstation", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        bring("card.close", in: app).tap()
        for id in ["section.power", "batch.max", "buy.supply", "buy.regulator", "buy.cooler", "buy.capacitor", "overclock", "research.lowPower", "plan.edit"] {
            XCTAssertFalse(bring(id, in: app).label.isEmpty, "\(id) says nothing")
            if id == "section.power" { app.descendants(matching: .any)[id].tap() }
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-029
    func testAnOpenCardLeavesTheControlsUsable() {
        let app = reach("adder")
        for id in ["buy.core", "overclock"] { XCTAssertTrue(bring(id, in: app).isEnabled) }
        bring("section.power", in: app).tap()
        _ = bring("buy.supply", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["card"].exists, "Only the player closes the card")
    }
    // @spec CLI-UI-024
    func testThePlanIsReorderedWithButtons() {
        let app = reach("computer")
        bring("plan.edit", in: app).tap()
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'plan.row.'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        let order = { rows.allElementsBoundByIndex.map(\.identifier) }, before = order()
        XCTAssertEqual(before, ["plan.row.parallelism", "plan.row.lithography", "plan.row.lowPower"])
        app.buttons["plan.earlier.lowPower"].tap()
        XCTAssertEqual(order(), ["plan.row.parallelism", "plan.row.lowPower", "plan.row.lithography"])
    }

    // MARK: Designs. The newest rules in the app have them.

    // @spec CLI-UI-005, CLI-UI-052
    func testTheDesignsSectionPassesAppleAccessibilityAudit() throws {
        let app = reach("server")
        app.buttons["card.close"].tap()
        bring("section.designs", in: app).tap()
        _ = bring("closed.copper", in: app)
        sleep(1)
        try audit(app)
    }
    // @spec CLI-UI-005, CLI-UI-059
    func testDesignsWorkAtTheLargestTextSize() throws {
        // Workstation, because Server is the last stage with designs and has nothing more to announce.
        let app = reach("workstation", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        bring("card.close", in: app).tap()
        for id in ["section.designs", "batch.next", "closed.copper", "closed.bus", "designs.more", "overclock"] {
            XCTAssertFalse(bring(id, in: app).label.isEmpty, "\(id) says nothing")
            if id == "section.designs" { app.descendants(matching: .any)[id].tap() }
        }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-053
    func testTheFirstDesignStandsBelowTheParts() {
        let app = launch()
        XCTAssertFalse(bring("closed.copper", in: app).label.isEmpty)
    }
}
