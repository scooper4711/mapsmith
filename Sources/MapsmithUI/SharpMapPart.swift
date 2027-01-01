import MapsmithCore
import SwiftUI

/// Where the user has scrolled to. A class of its own, so that scrolling redraws only what reads `middle`.
@MainActor @Observable
final class ShownPart {
    var middle = MapMiddle()
    /// The sizes of the newest layout, written by `ZoomableMap`'s body for the callbacks that run after the frame: they
    /// hold an old copy of the view. Only callbacks may read it, and it must stay unobserved: a body that read it would
    /// run again each time it is written.
    @ObservationIgnored var layout = MapScroll(map: .zero, visible: .zero)
    /// Lives as long as the preview, so that a cut still running when the user zooms out holds back the next one.
    let cuts = CutQueue()
}

/// The map at the size it is drawn, and the part of it that is on the screen.
@MainActor
struct ShownMap {
    let size: CGSize
    /// The room the map has. Handed down with each layout, never remembered from an `onChange`: that one missed the
    /// last of several changes in one frame, and the page lines kept a small window's size.
    let visible: CGSize
    let shownPart: ShownPart

    /// In points from the map's own corner.
    var part: CGRect { MapScroll(map: size, visible: visible).visiblePart(centering: shownPart.middle.center) }
}

/// The visible part of a zoomed map from its full image, over the smaller picture that stands in while it moves.
struct SharpMapPart: View {
    /// How long the map has to lie still before its part is cut.
    static let pause = Duration.milliseconds(150)

    let image: CGImage
    let rotated: Bool
    let map: ShownMap

    @Environment(\.displayScale) private var displayScale
    @State private var newest = NewestCut()

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let cut = newest.shown {
                Image(decorative: cut.image, scale: 1).resizable()
                    .frame(width: cut.part.width * map.size.width, height: cut.part.height * map.size.height)
                    .offset(x: cut.part.minX * map.size.width, y: cut.part.minY * map.size.height)
            }
        }
        .frame(width: map.size.width, height: map.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        // Nothing while the map settles, so its end always asks for the last size.
        .task(id: map.shownPart.middle.isSettling ? nil : request) { await cut(request) }
    }

    private var request: SharpRequest {
        let size = map.size, visible = map.part
        let part = CGRect(x: visible.minX / size.width, y: visible.minY / size.height,
                          width: visible.width / size.width, height: visible.height / size.height)
        return SharpRequest(image: image, rotated: rotated, part: part,
                            pixels: CGSize(width: visible.width * displayScale,
                                           height: visible.height * displayScale))
    }

    private func cut(_ request: SharpRequest) async {
        guard !map.shownPart.middle.isSettling else { return }
        newest.want(request)
        try? await Task.sleep(for: Self.pause)
        guard !Task.isCancelled else { return }
        if let cut = await map.shownPart.cuts.run({ try? request.cut() }) { newest.finish(cut) }
    }
}

/// Draws over the visible part of the map only: a canvas as large as a zoomed map would take too much memory.
struct VisibleCanvas: View {
    let map: ShownMap
    /// Draws in the map's own points; the rectangle is the visible part.
    let draw: (inout GraphicsContext, CGRect) -> Void

    var body: some View {
        let visible = map.part
        Canvas { context, _ in
            context.translateBy(x: -visible.minX, y: -visible.minY)
            draw(&context, visible)
        }
        .frame(width: visible.width, height: visible.height)
        .offset(x: visible.minX, y: visible.minY)
        .frame(width: map.size.width, height: map.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
