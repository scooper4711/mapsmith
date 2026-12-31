import MapsmithCore
import SwiftUI

/// Outlines and numbers each printer page over the map; shades trimmed edges.
struct TileOverlay: View {
    let plan: TilePlan
    let size: CGSize
    let shownPart: ShownPart

    var body: some View {
        ZStack(alignment: .topLeading) {
            VisibleCanvas(size: size, shownPart: shownPart, draw: drawPages)
            ForEach(pages.indices, id: \.self) { index in
                Text("\(index + 1)")
                    .font(.title2.bold())
                    .padding(6)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 6))
                    .frame(width: pages[index].width, height: pages[index].height)
                    .offset(x: pages[index].minX, y: pages[index].minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// The pages in points.
    private var pages: [CGRect] {
        let scale = size.width / plan.mapSize.width
        return plan.tiles.map { $0.applying(CGAffineTransform(scaleX: scale, y: scale)) }
    }

    private func drawPages(_ context: inout GraphicsContext, visible: CGRect) {
        var inside = Path()
        pages.forEach { inside.addRect($0) }
        context.drawLayer { shade in
            shade.clip(to: inside, options: .inverse)
            shade.fill(Path(visible), with: .color(.black.opacity(0.35)))
        }
        for page in pages where page.intersects(visible) {
            context.stroke(Path(page.insetBy(dx: 1, dy: 1)), with: .color(.accentColor),
                           style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
        }
    }
}
