import CoreGraphics

/// The spot of a zoomed map in the middle of the screen, which stays there when the map or the window changes its
/// size. The order of one change: `sizeChanged`, the frame ends, `frameEnded`; until then the map settles.
public struct MapMiddle: Equatable, Sendable {
    public private(set) var center = MapScroll.middle
    /// From a change of size to the end of its frame. What the map does meanwhile is not the user's scrolling, and the
    /// sharp part waits, so the end always asks for one at the last size.
    public private(set) var isSettling = false
    private var changes = 0

    public init() {}

    /// Returns the number of the change, for `frameEnded`, which the caller must call for every change.
    public mutating func sizeChanged() -> Int {
        isSettling = true
        changes += 1
        return changes
    }

    /// Only the newest change ends the settling: after an older one the map still moves by itself.
    public mutating func frameEnded(after change: Int) {
        if change == changes { isSettling = false }
    }

    public mutating func scrolled(to offset: CGPoint, in layout: MapScroll) {
        guard !isSettling else { return }
        center = layout.center(at: offset)
    }

    /// The map was turned to fit the paper, or back again.
    public mutating func turned(clockwise: Bool) { center = MapScroll.turned(center, clockwise: clockwise) }
}
