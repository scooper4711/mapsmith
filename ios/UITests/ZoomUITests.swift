import XCTest

/// Zooming in on the map with its buttons, and moving around it with one finger (#126).
@MainActor
final class ZoomUITests: XCTestCase {
    private var app: XCUIApplication!
    /// How far a page's number may be off, in points: its text is centered on whole pixels.
    private let slack: CGFloat = 3

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        app.launchArguments = ["-UITestSample"] + UITestLaunch.trimmedEdge
        app.launch()
        XCTAssertTrue(app.staticTexts["1"].waitForExistence(timeout: 30), app.debugDescription)
        settle()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testTheButtonsZoomInAndBackToTheWholeMap() {
        XCTAssertFalse(button("zoomOut").isEnabled)
        XCTAssertFalse(button("wholeMap").isEnabled)
        let whole = pageStep()

        button("zoomIn").tap()
        settle()
        XCTAssertEqual(pageStep(), 2 * whole, accuracy: slack)
        XCTAssertTrue(app.staticTexts["Zoom out to choose which edge is trimmed."].exists, app.debugDescription)
        keepScreenshot("Zoomed 2x")

        button("zoomIn").tap()
        button("zoomIn").tap()
        settle()
        XCTAssertFalse(button("zoomIn").isEnabled)
        keepScreenshot("Zoomed 8x")

        button("wholeMap").tap()
        settle()
        XCTAssertEqual(pageStep(), whole, accuracy: slack)
        XCTAssertTrue(app.staticTexts["Drag the map to choose which edge is trimmed."].exists, app.debugDescription)
    }

    func testOneFingerMovesAZoomedMap() {
        button("zoomIn").tap()
        settle()
        let before = page("1").frame
        drag(by: CGVector(dx: 120, dy: 0))
        settle()
        // The map follows the finger, except for the first part: on a busy Mac that can be a third of the way.
        let distance = page("1").frame.midX - before.midX
        XCTAssertTrue((60...125).contains(distance), "Moved \(distance) points")
        XCTAssertEqual(page("1").frame.midY, before.midY, accuracy: slack)

        let moved = page("1").frame
        button("zoomIn").tap()
        settle()
        button("zoomOut").tap()
        settle()
        XCTAssertEqual(page("1").frame.midX, moved.midX, accuracy: slack)
        keepScreenshot("Moved, zoomed in and out again")
    }

    func testAZoomedMapStaysZoomedWhenTheDeviceTurns() {
        let whole = pageStep()
        button("zoomIn").tap()
        settle()
        keepScreenshot("Before turning")
        XCUIDevice.shared.orientation = isPad ? .portrait : .landscapeLeft
        settle()
        XCTAssertTrue(button("wholeMap").isEnabled, app.debugDescription)
        keepScreenshot("After turning")
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        settle()
        XCTAssertEqual(pageStep(), 2 * whole, accuracy: slack)
    }

    /// The squares and the map's own lines are in the picture, to be looked at.
    func testTheGridStaysOnTheLinesOfAZoomedMap() throws {
        try XCTSkipUnless(isPad, "The iPhone's switch is in its settings.")
        let grid = app.switches["gridCheck"].firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 20), app.debugDescription)
        grid.tapSwitch()
        for size in ["2x", "4x", "8x"] {
            button("zoomIn").tap()
            settle()
            keepScreenshot("Grid at \(size)")
        }
    }

    /// A zoomed map starts at the edge of the screen, wherever its trimmed strip is, and can still be trimmed later.
    func testAMapWithAMovedTrimIsZoomedFromEdgeToEdge() {
        app.terminate()
        app.launchArguments = ["-UITestSample"] + UITestLaunch.wideTrimmedEdge
        app.launch()
        XCTAssertTrue(app.staticTexts["1"].waitForExistence(timeout: 30), app.debugDescription)
        settle()
        for (distance, strip, name) in [(150.0, 0.0, "right"), (-150.0, UITestLaunch.wideTrimmedPart, "left")] {
            drag(by: CGVector(dx: distance, dy: 0))
            settle()
            button("zoomIn").tap()
            settle()
            keepScreenshot("Trimmed at the \(name), 2x")
            for _ in 0..<3 { drag(by: CGVector(dx: 150, dy: 0)) }
            settle()
            keepScreenshot("Trimmed at the \(name), left edge")
            let map = app.scrollViews.containing(.staticText, identifier: "1").firstMatch.frame
            XCTAssertEqual(page("1").frame.midX - map.minX, (0.5 + strip) * pageStep(), accuracy: slack)
            button("wholeMap").tap()
            settle()
        }
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func button(_ identifier: String) -> XCUIElement { app.buttons[identifier].firstMatch }

    private func page(_ number: String) -> XCUIElement { app.staticTexts[number].firstMatch }

    /// How far apart the first two pages are.
    private func pageStep() -> CGFloat {
        let first = page("1").frame, second = page("2").frame
        return hypot(second.midX - first.midX, second.midY - first.midY)
    }

    /// From the middle of the map, where no button is.
    private func drag(by offset: CGVector) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: isPad ? 0.45 : 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(offset), withVelocity: .slow,
                    thenHoldForDuration: 0.3)
    }

    /// Lets a movement end and the sharp part arrive.
    private func settle() { _ = XCTWaiter().wait(for: [XCTestExpectation(description: "still")], timeout: 1.5) }

    private func keepScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
