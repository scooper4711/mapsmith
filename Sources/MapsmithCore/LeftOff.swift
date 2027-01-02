import CoreGraphics
import Foundation

/// What a plan leaves off the map's edges, and the pages that saves, in words for the user.
public struct LeftOff: Equatable, Sendable {
    /// Inches left off the width and the height of the map as it is shown.
    public private(set) var inches: CGSize
    /// At least one. An axis loses something only where that many pages can't hold all of it, so the same way up takes
    /// more pages to print everything; and had the other way up held everything on as many, the planner's tie rule
    /// would have taken it.
    ///
    /// Nil when printing all of the map would take more pages than a plan may have.
    public let savedPages: Int?

    /// Nil when the plan prints all of the map. `settings` must be those the plan was made with: with another page or
    /// grid the saved pages are wrong, since a plan doesn't know them.
    public init?(of plan: TilePlan, settings: TileSettings) {
        var skippingNothing = settings
        skippingNothing.minimumSliverInches = 0
        guard plan.trimmedSlack != .zero else { return nil }
        inches = CGSize(width: plan.trimmedSlack.width / plan.pixelsPerInch,
                        height: plan.trimmedSlack.height / plan.pixelsPerInch)
        savedPages = plan.planned(with: skippingNothing).map { $0.sheetCount - plan.sheetCount }
    }

    /// For the settings.
    public var sentence: String {
        let strips = zip(amounts, sides).map { "\($0) in of the \($1)" }.joined(separator: " and ")
        let gain = savedPages.map { " to save \($0) \($0 == 1 ? "page" : "pages")" } ?? ""
        return "Leaves off \(strips)\(gain)."
    }

    /// Only what is left off where the pages can move, by at least a pixel; nil when they can't move at all.
    func whereMoving(_ travel: TrimTravel) -> LeftOff? {
        var moving = self
        if travel.size.width < 1 { moving.inches.width = 0 }
        if travel.size.height < 1 { moving.inches.height = 0 }
        return moving.inches == .zero ? nil : moving
    }

    /// For the line under the map, which is in view before anybody prints.
    var dragHint: String {
        "Drag the map to choose which \(amounts.count == 1 ? "edge loses" : "edges lose") "
            + "\(inchesText)."
    }

    /// "1.25 and 1.00 in".
    /// The unit stays on the line of its number.
    var inchesText: String { "\(amounts.joined(separator: " and "))\u{A0}in" }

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
