import CoreGraphics

/// A part of the printed map to cut from its full image, as large as the screen can show.
public struct SharpRequest: Equatable, @unchecked Sendable {
    let image: CGImage
    let rotated: Bool
    /// The part of the map as it is shown, in fractions of its width and height.
    let part: CGRect
    /// The part's size on the screen, in pixels.
    let pixels: CGSize

    /// `rotated` when the map is shown turned 90° clockwise; `image` never is.
    public init(image: CGImage, rotated: Bool, part: CGRect, pixels: CGSize) {
        self.image = image
        self.rotated = rotated
        self.part = part
        self.pixels = pixels
    }

    /// Compares the images themselves: one of the same size could be another map.
    public static func == (one: SharpRequest, other: SharpRequest) -> Bool {
        one.showsSameMap(as: other) && one.part == other.part && one.pixels == other.pixels
    }

    func showsSameMap(as other: SharpRequest) -> Bool { image === other.image && rotated == other.rotated }

    /// Cuts the part out, no larger than the screen needs. Slow for a large map, so not for the main thread.
    public func cut() throws -> SharpCut {
        let size = CGSize(width: image.width, height: image.height)
        let source = MapCrop(unturned(part).applying(CGAffineTransform(scaleX: size.width, y: size.height)),
                             imageSize: size).rect
        let shown = turned(CGRect(x: source.minX / size.width, y: source.minY / size.height,
                                  width: source.width / size.width, height: source.height / size.height))
        let screen = rotated ? CGSize(width: pixels.height, height: pixels.width) : pixels
        let factor = min(1, max(screen.width / source.width, screen.height / source.height))
        let drawn = try Self.draw(try MapCrop(source, imageSize: size).image(from: image),
                                  width: max(1, Int((source.width * factor).rounded())),
                                  height: max(1, Int((source.height * factor).rounded())))
        return SharpCut(request: self, image: rotated ? try TileExporter.rotatedClockwise(drawn) : drawn, part: shown)
    }

    /// Fractions of the map as shown, in the image that isn't turned.
    private func unturned(_ part: CGRect) -> CGRect {
        guard rotated else { return part }
        return CGRect(x: part.minY, y: 1 - part.maxX, width: part.height, height: part.width)
    }

    private func turned(_ part: CGRect) -> CGRect {
        guard rotated else { return part }
        return CGRect(x: 1 - part.maxY, y: part.minX, width: part.height, height: part.width)
    }

    private static func draw(_ image: CGImage, width: Int, height: Int) throws -> CGImage {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw TileExportError.imageProcessingFailed("enlarging the map") }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let drawn = context.makeImage() else {
            throw TileExportError.imageProcessingFailed("enlarging the map")
        }
        return drawn
    }
}

/// A part of the map cut from the full image.
public struct SharpCut: @unchecked Sendable {
    let request: SharpRequest
    public let image: CGImage
    /// Where it lies on the map as shown, in fractions: the request's part, out to whole pixels.
    public let part: CGRect
}

/// The newest cut of the map on the screen. Cuts take time, so one can arrive after the user moved on.
public struct NewestCut {
    public private(set) var shown: SharpCut?
    private var wanted: SharpRequest?

    public init() {}

    /// Asks for another part; nil for the whole map. An older cut stays while it still lies on the same map.
    public mutating func want(_ request: SharpRequest?) {
        wanted = request
        if let shown, request?.showsSameMap(as: shown.request) != true { self.shown = nil }
    }

    /// Takes a finished cut, unless something else is wanted by now.
    public mutating func finish(_ cut: SharpCut) {
        if cut.request == wanted { shown = cut }
    }
}

/// Lets one cut run at a time: each reads the whole map again, and a large one takes hundreds of megabytes.
@MainActor
public final class CutQueue {
    private var running: Task<SharpCut?, Never>?

    public init() {}

    /// Runs `work` once the cut before it has ended; nil when the calling task was canceled by then. Work that has
    /// started can't be stopped, so the newest of several waiting tasks is the only one that isn't canceled.
    public func run(_ work: @escaping @Sendable () -> SharpCut?) async -> SharpCut? {
        while let before = running {
            _ = await before.value
            if running == before { running = nil }
        }
        guard !Task.isCancelled else { return nil }
        let cutting = Task.detached(priority: .userInitiated, operation: work)
        running = cutting
        return await cutting.value
    }
}
