import CoreGraphics
import Foundation
import MapsmithCore
import Observation

/// Where the print scale (map pixels per inch) came from.
enum ScaleSource: Equatable {
    case detected(CGFloat)
    case fallback(CGFloat, description: String, reason: String)
    case unavailable(reason: String)

    var pixelsPerInch: CGFloat? {
        switch self {
        case .detected(let value), .fallback(let value, _, _): return value
        case .unavailable: return nil
        }
    }
}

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
    var minimumSliverInches: Double = 1
    /// Where the pages sit when a thin edge strip is trimmed: dragged in the preview, centered for each new map.
    var trimAlignment = AppModel.centered
    /// Whether red squares of the scale's size are drawn over the map, while the grid check is held down.
    var showsGridCheck = false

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

    init() { page = printSetup.page }

    var selectedItem: MapItem? { items.first { $0.id == selectedItemID } }

    var pixelsPerInch: CGFloat? {
        manualPixelsPerInch.map { CGFloat($0) } ?? scaleSource?.pixelsPerInch
    }

    /// The selected map's size in pixels; zero while none is loaded.
    var mapPixelSize: CGSize {
        loadedMap.map { CGSize(width: $0.image.width, height: $0.image.height) } ?? .zero
    }

    /// Sets the scale as the user entered it; nil goes back to the detected scale. An entry that
    /// gives no usable scale is ignored.
    func setScale(_ entry: ScaleEntry?) {
        guard let entry else {
            manualPixelsPerInch = nil
            return
        }
        if let pixels = entry.pixelsPerInch(mapSize: mapPixelSize) { manualPixelsPerInch = pixels }
    }

    /// How the map is cut into pages; nil without a map or a scale, or when the scale needs too many pages.
    var plan: TilePlan? { plan(trimAlignment: trimAlignment) }

    /// The plan with the pages at `trimAlignment`, for the preview while the map is being dragged.
    func plan(trimAlignment: CGPoint) -> TilePlan? {
        guard loadedMap != nil, let ppi = pixelsPerInch, ppi > 0 else { return nil }
        let settings = TileSettings(page: page, minimumSliverInches: CGFloat(minimumSliverInches),
                                    trimAlignment: trimAlignment)
        return TilePlanner.plan(mapSize: mapPixelSize, pixelsPerInch: ppi, settings: settings)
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
        return InkEstimate.Key(itemID: itemID, plan: plan, page: page)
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
        case .failure(let error):
            errorMessage = "\(error)"
        }
    }

    // MARK: - Ink

    /// Works out the ink the current plan needs, off the main thread. Run from a view's `task(id:)`
    /// on `inkEstimateKey`, so a newer plan cancels the estimate for an older one.
    func estimateInk() async {
        guard let key = inkEstimateKey, let map = loadedMap else { return }
        guard inkCoverage?.key != key else { return }
        let page = self.page
        let pages = try? await Task.detached(priority: .utility) {
            try InkCoverageEstimator.coverage(map: map.image, plan: key.plan, page: page)
        }.value
        guard !Task.isCancelled, let pages, key == inkEstimateKey else { return }
        inkCoverage = InkEstimate(key: key, coverage: pages.reduce(.zero, +), pageCount: pages.count)
    }

    // MARK: - Export and print

    /// Renders the tiles, then asks where to save them (the view shows the file exporter for `exportedTiles`).
    func exportPDF() {
        guard let map = loadedMap, let plan else { return }
        let name = "\(documentTitle) tiles"
        renderTiles(map: map, plan: plan) { [weak self] data in
            self?.exportedTiles = TilesPDF(data: data, name: name)
        }
    }

    func printTiles() {
        guard let map = loadedMap, let plan else { return }
        let title = documentTitle
        let printSetup = self.printSetup
        renderTiles(map: map, plan: plan) { data in
            printSetup.printTiles(data, title: title)
        }
    }

    var documentTitle: String {
        let base = fileURL?.deletingPathExtension().lastPathComponent ?? "Map"
        guard let item = selectedItem, items.count > 1 else { return base }
        return "\(base) \(item.title)"
    }

    private func renderTiles(map: LoadedMap, plan: TilePlan, then finish: @escaping @MainActor (Data) -> Void) {
        isBusy = true
        let page = self.page
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = Result { try TileExporter.pdfData(map: map.image, plan: plan, page: page) }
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

/// The ink a plan needs in all, and the plan it was worked out for.
struct InkEstimate: Equatable {
    struct Key: Equatable {
        let itemID: UUID
        let plan: TilePlan
        let page: PageGeometry
    }

    let key: Key
    let coverage: InkCoverage
    let pageCount: Int
}
