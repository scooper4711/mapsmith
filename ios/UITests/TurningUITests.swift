import XCTest

/// Turning the device and back changes the map's room twice. The pages must still cover the map, with its trimmed edge
/// gray, and a zoomed map must still show the same spot.
@MainActor
final class TurningUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchArguments = ["-UITestSample"] + UITestLaunch.wideTrimmedEdge
        app.launch()
        XCTAssertTrue(app.staticTexts["1"].waitForExistence(timeout: 30), app.debugDescription)
        settle()
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testThePagesCoverTheMapAfterTurning() throws {
        let sideways = try grayShare("Sideways")
        XCTAssertGreaterThan(sideways, 0.01, "The sample has no trimmed edge")
        for (orientation, name) in [(UIDeviceOrientation.portrait, "Upright"), (.landscapeLeft, "Sideways again")] {
            XCUIDevice.shared.orientation = orientation
            settle()
            XCTAssertEqual(try grayShare(name), sideways, accuracy: 0.01, name)
        }
    }

    func testAZoomedMapShowsTheSameSpotAfterTurningThereAndBack() throws {
        app.buttons["zoomIn"].firstMatch.tap()
        settle()
        let before = app.staticTexts["1"].firstMatch.frame
        for (orientation, name) in [(UIDeviceOrientation.portrait, "Zoomed, upright"), (.landscapeLeft, "Zoomed again")] {
            XCUIDevice.shared.orientation = orientation
            settle()
            _ = try grayShare(name)
        }
        let after = app.staticTexts["1"].firstMatch.frame
        XCTAssertEqual(after.midX, before.midX, accuracy: 3)
        XCTAssertEqual(after.midY, before.midY, accuracy: 3)
    }

    /// How much of the map's paper color on the screen is darkened as left off. Keeps the picture.
    private func grayShare(_ name: String) throws -> Double {
        let screenshot = app.scrollViews.containing(.staticText, identifier: "1").firstMatch.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let image = try XCTUnwrap(screenshot.image.cgImage)
        let (width, height) = (image.width / 2, image.height / 2)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        var plain = 0, gray = 0
        for pixel in stride(from: 0, to: bytes.count, by: 4) {
            let red = Int(bytes[pixel]), blue = Int(bytes[pixel + 2])
            // The sample's paper is (237, 224, 194); the lines and the background have as much blue as red.
            guard red * 10 > blue * 11, red - blue < 70 else { continue }
            if red > 215 { plain += 1 } else if (135...175).contains(red) { gray += 1 }
        }
        XCTAssertGreaterThan(plain, 0, "The map isn't in the picture")
        return Double(gray) / Double(max(plain + gray, 1))
    }

    private func settle() { _ = XCTWaiter().wait(for: [XCTestExpectation(description: "still")], timeout: 2) }
}
