import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct MapCropTests {
    static let size = CGSize(width: 2000, height: 1000)

    @Test func keepsTheCropInsideTheImageOnWholePixels() {
        let crop = MapCrop(CGRect(x: -20, y: 10.4, width: 500.2, height: 2000), imageSize: Self.size)
        #expect(crop.rect == CGRect(x: 0, y: 10, width: 481, height: 990))
    }

    @Test(arguments: [CGRect(x: 3000, y: 0, width: 100, height: 100), CGRect(x: 10, y: 10, width: 0.5, height: 0)])
    func aCropWithNothingInsideIsTheWholeImage(rect: CGRect) {
        #expect(MapCrop(rect, imageSize: Self.size).rect == CGRect(origin: .zero, size: Self.size))
    }

    /// Lines every 100 px, 30 px in from the left and 70 px from the top.
    static let grid = MapGrid(spacing: 100, origin: CGPoint(x: 30, y: 70))

    @Test func snapsEachEdgeToTheNearestGridLine() {
        let crop = MapCrop(CGRect(x: 140, y: 160, width: 500, height: 400), imageSize: Self.size)
        let snapped = crop.snapped(to: Self.grid, imageSize: Self.size)
        #expect(snapped.rect == CGRect(x: 130, y: 170, width: 500, height: 400))
    }

    @Test func snapsToTheImageEdgeWhenItIsNearer() {
        let crop = MapCrop(CGRect(x: 8, y: 6, width: 1985, height: 990), imageSize: Self.size)
        #expect(crop.snapped(to: Self.grid, imageSize: Self.size).rect == CGRect(origin: .zero, size: Self.size))
    }

    @Test func aCropNarrowerThanASquareKeepsOneSquare() {
        let crop = MapCrop(CGRect(x: 520, y: 360, width: 20, height: 20), imageSize: Self.size)
        let snapped = crop.snapped(to: Self.grid, imageSize: Self.size)
        #expect(snapped.rect == CGRect(x: 530, y: 370, width: 100, height: 100))
    }

    @Test func scalesToThePreview() {
        let crop = MapCrop(CGRect(x: 130, y: 170, width: 500, height: 400), imageSize: Self.size)
        let preview = CGSize(width: 800, height: 400)
        #expect(crop.scaled(by: 0.4, imageSize: preview).rect == CGRect(x: 52, y: 68, width: 200, height: 160))
    }

    /// The top half is black and the bottom half white, so a crop read upside down would print the wrong half.
    @Test func printsOnlyTheCroppedPartTheRightWayUp() throws {
        let map = Self.blackTopHalf()
        let page = PageGeometry.a4Default
        let settings = TileSettings(page: page)
        let whole = try TestSupport.plan(mapSize: Self.size, pixelsPerInch: 100, settings: settings)
        let bottom = try MapCrop(CGRect(x: 0, y: 500, width: 1000, height: 500), imageSize: Self.size).image(from: map)
        let cropped = try TestSupport.plan(mapSize: CGSize(width: bottom.width, height: bottom.height),
                                           pixelsPerInch: 100, settings: settings)
        #expect(cropped.sheetCount < whole.sheetCount)
        let wholeInk = try InkCoverageEstimator.coverage(map: map, plan: whole, page: page).reduce(.zero, +)
        let croppedInk = try InkCoverageEstimator.coverage(map: bottom, plan: cropped, page: page).reduce(.zero, +)
        #expect(wholeInk.black > 0.5)
        #expect(croppedInk.black < 0.01)
        let top = try MapCrop(CGRect(x: 0, y: 0, width: 1000, height: 500), imageSize: Self.size).image(from: map)
        let topInk = try InkCoverageEstimator.coverage(map: top, plan: cropped, page: page).reduce(.zero, +)
        #expect(topInk.black > 0.3)
    }

    static func blackTopHalf() -> CGImage {
        let context = TestSupport.bitmapContext(width: Int(size.width), height: Int(size.height))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        // Core Graphics counts up from the bottom: this is the image's top half.
        context.fill(CGRect(x: 0, y: size.height / 2, width: size.width, height: size.height / 2))
        return context.makeImage()!
    }
}

@Suite struct CropHandleTests {
    static let size = CGSize(width: 2000, height: 1000)
    static let rect = CGRect(x: 200, y: 100, width: 800, height: 600)

    @Test func aCornerMovesItsTwoEdges() {
        let moved = CropHandle.topLeft.rect(Self.rect, moved: CGSize(width: 50, height: -40), imageSize: Self.size)
        #expect(moved == CGRect(x: 250, y: 60, width: 750, height: 640))
    }

    @Test func anEdgeMovesOnlyItself() {
        let moved = CropHandle.right.rect(Self.rect, moved: CGSize(width: 100, height: 300), imageSize: Self.size)
        #expect(moved == CGRect(x: 200, y: 100, width: 900, height: 600))
    }

    @Test func anEdgeStopsAtTheImageAndShortOfTheOtherEdge() {
        let out = CropHandle.bottom.rect(Self.rect, moved: CGSize(width: 0, height: 900), imageSize: Self.size)
        #expect(out.maxY == 1000)
        let past = CropHandle.left.rect(Self.rect, moved: CGSize(width: 5000, height: 0), imageSize: Self.size)
        #expect(past.width == CropHandle.smallestSide)
        #expect(past.maxX == Self.rect.maxX)
    }

    @Test func theInsideMovesTheWholeCropAndStaysInTheImage() {
        let moved = CropHandle.inside.rect(Self.rect, moved: CGSize(width: 5000, height: -50), imageSize: Self.size)
        #expect(moved == CGRect(x: 1200, y: 50, width: 800, height: 600))
    }

    @Test func handlesSitOnTheCornersAndEdges() {
        #expect(CropHandle.topLeft.anchor == .zero)
        #expect(CropHandle.right.anchor == CGPoint(x: 1, y: 0.5))
        #expect(CropHandle.inside.anchor == CGPoint(x: 0.5, y: 0.5))
    }
}
