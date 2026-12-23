import CoreGraphics
import TablesideShared
import Testing
@testable import MapsmithCore

@Suite struct PageGeometryTests {
    @Test func insetsThePaperByTheMargin() {
        let page = PageGeometry(paper: .letter, marginInches: 0.25)
        #expect(page.paperSize == CGSize(width: 612, height: 792))
        #expect(page.imageableRect == CGRect(x: 18, y: 18, width: 576, height: 756))
        #expect(page.imageableSizeInches == CGSize(width: 8, height: 10.5))
    }

    @Test func keepsTheMarginInRange() {
        #expect(PageGeometry(paper: .a4, marginInches: -1).imageableRect.minX == 0)
        #expect(PageGeometry(paper: .a4, marginInches: 9).imageableRect.minX == 2 * pointsPerInch)
    }

    @Test func startsOnA4WithItsMargin() {
        let margin = 4.2 / 25.4 * pointsPerInch
        #expect(PageGeometry.a4Default.paperSize == CGSize(width: 595.28, height: 841.89))
        #expect(PageGeometry.a4Default.imageableRect
                == CGRect(x: 0, y: 0, width: 595.28, height: 841.89).insetBy(dx: margin, dy: margin))
    }
}
