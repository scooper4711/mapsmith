import CoreGraphics
import TablesideShared

/// Points per inch in PDF and AppKit page coordinates.
public let pointsPerInch: CGFloat = 72

/// The physical page and the part of it the printer can mark, in points.
///
/// `imageableRect` uses PDF page coordinates: origin at the bottom-left of the paper.
public struct PageGeometry: Equatable, Sendable {
    public var paperSize: CGSize
    public var imageableRect: CGRect

    public init(paperSize: CGSize, imageableRect: CGRect) {
        self.paperSize = paperSize
        self.imageableRect = imageableRect
    }

    /// The margin is kept between nothing and a quarter of the narrowest paper's width.
    public static let marginRange: ClosedRange<CGFloat> = 0...2

    /// `paper` with `marginInches` left blank on every side, the margin clamped to `marginRange`.
    public init(paper: StandardPaper, marginInches: CGFloat) {
        let margin = min(max(marginInches, Self.marginRange.lowerBound), Self.marginRange.upperBound)
        self.init(paperSize: paper.size, imageableRect: paper.printableRect(marginInches: margin))
    }

    /// A4 with a uniform 4.2 mm margin — a safe default until the user picks a printer.
    public static let a4Default = PageGeometry(paper: .a4, marginInches: 4.2 / 25.4)

    /// Printable width and height in inches.
    public var imageableSizeInches: CGSize {
        CGSize(width: imageableRect.width / pointsPerInch, height: imageableRect.height / pointsPerInch)
    }
}
