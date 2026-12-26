import Foundation
import Testing
@testable import MapsmithCore

@Suite("What is typed in a number field stays until typing ends (#115)")
struct NumberEntryTests {
    private let decimals = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))
        .locale(Locale(identifier: "nb_NO"))
    private let kroner = Decimal.FormatStyle.Currency(code: "NOK").locale(Locale(identifier: "nb_NO"))

    @Test("An older number that comes back while keys arrive doesn't replace the typed text")
    func anOldNumberComesBackLate() {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = "0"
        #expect(margin.takeTyped() == .use(0))
        margin.text = "0,37"
        #expect(margin.takeTyped() == .use(0.37))
        margin.show(0)
        #expect(margin.text == "0,37")
        margin.text = "0,375"
        #expect(margin.takeTyped() == .use(0.375))
        margin.show(0.37)
        margin.show(0.375)
        #expect(margin.text == "0,375")
        margin.finish(over: 0.375)
        #expect(margin.text == "0,375")
    }

    @Test("Numbers that never come back one by one are done with once a later one does")
    func skippedNumbers() {
        var scale = NumberEntry(nil, format: decimals)
        for text in ["1", "14", "147"] {
            scale.text = text
            _ = scale.takeTyped()
        }
        scale.show(147)
        scale.show(14)
        #expect(scale.text == "14", "14 is set elsewhere now, so it shows")
    }

    @Test("A number that can't be used asks for nothing, and the one in use shows when typing ends (#119)",
          arguments: [(nil, ""), (85.5, "85,5")] as [(Double?, String)])
    func aNumberThatCannotBeUsed(inUse: Double?, shown: String) {
        var scale = NumberEntry(inUse, format: decimals, accepts: { $0 > 0 })
        scale.text = "0"
        #expect(scale.takeTyped() == .none)
        #expect(scale.text == "0", "Typing goes on, maybe to 0,5")
        scale.finish(over: inUse)
        #expect(scale.text == shown)
    }

    @Test("A number that starts with an unusable one is used once it can be")
    func aNumberThatStartsWithZero() {
        var scale = NumberEntry(nil, format: decimals, accepts: { $0 > 0 })
        scale.text = "0"
        #expect(scale.takeTyped() == .none)
        scale.text = "0,5"
        #expect(scale.takeTyped() == .use(0.5))
        scale.finish(over: 0.5)
        #expect(scale.text == "0,5")
    }

    @Test("A number that comes back with a rounding error is still the typed one")
    func roundingError() {
        var squares = NumberEntry(nil, format: decimals)
        squares.text = "30"
        #expect(squares.takeTyped() == .use(30))
        squares.text = "30,"
        squares.show(30.000_000_000_000_004)
        #expect(squares.text == "30,")
    }

    @Test("A number set elsewhere replaces the text, also while someone types")
    func setElsewhere() {
        var scale = NumberEntry(nil, format: decimals)
        scale.text = "85"
        #expect(scale.takeTyped() == .use(85))
        scale.show(85)
        scale.show(nil)
        #expect(scale.text.isEmpty)
        #expect(scale.takeTyped() == .none)
    }

    @Test("Typing a number and then the first one again asks for the first one", arguments: [0.3, 0.0])
    func changedBack(drawn: Double) {
        var margin = NumberEntry(0, format: decimals)
        margin.text = "0,3"
        #expect(margin.takeTyped() == .use(0.3))
        if drawn == 0.3 { margin.show(0.3) }
        margin.text = "0"
        #expect(margin.takeTyped() == .use(0))
        margin.finish(over: drawn)
        #expect(margin.text == "0")
    }

    @Test("Emptying a field that was empty before typing takes the typed number back")
    func emptiedAgain() {
        var scale = NumberEntry(nil, format: decimals)
        scale.text = "85"
        #expect(scale.takeTyped() == .use(85))
        scale.show(85)
        scale.text = ""
        #expect(scale.takeTyped() == .use(nil))
        scale.finish(over: 85)
        scale.show(nil)
        #expect(scale.text.isEmpty)
        #expect(scale.takeTyped() == .none)
    }

    @Test("Once typing ended, a number set elsewhere shows even when it was typed before")
    func setElsewhereAfterTyping() {
        var margin = NumberEntry(0, format: decimals)
        for text in ["0,3", "0"] {
            margin.text = text
            _ = margin.takeTyped()
        }
        margin.finish(over: 0)
        margin.show(0.3)
        #expect(margin.text == "0,3")
    }

    @Test("Focus passing through a field changes nothing, even when the field shows a rounded number")
    func untouched() {
        var squares = NumberEntry(25.694_117, format: decimals)
        #expect(squares.takeTyped() == .none)
        squares.finish(over: 25.694_117)
        #expect(squares.text == "25,694")
        squares.text = "25,694"
        #expect(squares.takeTyped() == .none)
    }

    @Test("An emptied field asks for no number, and shows the value again if that is refused")
    func emptied() {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = ""
        #expect(margin.takeTyped() == .use(nil))
        margin.finish(over: 0.25)
        #expect(margin.text == "0,25")
    }

    @Test("After a refused number the next one typed is asked for, the old one too", arguments: ["0,25", "0,3"])
    func typedAfterRefusal(next: String) throws {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = ""
        #expect(margin.takeTyped() == .use(nil))
        margin.text = next
        #expect(try margin.takeTyped() == .use(decimals.parseStrategy.parse(next)))
        margin.finish(over: 0.25)
        #expect(margin.text == next)
    }

    @Test("A digit deleted and typed again is used")
    func digitTypedAgain() {
        var pages = NumberEntry(12, format: decimals)
        pages.text = "1"
        #expect(pages.takeTyped() == .use(1))
        pages.show(1)
        pages.text = "12"
        #expect(pages.takeTyped() == .use(12))
    }

    @Test("Text that is no number asks for nothing and gives way to the value")
    func noNumber() {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = "abc"
        #expect(margin.takeTyped() == .none)
        margin.finish(over: 0.25)
        #expect(margin.text == "0,25")
    }

    @Test("A price typed without its currency is written out with it at the end")
    func price() {
        var price = NumberEntry(Decimal(0), format: kroner)
        price.text = "12499"
        #expect(price.takeTyped() == .use(12_499))
        #expect(price.text == "12499")
        price.finish(over: 0)
        #expect(price.text == kroner.format(12_499))
        price.show(12_499)
        #expect(price.text == kroner.format(12_499))
    }
}
