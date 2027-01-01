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

    /// Trailing rows/columns holding less than this much map are trimmed, not printed.
    public var minimumSliverInches: CGFloat
    /// Where the pages sit in a trimmed axis's slack, across and down in the (possibly rotated) map:
    /// 0 trims only the far end, 1 only the near end, 0.5 (the default) both ends equally.
    public var trimAlignment: CGPoint

    public init(page: PageGeometry, minimumSliverInches: CGFloat = standardMinimumSliverInches,
                trimAlignment: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        self.page = page
        self.minimumSliverInches = minimumSliverInches
        self.trimAlignment = trimAlignment
    }
}

/// Plans how to split a map across printer pages at true scale.
public enum TilePlanner {
    /// The most pages a plan may have across or down. A scale that needs more is a mistyped or misdetected one
    /// (ten Letter pages are over six feet of map), and a plan of thousands of pages can't be drawn.
    public static let maximumPagesPerSide = 10

    /// Plan tiles for a map of `mapSize` pixels printed at `pixelsPerInch`; nil when the scale would need more
    /// than `maximumPagesPerSide` pages across or down, both upright and turned.
    ///
    /// Tries the map both upright and rotated 90° and keeps whichever needs fewer sheets. On a tie it keeps the one
    /// that trims less of the map, and upright when they trim the same.
    public static func plan(mapSize: CGSize, pixelsPerInch: CGFloat, settings: TileSettings) -> TilePlan? {
        let upright = plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: settings, rotated: false)
        let turned = plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: settings, rotated: true)
        guard let upright else { return turned }
        guard let turned else { return upright }
        return (turned.sheetCount, turned.trimmedArea) < (upright.sheetCount, upright.trimmedArea) ? turned : upright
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
        let xSpans = across.spans(alignment: settings.trimAlignment.x)
        let ySpans = down.spans(alignment: settings.trimAlignment.y)

        let tiles = ySpans.flatMap { y in
            xSpans.map { x in CGRect(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound,
                                     height: y.upperBound - y.lowerBound) }
        }
        return TilePlan(rotated: rotated, columns: xSpans.count, rows: ySpans.count,
                        pixelsPerInch: pixelsPerInch, mapSize: size, tiles: tiles,
                        trimmedSlack: CGSize(width: across.slack, height: down.slack))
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
