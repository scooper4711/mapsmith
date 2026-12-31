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

    /// Also with the largest text and on a device held sideways, where the map has the least room.
    func testTheButtonsLieBelowTheMap() {
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["1"].waitForExistence(timeout: 30), app.debugDescription)
        for (orientation, name) in [(UIDeviceOrientation.portrait, "upright"), (.landscapeLeft, "sideways")] {
            XCUIDevice.shared.orientation = orientation
            settle()
            let map = app.scrollViews.containing(.staticText, identifier: "1").firstMatch.frame
            for identifier in ["zoomOut", "zoomIn", "wholeMap"] {
                XCTAssertGreaterThanOrEqual(button(identifier).frame.minY, map.maxY, identifier)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(button(identifier).frame), identifier)
            }
            keepScreenshot("Largest text, \(name), map \(Int(map.width)) by \(Int(map.height))")
        }
    }

    /// Both ways to type it on a US keyboard, with and without Shift.
    func testCommandPlusAndCommandEqualsZoomIn() throws {
        try XCTSkipUnless(isPad, "Keyboards are an iPad's.")
        let whole = pageStep()
        for (key, factor) in [("=", 2.0), ("+", 4), ("-", 2), ("0", 1)] {
            app.typeKey(key, modifierFlags: .command)
            settle()
            XCTAssertEqual(pageStep(), factor * whole, accuracy: slack, "Command and \(key)")
        }
    }

    func testTwoFingersZoomInAndBackToTheWholeMap() {
        let whole = pageStep()
        let map = app.scrollViews.containing(.staticText, identifier: "1").firstMatch
        let first = pinchedFactor(of: map)
        // XCTest counts its scale from fingers 14 points apart, but puts them down 6 to 7 apart (read from its recorded
        // events, iOS 27.2): its 1.1 spreads them 2.2 to 2.6 times. The map follows the fingers, no more and no less.
        XCTAssertTrue((1.9...3).contains(first), "Zoomed \(first) times")
        // The same pinch again goes on from where the first one ended, and enlarges just as much.
        let second = pinchedFactor(of: map)
        XCTAssertEqual(second / first, 1, accuracy: 0.15, "Zoomed \(first) and then \(second) times")
        XCTAssertTrue(button("wholeMap").isEnabled, app.debugDescription)
        keepScreenshot(String(format: "Pinched in %.2f and %.2f times", first, second))
        // Further than needed: the whole map is the smallest there is.
        for _ in 0..<2 { map.pinch(withScale: 0.2, velocity: -1) }
        settle()
        XCTAssertEqual(pageStep(), whole, accuracy: slack)
        XCTAssertFalse(button("wholeMap").isEnabled, app.debugDescription)
        keepScreenshot("Pinched out")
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

    /// How many times larger a small pinch makes the map.
    private func pinchedFactor(of map: XCUIElement) -> CGFloat {
        let before = pageStep()
        map.pinch(withScale: 1.1, velocity: 0.2)
        settle()
        return pageStep() / before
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
