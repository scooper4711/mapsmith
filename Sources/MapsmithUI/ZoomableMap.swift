import MapsmithCore
import SwiftUI

/// Shows the whole map, or a part of it larger, with the buttons for it. Scrolling moves around a zoomed map; the
/// whole map doesn't scroll, so a drag on it is free to choose the trimmed edge.
struct ZoomableMap<Map: View>: View {
    @Binding var zoom: MapZoom
    /// The whole map's size on the screen.
    let wholeSize: CGSize
    let visible: CGSize
    @ViewBuilder let map: (CGSize) -> Map

    @State private var position = ScrollPosition()
    /// The spot of the map in the middle, which stays there when the map or the window changes its size.
    @State private var center = MapScroll.middle

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            map(shownSize).frame(minWidth: visible.width, minHeight: visible.height)
        }
        .scrollPosition($position)
        .scrollDisabled(zoom.showsWholeMap)
        .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }, action: follow)
        .overlay(alignment: .bottomTrailing) { ZoomButtons(zoom: $zoom) }
    }

    private var shownSize: CGSize {
        CGSize(width: wholeSize.width * zoom.factor, height: wholeSize.height * zoom.factor)
    }

    /// Remembers the middle while the user scrolls, and goes back to it after a change of size.
    private func follow(from old: ScrollGeometry, to new: ScrollGeometry) {
        let scroll = MapScroll(map: shownSize, visible: visible)
        if old.contentSize == new.contentSize, old.containerSize == new.containerSize {
            center = scroll.center(at: new.contentOffset)
        } else {
            position.scrollTo(point: scroll.offset(centering: center))
        }
    }
}

/// Visible buttons, since a pinch is easy to miss.
private struct ZoomButtons: View {
    @Binding var zoom: MapZoom

    var body: some View {
        HStack {
            Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom.zoomOut() }
                .labelStyle(.iconOnly).disabled(zoom.showsWholeMap).accessibilityIdentifier("zoomOut")
            Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom.zoomIn() }
                .labelStyle(.iconOnly).disabled(zoom.isAtLimit).accessibilityIdentifier("zoomIn")
            Button("Whole Map") { zoom.showWholeMap() }
                .disabled(zoom.showsWholeMap).accessibilityIdentifier("wholeMap")
        }
        .buttonStyle(.bordered)
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .padding(8)
    }
}
