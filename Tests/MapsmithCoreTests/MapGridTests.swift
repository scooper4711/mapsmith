import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct MapGridTests {
    /// A map whose lines are 51 px and 29 px in from the corner, 80 px apart.
    private func map() throws -> CGImage {
        let grid = TestSupport.gridImage(width: 1600, height: 1200, spacing: 80, lineWidth: 2, noise: true)
        return try #require(grid.cropping(to: CGRect(x: 30, y: 50, width: 1400, height: 1000)))
    }

    /// How far apart two grids' lines are, across a line's own edge too: 1 px and 79 px are 2 px apart.
    private func distance(_ one: MapGrid, _ other: MapGrid) -> CGFloat {
        func apart(_ first: CGFloat, _ second: CGFloat) -> CGFloat {
            let rest = abs(first - second).truncatingRemainder(dividingBy: one.spacing)
            return min(rest, one.spacing - rest)
        }
        return max(apart(one.origin.x, other.origin.x), apart(one.origin.y, other.origin.y))
    }

    /// The crop's grid comes from the whole map's; finding it again in the cropped image gives the same lines.
    @Test(arguments: [CGRect(x: 200, y: 100, width: 800, height: 640), CGRect(x: 51, y: 29, width: 960, height: 720),
                      CGRect(x: 3, y: 7, width: 1200, height: 900)])
    func aCropKeepsTheMapsLines(rect: CGRect) throws {
        let map = try map()
        let cropped = GridLines(of: map).grid(spacing: 80).cropped(to: rect)
        let foundAgain = GridLines(of: try #require(map.cropping(to: rect))).grid(spacing: 80)
        #expect(distance(cropped, foundAgain) <= 2)
        #expect((0..<80).contains(cropped.origin.x) && (0..<80).contains(cropped.origin.y))
    }

    @Test func aTurnedMapKeepsTheLines() throws {
        let map = try map()
        let turned = GridLines(of: map).grid(spacing: 80).rotatedClockwise(height: CGFloat(map.height))
        let foundAgain = GridLines(of: try TileExporter.rotatedClockwise(map)).grid(spacing: 80)
        #expect(distance(turned, foundAgain) <= 2)
    }

    /// A crop that snapped to the grid starts on a line, so its own first lines are at its corner.
    @Test func aSnappedCropStartsOnALine() throws {
        let map = try map()
        let size = CGSize(width: map.width, height: map.height)
        let grid = GridLines(of: map).grid(spacing: 80)
        let crop = MapCrop(CGRect(x: 200, y: 100, width: 800, height: 640), imageSize: size)
            .snapped(to: grid, imageSize: size)
        #expect(distance(grid.cropped(to: crop.rect), MapGrid(spacing: 80, origin: .zero)) <= 1)
    }

    @Test func aZoomedMapKeepsTheLines() {
        let zoomed = MapGrid(spacing: 80, origin: CGPoint(x: 51, y: 29)).scaled(by: 0.5)
        #expect(zoomed == MapGrid(spacing: 40, origin: CGPoint(x: 25.5, y: 14.5)))
    }
}
