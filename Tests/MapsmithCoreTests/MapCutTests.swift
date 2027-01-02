import CoreGraphics
import TablesideShared
import Testing
@testable import MapsmithCore

/// Cutting along the grid against cutting anywhere, at 100 pixels per inch with a line in the map's corner.
@Suite struct MapCutTests {
    private func cut(_ width: CGFloat, _ height: CGFloat, on paper: StandardPaper, margin: CGFloat,
                     alongGrid: Bool = true) throws -> MapCut {
        let settings = TileSettings(page: PageGeometry(paper: paper, marginInches: margin),
                                    gridOrigin: alongGrid ? .zero : nil)
        return try #require(MapCut(mapSize: CGSize(width: width * 100, height: height * 100), pixelsPerInch: 100,
                                   settings: settings))
    }

    /// The six of 144 usual sizes, papers and margins where the grid takes more pages.
    struct Costly {
        let map: CGSize
        let paper: StandardPaper
        let margin: CGFloat
        let sheets: Int
        let gain: String
    }

    static let costly = [
        Costly(map: CGSize(width: 27, height: 39), paper: .a4, margin: 0.25, sheets: 16,
               gain: "to save 1 page. That leaves off 0.16\u{A0}in."),
        Costly(map: CGSize(width: 30, height: 40), paper: .a4, margin: 0.25, sheets: 16,
               gain: "to save 1 page. That leaves off 1.16\u{A0}in."),
        Costly(map: CGSize(width: 36, height: 48), paper: .a4, margin: 0.25, sheets: 25,
               gain: "to save 1 page. That leaves off 1.39\u{A0}in."),
        Costly(map: CGSize(width: 24, height: 36), paper: .a4, margin: 0, sheets: 10,
               gain: "to save 1 page. That leaves off 0.92\u{A0}in."),
        Costly(map: CGSize(width: 36, height: 48), paper: .a4, margin: 0, sheets: 24,
               gain: "to save 6 pages. That leaves off 0.92\u{A0}in."),
        Costly(map: CGSize(width: 36, height: 48), paper: .a3, margin: 0, sheets: 12,
               gain: "to save 3 pages. That leaves off 0.92\u{A0}in.")
    ]

    @Test(arguments: costly)
    func saysWhatTheGridCosts(example: Costly) throws {
        let cut = try cut(example.map.width, example.map.height, on: example.paper, margin: example.margin)
        #expect(cut.plan.sheetCount == example.sheets)
        let cost = try #require(cut.gridCost)
        #expect(cost.switchHint == "Turn this off \(example.gain)")
        #expect(cost.mapHint(settingsAreBehindButton: false)
                == "Turn off \"Cut pages along the grid\" \(example.gain)")
        #expect(cost.mapHint(settingsAreBehindButton: true)
                == "Turn off \"Cut pages along the grid\" in Settings \(example.gain)")
        #expect(cut.fallBackReason == nil)
    }

    @Test func saysNothingWhereTheGridCostsNoPage() throws {
        #expect(try cut(24, 30, on: .a4, margin: 0.25).gridCost == nil)
        #expect(try cut(36, 48, on: .a4, margin: 0, alongGrid: false).gridCost == nil)
    }

    /// Ten pages along the grid leave a strip off, and printing all of it would take eleven: no number to name.
    @Test func saysWhatIsLeftOffWhereAllOfItTakesTooManyPages() throws {
        let cut = try cut(72, 72, on: .a4, margin: 0.25)
        #expect(!cut.gridTakesTooManyPages)
        let leftOff = try #require(cut.leftOff)
        #expect(leftOff.savedPages == nil)
        #expect(leftOff.sentence.hasPrefix("Leaves off ") && !leftOff.sentence.contains("save"))
    }

    /// A map that fits without the grid is never refused because of it.
    @Test func cutsAnywhereWhenTheGridTakesTooManyPages() throws {
        let cut = try cut(75, 75, on: .a4, margin: 0.25)
        #expect(cut.gridTakesTooManyPages && cut.settings.gridOrigin == nil)
        #expect(cut.plan == (try self.cut(75, 75, on: .a4, margin: 0.25, alongGrid: false).plan))
        #expect(cut.fallBackReason == "This map is cut without aligning to the grid. Aligning to the grid would "
                + "take more than 10 pages across or down.")
        #expect(cut.gridCost == nil)
    }

    @Test(arguments: [nil, CGPoint.zero])
    func refusesAMapThatIsTooLargeEitherWay(origin: CGPoint?) {
        let settings = TileSettings(page: TestSupport.letterPage, gridOrigin: origin)
        #expect(MapCut(mapSize: CGSize(width: 20_000, height: 20_000), pixelsPerInch: 100, settings: settings) == nil)
    }

    /// The line under the map names an edge only where a drag changes something. There can be
    /// one grid line left for a seam to lie on, and then nothing moves.
    @Test(arguments: [StandardPaper.a4, .letter, .a3], [CGFloat(0), 0.25, 0.5])
    func promisesADragOnlyWhereThePagesMove(paper: StandardPaper, margin: CGFloat) throws {
        var still = 0
        for strip in [CGFloat(0.25), 0.5, 1, 1.5, 3] {
            for side in stride(from: CGFloat(12), through: 48, by: 0.3) {
                for line in [CGFloat(0), 35] {
                    let settings = TileSettings(page: PageGeometry(paper: paper, marginInches: margin),
                                                minimumSliverInches: strip, gridOrigin: CGPoint(x: line, y: line))
                    let size = CGSize(width: side * 100, height: side * 125)
                    guard let cut = MapCut(mapSize: size, pixelsPerInch: 100, settings: settings) else { continue }
                    let travel = cut.trimTravel.size, slack = cut.plan.trimmedSlack
                    let moving = [(slack.width, travel.width), (slack.height, travel.height)]
                        .filter { $0.0 > 0 && $0.1 >= 1 }
                    if slack != .zero, moving.isEmpty { still += 1 }
                    let named = moving.map { String(format: "%.2f", max($0.0 / 100, 0.01)) }.joined(separator: " and ")
                    let verb = moving.count == 1 ? "edge loses" : "edges lose"
                    #expect(cut.dragHint?.hasSuffix(" \(verb) \(named)\u{A0}in.") ?? moving.isEmpty,
                            "\(strip) in strips, \(side) in, line at \(line): \(cut.dragHint ?? "no line")")
                }
            }
        }
        #expect(still > 0, "No example where nothing moves")
    }

    /// No map that prints without the grid is refused with it, or loses an edge without a word.
    @Test(arguments: [StandardPaper.a4, .letter, .a3], [CGFloat(0), 0.25])
    func neverRefusesOrKeepsQuiet(paper: StandardPaper, margin: CGFloat) throws {
        for side in stride(from: CGFloat(60), through: 120, by: 0.5) {
            let settings = TileSettings(page: PageGeometry(paper: paper, marginInches: margin), gridOrigin: .zero)
            let size = CGSize(width: side * 100, height: side * 100)
            let cut = MapCut(mapSize: size, pixelsPerInch: 100, settings: settings)
            let anywhere = TilePlanner.plan(mapSize: size, pixelsPerInch: 100, settings: settings.withoutGrid)
            #expect((cut == nil) == (anywhere == nil), "\(side) in")
            if let cut { #expect((cut.plan.trimmedSlack == .zero) == (cut.leftOff == nil), "\(side) in") }
        }
    }
}
