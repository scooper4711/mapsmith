import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct TrimDragTests {
    let centered = CGPoint(x: 0.5, y: 0.5)

    @Test func theMapFollowsThePointerSoThePagesMoveTheOtherWay() {
        // 40 px of slack shown at half size is 20 points: 5 points right is a quarter of it.
        let moved = TrimDrag.alignment(from: centered, moved: CGSize(width: 5, height: -5),
                                       slack: CGSize(width: 40, height: 40), scale: 0.5)
        #expect(moved == CGPoint(x: 0.25, y: 0.75))
    }

    @Test func dragsStopAtTheEndsOfTheSlack() {
        let moved = TrimDrag.alignment(from: centered, moved: CGSize(width: 500, height: -500),
                                       slack: CGSize(width: 40, height: 40), scale: 1)
        #expect(moved == CGPoint(x: 0, y: 1))
    }

    @Test func anAxisWithoutSlackKeepsItsAlignment() {
        let moved = TrimDrag.alignment(from: centered, moved: CGSize(width: 30, height: 30),
                                       slack: CGSize(width: 0, height: 40), scale: 1)
        #expect(moved == CGPoint(x: 0.5, y: 0))
    }

    @Test func aCenteredPlanIsNotShifted() throws {
        let plan = try plan(alignment: CGPoint(x: 0.5, y: 0.5))
        #expect(TrimDrag.shift(of: plan, scale: 0.5) == .zero)
    }

    @Test func theMapIsShiftedSoThePagesStayPut() throws {
        // 20 px of slack each way; pages at the near end mean the map sits 10 px further along.
        let plan = try plan(alignment: CGPoint(x: 0, y: 1))
        #expect(TrimDrag.shift(of: plan, scale: 0.5) == CGSize(width: 5, height: -5))
    }

    @Test func aPlanWithoutTilesIsNotShifted() {
        let empty = TilePlan(rotated: false, columns: 0, rows: 0, pixelsPerInch: 100, mapSize: .zero, tiles: [],
                             trimmedSlack: CGSize(width: 20, height: 20))
        #expect(TrimDrag.shift(of: empty, scale: 1) == .zero)
    }

    private func plan(alignment: CGPoint) throws -> TilePlan {
        let settings = TileSettings(page: TestSupport.letterPage, minimumSliverInches: 0.5, trimAlignment: alignment)
        return try TestSupport.plan(mapSize: CGSize(width: 1620, height: 2120), pixelsPerInch: 100,
                                    settings: settings)
    }
}
