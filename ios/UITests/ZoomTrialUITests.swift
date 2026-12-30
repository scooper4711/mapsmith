import XCTest

/// A trial (#126): what one finger does to the map when it is shown whole, and when it is zoomed in.
@MainActor
final class ZoomTrialUITests: XCTestCase {
    func testOneFingerTrimsTheWholeMapAndMovesAZoomedOne() {
        continueAfterFailure = true
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        app.launchArguments = ["-UITestSample"] + UITestLaunch.trimmedEdge
        app.launch()
        let page = app.staticTexts["1"]
        XCTAssertTrue(page.waitForExistence(timeout: 30), app.debugDescription)
        report("whole", app)
        drag(app, by: CGVector(dx: 40, dy: 40))
        report("whole, dragged 40 right and down", app)
        app.buttons["zoomIn"].tap()
        sleep(2)
        report("zoomed 2x", app)
        drag(app, by: CGVector(dx: 60, dy: 60))
        sleep(2)
        report("zoomed 2x, dragged 60 right and down", app)
        app.buttons["zoomIn"].tap()
        sleep(2)
        report("zoomed 4x", app)
        app.buttons["zoomOut"].tap()
        sleep(2)
        report("back to 2x", app)
        app.buttons["zoomIn"].tap()
        sleep(2)
        report("4x again", app)
        app.buttons["wholeMap"].tap()
        sleep(2)
        report("whole again", app)
        drag(app, by: CGVector(dx: -40, dy: -40))
        report("whole again, dragged 40 left and up", app)
    }

    /// From the middle of the map, where no button is.
    private func drag(_ app: XCUIApplication, by offset: CGVector) {
        let page = app.staticTexts["2"].firstMatch
        let start = page.exists && page.isHittable
            ? page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 2))
            : app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(offset), withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    private func report(_ step: String, _ app: XCUIApplication) {
        let frames = ["1", "2", "5"].map { name -> String in
            let text = app.staticTexts[name].firstMatch
            return text.exists ? "\(name) at \(Int(text.frame.midX)),\(Int(text.frame.midY))" : "\(name) gone"
        }
        NSLog("TRIAL %@: %@", step, frames.joined(separator: "; "))
        let attachment = XCTAttachment(string: "\(step): \(frames.joined(separator: "; "))")
        attachment.name = "TRIAL"; attachment.lifetime = .keepAlways
        add(attachment)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = step; picture.lifetime = .keepAlways
        add(picture)
    }
}
