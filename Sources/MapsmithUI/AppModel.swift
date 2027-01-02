import CoreGraphics
import Foundation
import MapsmithCore
import Observation

/// One window's state: the open file, its maps, the selected map and its tile plan.
@MainActor @Observable
final class AppModel {
    private(set) var fileURL: URL?
    private(set) var items: [MapItem] = []
    private(set) var thumbnails: [UUID: CGImage] = [:]
    var selectedItemID: UUID? { didSet { if selectedItemID != oldValue { loadSelectedMap() } } }

    private(set) var loadedMap: LoadedMap?
    private(set) var preview: CGImage?
    private(set) var scaleSource: ScaleSource?
    private(set) var isBusy = false
    var errorMessage: String?

    /// User-entered pixels per inch; overrides detection when set.
    var manualPixelsPerInch: Double?
    /// Skip strips under, and whether pages meet on grid lines. Remembered.
    let edges: EdgeSettings
    /// Where the pages sit when a thin edge strip is trimmed: dragged in the preview, centered for each new map.
    var trimAlignment = AppModel.centered
    /// Whether red squares of the scale's size are drawn over the map, to check the scale by eye.
    var showsGridCheck = false
    /// How large the preview shows the map. Another map or crop starts whole; another scale or paper keeps it.
    var zoom = MapZoom()
    /// Whether the preview shows the whole map with the crop rectangle to drag, instead of the pages.
    var isCropping = false
    /// The part of the map that is printed; nil prints all of it.
    private(set) var crop: MapCrop?
    /// The printed part of the map and of its preview: all of them, or their crop.
    private(set) var printedImage: CGImage?
    private(set) var printedPreview: CGImage?
    private var gridLines: GridLines?

    /// The paper and printer the tiles are planned for (Page Setup on the Mac, the paper picker on the iPad).
    let printSetup = PrintSetup()
    private(set) var page: PageGeometry = .a4Default
    /// The rendered tiles waiting for the user to choose where to save them.
    var exportedTiles: TilesPDF?
    /// The ink the current plan needs, once worked out for `inkEstimateKey`.
    private(set) var inkCoverage: InkEstimate?
    private var loadTask: Task<Void, Never>?
    /// The shown file while it is read in place under security-scoped access (files chosen on the iPad).
    private var accessedURL: URL?

    init(edges: EdgeSettings = EdgeSettings()) {
        self.edges = edges
        page = printSetup.page
    }

    var selectedItem: MapItem? { items.first { $0.id == selectedItemID } }

    var pixelsPerInch: CGFloat? {
        manualPixelsPerInch.map { CGFloat($0) } ?? scaleSource?.pixelsPerInch
    }

    /// The selected map's size in pixels; zero while none is loaded.
    var mapPixelSize: CGSize {
        loadedMap.map { CGSize(width: $0.image.width, height: $0.image.height) } ?? .zero
    }

    /// Sets the scale as the user entered it; nil goes back to the detected scale. An entry that
    /// gives no usable scale is ignored. Squares are counted on the printed part, which is what the user sees (#131).
    func setScale(_ entry: ScaleEntry?) {
        guard let entry else {
            manualPixelsPerInch = nil
            return
        }
        if let pixels = entry.pixelsPerInch(mapSize: printedPixelSize) { manualPixelsPerInch = pixels }
    }

    /// The printed part's size in pixels: the crop's, or the whole map's.
    var printedPixelSize: CGSize {
        printedImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
    }

    /// The whole map's squares at the scale in use, on the map's own lines: for the red squares, for the pages and for
    /// a crop to snap to.
    private var grid: MapGrid? {
        guard let ppi = pixelsPerInch, ppi > 0 else { return nil }
        return gridLines?.grid(spacing: ppi)
    }

    /// The same squares on the printed part of the map.
    var printedGrid: MapGrid? {
        guard let crop else { return grid }
        return grid?.cropped(to: crop.rect)
    }

    /// Whether the pages meet on grid lines. Without a grid that Mapsmith found it would have to guess where they are.
    var cutsAlongGrid: Bool { edges.cutsAlongGrid && scaleSource?.foundGrid == true }

    /// How the map is cut into pages: the preview, the print, the PDF and the ink all take it from here. Nil without a
    /// map or a scale, or when the scale needs too many pages.
    var cut: MapCut? { cut(trimAlignment: trimAlignment) }
    var plan: TilePlan? { cut?.plan }

    /// The cut with the pages at `trimAlignment`, for the preview while the map is being dragged.
    func cut(trimAlignment: CGPoint) -> MapCut? {
        guard loadedMap != nil, let ppi = pixelsPerInch, ppi > 0 else { return nil }
        let settings = TileSettings(page: page, minimumSliverInches: CGFloat(edges.skipStripsUnder),
                                    trimAlignment: trimAlignment,
                                    gridOrigin: cutsAlongGrid ? printedGrid?.origin : nil)
        return MapCut(mapSize: printedPixelSize, pixelsPerInch: ppi, settings: settings)
    }

    static let centered = CGPoint(x: 0.5, y: 0.5)

    /// Whether the map has a scale, typed or detected, that would need more pages than a plan may have.
    var needsTooManyPages: Bool {
        guard loadedMap != nil, let ppi = pixelsPerInch, ppi > 0 else { return false }
        return plan == nil
    }

    /// What the ink estimate depends on; it is worked out again when this changes.
    var inkEstimateKey: InkEstimate.Key? {
        guard let plan, let itemID = selectedItemID else { return nil }
        return InkEstimate.Key(itemID: itemID, plan: plan, page: page, crop: crop)
    }

    var printerName: String { printSetup.printerName }
    var paperName: String { printSetup.paperName }

    /// Plans the tiles again after the paper changed.
    func refreshPage() { page = printSetup.page }

    // MARK: - Opening files

    func open(_ url: URL) {
        let isAccessing = url.startAccessingSecurityScopedResource()
        do {
            let found = try MapItem.items(in: url)
            stopAccessingShownFile()
            accessedURL = isAccessing ? url : nil
            fileURL = url
            items = found
            thumbnails = [:]
            selectedItemID = found.count == 1 ? found[0].id : nil
            if found.count != 1 { clearSelection() }
            loadThumbnails(for: found)
        } catch {
            if isAccessing { url.stopAccessingSecurityScopedResource() }
            errorMessage = "\(error)"
        }
    }

    private func stopAccessingShownFile() {
        accessedURL?.stopAccessingSecurityScopedResource()
        accessedURL = nil
    }

    private func loadThumbnails(for items: [MapItem]) {
        for item in items {
            Task.detached(priority: .utility) { [weak self] in
                let image = try? MapLoader.thumbnail(item.source, maximumSize: 320)
                await MainActor.run { if let image { self?.thumbnails[item.id] = image } }
            }
        }
    }

    // MARK: - Selecting a map

    private func clearSelection() {
        loadTask?.cancel()
        loadedMap = nil
        preview = nil
        scaleSource = nil
        manualPixelsPerInch = nil
        trimAlignment = Self.centered
        isCropping = false
        crop = nil
        gridLines = nil
        zoom.showWholeMap()
        showPrintedPart()
    }

    private func loadSelectedMap() {
        clearSelection()
        guard let item = selectedItem else { return }
        isBusy = true
        loadTask = Task.detached(priority: .userInitiated) { [weak self] in
            let result = Result { try MapAnalysis.analyse(item.source) }
            await MainActor.run { self?.finishLoading(item.id, result: result) }
        }
    }

    private func finishLoading(_ itemID: UUID, result: Result<MapAnalysis, Error>) {
        guard itemID == selectedItemID else { return }
        isBusy = false
        switch result {
        case .success(let analysis):
            loadedMap = analysis.map
            preview = analysis.preview
            scaleSource = analysis.scale
            gridLines = analysis.gridLines
            showPrintedPart()
        case .failure(let error):
            errorMessage = "\(error)"
        }
    }

    // MARK: - Crop

    /// Prints only `rect` of the map (its pixels, from the top left), with the edges on the grid's lines when there is
    /// a scale; nil, or all of the map, prints all of it. The pages are centered again.
    func setCrop(_ rect: CGRect?) {
        let size = mapPixelSize
        guard loadedMap != nil else { return }
        var newCrop = rect.map { MapCrop($0, imageSize: size) }
        if let unsnapped = newCrop, let grid {
            newCrop = unsnapped.snapped(to: grid, imageSize: size)
        }
        if newCrop?.rect == CGRect(origin: .zero, size: size) { newCrop = nil }
        guard newCrop != crop else { return }
        crop = newCrop
        trimAlignment = Self.centered
        zoom.showWholeMap()
        showPrintedPart()
    }

    /// Cuts the map and its preview to the crop. Cropping shares the pixels, so this copies nothing.
    private func showPrintedPart() {
        guard let map = loadedMap, let preview else {
            (printedImage, printedPreview) = (nil, nil)
            return
        }
        guard let crop else {
            (printedImage, printedPreview) = (map.image, preview)
            return
        }
        let previewSize = CGSize(width: preview.width, height: preview.height)
        let previewCrop = crop.scaled(by: CGFloat(preview.width) / mapPixelSize.width, imageSize: previewSize)
        printedImage = (try? crop.image(from: map.image)) ?? map.image
        printedPreview = (try? previewCrop.image(from: preview)) ?? preview
    }

    // MARK: - Ink

    /// Works out the ink the current plan needs, off the main thread. Run from a view's `task(id:)`
    /// on `inkEstimateKey`, so a newer plan cancels the estimate for an older one.
    func estimateInk() async {
        guard let key = inkEstimateKey, let image = printedImage else { return }
        guard inkCoverage?.key != key else { return }
        let page = self.page
        let pages = try? await Task.detached(priority: .utility) {
            try InkCoverageEstimator.coverage(map: image, plan: key.plan, page: page)
        }.value
        guard !Task.isCancelled, let pages, key == inkEstimateKey else { return }
        inkCoverage = InkEstimate(key: key, coverage: pages.reduce(.zero, +), pageCount: pages.count)
    }

    // MARK: - Export and print

    /// Renders the tiles, then asks where to save them (the view shows the file exporter for `exportedTiles`).
    func exportPDF() {
        guard let image = printedImage, let plan else { return }
        let name = "\(documentTitle) tiles"
        renderTiles(image: image, plan: plan) { [weak self] data in
            self?.exportedTiles = TilesPDF(data: data, name: name)
        }
    }

    func printTiles() {
        guard let image = printedImage, let plan else { return }
        let title = documentTitle
        let printSetup = self.printSetup
        renderTiles(image: image, plan: plan) { [weak self] data in
            do {
                try printSetup.printTiles(data, title: title)
            } catch {
                self?.errorMessage = error.localizedDescription
            }
        }
    }

    var documentTitle: String {
        let base = fileURL?.deletingPathExtension().lastPathComponent ?? "Map"
        guard let item = selectedItem, items.count > 1 else { return base }
        return "\(base) \(item.title)"
    }

    private func renderTiles(image: CGImage, plan: TilePlan, then finish: @escaping @MainActor (Data) -> Void) {
        isBusy = true
        let page = self.page
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = Result { try TileExporter.pdfData(map: image, plan: plan, page: page) }
            await MainActor.run {
                self?.isBusy = false
                switch result {
                case .success(let data): finish(data)
                case .failure(let error): self?.errorMessage = "\(error)"
                }
            }
        }
    }
}
