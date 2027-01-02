import CoreGraphics
import Foundation
import MapsmithCore
import Observation

/// Finds where the whole map's squares lie, once for each map and scale: for the red squares and for a crop's snapping.
@MainActor @Observable
final class GridFinder {
    private var found: MapGrid?
    /// Counts the maps, so a search that ends after another map was opened is dropped.
    private var mapNumber = 0

    /// Another map is open, so the lines are to be found again.
    func forget() {
        found = nil
        mapNumber += 1
    }

    /// The squares of `spacing` pixels; nil until they are found.
    func grid(spacing: CGFloat?) -> MapGrid? { found.flatMap { $0.spacing == spacing ? $0 : nil } }

    /// The same squares for somebody who can't wait, found on the spot unless they are known.
    func gridNow(on image: CGImage, spacing: CGFloat) -> MapGrid {
        if let grid = grid(spacing: spacing) { return grid }
        let grid = GridLines(of: image).grid(spacing: spacing)
        found = grid
        return grid
    }

    /// Finds the squares off the main thread. A search for an older map or scale changes nothing.
    func find(on image: CGImage, spacing: CGFloat) async {
        guard grid(spacing: spacing) == nil else { return }
        let searched = mapNumber
        let grid = await Task.detached(priority: .userInitiated) { GridLines(of: image).grid(spacing: spacing) }.value
        guard !Task.isCancelled, searched == mapNumber else { return }
        found = grid
    }
}

extension AppModel {
    /// The map and the scale to find the squares for; nil while they aren't shown.
    struct GridKey: Equatable {
        let itemID: UUID
        let pixelsPerInch: CGFloat
    }

    var gridKey: GridKey? {
        guard showsGridCheck, let itemID = selectedItemID, loadedMap != nil, let ppi = pixelsPerInch, ppi > 0
        else { return nil }
        return GridKey(itemID: itemID, pixelsPerInch: ppi)
    }

    /// Run from a view's `task(id:)` on `gridKey`, which cancels the search for an older one.
    func findGrid() async {
        guard let key = gridKey, let map = loadedMap else { return }
        await gridFinder.find(on: map.image, spacing: key.pixelsPerInch)
    }
}
