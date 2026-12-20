import CoreGraphics

/// A part of the crop rectangle that can be dragged: a corner or an edge moves those edges, the inside moves all of
/// it.
public enum CropHandle: CaseIterable, Sendable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, inside

    /// The smallest crop a drag leaves, in map pixels.
    public static let smallestSide: CGFloat = 8

    /// Where the handle sits on `rect`, as fractions of its width and height from its top-left corner.
    public var anchor: CGPoint {
        CGPoint(x: horizontalSide.fraction, y: verticalSide.fraction)
    }

    /// `rect` after the handle was dragged by `translation` (map pixels, y down), kept inside an image of `imageSize`.
    public func rect(_ rect: CGRect, moved translation: CGSize, imageSize: CGSize) -> CGRect {
        if self == .inside {
            let x = min(max(0, rect.minX + translation.width), imageSize.width - rect.width)
            let y = min(max(0, rect.minY + translation.height), imageSize.height - rect.height)
            return CGRect(origin: CGPoint(x: x, y: y), size: rect.size)
        }
        let horizontal = horizontalSide.edges(rect.minX...rect.maxX, by: translation.width, length: imageSize.width)
        let vertical = verticalSide.edges(rect.minY...rect.maxY, by: translation.height, length: imageSize.height)
        return CGRect(x: horizontal.lowerBound, y: vertical.lowerBound,
                      width: horizontal.upperBound - horizontal.lowerBound,
                      height: vertical.upperBound - vertical.lowerBound)
    }

    /// Which edge of the crop the handle moves across the map, and which down it.
    private var horizontalSide: Side {
        switch self {
        case .topLeft, .left, .bottomLeft: return .minimum
        case .topRight, .right, .bottomRight: return .maximum
        default: return .neither
        }
    }

    private var verticalSide: Side {
        switch self {
        case .topLeft, .top, .topRight: return .minimum
        case .bottomLeft, .bottom, .bottomRight: return .maximum
        default: return .neither
        }
    }

    /// The edge a handle moves on one axis: the near one, the far one, or neither.
    private enum Side {
        case minimum, maximum, neither

        var fraction: CGFloat {
            switch self {
            case .minimum: return 0
            case .maximum: return 1
            case .neither: return 0.5
            }
        }

        /// The axis's edges after the drag: the moved edge stays inside the image and short of the other edge.
        func edges(_ edges: ClosedRange<CGFloat>, by distance: CGFloat, length: CGFloat) -> ClosedRange<CGFloat> {
            let smallest = CropHandle.smallestSide
            switch self {
            case .minimum:
                return min(max(0, edges.lowerBound + distance), edges.upperBound - smallest)...edges.upperBound
            case .maximum:
                return edges.lowerBound...max(min(length, edges.upperBound + distance), edges.lowerBound + smallest)
            case .neither:
                return edges
            }
        }
    }
}
