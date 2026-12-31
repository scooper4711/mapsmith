import CoreGraphics
import MapsmithCore
import SwiftUI

/// Shows the grid check over the map until it is switched off.
struct GridCheckToggle: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        // The words are under the switch, not in its label: there they get half the iPad's narrow column and wrap.
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Show Grid", isOn: $model.showsGridCheck)
                .disabled(model.plan == nil || model.isCropping)
                .accessibilityHint(explanation)
                .accessibilityIdentifier("gridCheck")
            Text(explanation)
                .font(.caption).foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    /// What the switch does, or why it can't be used now.
    private var explanation: String {
        if model.plan == nil { return "Works once the map is split into pages." }
        if model.isCropping { return "Works again when you're done cropping." }
        return "Red squares to check the scale. They aren't printed."
    }
}

/// Bright red squares over the map, so the scale can be checked against the map's own grid by eye.
struct GridCheckOverlay: View {
    /// Squares smaller than this many points would only paint the map red.
    static let smallestSquare: CGFloat = 3

    let grid: MapGrid
    let size: CGSize
    let shownPart: ShownPart

    var body: some View {
        VisibleCanvas(size: size, shownPart: shownPart) { context, visible in
            guard grid.spacing >= Self.smallestSquare else { return }
            context.stroke(lines(in: visible), with: .color(.red), lineWidth: 1.5)
        }
    }

    private func lines(in visible: CGRect) -> Path {
        // The first line in view, counted from the map's corner, so the lines don't drift while it moves.
        let first = grid.cropped(to: visible).origin
        var path = Path()
        for x in stride(from: visible.minX + first.x, through: visible.maxX, by: grid.spacing) {
            path.move(to: CGPoint(x: x, y: visible.minY))
            path.addLine(to: CGPoint(x: x, y: visible.maxY))
        }
        for y in stride(from: visible.minY + first.y, through: visible.maxY, by: grid.spacing) {
            path.move(to: CGPoint(x: visible.minX, y: y))
            path.addLine(to: CGPoint(x: visible.maxX, y: y))
        }
        return path
    }
}
