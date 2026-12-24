import TablesideShared
import Testing
@testable import MapsmithCore

@MainActor @Suite struct InkPriceBookTests {
    @Test func aPrinterWithoutSavedPricesHasNone() {
        let book = InkPriceBook(storage: InMemorySettingsStorage())
        #expect(book.savedSet(for: "Nick Canon") == nil)
        #expect(book.completeSet(for: "Nick Canon") == nil)
    }

    @Test func savedPricesAreKeptPerPrinterAcrossLaunches() {
        let storage = InMemorySettingsStorage()
        InkPriceBook(storage: storage).save(InkSetTests.canonXL, for: "Nick Canon")

        let relaunched = InkPriceBook(storage: storage)
        #expect(relaunched.savedSet(for: "Nick Canon") == InkSetTests.canonXL)
        #expect(relaunched.completeSet(for: "Nick Canon") == InkSetTests.canonXL)
        #expect(relaunched.savedSet(for: "Xerox") == nil)
    }

    @Test func anIncompleteSetIsSavedButNotUsedForEstimates() {
        let book = InkPriceBook(storage: InMemorySettingsStorage())
        book.save(InkSet.defaults(from: []), for: "Nick Canon")
        #expect(book.savedSet(for: "Nick Canon") != nil)
        #expect(book.completeSet(for: "Nick Canon") == nil)
    }
}
