import MapsmithCore
import SwiftUI

/// Shows the whole map, or a part of it larger. Scrolling moves around a zoomed map; the
/// whole map doesn't scroll, so a drag on it is free to choose the trimmed edge.
struct ZoomableMap<Map: View>: View {
    @Binding var zoom: MapZoom
    let shownPart: ShownPart
    /// The whole map's size on the screen.
    let wholeSize: CGSize
    let visible: CGSize
    @ViewBuilder let map: (CGSize) -> Map

    @State private var position = ScrollPosition()
    /// How large the map was when the pinch began; nil without one.
    @GestureState private var pinchedFrom: CGFloat?

    var body: some View {
        shownPart.layout = MapScroll(map: shownSize, visible: visible)
        return ScrollView([.horizontal, .vertical]) {
            map(shownSize).frame(minWidth: visible.width, minHeight: visible.height)
        }
        .scrollPosition($position)
        .scrollDisabled(zoom.showsWholeMap)
        .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }, action: follow)
        .simultaneousGesture(pinch)
    }

    /// A second way to zoom, beside the buttons; the middle stays in the middle.
    private var pinch: some Gesture {
        MagnifyGesture()
            .updating($pinchedFrom) { _, start, _ in start = start ?? zoom.factor }
            .onChanged { zoom.zoom(to: (pinchedFrom ?? zoom.factor) * $0.magnification) }
    }

    private var shownSize: CGSize {
        CGSize(width: wholeSize.width * zoom.factor, height: wholeSize.height * zoom.factor)
    }

    /// Remembers the middle while the user scrolls, and goes back to it after a change of size.
    ///
    /// On macOS 27.3, a window that grew was measured to lay the map out at four heights in one frame (541, 489, 541,
    /// 714), and `onChange`, `onScrollGeometryChange` and `.task(id:)` all miss the last one. So the map goes back to
    /// its middle at once, and again in a task. That task ran after the last layout each time it was measured, which is
    /// seen, not promised: `WindowSizeTests` shows whether it still does.
    private func follow(from old: ScrollGeometry, to new: ScrollGeometry) {
        if old.contentSize == new.contentSize, old.containerSize == new.containerSize {
            shownPart.middle.scrolled(to: new.contentOffset, in: shownPart.layout)
            return
        }
        let change = shownPart.middle.sizeChanged()
        showTheMiddle()
        // Not the view's own task: that one is canceled with the view, and the map would never settle.
        Task {
            showTheMiddle()
            shownPart.middle.frameEnded(after: change)
        }
    }

    private func showTheMiddle() {
        position.scrollTo(point: shownPart.layout.offset(centering: shownPart.middle.center))
    }
}

/// What is below the map: how to choose the trimmed edge, and the buttons to zoom. Never on the map, whose last corner
/// can't be scrolled out from under them.
struct MapFooter: View {
    @Binding var zoom: MapZoom
    /// Nil when the pages hold all of the map.
    let leftOff: LeftOff?

    var body: some View {
        // Side by side where the hint has room for two short lines, so a low screen keeps its map.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                hint.frame(minWidth: 0, idealWidth: 160, maxWidth: .infinity)
                ZoomButtons(zoom: $zoom)
            }
            VStack(spacing: 12) {
                if leftOff != nil { hint }
                ZoomButtons(zoom: $zoom)
            }
        }
        // Two lines at most on a small iPhone, so the map keeps its room; Settings say it full size.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Takes the room of the longer hint, also when nothing is left off, so the map keeps its size when that changes.
    private var hint: some View {
        Text(leftOff?.dragHint ?? "Drag the map to choose which edge loses 1.00\u{A0}in.")
            .hidden().accessibilityHidden(true)
            .overlay {
                // No text at all when nothing is left off: an invisible one is still found by XCTest.
                if let leftOff {
                    Text(zoom.showsWholeMap ? leftOff.dragHint : "Zoom out to choose which edge is trimmed.")
                }
            }
            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
        .fixedSize()
        // The plus is Shift with the equals key on a US keyboard, and the menu's Command-plus insists on the Shift.
        .background {
            Button("Zoom In") { zoom.zoomIn() }
                .keyboardShortcut("=").disabled(zoom.isAtLimit).opacity(0).accessibilityHidden(true)
        }
    }
}
