import CoreGraphics
import Testing
@testable import MapsmithCore

@Suite struct MapZoomTests {
    @Test func startsWithTheWholeMapAndStopsAtTheLimit() {
        var zoom = MapZoom()
        #expect(zoom.showsWholeMap)
        zoom.zoomOut()
        #expect(zoom.showsWholeMap)
        for _ in 0..<10 { zoom.zoomIn() }
        #expect(zoom.isAtLimit)
        #expect(zoom.factor == MapZoom.limit)
        zoom.zoomOut()
        #expect(!zoom.isAtLimit)
        zoom.showWholeMap()
        #expect(zoom.showsWholeMap)
    }

    @Test func theSameSpotStaysInTheMiddleWhenTheMapGrows() {
        let visible = CGSize(width: 400, height: 300)
        let smaller = MapScroll(map: CGSize(width: 800, height: 600), visible: visible)
        let center = smaller.center(at: CGPoint(x: 100, y: 200))
        let larger = MapScroll(map: CGSize(width: 1600, height: 1200), visible: visible)
        #expect(larger.offset(centering: center) == CGPoint(x: 400, y: 550))
        #expect(larger.center(at: larger.offset(centering: center)) == center)
    }

    @Test func aSpotAtTheEdgeScrollsNoFurtherThanTheMap() {
        let scroll = MapScroll(map: CGSize(width: 800, height: 600), visible: CGSize(width: 400, height: 300))
        #expect(scroll.offset(centering: .zero) == .zero)
        #expect(scroll.offset(centering: CGPoint(x: 1, y: 1)) == CGPoint(x: 400, y: 300))
    }

    /// A wide map can be larger than the screen one way only; the other way it stays in the middle.
    @Test func aMapSmallerThanTheVisiblePartIsNotScrolled() {
        let scroll = MapScroll(map: CGSize(width: 800, height: 200), visible: CGSize(width: 400, height: 300))
        #expect(scroll.center(at: CGPoint(x: 200, y: 40)) == CGPoint(x: 0.75 - 0.25, y: 0.5))
        #expect(scroll.offset(centering: CGPoint(x: 0.9, y: 0.9)) == CGPoint(x: 400, y: 0))
    }
}
