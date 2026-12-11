import CoreGraphics

/// The arithmetic of dragging the map under the pages when an edge strip is trimmed.
public enum TrimDrag {
    /// The alignment after the map moved `moved` points from `start`: the map follows the pointer, so the pages
    /// move the other way through the slack. An axis without slack keeps its alignment.
    public static func alignment(from start: CGPoint, moved: CGSize, slack: CGSize, scale: CGFloat) -> CGPoint {
        CGPoint(x: axis(start.x, moved: moved.width, slack: slack.width * scale),
                y: axis(start.y, moved: moved.height, slack: slack.height * scale))
    }

    /// How far to move the drawn map so the pages stay where they sit when centered, and the map moves instead.
    public static func shift(of plan: TilePlan, scale: CGFloat) -> CGSize {
        guard let first = plan.tiles.first else { return .zero }
        return CGSize(width: (plan.trimmedSlack.width / 2 - first.minX) * scale,
                      height: (plan.trimmedSlack.height / 2 - first.minY) * scale)
    }

    private static func axis(_ start: CGFloat, moved: CGFloat, slack: CGFloat) -> CGFloat {
        guard slack > 0 else { return start }
        return min(max(start - moved / slack, 0), 1)
    }
}
