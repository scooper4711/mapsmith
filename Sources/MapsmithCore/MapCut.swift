import CoreGraphics

/// A map cut into pages, along its grid or anywhere, and what the user should know about that choice.
///
/// Everything that shows or makes pages takes both `plan` and `settings` from here, so the preview, the print, the PDF
/// and the ink can't disagree.
public struct MapCut: Equatable, Sendable {
    public let plan: TilePlan
    /// What `plan` was made with: without the grid's lines when those would take too many pages.
    public let settings: TileSettings
    /// Whether the map is cut anywhere because cutting along the grid takes more than
    /// `TilePlanner.maximumPagesPerSide` pages across or down.
    public let gridTakesTooManyPages: Bool

    /// Nil when the scale needs too many pages with the grid and without it.
    public init?(mapSize: CGSize, pixelsPerInch: CGFloat, settings: TileSettings) {
        func plan(_ settings: TileSettings) -> TilePlan? {
            TilePlanner.plan(mapSize: mapSize, pixelsPerInch: pixelsPerInch, settings: settings)
        }
        if let plan = plan(settings) {
            (self.plan, self.settings, gridTakesTooManyPages) = (plan, settings, false)
        } else if settings.gridOrigin != nil, let plan = plan(settings.withoutGrid) {
            (self.plan, self.settings, gridTakesTooManyPages) = (plan, settings.withoutGrid, true)
        } else {
            return nil
        }
    }

    /// What the plan leaves off; nil when it prints all of the map.
    public var leftOff: LeftOff? { LeftOff(of: plan, settings: settings) }

    /// How far a drag can move the pages over the map.
    public var trimTravel: TrimTravel { TrimTravel(of: plan, settings: settings) }

    /// The line under the map: how to choose the edge that is trimmed. Nil when nothing is left off, and when a drag
    /// would change nothing: a seam can have a single grid line to lie on.
    public var dragHint: String? { leftOff?.whereMoving(trimTravel)?.dragHint }

    /// The pages that cutting anywhere would save; nil when it saves none, or the map is cut that way already.
    public var gridCost: GridCost? {
        guard settings.gridOrigin != nil, let anywhere = plan.planned(with: settings.withoutGrid),
              anywhere.sheetCount < plan.sheetCount
        else { return nil }
        // By the strip's width, which is what the settings and the line under the map say: a narrower strip along the
        // map's long side can take as much of it.
        let leavesMoreOff = anywhere.widestStrip > plan.widestStrip
        return GridCost(pages: plan.sheetCount - anywhere.sheetCount,
                        leftOff: leavesMoreOff ? LeftOff(of: anywhere, settings: settings.withoutGrid) : nil)
    }

    /// Why the pages don't follow the grid although they should, for the settings and the line under the map.
    public var fallBackReason: String? {
        guard gridTakesTooManyPages else { return nil }
        return "This map is cut without aligning to the grid. Aligning to the grid would take more than "
            + "\(TilePlanner.maximumPagesPerSide) pages across or down."
    }
}

/// What cutting along the grid costs, in words for the user.
public struct GridCost: Equatable, Sendable {
    public let pages: Int
    /// What cutting anywhere leaves off, when that is more.
    let leftOff: LeftOff?

    /// For under the switch.
    public var switchHint: String { "Turn this off \(gain)" }

    /// For the line under the map. `isBehindButton` says whether the settings have to be opened first.
    public func mapHint(settingsAreBehindButton isBehindButton: Bool) -> String {
        "Turn off \"Cut pages along the grid\"\(isBehindButton ? " in Settings" : "") \(gain)"
    }

    private var gain: String {
        let price = leftOff.map { " That leaves off \($0.inchesText)." } ?? ""
        return "to save \(pages) \(pages == 1 ? "page" : "pages").\(price)"
    }
}

private extension TilePlan {
    var widestStrip: CGFloat { max(trimmedSlack.width, trimmedSlack.height) }
}

extension TileSettings {
    /// The same settings, cutting anywhere.
    var withoutGrid: TileSettings {
        var settings = self
        settings.gridOrigin = nil
        return settings
    }
}
