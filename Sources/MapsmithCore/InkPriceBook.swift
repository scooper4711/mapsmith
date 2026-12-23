import Foundation
import Observation

/// Where the ink sets are kept: `UserDefaults` in the app. The requirements are the `UserDefaults` methods the book
/// calls, so it conforms as it is. Tests keep theirs in memory, since every `UserDefaults` suite leaves a file in
/// `~/Library/Preferences` that nothing deletes.
public protocol InkPriceStorage: AnyObject {
    func data(forKey defaultName: String) -> Data?
    func set(_ value: Any?, forKey defaultName: String)
}

extension UserDefaults: InkPriceStorage {}

/// The ink sets the user has entered, one per printer, kept in `UserDefaults`.
@MainActor @Observable
public final class InkPriceBook {
    static let keyPrefix = "inkSet."

    @ObservationIgnored private let storage: any InkPriceStorage
    /// Bumped on every save, so views reading a set update when it changes.
    private var revision = 0

    public init(storage: any InkPriceStorage = UserDefaults.standard) {
        self.storage = storage
    }

    /// The printer's saved ink set, if the user has entered one.
    public func savedSet(for printer: String) -> InkSet? {
        _ = revision
        guard let data = storage.data(forKey: Self.keyPrefix + printer) else { return nil }
        return try? JSONDecoder().decode(InkSet.self, from: data)
    }

    /// The printer's saved set when it is complete enough to price a map.
    public func completeSet(for printer: String) -> InkSet? {
        savedSet(for: printer).flatMap { $0.isComplete ? $0 : nil }
    }

    public func save(_ set: InkSet, for printer: String) {
        guard let data = try? JSONEncoder().encode(set) else { return }
        storage.set(data, forKey: Self.keyPrefix + printer)
        revision += 1
    }
}
