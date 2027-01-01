import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct ScaleEntryTests {
    let mapSize = CGSize(width: 4200, height: 3000)

    @Test(arguments: [(ScaleEntry.pixelsPerSquare(150), 150.0), (.squaresAcross(28), 150), (.squaresDown(20), 150)])
    func turnsEachEntryIntoPixelsPerInch(entry: ScaleEntry, expected: Double) {
        #expect(entry.pixelsPerInch(mapSize: mapSize) == expected)
    }

    @Test(arguments: [ScaleEntry.pixelsPerSquare(0), .squaresAcross(-1), .squaresDown(0)])
    func refusesEntriesThatArentPositive(entry: ScaleEntry) {
        #expect(entry.pixelsPerInch(mapSize: mapSize) == nil)
    }

    @Test func needsAMapToCountSquares() {
        #expect(ScaleEntry.squaresAcross(28).pixelsPerInch(mapSize: .zero) == nil)
        #expect(ScaleEntry.pixelsPerSquare(150).pixelsPerInch(mapSize: .zero) == 150)
    }

    /// A 3000 px wide picture with 20 squares between two borders of 500 px: once the borders are cropped away, 20 is
    /// the count (#131). The scale stays when the crop is taken back, and the count is the whole picture's again.
    @Test func countsTheSquaresOfACrop() {
        let picture = CGSize(width: 3000, height: 2000)
        let crop = MapCrop(CGRect(x: 500, y: 0, width: 2000, height: 2000), imageSize: picture)
        let scale = ScaleEntry.squaresAcross(20).pixelsPerInch(mapSize: crop.rect.size)
        #expect(scale == 100)
        #expect(ScaleEntry.squares(mapSize: crop.rect.size, pixelsPerInch: 100).width == 20)
        #expect(ScaleEntry.squares(mapSize: picture, pixelsPerInch: 100).width == 30)
    }

    @Test func countsTheSquaresTheMapSpans() {
        #expect(ScaleEntry.squares(mapSize: mapSize, pixelsPerInch: 150) == CGSize(width: 28, height: 20))
        #expect(ScaleEntry.squares(mapSize: mapSize, pixelsPerInch: 0) == .zero)
    }
}
