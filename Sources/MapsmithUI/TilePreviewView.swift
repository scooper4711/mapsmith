import MapsmithCore
import SwiftUI

/// The selected map with the page boundaries it will be printed on.
struct TilePreviewView: View {
    @Environment(AppModel.self) private var model
    @State private var rotatedPreview: (source: CGImage, rotated: CGImage)?
    /// The grid check's squares in the image's pixels, and the image and scale they were found for.
    @State private var gridCheck: (key: GridCheckKey, layout: GridCheckLayout)?
    /// How far the map has been dragged so far. A gesture state, so a drag the system cancels falls back to the
    /// model's alignment; the model gets the new one only when the drag ends.
    @GestureState private var dragTranslation: CGSize = .zero
    /// How many times larger than the whole map it is shown.
    @State private var zoom: CGFloat = 1

    var body: some View {
        if model.isCropping, model.preview != nil {
            CropView()
        } else if let preview = model.printedPreview, let committed = model.plan {
            VStack(spacing: 12) {
                pages(of: committed, over: preview)
                if committed.trimmedSlack != .zero {
                    Text("Drag the map to choose which edge is trimmed.")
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

    /// The map with the pages over it; a drag moves the map when an edge is trimmed.
    private func pages(of committed: TilePlan, over preview: CGImage) -> some View {
        GeometryReader { proxy in
            let image = orientedPreview(preview, rotated: committed.rotated)
            let whole = fittedSize(CGSize(width: image.width, height: image.height), in: proxy.size)
            let fitted = CGSize(width: whole.width * zoom, height: whole.height * zoom)
            let canTrim = committed.trimmedSlack != .zero && zoom == 1
            let scale = fitted.width / committed.mapSize.width
            let plan = draggedPlan(committed, scale: scale)
            ScrollView([.horizontal, .vertical]) {
            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1).resizable().frame(width: fitted.width, height: fitted.height)
                TileOverlay(plan: plan, size: fitted)
                if model.showsGridCheck {
                    GridCheckOverlay(layout: gridCheckLayout(image: image, plan: plan)
                        .scaled(by: fitted.width / CGFloat(image.width)))
                        .frame(width: fitted.width, height: fitted.height)
                }
            }
            .frame(width: fitted.width, height: fitted.height)
            .offset(TrimDrag.shift(of: plan, scale: scale))
            .shadow(radius: 4)
            .contentShape(Rectangle())
            .gesture(trimDrag(plan: plan, scale: scale), isEnabled: canTrim)
            .modifier(GrabPointer(isEnabled: canTrim))
            .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
            }
            .scrollDisabled(zoom == 1)
            .defaultScrollAnchor(.center)
            .defaultScrollAnchor(.center, for: .sizeChanges)
            .overlay(alignment: .bottomTrailing) { zoomButtons }
        }
    }

    private var zoomButtons: some View {
        HStack {
            Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom = max(1, zoom / 2) }
                .labelStyle(.iconOnly).disabled(zoom == 1).accessibilityIdentifier("zoomOut")
            Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom = min(8, zoom * 2) }
                .labelStyle(.iconOnly).disabled(zoom == 8).accessibilityIdentifier("zoomIn")
            Button("Whole Map") { zoom = 1 }
                .disabled(zoom == 1).accessibilityIdentifier("wholeMap")
        }
        .buttonStyle(.bordered)
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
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

    /// The grid check's squares, found again only when the image or the scale changed.
    private func gridCheckLayout(image: CGImage, plan: TilePlan) -> GridCheckLayout {
        let key = GridCheckKey(image: image, pixelsPerInch: plan.pixelsPerInch)
        if let cached = gridCheck, cached.key == key { return cached.layout }
        let layout = GridCheckLayout(image: image, plan: plan)
        DispatchQueue.main.async { gridCheck = (key, layout) }
        return layout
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

/// What the grid check's squares depend on.
private struct GridCheckKey: Equatable {
    /// Kept, so that another map can't take its place in memory and pass for it.
    let image: CGImage
    let pixelsPerInch: CGFloat

    static func == (one: GridCheckKey, other: GridCheckKey) -> Bool {
        one.image === other.image && one.pixelsPerInch == other.pixelsPerInch
    }
}

/// Outlines and numbers each printer page over the map; shades trimmed edges.
struct TileOverlay: View {
    let plan: TilePlan
    let size: CGSize

    var body: some View {
        let scale = size.width / plan.mapSize.width
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.black.opacity(0.35))
                .mask {
                    Rectangle().overlay(alignment: .topLeading) {
                        // Top-leading, so each page's hole starts at its own corner: the overlay's implicit stack
                        // would center smaller edge pages inside the largest one and shade along the cut lines.
                        ZStack(alignment: .topLeading) {
                            ForEach(plan.tiles.indices, id: \.self) { index in
                                Rectangle().frame(width: plan.tiles[index].width * scale,
                                                  height: plan.tiles[index].height * scale)
                                    .offset(x: plan.tiles[index].minX * scale, y: plan.tiles[index].minY * scale)
                                    .blendMode(.destinationOut)
                            }
                        }
                    }
                    .compositingGroup()
                }
            ForEach(plan.tiles.indices, id: \.self) { index in
                let tile = plan.tiles[index]
                Rectangle()
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                    .overlay {
                        Text("\(index + 1)")
                            .font(.title2.bold())
                            .padding(6)
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(width: tile.width * scale, height: tile.height * scale)
                    .offset(x: tile.minX * scale, y: tile.minY * scale)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}
