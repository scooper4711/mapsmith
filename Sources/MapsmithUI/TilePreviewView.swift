import MapsmithCore
import SwiftUI

/// The selected map with the page boundaries it will be printed on.
struct TilePreviewView: View {
    @Environment(AppModel.self) private var model
    @State private var rotatedPreview: (source: CGImage, rotated: CGImage)?
    /// How far the map has been dragged so far. A gesture state, so a drag the system cancels falls back to the
    /// model's alignment; the model gets the new one only when the drag ends.
    @GestureState private var dragTranslation: CGSize = .zero
    @State private var shownPart = ShownPart()

    var body: some View {
        if model.isCropping, model.preview != nil {
            CropView()
        } else if let preview = model.printedPreview, let committed = model.plan {
            VStack(spacing: 12) {
                pages(of: committed, over: preview)
                if committed.trimmedSlack != .zero {
                    Text(model.zoom.showsWholeMap ? "Drag the map to choose which edge is trimmed."
                         : "Zoom out to choose which edge is trimmed.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        // Two lines at most on a small iPhone, so the map keeps its room; Settings say it full size.
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
            }
            .padding(24)
        } else if model.isBusy {
            ProgressView("Loading map and detecting grid…")
        } else if model.needsTooManyPages {
            ContentUnavailableView(
                "Too Many Pages", systemImage: "square.grid.3x3.fill",
                description: Text("""
                    At this scale the map would need more than \(TilePlanner.maximumPagesPerSide) pages across or \
                    down. Check the pixels per square in Settings.
                    """))
        } else if model.preview != nil {
            ContentUnavailableView(
                "Scale Needed", systemImage: "ruler",
                description: Text("No grid was found. Enter the pixels per grid square in Settings."))
        } else {
            ContentUnavailableView("Select a Map", systemImage: "square.grid.3x3",
                                   description: Text("Pick a map on the left to split it into printer pages."))
        }
    }

    /// The map with the pages over it, whole or zoomed in.
    private func pages(of committed: TilePlan, over preview: CGImage) -> some View {
        @Bindable var model = model
        return GeometryReader { proxy in
            let image = orientedPreview(preview, rotated: committed.rotated)
            let whole = fittedSize(CGSize(width: image.width, height: image.height), in: proxy.size)
            ZoomableMap(zoom: $model.zoom, shownPart: shownPart, wholeSize: whole, visible: proxy.size) { size in
                map(image, of: committed, size: size)
            }
        }
        .onChange(of: committed.rotated) { shownPart.center = MapScroll.turned(shownPart.center, clockwise: $1) }
        .task(id: model.gridKey) { await model.findGrid() }
    }

    /// The map at `size`; a drag moves the whole map when an edge is trimmed.
    private func map(_ image: CGImage, of committed: TilePlan, size: CGSize) -> some View {
        let scale = size.width / committed.mapSize.width
        let plan = draggedPlan(committed, scale: scale)
        let canTrim = plan.trimmedSlack != .zero && model.zoom.showsWholeMap
        return ZStack(alignment: .topLeading) {
            Image(decorative: image, scale: 1).resizable().frame(width: size.width, height: size.height)
            if !model.zoom.showsWholeMap, let full = model.printedImage {
                SharpMapPart(image: full, rotated: plan.rotated, size: size, shownPart: shownPart)
            }
            TileOverlay(plan: plan, size: size, shownPart: shownPart)
            if model.showsGridCheck, let grid = shownGrid(of: plan) {
                GridCheckOverlay(grid: grid.scaled(by: scale), size: size, shownPart: shownPart)
            }
        }
        .frame(width: size.width, height: size.height)
        // The pages hold still for a trim drag. A zoomed map has none, and its visible part is counted from its corner.
        .offset(model.zoom.showsWholeMap ? TrimDrag.shift(of: plan, scale: scale) : .zero)
        // The shadow of a zoomed map is out of sight, and as large as the map to draw.
        .shadow(radius: model.zoom.showsWholeMap ? 4 : 0)
        .contentShape(Rectangle())
        .gesture(trimDrag(plan: plan, scale: scale), isEnabled: canTrim)
        .modifier(GrabPointer(isEnabled: canTrim))
    }

    /// Moves the map under the pages within the trimmed slack, following the pointer.
    private func trimDrag(plan: TilePlan, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($dragTranslation) { drag, translation, _ in translation = drag.translation }
            .onEnded { drag in
                model.trimAlignment = TrimDrag.alignment(from: model.trimAlignment, moved: drag.translation,
                                                         slack: plan.trimmedSlack, scale: scale)
            }
    }

    /// The plan with the pages where the drag in progress puts them; the committed plan when there is none.
    private func draggedPlan(_ committed: TilePlan, scale: CGFloat) -> TilePlan {
        guard dragTranslation != .zero else { return committed }
        let alignment = TrimDrag.alignment(from: model.trimAlignment, moved: dragTranslation,
                                           slack: committed.trimmedSlack, scale: scale)
        return model.plan(trimAlignment: alignment) ?? committed
    }

    private func orientedPreview(_ preview: CGImage, rotated: Bool) -> CGImage {
        guard rotated else { return preview }
        if let cached = rotatedPreview, cached.source === preview { return cached.rotated }
        let turned = (try? TileExporter.rotatedClockwise(preview)) ?? preview
        DispatchQueue.main.async { rotatedPreview = (preview, turned) }
        return turned
    }

    /// The map's grid on the printed part of it, turned with the pages.
    private func shownGrid(of plan: TilePlan) -> MapGrid? {
        guard let grid = model.gridFinder.grid(spacing: plan.pixelsPerInch) else { return nil }
        let printed = model.crop.map { grid.cropped(to: $0.rect) } ?? grid
        return plan.rotated ? printed.rotatedClockwise(height: plan.mapSize.width) : printed
    }

    private func fittedSize(_ size: CGSize, in bounds: CGSize) -> CGSize {
        let factor = min(bounds.width / size.width, bounds.height / size.height)
        return CGSize(width: size.width * factor, height: size.height * factor)
    }
}

/// The open hand over a map that can be dragged, on the Mac.
private struct GrabPointer: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        #if os(macOS)
        content.pointerStyle(isEnabled ? .grabIdle : nil)
        #else
        content
        #endif
    }
}
