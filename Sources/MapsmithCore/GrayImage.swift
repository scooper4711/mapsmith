import CoreGraphics

/// An 8-bit grayscale copy of an image, for analysis.
struct GrayImage {
    let width: Int
    let height: Int
    let pixels: [UInt8]
    /// This copy's size against the original image's.
    let scale: CGFloat

    init(image: CGImage, scale: CGFloat) throws {
        self.scale = scale
        width = max(1, Int(CGFloat(image.width) * scale))
        height = max(1, Int(CGFloat(image.height) * scale))
        guard width > 2 * GridDetector.minimumSpacing, height > 2 * GridDetector.minimumSpacing else {
            throw GridDetectionError.imageTooSmall
        }
        var buffer = [UInt8](repeating: 0, count: width * height)
        let (pixelWidth, pixelHeight) = (width, height)
        buffer.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: pixelWidth, height: pixelHeight,
                                    bitsPerComponent: 8, bytesPerRow: pixelWidth, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.interpolationQuality = .high
            context?.draw(image, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        }
        pixels = buffer
    }

    /// Horizontal edge strength summed down each column (peaks at vertical grid lines).
    func columnEdgeProfile(cap: Int = .max) -> [Double] {
        var profile = [Double](repeating: 0, count: width - 1)
        for y in 0..<height {
            let row = y * width
            for x in 0..<(width - 1) {
                profile[x] += Double(Self.edge(pixels[row + x], pixels[row + x + 1], cap: cap))
            }
        }
        return profile
    }

    /// Vertical edge strength summed along each row (peaks at horizontal grid lines).
    func rowEdgeProfile(cap: Int = .max) -> [Double] {
        (0..<(height - 1)).map { y in
            let row = y * width, next = row + width
            var sum = 0
            for x in 0..<width { sum += Self.edge(pixels[row + x], pixels[next + x], cap: cap) }
            return Double(sum)
        }
    }

    /// Edge strength between two neighboring pixels, at most `cap`.
    static func edge(_ first: UInt8, _ second: UInt8, cap: Int) -> Int {
        min(cap, abs(Int(second) - Int(first)))
    }
}
