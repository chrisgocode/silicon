import XCTest

@MainActor final class AuditUITests: XCTestCase {
    // @spec CLI-UI-005
    func testTheMainScreenPassesAppleAccessibilityAudit() throws { try audit(launch()) }
    // @spec CLI-UI-005, CLI-UI-113, CLI-NAV-029, CLI-LAY-006
    func testTheFullMachinePassesAppleAccessibilityAudit() throws {
        let app = reach("workstation")
        sleep(3) // The picture zooms out for two seconds when a stage is reached.
        let shortcut = app.buttons["lab.shortcut"], tab = app.buttons["tab.build"]
        XCTAssertTrue(shortcut.exists && tab.exists)
        XCTAssertLessThanOrEqual(shortcut.frame.maxY, tab.frame.minY - 4)
        try audit(app)
        tap("card", in: app)
        tap("card.close", in: app)
        tap("tab.build", in: app)
        for (section, last) in [("compute", "buy.vector"), ("memory", "buy.cache"), ("power", "buy.capacitor")] {
            tap("section.\(section)", in: app)
            sleep(1) // While a finger is on a button it fades, and the audit would measure that color.
            try audit(app)
            // The rows that the tab bar covered.
            let row = bring(last, in: app)
            scroll(app, by: app.frame.height)
            XCTAssertLessThanOrEqual(settledTop(row) + row.frame.height, tab.frame.minY, "\(last) is still under the tab bar")
            try audit(app)
        }
    }
    // @spec CLI-UI-005, CLI-UI-052
    func testTheDesignsSectionPassesAppleAccessibilityAudit() throws {
        let app = reach("server")
        tap("card", in: app)
        tap("card.close", in: app)
        tap("tab.build", in: app)
        tap("section.designs", in: app)
        _ = bring("closed.copper", in: app)
        sleep(1)
        try audit(app)
        scroll(app, by: app.frame.height)
        sleep(2)
        try audit(app)
    }
}

@MainActor final class MachineTextUITests: XCTestCase {
    // @spec CLI-UI-005
    func testTheFullMachineWorksAtTheLargestTextSize() throws {
        let app = reach("workstation", largestText)
        tap("card", in: app)
        tap("card.close", in: app)
        tap("tab.build", in: app)
        tap("section.power", in: app)
        for id in ["batch", "buy.supply", "buy.regulator", "buy.cooler", "buy.capacitor"] {
            XCTAssertFalse(bring(id, in: app).label.isEmpty)
        }
        try audit(app, for: [.dynamicType, .textClipped])
        tap("tab.lab", in: app)
        for id in ["start.lowPower", "plan.skill"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        try audit(app, for: [.dynamicType, .textClipped])
    }
}

@MainActor final class DesignTextUITests: XCTestCase {
    // @spec CLI-UI-005
    func testEveryControlWorksAtTheLargestTextSize() throws {
        let app = launch(largestText)
        XCTAssertTrue(bring("overclock", in: app).isHittable)
        tap("tab.build", in: app)
        for id in ["buy.core", "buy.memory"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-005, CLI-UI-059
    func testDesignsWorkAtTheLargestTextSize() throws {
        // Workstation, because Server is the last stage with designs and has nothing more to announce.
        let app = reach("workstation", largestText)
        tap("card", in: app)
        tap("card.close", in: app)
        tap("tab.build", in: app)
        tap("batch", in: app)
        tap("batch.next", in: app)
        tap("section.designs", in: app)
        for id in ["closed.copper", "closed.bus", "designs.more"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        try audit(app, for: [.dynamicType, .textClipped])
    }
}

@MainActor final class MainScreenUITests: XCTestCase {
    // @spec CLI-UI-029, CLI-PIC-022, CLI-PIC-051
    func testAnOpenCardLeavesTheControlsUsable() {
        let app = reach("adder")
        XCTAssertTrue(app.buttons["overclock"].isHittable)
        tap("tab.build", in: app)
        tap("section.compute", in: app)
        let before = bring("buy.core", in: app).label
        tap("buy.core", in: app)
        XCTAssertTrue(appears(app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'buy.core' AND label != %@", before)).firstMatch, within: 3))
        tap("section.power", in: app)
        _ = bring("buy.supply", in: app)
        tap("tab.build", in: app)
        tap("card", in: app)
        XCTAssertTrue(appears(app.buttons["card.close"], within: 3))
    }
    // The key in Lab leads to the skill that opens plans. With it learned the same place edits the plan.
    // @spec CLI-UI-024, CLI-UI-119, CLI-UI-120
    func testThePlanOpensWithItsSkillAndIsReorderedWithButtons() {
        let app = reach("computer")
        tap("tab.lab", in: app)
        XCTAssertFalse(app.buttons["plan.edit"].exists)
        tap("plan.skill", in: app)
        XCTAssertTrue(bring("skill.detail", in: app).label.contains("automatic research"))
        tap("learn.labs", in: app)
        XCTAssertTrue(appears(app.descendants(matching: .any)["learned.labs"], within: 5))
        tap("tab.lab", in: app)
        XCTAssertFalse(app.buttons["plan.skill"].exists)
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
    func testTheFirstDesignIsBesideTheStartingPair() {
        let app = launch()
        tap("tab.build", in: app)
        tap("section.designs", in: app)
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'closed.'")).count, 1)
        XCTAssertFalse(bring("closed.copper", in: app).label.isEmpty)
    }
}

/// The skill tree. Server pays enough Insights to learn several skills.
@MainActor final class SkillTreeUITests: XCTestCase {
    private func openTree(_ more: [String] = []) -> XCUIApplication {
        let app = reach("server", more)
        tap("card", in: app)
        tap("card.close", in: app)
        tap("tab.skills", in: app)
        XCTAssertTrue(appears(app.descendants(matching: .any)["tree.next"], within: 5), "The tree did not open")
        return app
    }
    // @spec CLI-UI-005, CLI-UI-107
    func testTheSkillTreePassesAppleAccessibilityAudit() throws {
        let app = openTree()
        sleep(1)
        try audit(app)
        if app.buttons["branch.automation"].exists { tap("branch.automation", in: app) }
        tap("skill.orders", in: app)
        bring("learn.orders", in: app).tap()
        tap("orders.edit", in: app)
        _ = bring("orders.reserve", in: app)
        sleep(1)
        try audit(app)
    }
    // @spec CLI-UI-107, CLI-UI-098
    func testTheSkillTreeWorksAtTheLargestTextSize() throws {
        let app = openTree(largestText)
        XCTAssertFalse(bring("tree.next", in: app).label.isEmpty)
        tap("branch.automation", in: app)
        for id in ["skill.autoclock", "skill.teamwork"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        app.go("skill.orders", "learn.orders")
        XCTAssertFalse(bring("rearrange", in: app).label.isEmpty)
        app.go("orders.edit")
        for id in ["orders.parts", "orders.upgrades", "orders.designs", "orders.reserve"] { XCTAssertFalse(bring(id, in: app).label.isEmpty) }
        try audit(app, for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-107, CLI-UI-086
    func testThePlacesReadFromTopToBottom() {
        let app = openTree(largestText)
        tap("branch.efficiency", in: app)
        XCTAssertTrue(appears(app.descendants(matching: .any)["skill.longBurst"], within: 5))
        let ids = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'skill.'")).allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(ids, ["longBurst", "hotBurst", "nightMode", "recovery", "deepSleep", "redline"].map { "skill.\($0)" })
    }
    // @spec CLI-UI-092, CLI-UI-094, CLI-UI-095
    func testSkillsAreRearrangedOnTheSameTree() {
        let app = openTree()
        tap("skill.dense", in: app)
        tap("learn.dense", in: app)
        tap("rearrange", in: app)
        let confirm = app.buttons["rebuild.confirm"]
        XCTAssertTrue(appears(confirm, within: 5) && !confirm.isEnabled, "Nothing has changed yet")
        tap("mark.dense", in: app)
        if app.buttons["branch.efficiency"].exists { tap("branch.efficiency", in: app) }
        tap("mark.longBurst", in: app)
        XCTAssertTrue(confirm.isEnabled)
        tap("rebuild.cancel", in: app)
        tap("discard", in: app)
        if app.buttons["branch.efficiency"].exists { tap("branch.efficiency", in: app) }
        tap("skill.longBurst", in: app)
        XCTAssertTrue(appears(app.buttons["learn.longBurst"], within: 5))
    }
}

/// The living machine. Everything that needs no screen is checked in PictureTests.swift.
@MainActor final class PictureUITests: XCTestCase {
    /// The average brightness of a part of the screen, from 0 to 1.
    private func light(_ app: XCUIApplication, _ part: CGRect) -> CGFloat {
        let image = app.screenshot().image.cgImage!, w = CGFloat(image.width), h = CGFloat(image.height)
        let cut = image.cropping(to: CGRect(x: part.minX * w, y: part.minY * h, width: part.width * w, height: part.height * h))!
        var pixel: UInt8 = 0
        let c = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        c.interpolationQuality = .medium; c.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return CGFloat(pixel) / 255
    }
    // @spec CLI-UI-112, CLI-MSG-001, CLI-MSG-004, CLI-MSG-005
    func testTheAppStaysDarkAndListsItsMessages() {
        XCUIDevice.shared.appearance = .light
        let app = reach("processor"), whole = CGRect(x: 0, y: 0, width: 1, height: 1), said = app.buttons["message"], picture = app.images["picture"]
        XCTAssertLessThan(light(app, whole), 0.45)
        XCTAssertTrue(appears(app.buttons.matching(NSPredicate(format: "identifier == 'message' AND label == 'Billions of operations. No errors.'")).firstMatch, within: 5))
        XCTAssertFalse(picture.frame.intersects(said.frame))
        said.tap()
        XCTAssertTrue(appears(app.staticTexts["message.0"], within: 5))
        XCTAssertLessThan(light(app, whole), 0.45, "The log is dark too")
        let all = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'message.'")).allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(all, ["Billions of operations. No errors.", "1 + 1 = 10. Checked twice.", "A value was stored. It is still here.", "Two inputs. One answer.", "System started. Awaiting instructions."])
    }
    // @spec CLI-PIC-034, CLI-PIC-058, CLI-NAV-026, CLI-NAV-027
    func testOnlyStageAndTerminalOpenDetails() {
        let app = launch(), image = app.images["picture"]
        XCTAssertTrue(image.label.contains("Transistor") && image.label.contains("1 core"))
        XCTAssertFalse(app.buttons["picture"].exists)
        image.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["stage"].isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["picture.alone"].exists)
        tap("stage", in: app)
        _ = bring("goal", in: app)
        tap("back", in: app)
        tap("message", in: app)
        _ = bring("message.0", in: app)
    }
    // @spec CLI-UI-006, CLI-PIC-036
    func testReducedMotionKeepsTheStatus() {
        let app = launch(["-uiTestReduceMotion", "YES"])
        XCTAssertEqual(app.images["picture"].value as? String, "still")
        app.show("progress", "overclock", "message")
    }
    // An app from Xcode offers the page. Its numbers are checked in PictureTests.swift.
    // @spec CLI-PIC-044, CLI-PIC-047, CLI-PIC-060
    func testTheMeasurementStartsWithTaps() {
        let app = launch(["-uiTestOrigin", "xcode"])
        tap("portrait", in: app)
        bring("measure", in: app).tap()
        tap("measure.start", in: app)
        let button = app.buttons["measure.tap"]
        XCTAssertTrue(appears(button, within: 5) && button.label.contains("20"))
        button.tap()
        XCTAssertTrue(appears(app.buttons.matching(NSPredicate(format: "identifier == 'measure.tap' AND label CONTAINS '19'")).firstMatch, within: 3))
        tap("back", in: app)
        bring("measure", in: app).tap()
        XCTAssertTrue(appears(app.buttons["measure.restart"], within: 5))
        XCTAssertFalse(app.descendants(matching: .any)["measure.result"].exists)
        XCTAssertFalse(app.staticTexts["measure.interrupted"].label.isEmpty)
        tap("measure.restart", in: app)
        XCTAssertTrue(appears(button, within: 5) && button.label.contains("20"))
    }
}
