import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct TilePlannerTests {
    /// 8 × 10.5 in printable area at 100 PPI → 800 × 1050 px tiles.
    let settings = TileSettings(page: TestSupport.letterPage, minimumSliverInches: 0.5)

    @Test func exactFitUsesWholeTiles() throws {
        let plan = try TestSupport.plan(mapSize: CGSize(width: 1600, height: 1050), pixelsPerInch: 100,
                                        settings: settings)
        #expect((plan.columns, plan.rows, plan.rotated) == (2, 1, false))
        #expect(plan.tiles == [CGRect(x: 0, y: 0, width: 800, height: 1050),
                               CGRect(x: 800, y: 0, width: 800, height: 1050)])
    }

    @Test func partialEdgeTileIsNarrower() throws {
        let plan = try TestSupport.plan(mapSize: CGSize(width: 1000, height: 1000), pixelsPerInch: 100,
                                        settings: settings)
        #expect(plan.columns == 2)
        #expect(plan.tiles.last?.width == 200)
    }

    @Test func thinSliverIsTrimmedFromBothSides() {
        // 1620 px = 2 tiles + 20 px (0.2 in < 0.5 in) → trim 10 px each side.
        let spans = TilePlanner.spans(length: 1620, tile: 800, minimumSliver: 50)
        #expect(spans == [10..<810, 810..<1610])
    }

    @Test func trimAlignmentChoosesWhichEndLosesTheSliver() {
        let cut = AxisCut(length: 1620, tile: 800, minimumSliver: 50)
        #expect(cut.slack == 20)
        #expect(cut.spans(alignment: 0) == [0..<800, 800..<1600])
        #expect(cut.spans(alignment: 1) == [20..<820, 820..<1620])
        #expect(cut.spans(alignment: 0.25) == [5..<805, 805..<1605])
    }

    @Test func trimAlignmentIsClampedToTheSlack() {
        let cut = AxisCut(length: 1620, tile: 800, minimumSliver: 50)
        #expect(cut.spans(alignment: -3) == [0..<800, 800..<1600])
        #expect(cut.spans(alignment: 7) == [20..<820, 820..<1620])
    }

    @Test func untrimmedAxisHasNoSlackAndIgnoresAlignment() {
        let cut = AxisCut(length: 1650, tile: 800, minimumSliver: 50)
        #expect(cut.slack == 0)
        #expect(cut.spans(alignment: 1) == [0..<800, 800..<1600, 1600..<1650])
    }

    @Test func planMovesTheTilesByItsTrimAlignment() throws {
        // 1620 × 2120 px on 800 × 1050 px tiles: 20 px left over across and down.
        var moved = settings
        moved.trimAlignment = CGPoint(x: 0, y: 1)
        let plan = try TestSupport.plan(mapSize: CGSize(width: 1620, height: 2120), pixelsPerInch: 100,
                                        settings: moved)
        #expect(plan.rotated == false)
        #expect(plan.trimmedSlack == CGSize(width: 20, height: 20))
        #expect(plan.tiles.first?.origin == CGPoint(x: 0, y: 20))
        #expect(plan.tiles.last?.maxX == 1600)
        #expect(plan.tiles.last?.maxY == 2120)
    }

    @Test func aRemainderUnderAPixelLeavesNoSlack() {
        let cut = AxisCut(length: 1600.6, tile: 800, minimumSliver: 50)
        #expect(cut.slack == 0)
        #expect(cut.spans(alignment: 1) == [0..<800, 800..<1600])
    }

    @Test func sliverAtThresholdIsKept() {
        #expect(TilePlanner.spans(length: 1650, tile: 800, minimumSliver: 50).count == 3)
    }

    @Test func mapSmallerThanOneTileIsNeverDropped() {
        #expect(TilePlanner.spans(length: 10, tile: 800, minimumSliver: 50) == [0..<10])
    }

    @Test func rotatesWhenThatSavesSheets() throws {
        // 21 × 8 in: upright needs 3 × 1 = 3 sheets; rotated (8 × 21) needs 1 × 2 = 2.
        let plan = try TestSupport.plan(mapSize: CGSize(width: 2100, height: 800), pixelsPerInch: 100,
                                        settings: settings)
        #expect(plan.rotated)
        #expect(plan.mapSize == CGSize(width: 800, height: 2100))
        #expect(plan.sheetCount == 2)
    }

    /// 24 in of map on two A4 pages lengthwise leave 1.3 in over, which the standard setting skips.
    @Test func flipMatOnA4UsesEightSheetsByDefault() throws {
        let flipMat = CGSize(width: 7200, height: 9000)
        let standard = try TestSupport.plan(mapSize: flipMat, pixelsPerInch: 300,
                                            settings: TileSettings(page: .a4Default))
        #expect((standard.columns, standard.rows, standard.rotated) == (4, 2, true))
        let narrower = try TestSupport.plan(mapSize: flipMat, pixelsPerInch: 300,
                                            settings: TileSettings(page: .a4Default, minimumSliverInches: 1))
        #expect((narrower.columns, narrower.rows) == (3, 3))
    }

    /// 17 × 24 in takes six pages either way. Upright would skip an inch for nothing; turned prints all of it.
    @Test func trimsLessWhenBothWaysTakeAsManySheets() throws {
        let plan = try TestSupport.plan(mapSize: CGSize(width: 1700, height: 2400), pixelsPerInch: 100,
                                        settings: TileSettings(page: TestSupport.letterPage))
        #expect(plan.sheetCount == 6)
        #expect(plan.rotated)
        #expect(plan.trimmedSlack == .zero)
    }

    /// 8000 px across at 100 PPI is exactly ten Letter pages (800 px each).
    @Test func tenPagesAcrossIsStillPlanned() throws {
        let plan = try TestSupport.plan(mapSize: CGSize(width: 8000, height: 1050), pixelsPerInch: 100,
                                        settings: settings)
        #expect((plan.columns, plan.rows) == (10, 1))
    }

    @Test func moreThanTenPagesEitherWayIsNotPlanned() {
        let wide = CGSize(width: 8100, height: 8100)
        #expect(TilePlanner.plan(mapSize: wide, pixelsPerInch: 100, settings: settings) == nil)
    }

    /// 1 px per inch, as when "150" is acted on after its first digit: a Flip-Mat scan would be 900 × 858 pages.
    @Test func mistypedScaleIsNotPlanned() {
        let flipMat = CGSize(width: 7200, height: 9000)
        #expect(TilePlanner.plan(mapSize: flipMat, pixelsPerInch: 1, settings: settings) == nil)
        #expect(TilePlanner.plan(mapSize: flipMat, pixelsPerInch: 1e-300, settings: settings) == nil)
    }

    /// 84 × 10 in: upright needs 11 pages across, turned needs 8 down (10.5 in each), so only turned is offered.
    @Test func turnedPlanIsUsedWhenOnlyItIsWithinTheLimit() throws {
        let plan = try TestSupport.plan(mapSize: CGSize(width: 8400, height: 1000), pixelsPerInch: 100,
                                        settings: settings)
        #expect(plan.rotated)
        #expect((plan.columns, plan.rows) == (2, 8))
    }
}
