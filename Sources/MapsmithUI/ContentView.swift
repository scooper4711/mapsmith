import AppNotices
import MapsmithCore
import SwiftUI

/// The ways in and out the window has, which each platform supplies: the Mac with its panels and windows, the iPad
/// with sheets.
struct DocumentActions {
    var open: () -> Void = {}
    var openFromScrollkeeper: () -> Void = {}
    /// Ink prices; on the Mac they are in Settings, so this is nil there.
    var showInkPrices: (() -> Void)?
    /// The About screen; on the Mac it is in the app menu, so this is nil there.
    var showAbout: (() -> Void)?
}

extension EnvironmentValues {
    @Entry var documentActions = DocumentActions()
    /// Whether the settings sit beside the map rather than in a sheet over it.
    @Entry var settingsAreBesideTheMap = true
}

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(DocumentRouter.self) private var router
    @Environment(\.documentActions) private var actions
    @State private var showsInspector = true
    @State private var isDropTargeted = false
    @State private var columns = NavigationSplitViewVisibility.automatic
    /// The screen an iPhone opens on. Its width holds one column, and the list of maps is empty until a file is
    /// open, so starting there would show a blank screen.
    @State private var compactColumn = NavigationSplitViewColumn.detail
    #if os(iOS)
    /// Read here, outside the split view, whose columns are compact on the iPad too.
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        @Bindable var model = model
        NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: $compactColumn) {
            MapListView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 360)
        } detail: {
            detail
                // On the detail column rather than the split view, where the iPad shows no toolbar.
                .toolbar { toolbar }
                .navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                // An iPhone's way back to the list of maps, which has nothing to choose with fewer than two.
                .navigationBarBackButtonHidden(model.items.count < 2)
                #endif
                .inspector(isPresented: $showsInspector) {
                    SettingsInspector()
                        .inspectorColumnWidth(min: 260, ideal: 280, max: 360)
                        .environment(\.settingsAreBesideTheMap, isInspectorBesideTheMap)
                }
        }
        #if os(iOS)
        // The iPad has less room: an image or a one-map PDF has nothing to choose in the list, so the map gets it.
        .onChange(of: model.items.count, initial: true) {
            columns = model.items.count > 1 ? .automatic : .detailOnly
        }
        // An iPhone shows the map that was chosen in the list.
        .onChange(of: model.selectedItemID) { if model.selectedItemID != nil { compactColumn = .detail } }
        // Every opened file has new maps, so this runs once for each.
        .onChange(of: model.items.first?.id) { selectFirstMapOnAPhone() }
        // On an iPhone the settings are a sheet over the whole window, so they wait to be asked for.
        .onChange(of: sizeClass, initial: true) {
            if sizeClass == .compact { showsInspector = false }
        }
        #endif
        .onDrop(of: MapDrop.acceptedTypes, isTargeted: $isDropTargeted) { providers in
            MapDrop.open(providers, with: router)
        }
        .fileExporter(isPresented: isExporting, document: model.exportedTiles, contentType: .pdf,
                      defaultFilename: model.exportedTiles?.name) { result in
            if case let .failure(error) = result { model.errorMessage = "Export failed: \(error.localizedDescription)" }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    #if os(iOS)
    /// An iPhone has no room for the list beside the map, so a file with several maps opens on its first one. The
    /// iPad and the Mac show the list and leave the choice to the user.
    private func selectFirstMapOnAPhone() {
        guard sizeClass == .compact, model.selectedItemID == nil else { return }
        model.selectedItemID = model.items.first?.id
    }
    #endif

    /// The inspector is a column beside the map, except at a compact width, where it is a sheet.
    private var isInspectorBesideTheMap: Bool { !isCompact }

    /// True on an iPhone in portrait and in a narrow window on the iPad.
    private var isCompact: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    /// The file's name, except where it would push buttons under More: a small iPhone gives it a third of the bar, and
    /// more with large text. A larger one has no room for it anyway.
    private var title: String {
        isCompact ? "" : model.fileURL?.lastPathComponent ?? "Mapsmith"
    }

    private var isExporting: Binding<Bool> {
        Binding(get: { model.exportedTiles != nil }, set: { if !$0 { model.exportedTiles = nil } })
    }

    /// A window with no file shows the two ways in, here only; the sidebar stays an empty list.
    @ViewBuilder private var detail: some View {
        if model.fileURL == nil, !model.isBusy {
            EmptyWindowView(
                title: "Open a Map", symbol: "map", message: "Drop a PDF or an image of a battle map here.",
                isDropTargeted: isDropTargeted, open: actions.open,
                openFromScrollkeeper: actions.openFromScrollkeeper)
        } else {
            TilePreviewView()
        }
    }

    /// On the iPad and iPhone the empty window is the only other way to Scrollkeeper, so with a map open both ways in
    /// are under Open. The Mac has them in the File menu.
    @ViewBuilder private var openButton: some View {
        #if os(iOS)
        Menu("Open", systemImage: "folder") {
            Button("Open…", systemImage: "folder", action: actions.open)
            Button("Open from Scrollkeeper…", systemImage: "books.vertical", action: actions.openFromScrollkeeper)
        }
        #else
        Button("Open", systemImage: "folder", action: actions.open)
        #endif
    }

    /// Crop turns the crop mode on; in it, Done goes back to the pages and Reset to the whole map.
    @ViewBuilder private var cropButtons: some View {
        if model.isCropping {
            Button("Reset Crop", systemImage: "arrow.counterclockwise") { model.setCrop(nil) }
                .disabled(model.crop == nil)
            Button("Done", systemImage: "checkmark") { model.isCropping = false }
                .accessibilityIdentifier("cropDone")
        } else {
            Button("Crop", systemImage: "crop") { model.isCropping = true }
                .disabled(model.preview == nil || model.isBusy)
                .help("Choose the part of the map to print")
        }
    }

    @ViewBuilder private var regularButtons: some View {
        cropButtons
        exportButton
        printButton
        inkPricesButton
        aboutButton
        settingsButton
    }

    /// The most used first: what doesn't fit goes under More (#106).
    /// While cropping, Reset Crop and Done come before Print, so the way out stays in view.
    @ViewBuilder private var compactButtons: some View {
        if model.isCropping {
            cropButtons
            printButton
        } else {
            printButton
            cropButtons
        }
        settingsButton
        exportButton
        inkPricesButton
        aboutButton
    }

    private var exportButton: some View {
        Button("Export PDF", systemImage: "square.and.arrow.up") { model.exportPDF() }
            .disabled(model.plan == nil || model.isBusy)
    }

    private var printButton: some View {
        Button("Print", systemImage: "printer") { model.printTiles() }
            .disabled(model.plan == nil || model.isBusy)
    }

    @ViewBuilder private var inkPricesButton: some View {
        if let showInkPrices = actions.showInkPrices {
            Button("Ink Prices", systemImage: "drop", action: showInkPrices)
        }
    }

    @ViewBuilder private var aboutButton: some View {
        if let showAbout = actions.showAbout {
            Button("About", systemImage: "info.circle", action: showAbout)
        }
    }

    private var settingsButton: some View {
        Button("Settings", systemImage: "sidebar.right") { showsInspector.toggle() }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if model.isBusy { ProgressView().controlSize(.small) }
            openButton
            if isCompact { compactButtons } else { regularButtons }
        }
    }
}

/// Sidebar: a thumbnail for every map in the open file.
struct MapListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(model.items, selection: $model.selectedItemID) { item in
            VStack(alignment: .leading, spacing: 6) {
                thumbnail(for: item)
                Text(item.title).font(.callout)
            }
            .padding(.vertical, 4)
            .tag(item.id)
        }
    }

    @ViewBuilder private func thumbnail(for item: MapItem) -> some View {
        if let image = model.thumbnails[item.id] {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RoundedRectangle(cornerRadius: 4)
                .fill(.quaternary)
                .frame(height: 140)
                .overlay { ProgressView().controlSize(.small) }
        }
    }
}
