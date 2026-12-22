import XCTest

/// Runs in the simulator once the app target exists. It opens a fresh offline machine with `-uiTest offline`.
@MainActor final class MainScreenUITests: XCTestCase {
    private func launch(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launchArguments = ["-uiTest", "offline"] + more; app.launch()
        XCTAssertTrue(app.staticTexts["rate"].waitForExistence(timeout: 5))
        return app
    }
    // @spec CLI-UI-005
    func testTheMainScreenPassesAppleAccessibilityAudit() throws { try launch().performAccessibilityAudit() }
    // @spec CLI-UI-005
    func testEveryControlWorksAtTheLargestTextSize() throws {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for id in ["buy.core", "buy.memory", "overclock", "status"] {
            let e = app.descendants(matching: .any)[id]
            for _ in 0..<6 where !e.isHittable { app.swipeUp() }
            XCTAssertTrue(e.isHittable, "\(id) cannot be reached")
            XCTAssertFalse(e.label.isEmpty)
        }
        try app.performAccessibilityAudit(for: [.dynamicType, .textClipped])
    }
    // @spec CLI-UI-006
    func testReducedMotionKeepsTheStatus() {
        let app = launch(["-uiTestReduceMotion", "YES"])
        XCTAssertEqual(app.otherElements["circuit"].value as? String, "still")
        XCTAssertTrue(app.descendants(matching: .any)["status"].exists)
    }
}
