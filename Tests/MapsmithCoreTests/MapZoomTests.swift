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

    @Test func aPinchStopsAtTheWholeMapAndAtTheLimit() {
        var zoom = MapZoom()
        zoom.zoom(to: 2.5)
        #expect(zoom.factor == 2.5)
        zoom.zoomIn()
        #expect(zoom.factor == 5)
        zoom.zoom(to: 0.3)
        #expect(zoom.showsWholeMap)
        zoom.zoom(to: 40)
        #expect(zoom.isAtLimit)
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

    @Test func theVisiblePartFollowsTheMiddle() {
        let scroll = MapScroll(map: CGSize(width: 1000, height: 300), visible: CGSize(width: 400, height: 500))
        #expect(scroll.visiblePart(centering: CGPoint(x: 0.5, y: 0.5)) == CGRect(x: 300, y: 0, width: 400, height: 300))
        #expect(scroll.visiblePart(centering: CGPoint(x: 0, y: 0.5)) == CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    /// The top left of an upright map is the top right once it is turned clockwise, and turning back undoes it.
    @Test func theMiddleTurnsWithTheMap() {
        #expect(MapScroll.turned(CGPoint(x: 0, y: 0), clockwise: true) == CGPoint(x: 1, y: 0))
        let center = CGPoint(x: 0.25, y: 0.75)
        #expect(MapScroll.turned(MapScroll.turned(center, clockwise: true), clockwise: false) == center)
    }
}
