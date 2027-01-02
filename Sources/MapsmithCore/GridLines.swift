import CoreGraphics

/// Where a map's edges gather across and down: enough to place a grid of any spacing on its lines, without the picture.
///
/// Read once when the map is opened. Placing a grid takes well under a millisecond then, so the pages follow a typed
/// scale at once and never wait for a search.
public struct GridLines: Sendable {
    private let columns: [Double]
    private let rows: [Double]
    /// A pixel of the profiles against one of the image.
    private let scale: CGFloat

    /// An image too small for a grid has no lines.
    public init(of image: CGImage) {
        let scale = min(1, CGFloat(GridDetector.analysisSize) / CGFloat(max(image.width, image.height)))
        let gray = try? GrayImage(image: image, scale: scale)
        let cap = GridDetector.Attempt.faintGrid.edgeCap
        self.scale = scale
        columns = gray?.columnEdgeProfile(cap: cap) ?? []
        rows = gray?.rowEdgeProfile(cap: cap) ?? []
    }

    /// The squares of `spacing` pixels where the image has its own lines, or from its corner when it has none.
    public func grid(spacing: CGFloat) -> MapGrid {
        let period = spacing * scale
        return MapGrid(spacing: spacing, origin: CGPoint(x: GridDetector.phase(of: columns, period: period) / scale,
                                                         y: GridDetector.phase(of: rows, period: period) / scale))
    }
}
