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
        #expect(margin.takeTyped(over: 0.25) == .use(0))
        margin.text = "0,37"
        #expect(margin.takeTyped(over: 0.25) == .use(0.37))
        margin.show(0)
        #expect(margin.text == "0,37")
        margin.text = "0,375"
        #expect(margin.takeTyped(over: 0) == .use(0.375))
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
            _ = scale.takeTyped(over: nil)
        }
        scale.show(147)
        scale.show(14)
        #expect(scale.text == "14", "14 is set elsewhere now, so it shows")
    }

    @Test("A number that comes back with a rounding error is still the typed one")
    func roundingError() {
        var squares = NumberEntry(nil, format: decimals)
        squares.text = "30"
        #expect(squares.takeTyped(over: nil) == .use(30))
        squares.text = "30,"
        squares.show(30.000_000_000_000_004)
        #expect(squares.text == "30,")
    }

    @Test("A number set elsewhere replaces the text, also while someone types")
    func setElsewhere() {
        var scale = NumberEntry(nil, format: decimals)
        scale.text = "85"
        #expect(scale.takeTyped(over: nil) == .use(85))
        scale.show(85)
        scale.show(nil)
        #expect(scale.text.isEmpty)
        #expect(scale.takeTyped(over: nil) == .none)
    }

    @Test("Focus passing through a field changes nothing, even when the field shows a rounded number")
    func untouched() {
        var squares = NumberEntry(25.694_117, format: decimals)
        #expect(squares.takeTyped(over: 25.694_117) == .none)
        squares.finish(over: 25.694_117)
        #expect(squares.text == "25,694")
        squares.text = "25,694"
        #expect(squares.takeTyped(over: 25.694_117) == .none)
    }

    @Test("An emptied field asks for no number, and shows the value again if that is refused")
    func emptied() {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = ""
        #expect(margin.takeTyped(over: 0.25) == .use(nil))
        margin.finish(over: 0.25)
        #expect(margin.text == "0,25")
    }

    @Test("Text that is no number asks for nothing and gives way to the value")
    func noNumber() {
        var margin = NumberEntry(0.25, format: decimals)
        margin.text = "abc"
        #expect(margin.takeTyped(over: 0.25) == .none)
        margin.finish(over: 0.25)
        #expect(margin.text == "0,25")
    }

    @Test("A price typed without its currency is written out with it at the end")
    func price() {
        var price = NumberEntry(Decimal(0), format: kroner)
        price.text = "12499"
        #expect(price.takeTyped(over: 0) == .use(12_499))
        #expect(price.text == "12499")
        price.finish(over: 0)
        #expect(price.text == kroner.format(12_499))
        price.show(12_499)
        #expect(price.text == kroner.format(12_499))
    }
}
