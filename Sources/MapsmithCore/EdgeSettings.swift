import Foundation
import Observation
import TablesideShared

/// The user's choices for the pages' edges. Each is stored only once the user has changed it, so a later version's
/// default reaches everybody else. A stored value this version can't use reads as the default.
@MainActor @Observable
public final class EdgeSettings {
    enum Key {
        static let skipStripsUnder = "SkipStripsUnderInches"
        static let cutsAlongGrid = "CutPagesAlongGrid"
    }

    @ObservationIgnored private let storage: any SettingsStorage

    /// Edge strips that hold less map than this are trimmed.
    public var skipStripsUnder: Double { didSet { storage.set(skipStripsUnder, forKey: Key.skipStripsUnder) } }
    /// Whether pages meet on the lines of a map's grid, where one was found.
    public var cutsAlongGrid: Bool { didSet { storage.set(cutsAlongGrid, forKey: Key.cutsAlongGrid) } }

    public init(storage: any SettingsStorage = UserDefaultsStorage.standard) {
        self.storage = storage
        skipStripsUnder = Self.number(in: storage, forKey: Key.skipStripsUnder)
            .flatMap { TileSettings.minimumSliverRange.contains($0) ? $0 : nil }
            ?? Double(TileSettings.standardMinimumSliverInches)
        // On unless it was switched off: only a stored 0 says that.
        cutsAlongGrid = Self.number(in: storage, forKey: Key.cutsAlongGrid) != 0
    }

    /// A stored number, also one given as text, as a launch argument is.
    private static func number(in storage: any SettingsStorage, forKey key: String) -> Double? {
        let value = storage.object(forKey: key)
        return (value as? NSNumber)?.doubleValue ?? (value as? String).flatMap(Double.init)
    }
}
