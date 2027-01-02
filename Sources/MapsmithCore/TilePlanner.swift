import CoreGraphics

/// How a map is cut into printer pages.
public struct TilePlan: Equatable, Sendable {
    /// Whether the map is turned 90° clockwise before tiling, to use fewer sheets or leave less off.
    public let rotated: Bool
    public let columns: Int
    public let rows: Int
    /// Map pixels per inch of print.
    public let pixelsPerInch: CGFloat
    /// Size of the (possibly rotated) map in pixels.
    public let mapSize: CGSize
    /// One rect per page in (possibly rotated) map pixels, row by row from the top-left.
    /// Edge tiles are narrower when the map runs out; thin edge strips are trimmed.
    public let tiles: [CGRect]
    /// The map pixels a trimmed edge row or column leaves off, across and down (zero on an axis that isn't
    /// trimmed): how far the map can move under the pages.
    public let trimmedSlack: CGSize

    public var sheetCount: Int { tiles.count }

    /// How much of the map the trimmed edges take, in square pixels.
    var trimmedArea: CGFloat {
        mapSize.width * mapSize.height
            - (mapSize.width - trimmedSlack.width) * (mapSize.height - trimmedSlack.height)
    }
}

/// Settings that shape a tile plan.
public struct TileSettings: Equatable, Sendable {
    public var page: PageGeometry
    /// What the app starts with. With it a 24 × 30 in map takes eight A4 pages with narrow margins; at 1 in it took a
    /// ninth for a strip 1.1 in wide.
    public static let standardMinimumSliverInches: CGFloat = 1.5

    /// The inches the settings take. No page is this large, so 1500, which is how 1.500 reads where a period separates
    /// thousands, can't leave a page's worth of map off.
    public static let minimumSliverRange: ClosedRange<Double> = 0...100

    /// Trailing rows/columns holding less than this much map are trimmed, not printed.
    public var minimumSliverInches: CGFloat
    /// Where the pages sit in a trimmed axis's slack, across and down in the (possibly rotated) map:
    /// 0 trims only the far end, 1 only the near end, 0.5 (the default) both ends equally.
    public var trimAlignment: CGPoint
    /// Where a column line and a row line lie on the map as it is, not turned, for pages that meet on grid lines; nil
    /// cuts anywhere. Only the place: a square's size is the map's scale.
    public var gridOrigin: CGPoint?

    public init(page: PageGeometry, minimumSliverInches: CGFloat = standardMinimumSliverInches,
                trimAlignment: CGPoint = CGPoint(x: 0.5, y: 0.5), gridOrigin: CGPoint? = nil) {
        self.page = page
        self.minimumSliverInches = minimumSliverInches
        self.trimAlignment = trimAlignment
        self.gridOrigin = gridOrigin
    }
}

/// Plans how to split a map across printer pages at true scale.
public enum TilePlanner {
    /// The most pages a plan may have across or down. A scale that needs more is a mistyped or misdetected one
    /// (ten Letter pages are over six feet of map), and a plan of thousands of pages can't be drawn.
    public static let maximumPagesPerSide = 10

    /// Whether a typed scale, in pixels per square or as a count of squares, can be meant. No map has ten thousand of
    /// either, but 140.625 reads as 140625 where a period separates thousands.
    public static func acceptsScale(_ number: Double) -> Bool { number > 0 && number < 10_000 }

    /// Plan tiles for a map of `mapSize` pixels printed at `pixelsPerInch`; nil when the scale would need more
    /// than `maximumPagesPerSide` pages across or down, both upright and turned.
    ///
    /// Tries the map both upright and rotated 90° and keeps whichever needs fewer sheets. On a tie it keeps the one
    /// that trims less of the map, and upright when they trim the same.
    public static func plan(mapSize: CGSize, pixelsPerInch: CGFloat, settings: TileSettings) -> TilePlan? {
        // Compared with the map in the middle, so that dragging it never turns it.
        var centered = settings
        centered.trimAlignment = CGPoint(x: 0.5, y: 0.5)
        let plans = [false, true].compactMap {
            plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: centered, rotated: $0)
        }
        // The first of equals: upright.
        guard let best = plans.min(by: { ($0.sheetCount, $0.trimmedArea) < ($1.sheetCount, $1.trimmedArea) })
        else { return nil }
        return plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: settings, rotated: best.rotated)
    }

    static func plan(mapSize: CGSize, pixelsPerInch: CGFloat, settings: TileSettings, rotated: Bool) -> TilePlan? {
        let size = rotated ? CGSize(width: mapSize.height, height: mapSize.width) : mapSize
        let tileSize = CGSize(
            width: settings.page.imageableSizeInches.width * pixelsPerInch,
            height: settings.page.imageableSizeInches.height * pixelsPerInch
        )
        let sliver = settings.minimumSliverInches * pixelsPerInch
        guard isWithinPageLimit(length: size.width, tile: tileSize.width),
              isWithinPageLimit(length: size.height, tile: tileSize.height) else { return nil }
        let across = AxisCut(length: size.width, tile: tileSize.width, minimumSliver: sliver)
        let down = AxisCut(length: size.height, tile: tileSize.height, minimumSliver: sliver)
        let alignment = settings.trimAlignment
        var xPages: AxisPages? = across.pages(alignment: alignment.x)
        var yPages: AxisPages? = down.pages(alignment: alignment.y)
        if let origin = settings.gridOrigin {
            let map = MapGrid(spacing: pixelsPerInch, origin: origin)
            let grid = rotated ? map.rotatedClockwise(height: mapSize.height) : map
            xPages = across.along(line: grid.origin.x, spacing: grid.spacing).pages(alignment: alignment.x)
            yPages = down.along(line: grid.origin.y, spacing: grid.spacing).pages(alignment: alignment.y)
        }
        guard let xPages, let yPages else { return nil }
        return TilePlan(rotated: rotated, columns: xPages.spans.count, rows: yPages.spans.count,
                        pixelsPerInch: pixelsPerInch, mapSize: size, tiles: tiles(xPages.spans, yPages.spans),
                        trimmedSlack: CGSize(width: xPages.slack, height: yPages.slack))
    }

    private static func tiles(_ xSpans: [Range<CGFloat>], _ ySpans: [Range<CGFloat>]) -> [CGRect] {
        ySpans.flatMap { y in
            xSpans.map { x in CGRect(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound,
                                     height: y.upperBound - y.lowerBound) }
        }
    }

    /// Whether `length` fits on `maximumPagesPerSide` tiles. Compared as a ratio, before any page is counted or
    /// laid out: a tiny scale gives a count too large to hold, let alone to list.
    static func isWithinPageLimit(length: CGFloat, tile: CGFloat) -> Bool {
        guard length > 0, tile > 0 else { return true }
        return (length / tile).rounded(.up) <= CGFloat(maximumPagesPerSide)
    }

    /// Split `0..<length` into tile-sized spans, trimming a thin remainder equally from both ends.
    static func spans(length: CGFloat, tile: CGFloat, minimumSliver: CGFloat) -> [Range<CGFloat>] {
        AxisCut(length: length, tile: tile, minimumSliver: minimumSliver).spans(alignment: 0.5)
    }
}

/// The pages along one axis, and how much of the map they leave off together.
struct AxisPages {
    let spans: [Range<CGFloat>]
    let slack: CGFloat
}

/// How one axis of the map is cut into tile-sized spans.
struct AxisCut {
    let length: CGFloat
    let tile: CGFloat
    let minimumSliver: CGFloat

    private var fullTiles: Int { tile > 0 ? Int((length / tile).rounded(.down)) : 0 }
    private var remainder: CGFloat { length - CGFloat(fullTiles) * tile }
    private var trimsRemainder: Bool { fullTiles > 0 && remainder < minimumSliver }

    /// The map left off when the thin remainder is trimmed; zero when it is printed, or under a pixel, where the
    /// pages couldn't move anyway.
    var slack: CGFloat { trimsRemainder && remainder >= 1 ? remainder : 0 }

    func pages(alignment: CGFloat) -> AxisPages { AxisPages(spans: spans(alignment: alignment), slack: slack) }

    /// The same axis, cut on the lines `spacing` apart of which one lies at `line`.
    func along(line: CGFloat, spacing: CGFloat) -> GridAxisCut {
        GridAxisCut(length: length, tile: tile, minimumSliver: minimumSliver, spacing: spacing, firstLine: line)
    }

    /// The spans, with a trimmed remainder split between the ends by `alignment` (0 trims only the far end,
    /// 1 only the near end).
    func spans(alignment: CGFloat) -> [Range<CGFloat>] {
        guard length > 0, tile > 0 else { return [] }
        let count = trimsRemainder || remainder < 0.5 ? max(fullTiles, 1) : fullTiles + 1
        let start = (slack * min(max(alignment, 0), 1)).rounded(.down)
        let end = trimsRemainder ? start + CGFloat(fullTiles) * tile : length

        return (0..<count).map { index in
            let lower = (start + CGFloat(index) * tile).rounded()
            let upper = min((start + CGFloat(index + 1) * tile).rounded(), end.rounded())
            return lower..<upper
        }
    }
}
