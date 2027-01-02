import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct TrimDragTests {
    static let centered = CGPoint(x: 0.5, y: 0.5)
    /// Letter pages over 16.4 by 21.4 in at 100 pixels per inch, so 40 pixels are trimmed each way.
    private let trimmed = TrimmedMap(size: CGSize(width: 1640, height: 2140))

    @Test func theMapFollowsThePointerSoThePagesMoveTheOtherWay() throws {
        // 40 px of travel shown at half size is 20 points: 5 points right is a quarter of it.
        let moved = TrimDrag.alignment(from: Self.centered, moved: CGSize(width: 5, height: -5),
                                       travel: try trimmed.travel, scale: 0.5)
        #expect(moved == CGPoint(x: 0.25, y: 0.75))
    }

    @Test func dragsStopAtTheEndsOfTheTravel() throws {
        let moved = TrimDrag.alignment(from: Self.centered, moved: CGSize(width: 500, height: -500),
                                       travel: try trimmed.travel, scale: 1)
        #expect(moved == CGPoint(x: 0, y: 1))
    }

    @Test func anAxisWithoutTravelKeepsItsAlignment() throws {
        let travel = try TrimmedMap(size: CGSize(width: 1600, height: 2140)).travel
        let moved = TrimDrag.alignment(from: Self.centered, moved: CGSize(width: 30, height: 30), travel: travel,
                                       scale: 1)
        #expect(moved == CGPoint(x: 0.5, y: 0))
    }

    @Test func aCenteredPlanIsNotShifted() throws {
        #expect(try trimmed.shift(at: Self.centered, scale: 0.5) == .zero)
    }

    @Test func theMapIsShiftedSoThePagesStayPut() throws {
        // Pages at the near end mean the map sits 20 px further along.
        #expect(try trimmed.shift(at: CGPoint(x: 0, y: 1), scale: 0.5) == CGSize(width: 10, height: -10))
    }

    @Test func aPlanWithoutTilesIsNotShifted() throws {
        let empty = TilePlan(rotated: false, columns: 0, rows: 0, pixelsPerInch: 100, mapSize: .zero, tiles: [],
                             trimmedSlack: CGSize(width: 20, height: 20))
        #expect(TrimDrag.shift(of: empty, travel: try trimmed.travel, scale: 1) == .zero)
    }

    /// The pages meet on grid lines, so they jump from line to line under the drag.
    @Test(arguments: [CGPoint.zero, CGPoint(x: 30, y: 70)])
    func aDragAcrossSeamsOnGridLines(origin: CGPoint) throws {
        let map = TrimmedMap(size: CGSize(width: 1780, height: 2140), strip: 3, origin: origin)
        let travel = try map.travel, scale: CGFloat = 0.5
        let steps = stride(from: CGFloat(-200), through: 200, by: 1).map { CGSize(width: $0, height: 0) }
        var starts: [CGFloat] = []
        for moved in steps {
            let alignment = TrimDrag.alignment(from: Self.centered, moved: moved, travel: travel, scale: scale)
            let plan = try map.plan(at: alignment)
            let shift = TrimDrag.shift(of: plan, travel: travel, scale: scale)
            #expect(abs(shift.width) <= travel.size.width * scale / 2 + 0.01)
            // A page after a strip is full, so its far edge, the first seam, holds still on the screen.
            if plan.tiles[0].minX > 0 {
                let seam = plan.tiles[0].maxX * scale + shift.width
                #expect(abs(seam - (travel.middle.x + map.pageWidth) * scale) <= 0.51 * scale)
            }
            starts.append(plan.tiles[0].minX)
        }
        #expect(starts == starts.sorted(by: >), "The map only ever moves the way it is dragged")
        #expect(Set(starts).count >= 3, "The drag crosses two seams: \(Set(starts).sorted())")
    }
}

/// A map at 100 pixels per inch on Letter pages that trim an edge.
private struct TrimmedMap {
    let size: CGSize
    var strip: CGFloat = 0.5
    var origin: CGPoint?
    let pageWidth = TestSupport.letterPage.imageableSizeInches.width * 100

    private func settings(at alignment: CGPoint) -> TileSettings {
        TileSettings(page: TestSupport.letterPage, minimumSliverInches: strip, trimAlignment: alignment,
                     gridOrigin: origin)
    }

    func plan(at alignment: CGPoint) throws -> TilePlan {
        try TestSupport.plan(mapSize: size, pixelsPerInch: 100, settings: settings(at: alignment))
    }

    var travel: TrimTravel {
        get throws {
            TrimTravel(of: try plan(at: TrimDragTests.centered), settings: settings(at: TrimDragTests.centered))
        }
    }

    func shift(at alignment: CGPoint, scale: CGFloat) throws -> CGSize {
        TrimDrag.shift(of: try plan(at: alignment), travel: try travel, scale: scale)
    }
}
