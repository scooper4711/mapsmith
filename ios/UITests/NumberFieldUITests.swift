import XCTest

/// The field that somebody types in stays in view above the keyboard on the screen. Needs that keyboard, which CI's
/// simulators don't have, so these run by hand: when the fields of the settings change, and before an upload.
final class NumberFieldUITests: XCTestCase {
    @MainActor
    func testBothSquareFieldsStayInViewWhileTyping() throws {
        continueAfterFailure = false
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "An iPhone shows the settings by themselves")
        let app = XCUIApplication()
        app.launchArguments = UITestLaunch.sample
        app.launch()
        let across = app.textFields["Squares across"], down = app.textFields["Squares down"]
        XCTAssertTrue(across.waitForExistence(timeout: 30), app.debugDescription)
        across.tap()
        try XCTSkipUnless(app.keyboards.firstMatch.waitForExistence(timeout: 5), "No keyboard on the screen")
        app.tapKeys("25")
        app.expectInViewWhileTyping(across)

        // Squares down sets the same scale. It is one short drag away, since the keyboard covers it.
        let start = across.coordinate(withNormalizedOffset: CGVector(dx: -1, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -200)))
        down.tap()
        app.tapKeys("15")
        app.expectInViewWhileTyping(down)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        (screenshot.name, screenshot.lifetime) = ("Typing in Squares down", .keepAlways)
        add(screenshot)
    }
}

@MainActor
extension XCUIApplication {
    /// Types on the keyboard on the screen. `typeText` brings a keyboard of its own, and the one on the screen leaves
    /// with it as soon as another field is tapped.
    func tapKeys(_ keys: String) {
        for key in keys { keyboards.firstMatch.keys[String(key)].tap() }
    }

    /// The field lies above the keyboard with some points to spare, and takes a tap. Call it with a keyboard on the
    /// screen: without one there is nothing to measure.
    func expectInViewWhileTyping(_ field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        guard let edge = keyboardTop else {
            XCTFail("No keyboard on the screen", file: file, line: line)
            return
        }
        XCTAssertLessThanOrEqual(field.frame.maxY, edge - 4, "The keyboard covers the field", file: file, line: line)
        XCTAssertTrue(field.isHittable, debugDescription, file: file, line: line)
    }

    /// The upper edge of what covers the screen. The iPad's keyboard has a bar above its keys that isn't part of the
    /// keyboard's own frame: on an iPad (A16) the frame starts at 898 points and the bar at 843.
    private var keyboardTop: CGFloat? {
        let keyboard = keyboards.firstMatch, bar = descendants(matching: .any)["SystemInputAssistantView"].firstMatch
        guard keyboard.exists else { return nil }
        return bar.exists ? min(bar.frame.minY, keyboard.frame.minY) : keyboard.frame.minY
    }
}
