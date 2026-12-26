import XCTest

/// On an iPhone the window is one screen at a time: it opens on the map, never on the empty list of maps, and the
/// settings stay closed until asked for. Each test keeps a screenshot in the test results.
@MainActor
final class PhoneLayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "Only an iPhone has one screen at a time.")
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testTheWindowOpensOnTheWaysIn() {
        app.launch()

        XCTAssertTrue(app.buttons["Open…"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["Open…"].isHittable)
        XCTAssertTrue(app.buttons["Open from Scrollkeeper…"].isHittable)
        XCTAssertFalse(app.staticTexts["Paper"].exists, "The settings cover the window")
        keepScreenshot("iPhone empty window")
    }

    func testAMapShowsItsPagesWithTheSettingsClosed() {
        app.launchArguments = ["-UITestSample"]
        app.launch()

        let lastPage = app.staticTexts["8"]
        XCTAssertTrue(lastPage.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(lastPage.isHittable, "The settings cover the pages")
        keepScreenshot("iPhone map")
    }

    /// The smallest iPhone has room for three buttons, so the first three are the ones a map is printed with (#106).
    func testThePrintButtonStaysInView() {
        app.launchArguments = ["-UITestSample"]
        app.launch()
        XCTAssertTrue(waitForAMap(), app.debugDescription)
        expectInTheToolbar(["Open", "Print", "Crop"])
        keepScreenshot("iPhone toolbar")

        app.buttons["Crop"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10), app.debugDescription)
        expectInTheToolbar(["Open", "Reset Crop", "Done"])
        keepScreenshot("iPhone toolbar while cropping")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Crop"].waitForExistence(timeout: 10), app.debugDescription)
    }

    /// The buttons are in view, from left to right in this order.
    private func expectInTheToolbar(_ names: [String]) {
        let buttons = names.map { app.buttons[$0].firstMatch }
        for (name, button) in zip(names, buttons) {
            XCTAssertTrue(button.exists && button.isHittable, "\(name) isn't in the toolbar\n\(app.debugDescription)")
        }
        let positions = buttons.map(\.frame.minX)
        XCTAssertEqual(positions, positions.sorted(), "Not in the order \(names)")
    }

    /// The settings are a sheet over the map, which would hide the grid check's squares: no button for it.
    func testTheSettingsHaveNoGridCheck() {
        app.launchArguments = ["-UITestSample"]
        app.launch()
        XCTAssertTrue(waitForAMap(), app.debugDescription)
        app.tapToolbarButton("Settings")

        let detected = app.staticTexts["Grid detected: 100.0 px per square"]
        XCTAssertTrue(detected.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.descendants(matching: .any)["gridCheck"].exists, app.debugDescription)
        keepScreenshot("iPhone settings")
    }

    func testAFileOfSeveralMapsOpensOnItsFirst() {
        app.launchArguments = ["-UITestSamplePDF"]
        app.launch()

        XCTAssertTrue(waitForAMap(), "No map was chosen when the file opened\n\(app.debugDescription)")
        XCTAssertFalse(app.staticTexts["Select a Map"].exists)
        keepScreenshot("iPhone first map of two")
    }

    func testTheListOfMapsShowsTheOneChosen() {
        app.launchArguments = ["-UITestSamplePDF"]
        app.launch()
        XCTAssertTrue(waitForAMap(), app.debugDescription)

        // Found by its identifier: not every iPhone puts the toolbar in a navigation bar.
        app.buttons["BackButton"].tap()
        let secondMap = app.staticTexts["Page 2"]
        XCTAssertTrue(secondMap.waitForExistence(timeout: 10), "No way back to the list\n\(app.debugDescription)")
        keepScreenshot("iPhone list of maps")
        secondMap.tap()

        XCTAssertTrue(waitForAMap(), "Choosing a map in the list didn't show it\n\(app.debugDescription)")
        XCTAssertFalse(secondMap.isHittable, "The list still covers the map")

        // Back in the list, the map that was showing can be chosen again.
        app.buttons["BackButton"].tap()
        XCTAssertTrue(secondMap.waitForExistence(timeout: 10), app.debugDescription)
        secondMap.tap()
        XCTAssertTrue(waitForAMap(), "Choosing the same map again didn't show it\n\(app.debugDescription)")
        XCTAssertFalse(secondMap.isHittable, "The list still covers the map")
    }

    /// Each cartridge's row keeps its name and "pages" in view instead of squeezing them into a row several
    /// lines tall (TestFlight feedback on build 189: "Too much whitespace").
    func testInkPricesFitsTheScreen() {
        app.launchArguments = ["-UITestSample"]
        app.launch()
        app.tapToolbarButton("Ink Prices")

        let black = app.staticTexts["Black"].firstMatch
        XCTAssertTrue(black.waitForExistence(timeout: 10), app.debugDescription)
        let pages = app.staticTexts.matching(identifier: "pages")
        XCTAssertEqual(pages.count, 4, app.debugDescription)
        for label in pages.allElementsBoundByIndex {
            // On a small iPhone the last rows start below the screen's edge: the form scrolls to them.
            for _ in 0..<5 where !label.isHittable { scrollDownALittle() }
            XCTAssertTrue(label.isHittable, "A \"pages\" label is out of view\n\(app.debugDescription)")
        }
        XCTAssertLessThan(black.frame.height, 44, "A cartridge's name wraps\n\(app.debugDescription)")
        keepScreenshot("iPhone ink prices")
    }

    /// A short drag, since a swipe can go past a row.
    private func scrollDownALittle() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
    }

    /// Print is enabled once a map is loaded and cut into pages.
    private func waitForAMap() -> Bool {
        let print = app.buttons["Print"]
        let isReady = NSPredicate(format: "exists == true AND enabled == true")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: isReady, object: print)],
                                timeout: 30) == .completed
    }

    private func keepScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
