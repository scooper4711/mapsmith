import CoreGraphics
import MapsmithCore
import SwiftUI

/// Shows the grid check over the map for as long as it is held down.
struct GridCheckButton: View {
    @Environment(AppModel.self) private var model
    /// Where the settings are a sheet over the map, holding the button would hide the squares it draws.
    @Environment(\.settingsAreBesideTheMap) private var isBesideTheMap
    private let shape = RoundedRectangle(cornerRadius: 8)

    var body: some View {
        if isBesideTheMap { button }
    }

    private var button: some View {
        // Not a Label, which a form gives a wide icon column: the words then wrap beside a map on the iPad.
        HStack(spacing: 6) {
            Image(systemName: "grid")
            Text("Hold to Check Squares")
        }
        .font(.subheadline)
        .foregroundStyle(model.showsGridCheck ? Color.red : Color.accentColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.quaternary, in: shape)
        .contentShape(shape)
        .onLongPressGesture(minimumDuration: .infinity, perform: {},
                            onPressingChanged: { model.showsGridCheck = $0 })
        .disabled(model.plan == nil)
        .opacity(model.plan == nil ? 0.5 : 1)
        .help("Hold to draw squares of this size over the map")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Check Squares")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.showsGridCheck.toggle() }
        .accessibilityIdentifier("gridCheck")
        // The line under the row starts at the button, not at its words.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }
}

/// Where the check's squares fall on a shown map, in points.
struct GridCheckLayout: Equatable {
    var square: CGFloat
    var origin: CGPoint

    /// The squares of `plan`'s scale over `image` shown at `size`, lined up with the grid drawn in it.
    init(image: CGImage, plan: TilePlan, size: CGSize) {
        let imageSquare = plan.pixelsPerInch * CGFloat(image.width) / plan.mapSize.width
        let factor = size.width / CGFloat(image.width)
        let found = (try? GridDetector.origin(in: image, spacing: imageSquare)) ?? .zero
        square = imageSquare * factor
        origin = CGPoint(x: found.x * factor, y: found.y * factor)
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
