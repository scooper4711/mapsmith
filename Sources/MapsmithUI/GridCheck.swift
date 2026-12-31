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

/// Where the check's squares fall on a map, in the units of the size it is shown at.
struct GridCheckLayout: Equatable {
    var square: CGFloat
    var origin: CGPoint

    /// The squares of `plan`'s scale in the pixels of `image`, lined up with the grid drawn in it.
    init(image: CGImage, plan: TilePlan) {
        square = plan.pixelsPerInch * CGFloat(image.width) / plan.mapSize.width
        origin = (try? GridDetector.origin(in: image, spacing: square)) ?? .zero
    }

    /// The same squares on a map shown `factor` times as large.
    func scaled(by factor: CGFloat) -> GridCheckLayout {
        var scaled = self
        scaled.square *= factor
        scaled.origin = CGPoint(x: origin.x * factor, y: origin.y * factor)
        return scaled
    }
}

/// Bright red squares over the map, so the scale can be checked against the map's own grid by eye.
struct GridCheckOverlay: View {
    /// Squares smaller than this many points would only paint the map red.
    static let smallestSquare: CGFloat = 3

    let layout: GridCheckLayout

    var body: some View {
        Canvas { context, size in
            guard layout.square >= Self.smallestSquare else { return }
            context.stroke(gridPath(in: size), with: .color(.red), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func gridPath(in size: CGSize) -> Path {
        var path = Path()
        for x in stride(from: layout.origin.x, through: size.width, by: layout.square) {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: layout.origin.y, through: size.height, by: layout.square) {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
        }
        return path
    }
}
