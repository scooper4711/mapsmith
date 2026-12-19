import CoreGraphics
import Foundation
import Testing
@testable import MapsmithCore

/// Shared builders for MapsmithCore tests.
enum TestSupport {
    static let testDataDirectory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("TestData")

    /// The local sample Flip-Mat PDFs (gitignored; tests using them are skipped when absent).
    static var samplePDFs: [URL] {
        let files = try? FileManager.default.contentsOfDirectory(at: testDataDirectory,
                                                                  includingPropertiesForKeys: nil)
        return (files ?? []).filter { $0.pathExtension.lowercased() == "pdf" }.sorted { $0.path < $1.path }
    }

    static var hasSamplePDFs: Bool { !samplePDFs.isEmpty }

    /// The plan for a map whose scale is within the page limit; throws when the planner refuses it.
    static func plan(mapSize: CGSize, pixelsPerInch: CGFloat, settings: TileSettings) throws -> TilePlan {
        try #require(TilePlanner.plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: settings))
    }

    /// A white RGB image with black grid lines every `spacing` pixels, over optional noise.
    static func gridImage(width: Int, height: Int, spacing: CGFloat, lineWidth: CGFloat = 1,
                          noise: Bool = false) -> CGImage {
        let context = bitmapContext(width: width, height: height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        if noise { drawNoise(context, width: width, height: height) }
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        var position: CGFloat = 0
        while position < CGFloat(max(width, height)) {
            context.fill(CGRect(x: position, y: 0, width: lineWidth, height: CGFloat(height)))
            context.fill(CGRect(x: 0, y: position, width: CGFloat(width), height: lineWidth))
            position += spacing
        }
        return context.makeImage()!
    }

    /// Lines halfway between a grid's lines, as some maps draw: a gray (0 is black) and solid or dashed (a quarter
    /// square on, half a square off).
    struct HalfSquareLines {
        var gray: CGFloat
        var dashed: Bool
    }

    /// A 1500 x 1200 px grid of 3 px black lines every `spacing` px over noise, with `inner` lines halfway between.
    static func halfSquareGridImage(spacing: CGFloat, inner: HalfSquareLines) -> CGImage {
        let (width, height) = (1500, 1200)
        let base = gridImage(width: width, height: height, spacing: spacing, lineWidth: 3, noise: true)
        let context = bitmapContext(width: width, height: height)
        context.draw(base, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(gray: inner.gray, alpha: 1))
        let dash = inner.dashed ? spacing / 4 : CGFloat(max(width, height))
        var position = spacing / 2
        while position < CGFloat(max(width, height)) {
            var along: CGFloat = 0
            while along < CGFloat(max(width, height)) {
                context.fill(CGRect(x: position, y: along, width: 3, height: dash))
                context.fill(CGRect(x: along, y: position, width: dash, height: 3))
                along += inner.dashed ? 3 * dash : 2 * dash
            }
            position += spacing
        }
        return context.makeImage()!
    }

    /// A dungeon on a dark ground: light rooms with 12 px dark walls around them, and a faint 1 px grid every
    /// `spacing` px drawn only inside the rooms, as on The Sleeping Lantern's page 6.
    static func faintGridDungeonImage(spacing: CGFloat) -> CGImage {
        let (width, height) = (2184, 1512)
        let context = bitmapContext(width: width, height: height)
        context.setFillColor(CGColor(gray: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // Rooms in squares.
        let rooms = [
            CGRect(x: 1, y: 7, width: 5, height: 4), CGRect(x: 6, y: 8, width: 3, height: 2),
            CGRect(x: 9, y: 2, width: 6, height: 8), CGRect(x: 15, y: 8, width: 3, height: 2),
            CGRect(x: 18, y: 5, width: 7, height: 6), CGRect(x: 20, y: 11, width: 2, height: 3),
            CGRect(x: 17, y: 14, width: 8, height: 2), CGRect(x: 11, y: 0, width: 2, height: 2),
            CGRect(x: 8, y: 15, width: 4, height: 1)
        ]
        for squares in rooms {
            let room = CGRect(x: squares.minX * spacing + 7, y: squares.minY * spacing + 5,
                              width: squares.width * spacing, height: squares.height * spacing)
            context.setFillColor(CGColor(gray: 0.15, alpha: 1))
            context.fill(room.insetBy(dx: -12, dy: -12))
            context.setFillColor(CGColor(gray: 0.72, alpha: 1))
            context.fill(room)
            context.setFillColor(CGColor(gray: 0.64, alpha: 1))
            for line in 1..<Int(squares.width) {
                let x = room.minX + CGFloat(line) * spacing
                context.fill(CGRect(x: x, y: room.minY, width: 1, height: room.height))
            }
            for line in 1..<Int(squares.height) {
                context.fill(CGRect(x: room.minX, y: room.minY + CGFloat(line) * spacing, width: room.width, height: 1))
            }
        }
        return context.makeImage()!
    }

    /// Busy art with a few dark walls and no grid lines, the same for the same `seed`. Each wall's thickness is drawn
    /// from `wallWidths`; walls all of one thickness repeat their two edges at that distance, as a grid would.
    static func gridlessDungeonImage(seed: UInt64, wallWidths: ClosedRange<CGFloat> = 6...40) -> CGImage {
        let (width, height) = (2184, 1512)
        let context = bitmapContext(width: width, height: height)
        context.setFillColor(CGColor(gray: 0.72, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        var generator = SeededGenerator(seed: seed)
        drawNoise(context, width: width, height: height, using: &generator)
        context.setFillColor(CGColor(gray: 0.15, alpha: 1))
        for _ in 0..<8 {
            let wall = CGRect(x: .random(in: 0...CGFloat(width - 400), using: &generator),
                              y: .random(in: 0...CGFloat(height - 400), using: &generator),
                              width: .random(in: 150...400, using: &generator),
                              height: .random(in: 150...400, using: &generator))
            context.stroke(wall, width: .random(in: wallWidths, using: &generator))
        }
        return context.makeImage()!
    }

    static func blankImage(width: Int, height: Int) -> CGImage {
        let context = bitmapContext(width: width, height: height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    static func bitmapContext(width: Int, height: Int) -> CGContext {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    }

    /// Random grey blobs, so detection has to find the grid through busy "art".
    /// The same noise every run, so a test can't pass or fail by chance.
    static func drawNoise(_ context: CGContext, width: Int, height: Int) {
        var generator = SeededGenerator(seed: 78)
        drawNoise(context, width: width, height: height, using: &generator)
    }

    static func drawNoise(_ context: CGContext, width: Int, height: Int,
                          using generator: inout some RandomNumberGenerator) {
        for _ in 0..<400 {
            let gray = CGFloat.random(in: 0.3...0.9, using: &generator)
            context.setFillColor(CGColor(gray: gray, alpha: 1))
            let size = CGFloat.random(in: 5...60, using: &generator)
            context.fillEllipse(in: CGRect(x: .random(in: 0...CGFloat(width), using: &generator),
                                           y: .random(in: 0...CGFloat(height), using: &generator),
                                           width: size, height: size))
        }
    }

    /// Write a PDF whose pages contain the given images at the given rects (points).
    static func writePDF(pages: [[(CGImage, CGRect)]],
                         pageSize: CGSize = CGSize(width: 612, height: 792)) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil)!
        for placements in pages {
            context.beginPDFPage(nil)
            for (image, rect) in placements { context.draw(image, in: rect) }
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }

    static let letterPage = PageGeometry(
        paperSize: CGSize(width: 612, height: 792),
        imageableRect: CGRect(x: 18, y: 18, width: 576, height: 756)  // 8 × 10.5 in
    )
}

/// The same random numbers for the same seed (SplitMix64), for test images that must not change between runs.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
