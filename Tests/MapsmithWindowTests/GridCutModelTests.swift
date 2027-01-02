#if os(macOS)
import CoreGraphics
import Foundation
import ImageIO
import MapsmithCore
@testable import MapsmithUI
import TablesideShared
import Testing
import UniformTypeIdentifiers

/// The model's side of cutting along the grid. No window, so these run on CI too.
@MainActor @Suite(.serialized) struct GridCutModelTests {
    private let storage = InMemorySettingsStorage()
    private let model: AppModel

    init() { model = AppModel(edges: EdgeSettings(storage: storage)) }

    @Test func everythingTakesTheSamePlan() async throws {
        try await open(Self.map(squares: 25))
        try seamsAreOnLines(of: 25)
        let plan = try #require(model.plan)
        #expect(model.cut?.plan == plan && model.inkEstimateKey?.plan == plan)
        #expect(model.cut(trimAlignment: model.trimAlignment)?.plan == plan)
        model.exportPDF()
        try await wait { model.exportedTiles != nil }
        let data = try #require(model.exportedTiles?.data)
        let file = try #require(CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init))
        #expect(file.numberOfPages == plan.sheetCount)
    }

    /// The second scale's pages come with the second scale, with nothing of the first left.
    @Test func twoScalesTypedInARow() async throws {
        try await open(Self.map(squares: 25))
        model.setScale(.pixelsPerSquare(20))
        model.setScale(.pixelsPerSquare(50))
        try seamsAreOnLines(of: 50)
        #expect(model.plan?.pixelsPerInch == 50)
        #expect(model.printedGrid?.spacing == 50)
    }

    @Test func aCropMovesTheLinesWithIt() async throws {
        try await open(Self.map(squares: 25))
        model.setCrop(CGRect(x: 105, y: 80, width: 600, height: 550))
        #expect(model.crop != nil)
        try seamsAreOnLines(of: 25)
    }

    /// There it would have to guess where the lines are. That says nothing about the next map.
    @Test func aMapWithoutAGridIsCutAnywhereAndChangesNothing() async throws {
        try await open(Self.map(squares: nil))
        #expect(model.scaleSource?.foundGrid == false)
        model.setScale(.pixelsPerSquare(50))
        #expect(!model.cutsAlongGrid && model.cut?.settings.gridOrigin == nil && model.plan != nil)
        #expect(storage.object(forKey: "CutPagesAlongGrid") == nil)
        try await open(Self.map(squares: 25))
        #expect(model.cutsAlongGrid)
    }

    @Test func switchedOffItStaysOffForTheNextMap() async throws {
        try await open(Self.map(squares: 25))
        model.edges.cutsAlongGrid = false
        #expect(model.cut?.settings.gridOrigin == nil)
        try await open(Self.map(squares: 30))
        #expect(!model.cutsAlongGrid)
    }

    /// The map's lines lie a corner's width in, so a seam on a line isn't one by chance.
    private func seamsAreOnLines(of spacing: CGFloat) throws {
        let plan = try #require(model.plan), grid = try #require(model.printedGrid)
        let shown = plan.rotated ? grid.rotatedClockwise(height: plan.mapSize.width) : grid
        let seams = Set(plan.tiles.map(\.minX)).filter { $0 > plan.tiles[0].minX }
        #expect(!seams.isEmpty)
        for seam in seams {
            #expect(abs((seam - shown.origin.x).remainder(dividingBy: spacing)) <= 0.51, "\(seam)")
        }
    }

    private func open(_ image: CGImage) async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let png = UTType.png.identifier as CFString
        let file = try #require(CGImageDestinationCreateWithURL(url as CFURL, png, 1, nil))
        CGImageDestinationAddImage(file, image, nil)
        try #require(CGImageDestinationFinalize(file))
        model.open(url)
        try await wait { model.loadedMap != nil && !model.isBusy }
    }

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1500 where !isDone() { try await Task.sleep(for: .milliseconds(20)) }
        try #require(isDone(), "\(model.errorMessage ?? "timed out")")
    }

    /// A map of 810 by 1065 pixels with lines every `squares` pixels from 9 in, or without any.
    private static func map(squares: Int?) throws -> CGImage {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: 810, height: 1065, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(gray: 0.9, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 810, height: 1065))
        guard let squares else { return try #require(context.makeImage()) }
        context.setFillColor(CGColor(gray: 0.2, alpha: 1))
        for x in stride(from: 9, to: 810, by: squares) { context.fill(CGRect(x: x, y: 0, width: 2, height: 1065)) }
        for y in stride(from: 9, to: 1065, by: squares) { context.fill(CGRect(x: 0, y: y, width: 810, height: 2)) }
        return try #require(context.makeImage())
    }
}
#endif
