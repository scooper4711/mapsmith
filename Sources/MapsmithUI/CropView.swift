import MapsmithCore
import SwiftUI

/// The whole map with the crop over it: drag a corner or an edge to move it, or the inside to move all of it.
struct CropView: View {
    @Environment(AppModel.self) private var model
    /// The crop as the drag in progress puts it, in map pixels; nil when nothing is being dragged.
    @State private var dragged: CGRect?

    var body: some View {
        if let preview = model.preview {
            GeometryReader { proxy in
                let mapSize = model.mapPixelSize
                let fitted = Self.fittedSize(mapSize, in: proxy.size)
                let scale = fitted.width / mapSize.width
                let rect = dragged ?? model.crop?.rect ?? CGRect(origin: .zero, size: mapSize)
                let shown = rect.applying(CGAffineTransform(scaleX: scale, y: scale))
                ZStack(alignment: .topLeading) {
                    Image(decorative: preview, scale: 1).resizable().frame(width: fitted.width, height: fitted.height)
                    CropShade(crop: shown)
                    ForEach(Self.drawingOrder, id: \.self) { handle in
                        handleView(handle, on: shown)
                            .gesture(drag(handle, from: rect, scale: scale, mapSize: mapSize))
                    }
                }
                .frame(width: fitted.width, height: fitted.height)
                .shadow(radius: 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(24)
        }
    }

    /// The inside is the crop itself; a corner or an edge is a knob on it, large enough for a finger.
    @ViewBuilder private func handleView(_ handle: CropHandle, on crop: CGRect) -> some View {
        if handle == .inside {
            Rectangle().fill(.clear).contentShape(Rectangle())
                .frame(width: crop.width, height: crop.height)
                .offset(x: crop.minX, y: crop.minY)
        } else {
            let center = CGPoint(x: crop.minX + crop.width * handle.anchor.x,
                                 y: crop.minY + crop.height * handle.anchor.y)
            Circle().fill(.white).overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 2))
                .frame(width: 14, height: 14)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.name(of: handle))
                .accessibilityIdentifier("cropHandle-\(handle)")
                .offset(x: center.x - 22, y: center.y - 22)
        }
    }

    /// Moves `handle` with the pointer; the model snaps the crop to the grid when the drag ends.
    private func drag(_ handle: CropHandle, from rect: CGRect, scale: CGFloat, mapSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { drag in
                let start = model.crop?.rect ?? CGRect(origin: .zero, size: mapSize)
                let moved = CGSize(width: drag.translation.width / scale, height: drag.translation.height / scale)
                dragged = handle.rect(start, moved: moved, imageSize: mapSize)
            }
            .onEnded { _ in
                model.setCrop(dragged)
                dragged = nil
            }
    }

    /// The inside first, so the knobs on its corners and edges lie above it and get their own drags.
    static let drawingOrder = [CropHandle.inside] + CropHandle.allCases.filter { $0 != .inside }

    /// What VoiceOver calls a knob.
    static func name(of handle: CropHandle) -> String {
        switch handle {
        case .topLeft: return "Crop, top-left corner"
        case .top: return "Crop, top edge"
        case .topRight: return "Crop, top-right corner"
        case .right: return "Crop, right edge"
        case .bottomRight: return "Crop, bottom-right corner"
        case .bottom: return "Crop, bottom edge"
        case .bottomLeft: return "Crop, bottom-left corner"
        case .left: return "Crop, left edge"
        case .inside: return "Crop"
        }
    }

    static func fittedSize(_ size: CGSize, in bounds: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return .zero }
        let factor = min(bounds.width / size.width, bounds.height / size.height)
        return CGSize(width: size.width * factor, height: size.height * factor)
    }
}

/// Darkens the map outside the crop and outlines it.
private struct CropShade: View {
    let crop: CGRect

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.black.opacity(0.5))
                .mask {
                    Rectangle().overlay(alignment: .topLeading) {
                        Rectangle().frame(width: crop.width, height: crop.height)
                            .offset(x: crop.minX, y: crop.minY)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
            Rectangle().strokeBorder(Color.accentColor, lineWidth: 2)
                .frame(width: crop.width, height: crop.height)
                .offset(x: crop.minX, y: crop.minY)
        }
        .allowsHitTesting(false)
    }
}
