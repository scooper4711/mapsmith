import CoreGraphics
import Foundation

/// Why grid detection could not produce a spacing.
public enum GridDetectionError: Error, Equatable, CustomStringConvertible {
    case imageTooSmall
    case noGridFound(axis: String)
    case axesDisagree(horizontal: CGFloat, vertical: CGFloat)

    public var description: String {
        switch self {
        case .imageTooSmall:
            return "Grid detection failed: image too small"
        case .noGridFound(let axis):
            return "Grid detection failed: no regular \(axis) grid lines found"
        case let .axesDisagree(horizontal, vertical):
            return String(format: "Grid detection failed: column spacing %.1f px ≠ row spacing %.1f px",
                          horizontal, vertical)
        }
    }
}

/// Finds the grid-square spacing of a battle map.
///
/// Sums edge strength down every column and along every row, removes the slowly
/// varying background, and finds the repeat distance of the resulting profiles by
/// autocorrelation. Grid lines run the full length of the map, so they dominate
/// the profiles even when the art is busy.
public enum GridDetector {
    /// Longest side the image is reduced to before analysis.
    static let analysisSize = 2000
    /// Smallest spacing considered, in analysis pixels.
    static let minimumSpacing = 8
    /// How strong, against a longer repeat, the band at a half or a third of it must be to be the square: the same
    /// bar as for any shorter repeat.
    static let subSquareStrength = 0.85
    /// How strong, against the square's band, the band at twice the square must be. A grid repeats at every multiple
    /// of its square; the two edges of walls all of one thickness repeat at that thickness and hardly at twice it,
    /// however strongly (#82). Measured: grids 0.71 and up, The Sleeping Lantern's page 6 included; walls of one
    /// thickness 0.29 at most.
    static let secondRepeatStrength = 0.4
    /// Maximum relative difference between column and row spacing.
    static let axisTolerance = 0.02

    /// How one try at the grid reads the image: the most a single pixel step counts toward an edge profile, and the
    /// autocorrelation peak (relative to lag 0) needed on each axis to accept a grid.
    struct Attempt {
        let edgeCap: Int
        let minimumStrength: Double

        /// Texture and walls of mixed thickness repeat up to 0.24 on an axis without any grid line, and were taken for
        /// a grid at the old bar of 0.1 (#82). Grids reach 0.47 or more here: the sample Flip-Mats, the demo maps and
        /// the synthetic grids. A weaker grid still has the second try. Walls all of one thickness repeat as strongly
        /// as a grid: `secondRepeatStrength` tells them apart.
        static let normal = Attempt(edgeCap: .max, minimumStrength: 0.3)
        /// The second try, for faint lines between dark walls, where uncapped a few walls outweigh the whole grid.
        /// Capping isn't the first try because it also lifts faint lines drawn between the grid's to the grid's
        /// strength. It brings walls and texture up too, so it needs a stronger repeat: The Sleeping Lantern's
        /// page 6 reaches 0.32 on its weaker axis, false grids in texture and walls under 0.22.
        static let faintGrid = Attempt(edgeCap: 32, minimumStrength: 0.25)
    }

    /// Grid spacing in pixels of `image`.
    public static func spacing(in image: CGImage) throws -> CGFloat {
        let scale = min(1, CGFloat(analysisSize) / CGFloat(max(image.width, image.height)))
        let gray = try GrayImage(image: image, scale: scale)
        let attempt: Attempt, found: CGFloat
        do {
            (attempt, found) = (.normal, try spacing(of: gray, attempt: .normal))
        } catch {
            guard let faintGrid = try? spacing(of: gray, attempt: .faintGrid) else { throw error }
            (attempt, found) = (.faintGrid, faintGrid)
        }
        return wholePixelSquare(in: image, scale: scale, found: found, attempt: attempt) ?? found / scale
    }

    /// The square, in image pixels, when `found` (analysis pixels at `scale`) is two or three of them. Thin lines at
    /// a square of 64.5 analysis pixels repeat exactly only every second square, and their square stays under
    /// `subSquareStrength` (#78). Read again at a size where a half or a third of `found` is a whole number of
    /// pixels, a grid's square repeats at full strength, and lines drawn between a grid's lines still don't.
    static func wholePixelSquare(in image: CGImage, scale: CGFloat, found: CGFloat, attempt: Attempt) -> CGFloat? {
        for divisor in [3, 2] {
            let square = found / CGFloat(divisor)
            let whole = square.rounded(.down)
            guard whole >= CGFloat(minimumSpacing), square - whole >= 0.1, square - whole <= 0.9 else { continue }
            let rescaled = scale * whole / square
            guard let gray = try? GrayImage(image: image, scale: rescaled),
                  let again = try? spacing(of: gray, attempt: attempt),
                  abs(again - whole) <= whole * axisTolerance
            else { continue }
            return again / rescaled
        }
        return nil
    }

    /// Where a grid of `spacing` pixels lies in `image`: the distance of a column line from the left edge and of a
    /// row line from the top, each less than `spacing`.
    public static func origin(in image: CGImage, spacing: CGFloat) throws -> CGPoint {
        let scale = min(1, CGFloat(analysisSize) / CGFloat(max(image.width, image.height)))
        let gray = try GrayImage(image: image, scale: scale)
        let period = spacing * scale
        let cap = Attempt.faintGrid.edgeCap
        return CGPoint(x: phase(of: gray.columnEdgeProfile(cap: cap), period: period) / scale,
                       y: phase(of: gray.rowEdgeProfile(cap: cap), period: period) / scale)
    }

    /// Grid spacing of `gray` in analysis pixels, read as `attempt` says.
    static func spacing(of gray: GrayImage, attempt: Attempt) throws -> CGFloat {
        let bar = attempt.minimumStrength
        let columnSpacing = try period(of: gray.columnEdgeProfile(cap: attempt.edgeCap), axis: "vertical",
                                       minimumStrength: bar)
        let rowSpacing = try period(of: gray.rowEdgeProfile(cap: attempt.edgeCap), axis: "horizontal",
                                    minimumStrength: bar)
        guard abs(columnSpacing - rowSpacing) / max(columnSpacing, rowSpacing) <= axisTolerance else {
            let scale = gray.scale
            throw GridDetectionError.axesDisagree(horizontal: columnSpacing / scale, vertical: rowSpacing / scale)
        }
        return (columnSpacing + rowSpacing) / 2
    }

    /// Dominant repeat distance of `profile`, refined to sub-pixel precision; there must be a repeat at least
    /// `minimumStrength` strong. The axis only names the error.
    static func period(of profile: [Double], axis: String,
                       minimumStrength: Double = Attempt.normal.minimumStrength) throws -> CGFloat {
        let signal = highPass(profile, radius: 8)
        let correlation = autocorrelation(signal, maximumLag: signal.count / 2)
        let searchLimit = signal.count / 4  // require at least four repeats
        guard searchLimit > minimumSpacing else { throw GridDetectionError.imageTooSmall }

        let peaks = localMaxima(correlation, in: minimumSpacing...searchLimit)
        guard let strongest = peaks.map({ correlation[$0] }).max(), strongest >= minimumStrength,
              let candidate = peaks.first(where: { correlation[$0] >= strongest * 0.85 })
        else { throw GridDetectionError.noGridFound(axis: axis) }

        let fundamental = trueSquare(of: candidate, peaks: peaks, correlation: correlation)
        guard repeatsAgain(fundamental, correlation: correlation) else {
            throw GridDetectionError.noGridFound(axis: axis)
        }
        return refine(fundamental: fundamental, correlation: correlation)
    }

    /// The square that `lag` is a multiple of, when it is one. A grid line lands on whole analysis pixels, so at a
    /// fractional spacing thin lines repeat their exact pattern only every two or three squares, and that repeat
    /// outscores the square, whose own peak is split over two lags (#76). A half or a third of the lag whose band
    /// (a peak and its neighbors) is nearly as strong as the lag's is the square; lines drawn between a grid's
    /// lines, solid or dashed, stay well below that.
    static func trueSquare(of lag: Int, peaks: [Int], correlation: [Double]) -> Int {
        for divisor in [3, 2] {
            let target = Double(lag) / Double(divisor)
            let near = peaks.filter { abs(Double($0) - target) <= 1.5 && $0 >= minimumSpacing }
            if let peak = near.max(by: { band(correlation, at: $0) < band(correlation, at: $1) }),
               band(correlation, at: peak) >= band(correlation, at: lag) * subSquareStrength {
                return peak
            }
        }
        return lag
    }

    /// Whether the repeat at `lag` comes back at twice the distance, as a grid's does. The search stops at a quarter of
    /// the profile and the correlation runs to half of it, so twice the lag is always there.
    static func repeatsAgain(_ lag: Int, correlation: [Double]) -> Bool {
        band(correlation, at: 2 * lag) >= band(correlation, at: lag) * secondRepeatStrength
    }

    /// The correlation at `lag` and its two neighbors: a square at a fractional spacing spreads its peak over two
    /// lags.
    static func band(_ correlation: [Double], at lag: Int) -> Double {
        (max(1, lag - 1)...min(correlation.count - 1, lag + 1)).reduce(0) { $0 + max(0, correlation[$1]) }
    }

    /// Where in each repeat of `period` the edges of `profile` gather most: each edge is folded into one of a
    /// period's whole pixels, and the busiest is the lines' offset. Zero for a period under a pixel or longer than
    /// the profile, which has no line to line up with (and a typed scale can be any size).
    static func phase(of profile: [Double], period: CGFloat) -> CGFloat {
        guard period.isFinite, period >= 1, period < CGFloat(profile.count) else { return 0 }
        let binCount = max(1, Int(period.rounded()))
        var bins = [Double](repeating: 0, count: binCount)
        for (index, value) in highPass(profile, radius: 8).enumerated() where value > 0 {
            // The edge at `index` lies between pixels `index` and `index + 1`.
            let position = (CGFloat(index) + 1).truncatingRemainder(dividingBy: period)
            bins[min(binCount - 1, Int(position / period * CGFloat(binCount)))] += value
        }
        let busiest = bins.indices.max { bins[$0] < bins[$1] } ?? 0
        return (CGFloat(busiest) + 0.5) * period / CGFloat(binCount)
    }

    /// Improve precision by locating the farthest clear multiple of the fundamental lag. The fundamental is a whole
    /// lag, so it steps out by doubling, each step predicted from the last: predicted from the whole lag alone, the
    /// farthest multiple of a square of 34.5 lags misses its window (#78).
    static func refine(fundamental: Int, correlation: [Double]) -> CGFloat {
        let farthest = max(1, (correlation.count - 1 - fundamental / 2) / fundamental)
        var spacing = CGFloat(fundamental)
        var multiple = 1
        while multiple < farthest {
            multiple = min(farthest, multiple * 2)
            spacing = peak(near: spacing * CGFloat(multiple), window: max(1, fundamental / 4),
                           correlation: correlation) / CGFloat(multiple)
        }
        return farthest == 1 ? peak(near: spacing, window: max(1, fundamental / 4), correlation: correlation) : spacing
    }

    /// The sub-lag position of the highest correlation within `window` lags of `expected`.
    static func peak(near expected: CGFloat, window: Int, correlation: [Double]) -> CGFloat {
        let center = Int(expected.rounded())
        let range = max(1, center - window)...min(correlation.count - 2, center + window)
        let peak = range.max { correlation[$0] < correlation[$1] } ?? center
        return CGFloat(peak) + parabolicOffset(correlation, at: peak)
    }

    static func highPass(_ values: [Double], radius: Int) -> [Double] {
        var prefix = [0.0]
        prefix.reserveCapacity(values.count + 1)
        for value in values { prefix.append(prefix[prefix.count - 1] + value) }
        return values.indices.map { index in
            let low = max(0, index - radius), high = min(values.count, index + radius + 1)
            return values[index] - (prefix[high] - prefix[low]) / Double(high - low)
        }
    }

    static func autocorrelation(_ values: [Double], maximumLag: Int) -> [Double] {
        let zeroLag = values.reduce(0) { $0 + $1 * $1 }
        guard zeroLag > 0 else { return [Double](repeating: 0, count: maximumLag + 1) }
        return (0...maximumLag).map { lag in
            var sum = 0.0
            for index in 0..<(values.count - lag) { sum += values[index] * values[index + lag] }
            return sum / zeroLag
        }
    }

    static func localMaxima(_ values: [Double], in range: ClosedRange<Int>) -> [Int] {
        range.filter { $0 > 0 && $0 < values.count - 1 && values[$0] > values[$0 - 1] && values[$0] >= values[$0 + 1] }
    }

    static func parabolicOffset(_ values: [Double], at index: Int) -> CGFloat {
        guard index > 0, index < values.count - 1 else { return 0 }
        let left = values[index - 1], center = values[index], right = values[index + 1]
        let denominator = left - 2 * center + right
        return denominator == 0 ? 0 : CGFloat(0.5 * (left - right) / denominator)
    }
}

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
