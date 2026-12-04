import XCTest

/// The App Store's pictures: tabletop-kit's `store-screenshots.sh`, with the store's demo files from tableside-store
/// passed in `TEST_RUNNER_` variables. Skipped unless the script names the folder to save into.
///
/// - `STORE_MAP`: a Flip-Mat-sized map (30 x 23 squares), which borderless A3 prints on four pages
/// - `STORE_MAPS_PDF`: a PDF of two such maps
/// - `STORE_SCROLLKEEPER`: a folder laid out like Scrollkeeper's in the App Group, with its library list and covers
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!

    override func setUpWithError() throws {
        let path = environment("SCREENSHOT_DIR")
        try XCTSkipIf(path.isEmpty, "Set SCREENSHOT_DIR to make the store screenshots.")
        folder = URL(fileURLWithPath: path)
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
    }

    private func environment(_ name: String) -> String {
        ProcessInfo.processInfo.environment[name] ?? ""
    }
}

// The pictures. XCUIApplication is main-actor isolated, and the setUp overrides above can't be.
@MainActor
extension StoreScreenshots {
    func test01Map() throws {
        try launchMap()
        try save("1-map")
    }

    /// The iPhone's inspector is a screen of its own, scrolled to the result; the iPad's sits beside the map, so
    /// its second shot hides it and shows the whole map.
    func test02Result() throws {
        try launchMap()
        showResultOrWholeMap()
        try save(isPhone ? "2-result" : "2-whole-map")
    }

    /// What the printer's cartridges cost and yield.
    func test03InkPrices() throws {
        try launchMap()
        app.buttons["Ink Prices"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Ink Prices"].waitForExistence(timeout: 10), app.debugDescription)
        try save("3-ink-prices")
    }

    /// The maps in the user's paizo.com library, searched. The window offers Open from Scrollkeeper while it is
    /// empty.
    func test04OpenFromScrollkeeper() throws {
        let library = environment("STORE_SCROLLKEEPER")
        try XCTSkipIf(library.isEmpty, "Set STORE_SCROLLKEEPER to the demo Scrollkeeper folder.")
        app.launchEnvironment["UITestScrollkeeperFolder"] = library
        launch(arguments: Self.canonSetup)
        let open = app.buttons["Open from Scrollkeeper…"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let search = app.textFields["Search your maps"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), app.debugDescription)
        search.tap()
        search.typeText("forest\n")
        try save("4-open-from-scrollkeeper")
    }

    func test05Maps() throws {
        try launchMaps()
        try save("5-maps")
    }

    func test06Print() throws {
        try launchMap()
        app.buttons["Print"].firstMatch.tap()
        try save("6-print", settle: 5)
    }

    func test07ExportPDF() throws {
        try launchMap()
        app.buttons["Export PDF"].firstMatch.tap()
        // The exporter draws blank for a while before its folders appear.
        let move = app.buttons.matching(NSPredicate(format: "label IN {'Move', 'Save', 'Export'}")).firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 30), app.debugDescription)
        try save("7-export-pdf", settle: 5)
    }

    func test08MapDark() throws {
        app.launchEnvironment["UITestAppearance"] = "dark"
        try launchMap()
        try save("8-map-dark")
    }

    func test09ResultDark() throws {
        app.launchEnvironment["UITestAppearance"] = "dark"
        try launchMap()
        showResultOrWholeMap()
        try save(isPhone ? "9-result-dark" : "9-whole-map-dark")
    }

    func test10MapsDark() throws {
        app.launchEnvironment["UITestAppearance"] = "dark"
        try launchMaps()
        try save("10-maps-dark")
    }

    // MARK: - Staging

    private func launchMap() throws {
        let map = environment("STORE_MAP")
        try XCTSkipIf(map.isEmpty, "Set STORE_MAP to the map to show.")
        app.launchEnvironment["UITestSampleFile"] = map
        launch(arguments: Self.canonSetup)
        waitForPages()
    }

    /// The list of maps in a file of two, over the first map. The iPad in portrait keeps the list behind Show
    /// Sidebar, and may close it once a map is chosen; the iPhone opens on the first map, so it goes back to the list.
    private func launchMaps() throws {
        let maps = environment("STORE_MAPS_PDF")
        try XCTSkipIf(maps.isEmpty, "Set STORE_MAPS_PDF to the file of maps to show.")
        app.launchEnvironment["UITestSampleFile"] = maps
        launch(arguments: Self.canonSetup)
        if isPhone {
            waitForPages()
            app.buttons["BackButton"].tap()
        } else {
            let first = app.staticTexts["Page 1"]
            showSidebar(until: first)
            first.tap()
            waitForPages()
            if !first.isHittable { showSidebar(until: first) }
        }
    }

    private func showSidebar(until item: XCUIElement) {
        let show = app.buttons["Show Sidebar"]
        if !item.waitForExistence(timeout: 10) || !item.isHittable, show.exists { show.tap() }
        XCTAssertTrue(item.waitForExistence(timeout: 30), app.debugDescription)
    }

    private func launch(arguments: [String]) {
        app.launchArguments = ["-AppleLanguages", "(en)"] + arguments
        app.launch()
    }

    /// Print is enabled once the map is loaded and cut into pages.
    private func waitForPages() {
        let print = app.buttons["Print"].firstMatch
        let isReady = NSPredicate(format: "exists == true AND enabled == true")
        let ready = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: isReady, object: print)], timeout: 30)
        XCTAssertEqual(ready, .completed, app.debugDescription)
    }

    /// The inspector scrolled down to the pages, the printed size and the ink. The iPhone shows the inspector over
    /// the map, so it is opened first.
    private func showResultOrWholeMap() {
        app.buttons["Settings"].firstMatch.tap()
        guard isPhone else { return }
        let printedSize = app.staticTexts["Printed size"].firstMatch
        // The inspector's list builds its rows as they scroll into view.
        for _ in 0..<8 where !printedSize.exists { app.swipeUp() }
        XCTAssertTrue(printedSize.waitForExistence(timeout: 10), app.debugDescription)
        printedSize.swipeUp()
    }

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    private static let printer = "Canon PIXMA TS9500 series"

    /// Borderless A3 (no margin), a Canon PIXMA TS9500 series and its cartridges, in Norwegian kroner: the prices
    /// and yields Stephen uses for his own Canon, the same as the Mac pictures show. The photo black isn't used for
    /// maps.
    private static var canonSetup: [String] {
        let cartridges = [
            ("Magenta", "magenta", "12.5", 830), ("Black(BK)", "unused", "0", 0), ("Yellow", "yellow", "12.5", 830),
            ("Black(PGBK)", "black", "12.5", 600), ("Cyan", "cyan", "12.5", 830),
        ].map { #"{"name":"\#($0.0)","ink":"\#($0.1)","price":\#($0.2),"ratedPages":\#($0.3)}"# }
        let json = #"{"cartridges":[\#(cartridges.joined(separator: ","))]}"#
        let hex = json.utf8.map { String(format: "%02x", $0) }.joined()
        return ["-AppleLocale", "en_NO", "-PaperChoice", "a3", "-PaperMarginInches", "0",
                "-InkPrinterName", printer, "-inkSet.\(printer)", "<\(hex)>"]
    }

    private func save(_ name: String, settle: TimeInterval = 3) throws {
        Thread.sleep(forTimeInterval: settle)
        let file = folder.appendingPathComponent("\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
    }
}
