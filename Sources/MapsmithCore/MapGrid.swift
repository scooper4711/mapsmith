import CoreGraphics

/// A map's grid: the size of a square and where a column line and a row line lie, in the image's pixels from its
/// top-left corner.
///
/// It is found once, on the full image. A crop, a turned page and a zoomed map all show these same lines, moved.
public struct MapGrid: Equatable, Sendable {
    public var spacing: CGFloat
    public var origin: CGPoint

    public init(spacing: CGFloat, origin: CGPoint) {
        self.spacing = spacing
        self.origin = origin
    }

    /// The squares of `spacing` pixels where `image` has its own lines, or from its corner when it has none.
    public init(of image: CGImage, spacing: CGFloat) {
        self.init(spacing: spacing, origin: (try? GridDetector.origin(in: image, spacing: spacing)) ?? .zero)
    }

    /// The same lines on the part of the map in `rect`.
    public func cropped(to rect: CGRect) -> MapGrid {
        MapGrid(spacing: spacing, origin: CGPoint(x: firstLine(origin.x - rect.minX),
                                                  y: firstLine(origin.y - rect.minY)))
    }

    /// The same lines on a map `height` pixels high once it is turned 90° clockwise, as `TilePlan.rotated` does.
    public func rotatedClockwise(height: CGFloat) -> MapGrid {
        MapGrid(spacing: spacing, origin: CGPoint(x: firstLine(height - origin.y), y: origin.x))
    }

    /// The same lines on a map shown `factor` times as large.
    public func scaled(by factor: CGFloat) -> MapGrid {
        MapGrid(spacing: spacing * factor, origin: CGPoint(x: origin.x * factor, y: origin.y * factor))
    }

    /// The first line at or after the edge, for a line at `position`.
    private func firstLine(_ position: CGFloat) -> CGFloat {
        guard spacing.isFinite, spacing > 0 else { return 0 }
        let rest = position.truncatingRemainder(dividingBy: spacing)
        return rest < 0 ? rest + spacing : rest
    }
}
