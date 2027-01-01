import CoreGraphics
import Foundation

/// What a plan leaves off the map's edges, and the pages that saves, in words for the user.
public struct LeftOff: Equatable, Sendable {
    /// Inches left off the width and the height of the map as it is shown.
    public let inches: CGSize
    /// At least one. An axis loses something only where that many pages can't hold all of it, so the same way up takes
    /// more pages to print everything; and had the other way up held everything on as many, the planner's tie rule
    /// would have taken it.
    public let savedPages: Int

    /// Nil when the plan prints all of the map. `settings` must be those the plan was made with: with another page or
    /// grid the saved pages are wrong, since a plan doesn't know them.
    public init?(of plan: TilePlan, settings: TileSettings) {
        // The settings' grid lies on the map as it is, not turned.
        let map = plan.rotated ? CGSize(width: plan.mapSize.height, height: plan.mapSize.width) : plan.mapSize
        var skippingNothing = settings
        skippingNothing.minimumSliverInches = 0
        guard plan.trimmedSlack != .zero,
              let everything = TilePlanner.plan(mapSize: map, pixelsPerInch: plan.pixelsPerInch,
                                                settings: skippingNothing)
        else { return nil }
        inches = CGSize(width: plan.trimmedSlack.width / plan.pixelsPerInch,
                        height: plan.trimmedSlack.height / plan.pixelsPerInch)
        savedPages = everything.sheetCount - plan.sheetCount
    }

    /// For the settings.
    public var sentence: String {
        let strips = zip(amounts, sides).map { "\($0) in of the \($1)" }.joined(separator: " and ")
        return "Leaves off \(strips) to save \(savedPages) \(savedPages == 1 ? "page" : "pages")."
    }

    /// For the line under the map, which is in view before anybody prints.
    public var dragHint: String {
        "Drag the map to choose which \(amounts.count == 1 ? "edge loses" : "edges lose") "
            + "\(amounts.joined(separator: " and ")) in."
    }

    private var sides: [String] { (inches.width > 0 ? ["width"] : []) + (inches.height > 0 ? ["height"] : []) }

    /// A strip of a few pixels is still something, not 0.00 in.
    private var amounts: [String] {
        [inches.width, inches.height].filter { $0 > 0 }.map { String(format: "%.2f", max($0, 0.01)) }
    }
}

extension TilePlan {
    /// The map that comes out of the printer, in inches: without the strips left off.
    public var printedInches: CGSize {
        CGSize(width: (mapSize.width - trimmedSlack.width) / pixelsPerInch,
               height: (mapSize.height - trimmedSlack.height) / pixelsPerInch)
    }
}
