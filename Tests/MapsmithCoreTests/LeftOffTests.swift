import CoreGraphics
import Testing
@testable import MapsmithCore

/// Letter pages with 8 × 10.5 in of map each.
@Suite struct LeftOffTests {
    private let settings = TileSettings(page: TestSupport.letterPage)

    private func plan(_ width: CGFloat, _ height: CGFloat, skipping strip: CGFloat = 1.5) throws -> TilePlan {
        try TestSupport.plan(mapSize: CGSize(width: width * 100, height: height * 100), pixelsPerInch: 100,
                             settings: TileSettings(page: TestSupport.letterPage, minimumSliverInches: strip))
    }

    @Test func saysWhatIsLeftOffOneSide() throws {
        let plan = try plan(9.25, 10)
        let leftOff = try #require(LeftOff(of: plan, settings: settings))
        #expect(leftOff.sentence == "Leaves off 1.25 in of the width to save 1 page.")
        #expect(leftOff.dragHint == "Drag the map to choose which edge loses 1.25\u{A0}in.")
        #expect(plan.printedInches == CGSize(width: 8, height: 10))
    }

    /// All of it would take six pages turned; without the strips it takes four upright.
    @Test func saysWhatIsLeftOffBothSides() throws {
        let plan = try plan(17.25, 22)
        let leftOff = try #require(LeftOff(of: plan, settings: settings))
        #expect(leftOff.sentence == "Leaves off 1.25 in of the width and 1.00 in of the height to save 2 pages.")
        #expect(leftOff.dragHint == "Drag the map to choose which edges lose 1.25 and 1.00\u{A0}in.")
        #expect(plan.printedInches == CGSize(width: 16, height: 21))
    }

    /// The app tells people that 0 prints everything.
    @Test func leavesNothingOffWhenNoStripIsSkipped() throws {
        let plan = try plan(9.25, 10, skipping: 0)
        #expect(LeftOff(of: plan, settings: settings) == nil)
        #expect(plan.printedInches == CGSize(width: 9.25, height: 10))
    }

    /// Nothing is left off without saving a page, whichever way up the map goes.
    @Test func neverLeavesAnythingOffForNothing() throws {
        for width in stride(from: CGFloat(6), through: 40, by: 1.25) {
            for height in stride(from: CGFloat(6), through: 40, by: 1.25) {
                guard let leftOff = LeftOff(of: try plan(width, height), settings: settings) else { continue }
                #expect(try #require(leftOff.savedPages) > 0, "\(width) × \(height)")
            }
        }
    }
}
