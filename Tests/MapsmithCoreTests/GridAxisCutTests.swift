import CoreGraphics
import Testing
@testable import MapsmithCore

/// Pages that meet on grid lines (#132).
@Suite struct GridAxisCutTests {
    /// Papers and margins as inches of map on a page.
    static let pages: [CGSize] = [CGSize(width: 8, height: 10.5), CGSize(width: 8.5, height: 11),
                                  CGSize(width: 7.768, height: 11.193), CGSize(width: 8.032, height: 11.457),
                                  CGSize(width: 11.693, height: 16.535)]
    static let maps: [CGSize] = [CGSize(width: 24, height: 30), CGSize(width: 30, height: 23),
                                 CGSize(width: 27.4, height: 38.7), CGSize(width: 12, height: 18),
                                 CGSize(width: 9.3, height: 40.2), CGSize(width: 20, height: 20)]
    /// Where the first line lies: on the edge, after a border, and anywhere, as after a crop that isn't on the lines.
    static let origins: [CGPoint] = [.zero, CGPoint(x: 0.5, y: 0.25), CGPoint(x: 0.97, y: 0.61)]
    static let scales: [CGFloat] = [100, 150.3, 306.22]

    private func page(_ inches: CGSize) -> PageGeometry {
        let points = CGSize(width: inches.width * pointsPerInch, height: inches.height * pointsPerInch)
        return PageGeometry(paperSize: points, imageableRect: CGRect(origin: .zero, size: points))
    }

    /// How far `position` is from the nearest line.
    private func offLine(_ position: CGFloat, _ line: CGFloat, _ spacing: CGFloat) -> CGFloat {
        let squares = (position - line) / spacing
        return abs(squares - squares.rounded()) * spacing
    }

    private func check(_ plan: TilePlan, origin: CGPoint, settings: TileSettings, _ name: Comment) {
        let scale = plan.pixelsPerInch, paper = settings.page.imageableSizeInches
        let shown = MapGrid(spacing: scale, origin: origin)
        let grid = plan.rotated ? shown.rotatedClockwise(height: plan.mapSize.width) : shown
        for tile in plan.tiles {
            if tile.maxX < plan.tiles[plan.tiles.count - 1].maxX {
                #expect(offLine(tile.maxX, grid.origin.x, scale) <= 0.51, name)
            }
            if tile.maxY < plan.tiles[plan.tiles.count - 1].maxY {
                #expect(offLine(tile.maxY, grid.origin.y, scale) <= 0.51, name)
            }
            #expect(tile.width <= paper.width * scale + 1 && tile.height <= paper.height * scale + 1, name)
            #expect(tile.width >= 1 && tile.height >= 1, name)
        }
        let inches = plan.tiles.map { $0.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)) }
        checkEnds(inches.map { $0.minX...$0.maxX }, length: plan.mapSize.width / scale, paper: paper.width, name)
        checkEnds(inches.map { $0.minY...$0.maxY }, length: plan.mapSize.height / scale, paper: paper.height, name)
        let limit = max(1, settings.minimumSliverInches * scale) + 1
        #expect(plan.trimmedSlack.width < limit && plan.trimmedSlack.height < limit, name)
        if let leftOff = LeftOff(of: plan, settings: settings) { #expect((leftOff.savedPages ?? 0) > 0, name) }
    }

    /// What is left off at one end can't be had by moving the seams a square: the page at the other end is full.
    private func checkEnds(_ pages: [ClosedRange<CGFloat>], length: CGFloat, paper: CGFloat, _ name: Comment) {
        let first = pages[0], last = pages[pages.count - 1], pixel: CGFloat = 0.011
        if length - last.upperBound > pixel { #expect(first.upperBound - first.lowerBound + 1 > paper - pixel, name) }
        if first.lowerBound > pixel { #expect(last.upperBound - last.lowerBound + 1 > paper - pixel, name) }
    }

    /// Upright and turned, with a border or a crop off the lines, and with maps that aren't whole squares.
    @Test(arguments: scales, [CGFloat(0), 1, 1.5])
    func everySeamIsOnALineAndNothingIsLeftOffForNothing(scale: CGFloat, strip: CGFloat) throws {
        var plans = 0
        for inches in Self.pages { for map in Self.maps { for origin in Self.origins {
            let place = CGPoint(x: origin.x * scale, y: origin.y * scale)
            let size = CGSize(width: (map.width * scale).rounded(), height: (map.height * scale).rounded())
            for drag in [0, 0.5, 1] as [CGFloat] {
                let settings = TileSettings(page: page(inches), minimumSliverInches: strip,
                                            trimAlignment: CGPoint(x: drag, y: drag), gridOrigin: place)
                let plan = try TestSupport.plan(mapSize: size, pixelsPerInch: scale, settings: settings)
                check(plan, origin: place, settings: settings, "\(map) at \(origin) on \(inches), dragged to \(drag)")
                plans += 1
            }
        } } }
        #expect(plans == 270)
    }

    /// Ten pages of 7 squares of 150.3 px: adding up rounded pages would be 3 px off at the end.
    @Test func theLastSeamIsOnItsLineToo() throws {
        let cut = GridAxisCut(length: 10_600, tile: 7.768 * 150.3, minimumSliver: 0, spacing: 150.3, firstLine: 0)
        let spans = try #require(cut.spans(alignment: 0.5))
        #expect(spans.count == 10)
        #expect(offLine(spans[8].upperBound, 0, 150.3) <= 0.51)
    }

    /// The outer pages are as full as the paper allows, so a 24 × 30 in map still takes four pages of A3.
    @Test func onlyThePagesInTheMiddleAreNarrower() throws {
        let cut = GridAxisCut(length: 3000, tile: 776.8, minimumSliver: 150, spacing: 100, firstLine: 0)
        let spans = try #require(cut.spans(alignment: 0.5))
        #expect(spans == [23..<800, 800..<1500, 1500..<2200, 2200..<2977])
        let flipMat = try TestSupport.plan(mapSize: CGSize(width: 2400, height: 3000), pixelsPerInch: 100,
                                           settings: TileSettings(page: page(Self.pages[4]), gridOrigin: .zero))
        #expect(flipMat.sheetCount == 4)
    }

    /// A square prints an inch wide on every page, those in the middle too: a narrower page isn't stretched to fill.
    @Test func aPageInTheMiddlePrintsItsSquaresAtOneInch() throws {
        let settings = TileSettings(page: page(Self.pages[2]), minimumSliverInches: 0, gridOrigin: .zero)
        let map = TestSupport.gridImage(width: 3000, height: 1000, spacing: 100)
        let plan = try #require(TilePlanner.plan(mapSize: CGSize(width: 3000, height: 1000), pixelsPerInch: 100,
                                                 settings: settings, rotated: false))
        #expect(plan.tiles[1].width == 700)
        let data = try TileExporter.pdfData(map: map, plan: plan, page: settings.page)
        let provider = try #require(CGDataProvider(data: data as CFData))
        let file = try #require(CGPDFDocument(provider))
        let (width, height) = (Int(settings.page.paperSize.width), Int(settings.page.paperSize.height))
        let context = TestSupport.bitmapContext(width: width, height: height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let middle = try #require(file.page(at: 2))
        context.drawPDFPage(middle)
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        // Halfway down a square near the top, where only column lines are dark.
        let row = 36 * context.bytesPerRow
        let dark = (0..<width).filter { pixels[row + $0 * 4] < 250 }
        let last = try #require(dark.last)
        #expect(file.numberOfPages == plan.sheetCount)
        #expect((6 * 72 - 1...7 * 72 + 1).contains(last), "the last line on the page is at \(last) points")
        #expect((1...6).allSatisfy { square in dark.contains { abs($0 - square * 72) <= 1 } })
    }

    /// Dragging chooses the edge that loses the strip; it never adds a page or turns the map.
    @Test func draggingMovesTheSeamsFromLineToLine() throws {
        let map = CGSize(width: 2400, height: 3000)
        var plans: [TilePlan] = []
        for alignment in [0, 0.5, 1] as [CGFloat] {
            let settings = TileSettings(page: page(Self.pages[2]), trimAlignment: CGPoint(x: alignment, y: alignment),
                                        gridOrigin: .zero)
            let plan = try TestSupport.plan(mapSize: map, pixelsPerInch: 100, settings: settings)
            check(plan, origin: .zero, settings: settings, "alignment \(alignment)")
            plans.append(plan)
        }
        #expect(Set(plans.map(\.sheetCount)).count == 1 && Set(plans.map(\.rotated)).count == 1)
        #expect(plans[0].tiles[0].minX <= plans[1].tiles[0].minX && plans[1].tiles[0].minX <= plans[2].tiles[0].minX)
    }

    /// Maud's case: sparing the left edge costs 32 px at the right, not the 132 that one square less would.
    @Test func aFullDragLeavesOffNoMoreThanItsEdgeNeeds() {
        let cut = GridAxisCut(length: 1514, tile: 776.8, minimumSliver: 150, spacing: 100, firstLine: 5)
        #expect(cut.spans(alignment: 0) == [0..<705, 705..<1482])
        #expect(cut.spans(alignment: 1) == [28..<805, 805..<1514])
    }

    @Test func refusesMoreThanTenPages() {
        let cut = GridAxisCut(length: 8000, tile: 776.8, minimumSliver: 0, spacing: 100, firstLine: 0)
        #expect(cut.spans(alignment: 0.5) == nil)
        #expect(GridAxisCut(length: 500, tile: 80, minimumSliver: 0, spacing: 100, firstLine: 0)
            .spans(alignment: 0.5) == nil)
    }
}
