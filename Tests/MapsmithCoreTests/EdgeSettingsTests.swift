import TablesideShared
import Testing
@testable import MapsmithCore

@MainActor @Suite struct EdgeSettingsTests {
    private let storage = InMemorySettingsStorage()

    @Test func startsWithTheDefaultsAndStoresNothing() {
        let edges = EdgeSettings(storage: storage)
        #expect(edges.skipStripsUnder == 1.5 && edges.cutsAlongGrid)
        #expect(storage.object(forKey: EdgeSettings.Key.skipStripsUnder) == nil)
        #expect(storage.object(forKey: EdgeSettings.Key.cutsAlongGrid) == nil)
    }

    @Test func remembersEachChoiceByItself() {
        EdgeSettings(storage: storage).cutsAlongGrid = false
        #expect(!EdgeSettings(storage: storage).cutsAlongGrid)
        #expect(storage.object(forKey: EdgeSettings.Key.skipStripsUnder) == nil, "A later default still reaches it")
        EdgeSettings(storage: storage).skipStripsUnder = 0
        #expect(EdgeSettings(storage: storage).skipStripsUnder == 0)
        EdgeSettings(storage: storage).cutsAlongGrid = true
        #expect(EdgeSettings(storage: storage).cutsAlongGrid)
    }

    @Test(arguments: ["-1", "101", "nan", "inf", "wide", ""])
    func aStripItCannotUseReadsAsTheDefault(stored: String) {
        storage.set(stored, forKey: EdgeSettings.Key.skipStripsUnder)
        #expect(EdgeSettings(storage: storage).skipStripsUnder == 1.5)
        #expect(storage.string(forKey: EdgeSettings.Key.skipStripsUnder) == stored, "Reading changes nothing")
    }

    /// Such as a choice of three from a later version.
    @Test(arguments: ["2", "-1", "perSquare", ""])
    func aChoiceItDoesNotKnowReadsAsOn(stored: String) {
        storage.set(stored, forKey: EdgeSettings.Key.cutsAlongGrid)
        #expect(EdgeSettings(storage: storage).cutsAlongGrid)
    }

    @Test func aLaunchArgumentIsText() {
        storage.set("0", forKey: EdgeSettings.Key.cutsAlongGrid)
        storage.set("0.75", forKey: EdgeSettings.Key.skipStripsUnder)
        let edges = EdgeSettings(storage: storage)
        #expect(!edges.cutsAlongGrid && edges.skipStripsUnder == 0.75)
    }
}
