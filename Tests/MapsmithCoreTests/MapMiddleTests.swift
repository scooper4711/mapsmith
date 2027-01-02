import CoreGraphics
import MapsmithCore
import Testing

/// What a zoomed map does when its window changes size, without a window.
struct MapMiddleTests {
    private let small = MapScroll(map: CGSize(width: 704, height: 953), visible: CGSize(width: 352, height: 489))
    private let large = MapScroll(map: CGSize(width: 1055, height: 1428), visible: CGSize(width: 752, height: 714))

    @Test func scrollingMovesTheMiddle() {
        var middle = MapMiddle()
        middle.scrolled(to: CGPoint(x: 0, y: 0), in: small)
        #expect(middle.center == small.center(at: .zero))
    }

    @Test func aMoveDuringAChangeOfSizeIsNotTheUsers() {
        var middle = MapMiddle()
        _ = middle.sizeChanged()
        middle.scrolled(to: .zero, in: small)
        #expect(middle.center == MapScroll.middle)
        #expect(middle.isSettling)
    }

    /// While a window is pulled larger, the end of one change arrives after the next has begun.
    @Test func onlyTheNewestChangeEndsTheSettling() {
        var middle = MapMiddle()
        let first = middle.sizeChanged()
        let second = middle.sizeChanged()
        middle.frameEnded(after: first)
        middle.scrolled(to: .zero, in: small)
        #expect(middle.isSettling)
        #expect(middle.center == MapScroll.middle)
        middle.frameEnded(after: second)
        #expect(!middle.isSettling)
    }

    @Test func aScrollRightAfterAChangeIsRemembered() {
        var middle = MapMiddle()
        middle.frameEnded(after: middle.sizeChanged())
        middle.scrolled(to: CGPoint(x: 303, y: 714), in: large)
        #expect(middle.center == large.center(at: CGPoint(x: 303, y: 714)))
        #expect(middle.center != MapScroll.middle)
    }

    @Test func turningTakesTheMiddleAlongAlsoWhileItSettles() {
        var middle = MapMiddle()
        middle.scrolled(to: .zero, in: small)
        let before = middle.center
        _ = middle.sizeChanged()
        middle.turned(clockwise: true)
        #expect(middle.center == MapScroll.turned(before, clockwise: true))
        middle.turned(clockwise: false)
        #expect(abs(middle.center.x - before.x) < 1e-9 && abs(middle.center.y - before.y) < 1e-9)
    }
}
