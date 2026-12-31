import CoreGraphics

/// How large the map is shown: the whole map at 1, and up to `limit` times larger. Never part of what is printed.
public struct MapZoom: Equatable, Sendable {
    public static let limit: CGFloat = 8
    static let step: CGFloat = 2

    public private(set) var factor: CGFloat = 1

    public init() {}

    public var showsWholeMap: Bool { factor == 1 }
    public var isAtLimit: Bool { factor == Self.limit }

    public mutating func zoomIn() { factor = min(Self.limit, factor * Self.step) }
    public mutating func zoomOut() { factor = max(1, factor / Self.step) }
    public mutating func showWholeMap() { factor = 1 }
    /// Any size in between, for a pinch.
    public mutating func zoom(to wanted: CGFloat) { factor = min(max(wanted, 1), Self.limit) }
}

/// Where a scrolled map is: the map in the middle of its content, which is never smaller than the visible part.
public struct MapScroll: Equatable, Sendable {
    public static let middle = CGPoint(x: 0.5, y: 0.5)

    var map: CGSize
    var visible: CGSize

    public init(map: CGSize, visible: CGSize) {
        self.map = map
        self.visible = visible
    }

    /// The spot of the map in the middle of the visible part, as fractions of the map's width and height.
    public func center(at offset: CGPoint) -> CGPoint {
        CGPoint(x: Self.center(offset.x, map: map.width, visible: visible.width),
                y: Self.center(offset.y, map: map.height, visible: visible.height))
    }

    /// How far to scroll for `center` to be in the middle, or as near to it as the map's edges allow.
    public func offset(centering center: CGPoint) -> CGPoint {
        CGPoint(x: Self.offset(center.x, map: map.width, visible: visible.width),
                y: Self.offset(center.y, map: map.height, visible: visible.height))
    }

    /// The visible part of the map with `center` in its middle, in points from the map's own corner.
    public func visiblePart(centering center: CGPoint) -> CGRect {
        CGRect(origin: offset(centering: center),
               size: CGSize(width: min(map.width, visible.width), height: min(map.height, visible.height)))
    }

    /// Where the spot in the middle goes when the map is turned to fit the paper, or back again.
    public static func turned(_ center: CGPoint, clockwise: Bool) -> CGPoint {
        clockwise ? CGPoint(x: 1 - center.y, y: center.x) : CGPoint(x: center.y, y: 1 - center.x)
    }

    private static func center(_ offset: CGFloat, map: CGFloat, visible: CGFloat) -> CGFloat {
        guard map > visible else { return 0.5 }
        return (offset + visible / 2) / map
    }

    private static func offset(_ center: CGFloat, map: CGFloat, visible: CGFloat) -> CGFloat {
        guard map > visible else { return 0 }
        return min(max(center * map - visible / 2, 0), map - visible)
    }
}
