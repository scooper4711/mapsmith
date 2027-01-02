import XCTest

/// The switch that makes pages meet on the map's grid lines, and what Mapsmith says about its cost (#132).
final class GridCutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = UITestLaunch.sample + UITestLaunch.costlyGrid
    }

    /// With the switch on, this map takes nine pages; without, eight.
    @MainActor
    func testTheCostComesAndGoesWithTheSwitch() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "An iPhone shows the map or the settings")
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let hint = app.staticTexts["gridCutHint"], toggle = app.switches["cutAlongGrid"].firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(hint.label.hasPrefix("Turn off \"Cut pages along the grid\" to save 1 page. That leaves off 1.3"),
                      hint.label)
        XCTAssertTrue(hint.isHittable && app.staticTexts["9"].isHittable, app.debugDescription)
        scrollSettings(to: toggle)
        XCTAssertEqual(toggle.value as? String, "1")
        keepScreenshot("Cut along the grid")

        toggle.tapSwitch()
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: hint)], timeout: 20)
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.staticTexts["9"].exists, app.debugDescription)
        keepScreenshot("Cut anywhere")

        toggle.tapSwitch()
        XCTAssertTrue(hint.waitForExistence(timeout: 20), app.debugDescription)
    }

    /// On an iPhone the settings are behind a button, so the line says where the switch is.
    @MainActor
    func testAnIPhoneSaysWhereTheSwitchIs() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "The iPad has the settings beside the map")
        app.launch()
        let hint = app.staticTexts["gridCutHint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(hint.label.hasPrefix("Turn off \"Cut pages along the grid\" in Settings to save 1 page. "
                                           + "That leaves off 1.3"), hint.label)
        XCTAssertTrue(hint.isHittable, app.debugDescription)
        keepScreenshot("iPhone, cut along the grid")

        app.tapToolbarButton("Settings")
        let toggle = app.switches["cutAlongGrid"].firstMatch
        XCTAssertTrue(app.staticTexts["Paper"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        scrollSettings(to: toggle)
        XCTAssertEqual(toggle.value as? String, "1")
        keepScreenshot("iPhone settings, cut along the grid")
    }

    /// Drags beside the fields, which can take a drag for themselves, until the switch and its words are in view.
    @MainActor
    private func scrollSettings(to toggle: XCUIElement) {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: isPad ? 0.69 : 0.06, dy: 0.7))
        for _ in 0..<12 where !(toggle.exists && toggle.isHittable && toggle.frame.maxY < app.frame.maxY - 120) {
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
        }
        XCTAssertTrue(toggle.exists && toggle.isHittable, app.debugDescription)
    }

    private func keepScreenshot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        (attachment.name, attachment.lifetime) = (name, .keepAlways)
        add(attachment)
    }
}
