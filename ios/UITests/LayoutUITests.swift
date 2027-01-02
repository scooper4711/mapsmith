import XCTest

/// The window in both orientations, empty and with a map: what a user sees first, and the map with its pages and
/// the inspector. Each test keeps a screenshot in the test results.
final class LayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testEmptyWindowInLandscape() {
        showEmptyWindow(.landscapeLeft)
    }

    func testEmptyWindowInPortrait() {
        showEmptyWindow(.portrait)
    }

    func testMapAndInspectorInLandscape() throws {
        try skipOnAPhone()
        showMap(.landscapeLeft)
    }

    func testMapAndInspectorInPortrait() throws {
        try skipOnAPhone()
        showMap(.portrait)
    }

    /// The iPad has room for the list beside the map, so the choice is the user's (the iPhone makes it:
    /// PhoneLayoutUITests).
    func testAFileOfSeveralMapsWaitsForAChoice() throws {
        try skipOnAPhone()
        launch(.landscapeLeft, arguments: ["-UITestSamplePDF"])
        XCTAssertTrue(app.staticTexts["Page 2"].waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Select a Map"].exists, app.debugDescription)
        keepScreenshot("Two maps, none chosen")
    }

    func testOpenFromScrollkeeperSaysWhereTheMapsComeFrom() {
        launch(.landscapeLeft)
        app.buttons["Open from Scrollkeeper…"].tap()
        expectTheScrollkeeperList()
        keepScreenshot("Open from Scrollkeeper")
    }

    /// With a map open, the empty window's two ways in are under Open in the toolbar (#96).
    func testOpenFromScrollkeeperWithAMapOpen() {
        launch(.landscapeLeft, arguments: UITestLaunch.sample)
        XCTAssertTrue(app.staticTexts["8"].waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["Open"].tap()
        let fromScrollkeeper = app.buttons["Open from Scrollkeeper…"]
        XCTAssertTrue(fromScrollkeeper.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["Open…"].exists, app.debugDescription)
        keepScreenshot("Open menu with a map open")
        fromScrollkeeper.tap()
        expectTheScrollkeeperList()
    }

    /// Unsigned in the simulator, the app has no App Group, so there is no library to show. What it says depends on
    /// whether the simulator has Scrollkeeper installed.
    private func expectTheScrollkeeperList() {
        let notice = app.staticTexts.matching(NSPredicate(
            format: "label IN %@", ["Scrollkeeper Isn't Installed", "No Maps from Scrollkeeper Yet"]))
        XCTAssertTrue(notice.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
    }

    /// An iPhone has no room for the inspector beside the map (PhoneLayoutUITests).
    private func skipOnAPhone(_ reason: String = "The iPhone shows one screen at a time.") throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .phone, reason)
    }

    private func showEmptyWindow(_ orientation: UIDeviceOrientation) {
        launch(orientation)
        XCTAssertTrue(app.buttons["Open…"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["Open…"].isHittable)
        XCTAssertTrue(app.buttons["Open from Scrollkeeper…"].isHittable)
        keepScreenshot("Empty window, \(orientation == .portrait ? "portrait" : "landscape")")
    }

    /// Dragging the crop's corner to the middle of the sample leaves a quarter of it, which fits on fewer pages.
    func testCroppingPrintsFewerPages() throws {
        try skipOnAPhone("Written for the iPad: it reads the settings, which start closed on an iPhone.")
        launch(.landscapeLeft, arguments: UITestLaunch.sample)
        XCTAssertTrue(app.staticTexts["Grid detected: 100.0 px per square"].waitForExistence(timeout: 20),
                      app.debugDescription)
        XCTAssertTrue(app.staticTexts["8"].exists, app.debugDescription)
        cropToTheMiddle()
        let eighthPage = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.staticTexts["8"])
        wait(for: [eighthPage], timeout: 10)
        XCTAssertTrue(app.staticTexts["1"].exists, app.debugDescription)
        keepScreenshot("Pages of the crop")
    }

    /// After a crop the squares are counted on what is left of the map, and typing a count doesn't move the crop (#131).
    @MainActor
    func testSquaresAreCountedOnTheCrop() throws {
        try skipOnAPhone()
        showMap(.portrait)
        let across = app.textFields["Squares across"], scale = app.textFields["Pixels per square"]
        XCTAssertEqual(across.placeholderValue, "30.0")
        XCTAssertTrue(text(containing: "3000 × 2000 px").exists, app.debugDescription)
        cropToTheMiddle()
        let isCounted = expectation(for: NSPredicate(format: "placeholderValue != %@", "30.0"), evaluatedWith: across)
        wait(for: [isCounted], timeout: 10)
        let squares = try XCTUnwrap(across.placeholderValue.flatMap(Double.init))
        XCTAssertEqual(squares, 15, accuracy: 2)
        XCTAssertTrue(text(containing: "Cropped image size").exists, app.debugDescription)
        XCTAssertFalse(text(containing: "3000 × 2000 px").exists, app.debugDescription)
        tapNumber(of: across)
        across.typeText("10")
        let isTyped = expectation(for: NSPredicate(format: "value != placeholderValue"), evaluatedWith: scale)
        wait(for: [isTyped], timeout: 10)
        // The sample's squares are 100 px, so ten squares across the crop are this large.
        XCTAssertEqual(try number(in: scale), squares * 10, accuracy: 1)
        XCTAssertEqual(try number(in: across), 10)
        keepScreenshot("Ten squares across the crop")
        // With CI's hardware keyboard there is none on the screen.
        if app.keyboards.firstMatch.exists { app.expectInViewWhileTyping(across) }
        let typedScale = try number(in: scale)
        let reset = app.buttons["Reset Crop"]
        app.buttons["Crop"].tap()
        // With CI's hardware keyboard, the first tap only closes the iPad's number pad.
        if !reset.waitForExistence(timeout: 5) { app.buttons["Crop"].tap() }
        XCTAssertTrue(reset.waitForExistence(timeout: 10), app.debugDescription)
        reset.tap()
        app.buttons["cropDone"].tap()
        let isWhole = expectation(for: NSPredicate(format: "value != %@", "10"), evaluatedWith: across)
        wait(for: [isWhole], timeout: 10)
        XCTAssertEqual(try number(in: across), 3000 / typedScale, accuracy: 0.1)
        XCTAssertTrue(text(containing: "3000 × 2000 px").exists, app.debugDescription)
        XCTAssertFalse(text(containing: "Cropped image size").exists, app.debugDescription)
        XCTAssertEqual(try number(in: scale), typedScale)
        let hideKeyboard = app.buttons["Hide keyboard"].firstMatch
        if hideKeyboard.exists, hideKeyboard.isHittable { hideKeyboard.tap() }
        let isTurned = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The map is turned'")).firstMatch
        XCTAssertTrue(isTurned.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(isTurned.isHittable, app.debugDescription)
        keepScreenshot("The same scale on the whole map")
    }

    /// What can be dragged, and what draws the grid, is said on screen (#114).
    @MainActor
    func testTheMapAndTheGridCheckSayWhatToDo() throws {
        try skipOnAPhone()
        for (orientation, name) in [(UIDeviceOrientation.landscapeLeft, "landscape"), (.portrait, "portrait")] {
            launch(orientation, arguments: UITestLaunch.sampleCutAnywhere + UITestLaunch.trimmedEdge)
            let hint = app.trimHint
            XCTAssertTrue(hint.waitForExistence(timeout: 20), app.debugDescription)
            XCTAssertTrue(hint.isHittable, app.debugDescription)
            XCTAssertTrue(app.descendants(matching: .any)["gridCheck"].isHittable, app.debugDescription)
            keepScreenshot("Trimmed edge and grid check, \(name)")
        }
    }

    /// What is left off at the edges is said before anything is printed, and 0 prints all of the map.
    @MainActor
    func testTheSettingsSayWhatIsLeftOff() throws {
        try skipOnAPhone()
        launch(.portrait, arguments: UITestLaunch.sampleCutAnywhere + UITestLaunch.wideTrimmedEdge)
        XCTAssertTrue(app.trimHint.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(app.trimHint.isHittable, app.debugDescription)
        let leftOff = app.staticTexts["leftOff"]
        let strips = app.textFields["Skip strips under (in)"]
        XCTAssertTrue(strips.waitForExistence(timeout: 10), app.debugDescription)
        // The inspector builds its rows as they scroll into view. Dragged from above the field, which starts at the
        // screen's lower edge: a drag from there opens the app switcher.
        let start = app.textFields["Squares across"].coordinate(withNormalizedOffset: CGVector(dx: -1, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -400)))
        XCTAssertTrue(leftOff.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(leftOff.isHittable, app.debugDescription)
        keepScreenshot("What is left off")
        tapNumber(of: strips)
        strips.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "0")
        let isGone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: isGone, evaluatedWith: leftOff), expectation(for: isGone, evaluatedWith: app.trimHint)],
             timeout: 10)
        keepScreenshot("Nothing left off")
        app.buttons["zoomIn"].tap()
        // With CI's hardware keyboard, the first tap only closes the iPad's number pad.
        if !app.buttons["zoomOut"].isEnabled { app.buttons["zoomIn"].tap() }
        XCTAssertTrue(app.buttons["zoomOut"].isEnabled, app.debugDescription)
        XCTAssertFalse(app.staticTexts["Zoom out to choose which edge is trimmed."].exists, app.debugDescription)
        keepScreenshot("Nothing left off, zoomed")
    }

    /// The red squares stay on the map until they are switched off, and the switch says which it is.
    @MainActor
    func testTheGridStaysOnUntilItIsSwitchedOff() throws {
        try skipOnAPhone()
        showMap(.landscapeLeft)
        let grid = app.switches["gridCheck"].firstMatch
        XCTAssertEqual(grid.value as? String, "0")
        for (value, name) in [("1", "on"), ("0", "off")] {
            grid.tapSwitch()
            let isSwitched = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: grid)
            // A simulator that has just started can take longer than 5 seconds to answer.
            wait(for: [isSwitched], timeout: 20)
            keepScreenshot("Grid \(name)")
        }
    }

    /// No map has 0 pixels per square, so the field goes back to the scale in use once it is left (#119).
    @MainActor
    func testAScaleOfZeroGivesWayToTheOneInUse() throws {
        try skipOnAPhone()
        showMap(.portrait)
        let scale = app.textFields["Pixels per square"]
        // Above the scale, so the keyboard doesn't cover it.
        let margin = app.textFields["Margin (in)"]
        tapNumber(of: scale)
        for typed in ["90", "0"] {
            scale.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + typed)
            // Takes longer than the pause after which a typed number is used.
            keepScreenshot("Typed \(typed)")
            XCTAssertEqual(scale.value as? String, typed)
        }
        // The first tap may only close the iPad's number pad.
        tapNumber(of: margin)
        tapNumber(of: margin)
        let isShown = expectation(for: NSPredicate(format: "value == %@", "90"), evaluatedWith: scale)
        wait(for: [isShown], timeout: 5)
        keepScreenshot("The scale in use after a typed 0")
    }

    /// VoiceOver reads a field by its name; without one it says only the number (#115).
    func testNumberFieldsHaveNames() throws {
        try skipOnAPhone()
        showMap(.portrait)
        for name in ["Margin (in)", "Pixels per square", "Squares across", "Squares down", "Skip strips under (in)"] {
            XCTAssertEqual(app.textFields.matching(identifier: name).count, 1, "\(name)\n\(app.debugDescription)")
        }
    }

    @MainActor
    func testInkPriceFieldsHaveNames() {
        launch(.portrait, arguments: UITestLaunch.sample)
        app.tapToolbarButton("Ink Prices")
        XCTAssertTrue(app.staticTexts["Black"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertEqual(app.textFields.matching(identifier: "Price").count, 4, app.debugDescription)
        XCTAssertEqual(app.textFields.matching(identifier: "Pages").count, 4, app.debugDescription)
    }

    /// Drags the crop's bottom right corner to the middle of the map, which leaves about a quarter of it.
    private func cropToTheMiddle() {
        app.buttons["Crop"].tap()
        let corner = app.descendants(matching: .any)["cropHandle-bottomRight"]
        XCTAssertTrue(corner.waitForExistence(timeout: 5), app.debugDescription)
        let opposite = app.descendants(matching: .any)["cropHandle-topLeft"]
        let start = corner.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let middle = start.withOffset(CGVector(dx: (opposite.frame.midX - corner.frame.midX) / 2,
                                               dy: (opposite.frame.midY - corner.frame.midY) / 2))
        start.press(forDuration: 0.2, thenDragTo: middle)
        keepScreenshot("Crop dragged to the middle")
        app.buttons["cropDone"].tap()
    }

    @MainActor
    private func text(containing words: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    /// The number in a field, which the device may write with a comma.
    @MainActor
    private func number(in field: XCUIElement) throws -> Double {
        let text = try XCTUnwrap(field.value as? String)
        return try XCTUnwrap(Double(text.replacingOccurrences(of: ",", with: ".")), text)
    }

    /// Taps behind the number, which stands at the right end of its field.
    @MainActor
    private func tapNumber(of field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
    }

    private func showMap(_ orientation: UIDeviceOrientation) {
        launch(orientation, arguments: UITestLaunch.sample)
        // The sample's 100 px squares are found, and the inspector shows the paper and the page count.
        let detected = app.staticTexts["Grid detected: 100.0 px per square"]
        XCTAssertTrue(detected.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(app.buttons["Paper"].exists || app.staticTexts["Paper"].exists, app.debugDescription)
        XCTAssertTrue(app.staticTexts["Margin (in)"].exists, app.debugDescription)
        for action in ["Open", "Export PDF", "Print", "Ink Prices"] {
            XCTAssertTrue(app.buttons[action].isHittable, "No \(action) button in the toolbar")
        }
        // All of the grid's switch is in view beside the map, not only its top.
        let grid = app.switches["gridCheck"].firstMatch
        XCTAssertTrue(app.windows.firstMatch.frame.contains(grid.frame), app.debugDescription)
        XCTAssertTrue(grid.isHittable, app.debugDescription)
        // Every page is on screen, none under the inspector.
        let lastPage = app.staticTexts["8"]
        XCTAssertTrue(lastPage.exists && lastPage.isHittable, app.debugDescription)
        keepScreenshot("Map and inspector, \(orientation == .portrait ? "portrait" : "landscape")")
    }

    private func launch(_ orientation: UIDeviceOrientation, arguments: [String] = []) {
        XCUIDevice.shared.orientation = orientation
        app.launchArguments = arguments
        app.launch()
    }

    private func keepScreenshot(_ name: String) {
        // Let a rotation finish first. The screen's screenshot, unlike the app's, isn't cropped to portrait.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
