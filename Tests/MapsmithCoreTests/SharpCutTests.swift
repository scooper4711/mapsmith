import CoreGraphics
import Foundation
import Synchronization
import Testing
@testable import MapsmithCore

@Suite struct SharpCutTests {
    /// 40 by 20 squares of 10 px, each with a gray of its own, so a cut shows which part it holds.
    private func map() throws -> CGImage {
        let context = TestSupport.bitmapContext(width: 400, height: 200)
        for row in 0..<20 {
            for column in 0..<40 {
                context.setFillColor(CGColor(srgbRed: CGFloat(column) / 40, green: CGFloat(row) / 20, blue: 0,
                                             alpha: 1))
                context.fill(CGRect(x: column * 10, y: 200 - (row + 1) * 10, width: 10, height: 10))
            }
        }
        return try #require(context.makeImage())
    }

    /// The image's red, green and blue bytes, row by row.
    private func pixels(_ image: CGImage) throws -> [UInt8] {
        let context = TestSupport.bitmapContext(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let copy = try #require(context.makeImage())
        return [UInt8](try #require(copy.dataProvider?.data) as Data)
    }

    private func request(_ image: CGImage, rotated: Bool = false, part: CGRect,
                         pixels: CGSize = CGSize(width: 4000, height: 4000)) -> SharpRequest {
        SharpRequest(image: image, rotated: rotated, part: part, pixels: pixels)
    }

    @Test func cutsTheFullImagesOwnPixels() throws {
        let map = try map()
        let cut = try request(map, part: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25)).cut()
        let expected = try #require(map.cropping(to: CGRect(x: 100, y: 100, width: 200, height: 50)))
        #expect(cut.part == CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25))
        #expect(try pixels(cut.image) == pixels(expected))
    }

    /// On a turned page the part is the turned map's.
    @Test func cutsATurnedMapWhereItIsShown() throws {
        let map = try map()
        let cut = try request(map, rotated: true, part: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25)).cut()
        let turned = try TileExporter.rotatedClockwise(map)
        let expected = try #require(turned.cropping(to: CGRect(x: 50, y: 200, width: 100, height: 100)))
        #expect(cut.part == CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25))
        #expect(try pixels(cut.image) == pixels(expected))
    }

    /// A part between two pixels takes both, and says where they lie.
    @Test func growsToWholePixels() throws {
        let cut = try request(try map(), part: CGRect(x: 0.25125, y: 0.5, width: 0.5, height: 0.25)).cut()
        #expect(cut.part == CGRect(x: 0.25, y: 0.5, width: 0.5025, height: 0.25))
    }

    @Test func isNoLargerThanTheScreenNeeds() throws {
        let cut = try request(try map(), part: CGRect(x: 0, y: 0, width: 1, height: 1),
                              pixels: CGSize(width: 100, height: 50)).cut()
        #expect(cut.image.width == 100 && cut.image.height == 50)
    }

    @Test func aLateCutDoesNotReplaceANewerOne() throws {
        let map = try map()
        let older = request(map, part: CGRect(x: 0, y: 0, width: 0.5, height: 0.5))
        let newer = request(map, part: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5))
        var newest = NewestCut()
        newest.want(older)
        newest.want(newer)
        newest.finish(try newer.cut())
        newest.finish(try older.cut())
        #expect(newest.shown?.part == CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5))
    }

    /// Another map, even of the same size, never shows a cut of the one before.
    @Test func aCutOfAnotherMapIsDropped() throws {
        let part = CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        let first = request(try map(), part: part), second = request(try map(), part: part)
        var newest = NewestCut()
        newest.want(first)
        newest.finish(try first.cut())
        #expect(newest.shown != nil)
        newest.want(second)
        #expect(newest.shown == nil)
        newest.finish(try first.cut())
        #expect(newest.shown == nil)
    }

    @Test func aCutOfTheSameMapStaysWhileItMoves() throws {
        let map = try map()
        let first = request(map, part: CGRect(x: 0, y: 0, width: 0.5, height: 0.5))
        var newest = NewestCut()
        newest.want(first)
        newest.finish(try first.cut())
        newest.want(request(map, part: CGRect(x: 0.1, y: 0, width: 0.5, height: 0.5)))
        #expect(newest.shown != nil)
        newest.want(nil)
        #expect(newest.shown == nil)
    }

    /// Moving on in short steps: the cut that runs ends first, the ones in between never start.
    @MainActor @Test func onlyOneCutRunsAtATime() async throws {
        let cut = try request(try map(), part: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)).cut()
        let queue = CutQueue(), log = CutLog(), gate = DispatchSemaphore(value: 0)
        let first = Task { await queue.run { log.start("first"); gate.wait(); log.end("first"); return cut } }
        while log.entries.isEmpty { await Task.yield() }
        let between = Task { await queue.run { log.start("between"); return cut } }
        await Task.yield()
        between.cancel()
        let last = Task { await queue.run { log.start("last"); log.end("last"); return cut } }
        await Task.yield()
        #expect(log.entries == ["first starts"])
        gate.signal()
        let results = await [first.value != nil, between.value != nil, last.value != nil]
        #expect(results == [true, false, true])
        #expect(log.entries == ["first starts", "first ends", "last starts", "last ends"])
    }
}

/// What the cuts did, in order.
private final class CutLog: Sendable {
    private let log = Mutex<[String]>([])

    var entries: [String] { log.withLock { $0 } }

    func start(_ name: String) { log.withLock { $0.append("\(name) starts") } }
    func end(_ name: String) { log.withLock { $0.append("\(name) ends") } }
}
