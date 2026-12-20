import CoreGraphics

/// The part of a map that is printed: a rectangle of whole pixels inside the map image.
///
/// Its origin is the image's top-left corner, as in `CGImage.cropping(to:)` and `GridDetector.origin(in:spacing:)`,
/// so the crop, the grid's lines and the cut image all use one space and nothing is flipped.
public struct MapCrop: Equatable, Sendable {
    public let rect: CGRect

    /// `rect` made whole pixels and kept inside an image of `imageSize`; the whole image when nothing of it is left.
    public init(_ rect: CGRect, imageSize: CGSize) {
        let bounds = CGRect(origin: .zero, size: imageSize)
        let inside = rect.standardized.integral.intersection(bounds)
        self.rect = inside.isNull || inside.width < 1 || inside.height < 1 ? bounds : inside
    }

    /// The crop with each edge moved to the nearest line of `grid` or edge of the image, so the printed pages start
    /// on a square. An edge never passes the opposite one: a crop narrower than a square keeps one square.
    public func snapped(to grid: MapGrid, imageSize: CGSize) -> MapCrop {
        let horizontal = Self.snap(rect.minX...rect.maxX, spacing: grid.spacing, offset: grid.origin.x,
                                   length: imageSize.width)
        let vertical = Self.snap(rect.minY...rect.maxY, spacing: grid.spacing, offset: grid.origin.y,
                                 length: imageSize.height)
        let snapped = CGRect(x: horizontal.lowerBound, y: vertical.lowerBound,
                             width: horizontal.upperBound - horizontal.lowerBound,
                             height: vertical.upperBound - vertical.lowerBound)
        return MapCrop(snapped, imageSize: imageSize)
    }

    /// The crop on a copy of the map that is `factor` times its size, such as the preview.
    public func scaled(by factor: CGFloat, imageSize: CGSize) -> MapCrop {
        MapCrop(rect.applying(CGAffineTransform(scaleX: factor, y: factor)), imageSize: imageSize)
    }

    /// The cropped part of `image`. It shares the image's pixels rather than copying them.
    public func image(from image: CGImage) throws -> CGImage {
        guard let cut = image.cropping(to: rect) else {
            throw TileExportError.imageProcessingFailed("cropping the map")
        }
        return cut
    }

    static func snap(_ edges: ClosedRange<CGFloat>, spacing: CGFloat, offset: CGFloat,
                     length: CGFloat) -> ClosedRange<CGFloat> {
        guard spacing.isFinite, spacing >= 1 else { return edges }
        let lower = nearestStop(to: edges.lowerBound, spacing: spacing, offset: offset, length: length)
        var upper = nearestStop(to: edges.upperBound, spacing: spacing, offset: offset, length: length)
        if upper <= lower { upper = min(length, lower + spacing) }
        return lower...upper
    }

    /// The grid line or image edge nearest to `value`.
    static func nearestStop(to value: CGFloat, spacing: CGFloat, offset: CGFloat, length: CGFloat) -> CGFloat {
        let line = offset + ((value - offset) / spacing).rounded() * spacing
        let stops = [0, length] + (0...length ~= line ? [line] : [])
        return stops.min { abs($0 - value) < abs($1 - value) } ?? value
    }
}

/// A map's grid: the size of a square and where a column line and a row line lie, in the image's pixels from its
/// top-left corner.
public struct MapGrid: Equatable, Sendable {
    public var spacing: CGFloat
    public var origin: CGPoint

    public init(spacing: CGFloat, origin: CGPoint) {
        self.spacing = spacing
        self.origin = origin
    }
}
