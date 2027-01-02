import CoreGraphics

/// The arithmetic of dragging the map under the pages when an edge strip is trimmed.
public enum TrimDrag {
    /// The alignment after the map moved `moved` points from `start`: the map follows the pointer, so the pages
    /// move the other way through their travel. An axis without travel keeps its alignment.
    public static func alignment(from start: CGPoint, moved: CGSize, travel: TrimTravel, scale: CGFloat) -> CGPoint {
        CGPoint(x: axis(start.x, moved: moved.width, travel: travel.size.width * scale),
                y: axis(start.y, moved: moved.height, travel: travel.size.height * scale))
    }

    /// How far to move the drawn map so the pages stay where they sit in the middle of their travel, and the map moves
    /// instead.
    public static func shift(of plan: TilePlan, travel: TrimTravel, scale: CGFloat) -> CGSize {
        guard let first = plan.tiles.first else { return .zero }
        return CGSize(width: (travel.middle.x - first.minX) * scale, height: (travel.middle.y - first.minY) * scale)
    }

    private static func axis(_ start: CGFloat, moved: CGFloat, travel: CGFloat) -> CGFloat {
        guard travel > 0 else { return start }
        return min(max(start - moved / travel, 0), 1)
    }
}

/// How far the pages can move over the map: from where the first page begins when only the far edges are trimmed, to
/// where it begins when only the near ones are.
///
/// Not the strip that is left off, which is another one at each alignment when the pages meet on grid lines.
public struct TrimTravel: Equatable, Sendable {
    let nearest: CGPoint
    let farthest: CGPoint

    var size: CGSize { CGSize(width: farthest.x - nearest.x, height: farthest.y - nearest.y) }
    var middle: CGPoint { CGPoint(x: (nearest.x + farthest.x) / 2, y: (nearest.y + farthest.y) / 2) }

    /// `settings` must be those the plan was made with.
    public init(of plan: TilePlan, settings: TileSettings) {
        func start(at alignment: CGFloat) -> CGPoint {
            var moved = settings
            moved.trimAlignment = CGPoint(x: alignment, y: alignment)
            return plan.planned(with: moved)?.tiles.first?.origin ?? .zero
        }
        (nearest, farthest) = (start(at: 0), start(at: 1))
    }
}

extension TilePlan {
    /// The same map at the same scale, planned with other settings.
    func planned(with settings: TileSettings) -> TilePlan? {
        // The settings' grid lies on the map as it is, not turned.
        let map = rotated ? CGSize(width: mapSize.height, height: mapSize.width) : mapSize
        return TilePlanner.plan(mapSize: map, pixelsPerInch: pixelsPerInch, settings: settings)
    }
}
