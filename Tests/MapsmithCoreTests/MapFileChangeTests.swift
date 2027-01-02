import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import MapsmithCore

/// The pages are made from the map that was opened, whatever happens to its file afterward (#136). Nothing draws the
/// map before its file changes: a drawn map may stay in memory, until the system needs the room, and hide the fault.
@Suite struct MapFileChangeTests {
    enum Change: CaseIterable { case newFile, writtenInPlace, movedOver, deleted }

    @Test(arguments: [UTType.png, .jpeg], Change.allCases)
    func thePagesHoldTheOpenedMap(type: UTType, change: Change) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "Map")
        try mapFile(spacing: 100, type).write(to: file)

        let map = try MapLoader.load(.imageFile(file)).image
        try make(change, to: file, with: mapFile(spacing: 140, type))

        #expect(abs(try squareOnTheFirstPage(of: map, pixelsPerInch: 100) - 1) < 0.01)
    }

    private func make(_ change: Change, to file: URL, with replacement: Data) throws {
        switch change {
        case .newFile:
            try FileManager.default.removeItem(at: file)
            try replacement.write(to: file)
        case .writtenInPlace:
            let handle = try FileHandle(forWritingTo: file)
            try handle.truncate(atOffset: 0)
            try handle.write(contentsOf: replacement)
            try handle.close()
        case .movedOver:
            let other = file.appendingPathExtension("new")
            try replacement.write(to: other)
            try #require(rename(other.path, file.path) == 0)
        case .deleted:
            try FileManager.default.removeItem(at: file)
        }
    }

    /// The printed size of a square in inches, measured on the exported page.
    private func squareOnTheFirstPage(of map: CGImage, pixelsPerInch: CGFloat) throws -> CGFloat {
        let settings = TileSettings(page: TestSupport.letterPage)
        let plan = try TestSupport.plan(mapSize: CGSize(width: map.width, height: map.height),
                                        pixelsPerInch: pixelsPerInch, settings: settings)
        let pages = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: pages) }
        try TileExporter.pdfData(map: map, plan: plan, page: settings.page).write(to: pages)
        let page = try MapLoader.load(try #require(MapItem.items(in: pages).first).source)
        return try GridDetector.spacing(in: page.image) / #require(page.fallbackPixelsPerInch)
    }

    private func mapFile(spacing: CGFloat, _ type: UTType) throws -> Data {
        let image = TestSupport.gridImage(width: 2000, height: 2600, spacing: spacing, lineWidth: 3, noise: true)
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
