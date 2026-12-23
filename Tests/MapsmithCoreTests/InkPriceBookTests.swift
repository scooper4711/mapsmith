import Foundation
import Testing
@testable import MapsmithCore

@MainActor @Suite struct InkPriceBookTests {
    @Test func aPrinterWithoutSavedPricesHasNone() {
        let book = InkPriceBook(storage: MemoryStorage())
        #expect(book.savedSet(for: "Nick Canon") == nil)
        #expect(book.completeSet(for: "Nick Canon") == nil)
    }

    @Test func savedPricesAreKeptPerPrinterAcrossLaunches() {
        let storage = MemoryStorage()
        InkPriceBook(storage: storage).save(InkSetTests.canonXL, for: "Nick Canon")

        let relaunched = InkPriceBook(storage: storage)
        #expect(relaunched.savedSet(for: "Nick Canon") == InkSetTests.canonXL)
        #expect(relaunched.completeSet(for: "Nick Canon") == InkSetTests.canonXL)
        #expect(relaunched.savedSet(for: "Xerox") == nil)
    }

    @Test func anIncompleteSetIsSavedButNotUsedForEstimates() {
        let book = InkPriceBook(storage: MemoryStorage())
        book.save(InkSet.defaults(from: []), for: "Nick Canon")
        #expect(book.savedSet(for: "Nick Canon") != nil)
        #expect(book.completeSet(for: "Nick Canon") == nil)
    }
}

/// Ink sets kept in memory only.
private final class MemoryStorage: InkPriceStorage {
    private var values: [String: Any] = [:]

    func data(forKey defaultName: String) -> Data? {
        values[defaultName] as? Data
    }

    func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
    }
}
