import XCTest

@MainActor
extension XCUIApplication {
    /// The line under the map when an edge is trimmed. It says how much, which depends on the paper.
    var trimHint: XCUIElement {
        staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Drag the map to choose which edge loses'")).firstMatch
    }

    /// Taps a button of the toolbar, also when it is under More for lack of room, as some are on an iPhone.
    func tapToolbarButton(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = buttons[name].firstMatch
        // iOS 18 names it More; iOS 27 also gives it an identifier.
        let more = buttons.matching(NSPredicate(format: "identifier == 'TopOverflowBarButtonItem' OR label == 'More'"))
            .firstMatch
        let isEitherShown = NSPredicate { _, _ in button.exists || more.exists }
        _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: isEitherShown, object: nil)], timeout: 15)
        if !button.exists, more.exists { more.tap() }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(name) button\n\(debugDescription)",
                      file: file, line: line)
        button.tap()
    }
}

extension XCUIElement {
    /// Taps the control of a switch in a form. The element is the whole row, and a tap on its words does nothing.
    @MainActor
    func tapSwitch() {
        coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -49, dy: 25)).tap()
    }
}
