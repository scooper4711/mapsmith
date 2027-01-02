import XCTest

/// The field that somebody types in stays in view above the keyboard on the screen. Needs that keyboard, which CI's
/// simulators don't have, so these run by hand: when the fields of the settings change, and before an upload.
final class NumberFieldUITests: XCTestCase {
    /// Each field in an app started afresh, so that one field's number can't decide what the other does.
    @MainActor
    func testASquareFieldStaysInViewWhileTyping() throws {
        continueAfterFailure = false
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "An iPhone shows the settings by themselves")
        XCUIDevice.shared.orientation = .portrait
        for (name, typed) in [("Squares across", "25"), ("Squares down", "15")] {
            let app = XCUIApplication()
            app.launchArguments = UITestLaunch.sample
            app.launch()
            let field = app.textFields[name]
            XCTAssertTrue(field.waitForExistence(timeout: 30), app.debugDescription)
            field.tap()
            try XCTSkipUnless(app.waitForKeyboardOnScreen(), "No keyboard on the screen")
            app.tapKeys(typed)
            XCTAssertEqual(field.value as? String, typed)
            app.expectInViewWhileTyping(field)
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            (screenshot.name, screenshot.lifetime) = ("Typing in \(name)", .keepAlways)
            add(screenshot)
        }
    }

    /// A number pad's keyboard goes away when the next field is tapped (#142).
    @MainActor
    func testTheKeyboardStaysForTheNextField() throws {
        continueAfterFailure = false
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "An iPhone shows the settings by themselves")
        let app = XCUIApplication()
        app.launchArguments = UITestLaunch.sample
        app.launch()
        let across = app.textFields["Squares across"], margin = app.textFields["Margin (in)"]
        XCTAssertTrue(across.waitForExistence(timeout: 30), app.debugDescription)
        across.tap()
        try XCTSkipUnless(app.keyboards.firstMatch.waitForExistence(timeout: 5), "No keyboard on the screen")
        app.tapKeys("25")
        margin.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(app.keyboards.firstMatch.exists, "The keyboard went away\n\(app.debugDescription)")
        let before = margin.value as? String
        app.tapKeys("1")
        XCTAssertNotEqual(margin.value as? String, before, "The key didn't reach the next field")
    }
}

@MainActor
extension XCUIApplication {
    /// Types on the keyboard on the screen, as a person does. `typeText` can bring a keyboard of its own.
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

    /// Gives the keyboard time to come up.
    func waitForKeyboardOnScreen() -> Bool {
        let isShown = NSPredicate { _, _ in self.keyboardTop != nil }
        let shown = XCTNSPredicateExpectation(predicate: isShown, object: nil)
        return XCTWaiter().wait(for: [shown], timeout: 5) == .completed
    }

    /// The upper edge of what covers the screen. The iPad's keyboard has a bar above its keys that isn't part of the
    /// keyboard's own frame: on an iPad (A16) the frame starts at 898 points and the bar at 843.
    ///
    /// Nil without a keyboard on the screen. With a hardware keyboard, as on CI, there is one below the screen's edge.
    var keyboardTop: CGFloat? {
        let keyboard = keyboards.firstMatch, bar = descendants(matching: .any)["SystemInputAssistantView"].firstMatch
        guard keyboard.exists, keyboard.frame.minY < frame.maxY else { return nil }
        return bar.exists ? min(bar.frame.minY, keyboard.frame.minY) : keyboard.frame.minY
    }
}
