import CoreGraphics
import Foundation
import Testing
@testable import MapsmithCore

@Suite struct GridDetectorTests {
    @Test(arguments: [50.0, 72.0, 100.0, 150.0])
    func detectsCleanGrid(spacing: Double) throws {
        let image = TestSupport.gridImage(width: 1500, height: 1200, spacing: spacing)
        #expect(abs(try GridDetector.spacing(in: image) - spacing) / spacing < 0.005)
    }

    @Test func detectsGridThroughBusyArt() throws {
        let image = TestSupport.gridImage(width: 1600, height: 1600, spacing: 80, lineWidth: 2, noise: true)
        #expect(abs(try GridDetector.spacing(in: image) - 80) < 0.5)
    }

    @Test func detectsNonIntegerSpacingInLargeImage() throws {
        // Downsampled to 2000 px for analysis; result must scale back.
        let image = TestSupport.gridImage(width: 4000, height: 3000, spacing: 150.5, lineWidth: 2)
        #expect(abs(try GridDetector.spacing(in: image) - 150.5) < 0.75)
    }

    /// A Flip-Mat is 30 squares across, so analysis puts a square at 2000 / 30 = 66.67 px whatever the map's
    /// resolution. Thin lines then fall on whole pixels in a pattern that repeats every third square (#76).
    @Test(arguments: [1.0, 3.0])
    func detectsFlipMatGridWithThinLines(lineWidth: Double) throws {
        let image = TestSupport.gridImage(width: 3000, height: 2300, spacing: 100, lineWidth: lineWidth, noise: true)
        #expect(abs(try GridDetector.spacing(in: image) - 100) < 0.5)
    }

    /// Larger maps put a square at 2000 / 43 = 46.5 px, whose thin lines repeat exactly only every second square, or
    /// at 34.5 px (58 across), which the whole-pixel square predicts the farthest repeat from too far off (#78).
    @Test(arguments: [31, 43, 52, 58])
    func detectsLargeMapGridWithThinLines(squaresAcross: Int) throws {
        let image = TestSupport.gridImage(width: squaresAcross * 100, height: squaresAcross * 80, spacing: 100,
                                          noise: true)
        #expect(abs(try GridDetector.spacing(in: image) - 100) < 0.5)
    }

    /// A grid finer than a large map's 2000 px analysis copy can hold to a whole window must still return or throw;
    /// it once stepped past the end of the correlation and stopped the app.
    @Test(arguments: Array(stride(from: 71, through: 125, by: 6)))
    func returnsOrRefusesOnVeryLargeMaps(squaresAcross: Int) {
        let image = TestSupport.gridImage(width: squaresAcross * 40, height: squaresAcross * 32, spacing: 40,
                                          noise: true)
        _ = try? GridDetector.spacing(in: image)
    }

    /// Refining a whole-lag guess finds the square, rounded down or up, near the end of the correlation too.
    @Test(arguments: Array(stride(from: 8.5, through: 30.5, by: 1.0)))
    func refinesTheSquareFromAWholeLag(square: Double) {
        let correlation = (0...1000).map { lag in
            let offset = Double(lag).truncatingRemainder(dividingBy: square)
            return max(0, 1 - min(offset, square - offset))
        }
        for fundamental in [Int(square.rounded(.down)), Int(square.rounded(.up))] {
            #expect(abs(GridDetector.refine(fundamental: fundamental, correlation: correlation) - square) < 0.05)
        }
    }

    /// Faint lines between the grid's are part of the art, not the grid: the square stays the square. At 101 px
    /// the half square is 50.5 px, so the second look at a whole-pixel half runs too.
    @Test(arguments: [100.0, 101.0])
    func keepsTheSquareWithFaintHalfSquareLines(spacing: Double) throws {
        let image = TestSupport.halfSquareGridImage(spacing: spacing, inner: .init(gray: 0.6, dashed: false))
        #expect(abs(try GridDetector.spacing(in: image) - spacing) < 0.5)
    }

    @Test(arguments: [80.0, 81.0, 100.0])
    func keepsTheSquareWithDashedHalfSquareLines(spacing: Double) throws {
        let image = TestSupport.halfSquareGridImage(spacing: spacing, inner: .init(gray: 0, dashed: true))
        #expect(abs(try GridDetector.spacing(in: image) - spacing) < 0.5)
    }

    /// Faint grid lines only inside rooms, whose dark walls stand at a few places: uncapped edges find the walls'
    /// repeat on one axis, so the capped second try has to find the grid.
    @Test func detectsFaintGridBetweenDarkWalls() throws {
        let image = TestSupport.faintGridDungeonImage(spacing: 84)
        #expect(abs(try GridDetector.spacing(in: image) - 84) < 0.5)
    }

    /// Cropped 30 px from the left and 50 px from the top, a grid of 2 px lines every 80 px has their middles 51 px
    /// and 29 px in. Either edge of a line may win, so allow a line's width.
    @Test func findsWhereTheGridLies() throws {
        let grid = TestSupport.gridImage(width: 1600, height: 1200, spacing: 80, lineWidth: 2, noise: true)
        let image = try #require(grid.cropping(to: CGRect(x: 30, y: 50, width: 1400, height: 1000)))
        let origin = GridLines(of: image).grid(spacing: 80).origin
        #expect(abs(origin.x - 51) <= 2)
        #expect(abs(origin.y - 29) <= 2)
    }

    /// The middle of a line, not one of its two edges, also on a picture much larger than what is analyzed.
    @Test(arguments: [(1500, 1, 75), (3000, 3, 150), (4800, 4, 120), (7200, 3, 150), (9000, 6, 300)])
    func placesTheGridOnTheMiddleOfItsLines(width: Int, line: Int, spacing: Int) {
        let image = TestSupport.gridImage(width: width, height: width * 3 / 4, spacing: CGFloat(spacing),
                                          lineWidth: CGFloat(line))
        let found = GridLines(of: image).grid(spacing: CGFloat(spacing)).origin.x
        let off = (found - CGFloat(line) / 2).remainder(dividingBy: CGFloat(spacing))
        #expect(abs(off) <= 1, "\(off) px beside the middle")
    }

    /// A typed scale can be any size; a square larger than the map has no line to line up with.
    @Test(arguments: [5000.0, 85_000_000.0, 1e300, .infinity, 0.5])
    func placesAnOutOfRangeSquareAtTheCorner(spacing: Double) throws {
        let image = TestSupport.gridImage(width: 800, height: 600, spacing: 80)
        #expect(GridLines(of: image).grid(spacing: spacing).origin == .zero)
    }

    /// Without grid lines, flattening the strong edges on the second try must not turn texture and walls into a grid:
    /// a refusal asks for the scale, a false grid prints at a wrong one. This checks the second try on its own.
    @Test(arguments: UInt64(1)...20)
    func faintGridTryRefusesTextureAndWalls(seed: UInt64) throws {
        let image = TestSupport.gridlessDungeonImage(seed: seed)
        let gray = try GrayImage(image: image, scale: CGFloat(GridDetector.analysisSize) / CGFloat(image.width))
        #expect(throws: GridDetectionError.self) {
            try GridDetector.spacing(of: gray, attempt: .faintGrid)
        }
    }

    /// Texture and walls repeat a little everywhere: with no grid line, both tries must refuse, or the map prints at
    /// a wrong scale with nothing to say so (#82).
    @Test(arguments: UInt64(1)...40)
    func refusesTextureAndWallsWithoutGridLines(seed: UInt64) {
        #expect(throws: GridDetectionError.self) {
            try GridDetector.spacing(in: TestSupport.gridlessDungeonImage(seed: seed))
        }
    }

    /// Walls all of one thickness repeat their two edges at that distance as strongly as a grid's lines, but not at
    /// twice it (#82).
    @Test(arguments: UInt64(1)...40)
    func refusesWallsAllOfOneThickness(seed: UInt64) {
        #expect(throws: GridDetectionError.self) {
            try GridDetector.spacing(in: TestSupport.gridlessDungeonImage(seed: seed, wallWidths: 16...16))
        }
    }

    @Test func blankImageHasNoGrid() {
        #expect(throws: GridDetectionError.self) {
            try GridDetector.spacing(in: TestSupport.blankImage(width: 800, height: 800))
        }
    }

    @Test func tinyImageIsRejected() {
        #expect(throws: GridDetectionError.imageTooSmall) {
            try GridDetector.spacing(in: TestSupport.blankImage(width: 10, height: 10))
        }
    }

    /// A made-up Flip-Mat page of 24 x 30 in at 150 DPI with one-inch squares, from the file to its scale: the squares
    /// must come out as large as the PDF draws them. CI doesn't have the real ones, so it skips the test below.
    @Test func aDrawnFlipMatHasOneInchSquares() throws {
        let map = TestSupport.gridImage(width: 3600, height: 4500, spacing: 150, lineWidth: 2, noise: true)
        let page = CGRect(x: 0, y: 0, width: 24 * pointsPerInch, height: 30 * pointsPerInch)
        let url = try TestSupport.writePDF(pages: [[(map, page)]], pageSize: page.size)
        defer { try? FileManager.default.removeItem(at: url) }

        let item = try #require(MapItem.items(in: url).first)
        let loaded = try MapLoader.load(item.source)
        let pdfScale = try #require(loaded.fallbackPixelsPerInch)
        let spacing = try GridDetector.spacing(in: loaded.image)
        #expect(abs(spacing - pdfScale) / pdfScale < 0.005, "\(spacing) for \(pdfScale)")
    }

    /// Flip-Mat squares are about 1 in at PDF scale; PZO7303E's are drawn 2% large, which
    /// is exactly what detection is for, so allow 3%.
    @Test(.enabled(if: TestSupport.hasSamplePDFs))
    func sampleFlipMatsHaveRoughlyOneInchSquares() throws {
        for url in TestSupport.samplePDFs {
            for item in try MapItem.items(in: url) {
                let map = try MapLoader.load(item.source)
                let spacing = try GridDetector.spacing(in: map.image)
                let pdfScale = try #require(map.fallbackPixelsPerInch)
                #expect(abs(spacing - pdfScale) / pdfScale < 0.03, "\(url.lastPathComponent) \(item.title): \(spacing)")
            }
        }
    }
}
