#if os(macOS)
import AppKit
import MapsmithCore
@testable import MapsmithUI
import SwiftUI
import Testing

/// The whole window in a size of its own, never on the screen. Only with the settings beside the map does a growing
/// window lay the map out several times in one frame, which the pages and the zoomed map's middle once missed.
/// Run by hand on a Mac with a desktop; never on CI, where a slow Mac's timing could stop an upload.
@MainActor
@Suite(.enabled(if: CGSessionCopyCurrentDictionary() != nil, "A window needs a desktop session"),
       .disabled(if: ProcessInfo.processInfo.environment["CI"] != nil, "Run by hand before changing the map's views"),
       .serialized)
struct WindowSizeTests {
    private static let small = CGSize(width: 900, height: 652), large = CGSize(width: 1300, height: 850)

    private let model = AppModel()
    private let window = NSWindow(contentRect: CGRect(origin: .zero, size: large),
                                  styleMask: [.titled, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: true)

    @Test func thePagesCoverTheMapInAWindowThatGrewAgain() async throws {
        let file = try await showMap()
        defer { try? FileManager.default.removeItem(at: file) }
        let before = try shadedShare()
        try #require(before > 0.02, "The sample has no trimmed edge")
        try await shrinkAndGrow()
        let after = try shadedShare()
        #expect(abs(after - before) < 0.01, "\(before) became \(after)")
    }

    @Test func aZoomedMapKeepsItsMiddleInAWindowThatGrewAgain() async throws {
        let file = try await showMap()
        defer { try? FileManager.default.removeItem(at: file) }
        model.zoom.zoomIn()
        try await settle()
        let before = try middle()
        try await shrinkAndGrow()
        let after = try middle()
        #expect(abs(after.x - before.x) < 0.005 && abs(after.y - before.y) < 0.005, "\(before) became \(after)")
    }

    /// Returns the map's file, which must stay until the test is over: the picture is read from it when it is drawn.
    private func showMap() async throws -> URL {
        window.contentView = NSHostingView(rootView: ContentView().environment(model).environment(DocumentRouter())
            .environment(InkPriceBook()))
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).png")
        try plainMap().write(to: file)
        model.open(file)
        for _ in 0..<100 where model.preview == nil { try await settle(.milliseconds(100)) }
        model.manualPixelsPerInch = 10
        try await settle(.seconds(2))
        try #require(model.plan != nil)
        return file
    }

    private func shrinkAndGrow() async throws {
        for size in [Self.small, Self.large] {
            window.setContentSize(size)
            try await settle()
        }
    }

    private func settle(_ time: Duration = .milliseconds(700)) async throws {
        window.contentView?.layoutSubtreeIfNeeded()
        try await Task.sleep(for: time)
    }

    /// 17 x 23 in at 10 px to the inch, which leaves an edge over on A4 and on Letter. Pure green, easy to find.
    private func plainMap() throws -> Data {
        let context = try #require(CGContext(data: nil, width: 170, height: 230, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(red: 0, green: 1, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 170, height: 230))
        let image = try #require(context.makeImage())
        return try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    }

    /// How much of the map on the screen is darkened as left off.
    private func shadedShare() throws -> Double {
        let content = try #require(window.contentView)
        let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: picture)
        var plain = 0, shaded = 0
        for x in stride(from: 0, to: picture.pixelsWide, by: 4) {
            for y in stride(from: 0, to: picture.pixelsHigh, by: 4) {
                guard let color = picture.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                      color.greenComponent > 0.4, color.greenComponent > 2 * color.blueComponent,
                      color.greenComponent > 1.5 * color.redComponent else { continue }
                if color.greenComponent > 0.8 { plain += 1 } else { shaded += 1 }
            }
        }
        try #require(plain > 0, "The map isn't in the picture")
        return Double(shaded) / Double(plain + shaded)
    }

    /// The spot of the map in the middle of the scroll view, as fractions of its size.
    private func middle() throws -> CGPoint {
        let scroll = try #require(window.contentView.flatMap(mapScrollView))
        let size = try #require(scroll.documentView?.frame.size)
        return CGPoint(x: scroll.contentView.bounds.midX / size.width, y: scroll.contentView.bounds.midY / size.height)
    }

    /// The only one that scrolls both ways while the map is zoomed.
    private func mapScrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, let content = scroll.documentView,
           content.frame.width > scroll.contentView.bounds.width + 1,
           content.frame.height > scroll.contentView.bounds.height + 1 { return scroll }
        return view.subviews.lazy.compactMap(mapScrollView).first
    }
}
#endif
