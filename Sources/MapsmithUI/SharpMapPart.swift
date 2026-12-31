import MapsmithCore
import SwiftUI

/// Which part of the map is on the screen. A class of its own, so that scrolling redraws only what follows it.
@MainActor @Observable
final class ShownPart {
    /// The spot of the map in the middle, which stays there when the map or the window changes its size.
    var center = MapScroll.middle
    var visible = CGSize.zero
    /// Lives as long as the preview, so that a cut still running when the user zooms out holds back the next one.
    let cuts = CutQueue()

    func part(of size: CGSize) -> CGRect {
        MapScroll(map: size, visible: visible).visiblePart(centering: center)
    }
}

/// The visible part of a zoomed map from its full image, over the smaller picture that stands in while it moves.
struct SharpMapPart: View {
    /// How long the map has to lie still before its part is cut.
    static let pause = Duration.milliseconds(150)

    let image: CGImage
    let rotated: Bool
    let size: CGSize
    let shownPart: ShownPart

    @Environment(\.displayScale) private var displayScale
    @State private var newest = NewestCut()

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let cut = newest.shown {
                Image(decorative: cut.image, scale: 1).resizable()
                    .frame(width: cut.part.width * size.width, height: cut.part.height * size.height)
                    .offset(x: cut.part.minX * size.width, y: cut.part.minY * size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .task(id: request) { await cut(request) }
    }

    private var request: SharpRequest {
        let visible = shownPart.part(of: size)
        let part = CGRect(x: visible.minX / size.width, y: visible.minY / size.height,
                          width: visible.width / size.width, height: visible.height / size.height)
        return SharpRequest(image: image, rotated: rotated, part: part,
                            pixels: CGSize(width: visible.width * displayScale,
                                           height: visible.height * displayScale))
    }

    private func cut(_ request: SharpRequest) async {
        newest.want(request)
        try? await Task.sleep(for: Self.pause)
        guard !Task.isCancelled else { return }
        if let cut = await shownPart.cuts.run({ try? request.cut() }) { newest.finish(cut) }
    }
}

/// Draws over the visible part of the map only: a canvas as large as a zoomed map would take too much memory.
struct VisibleCanvas: View {
    let size: CGSize
    let shownPart: ShownPart
    /// Draws in the map's own points; the rectangle is the visible part.
    let draw: (inout GraphicsContext, CGRect) -> Void

    var body: some View {
        let visible = shownPart.part(of: size)
        Canvas { context, _ in
            context.translateBy(x: -visible.minX, y: -visible.minY)
            draw(&context, visible)
        }
        .frame(width: visible.width, height: visible.height)
        .offset(x: visible.minX, y: visible.minY)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
