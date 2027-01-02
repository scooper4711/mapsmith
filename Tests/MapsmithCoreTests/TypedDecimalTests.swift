import Foundation
import Testing
@testable import MapsmithCore

@Suite("A typed decimal counts with a period and with a comma, in every region")
struct TypedDecimalTests {
    /// Norway and France group with a space, Germany with a period, Switzerland with an apostrophe; Egypt has signs of
    /// its own.
    static let regions = ["en_US", "de_DE", "nb_NO", "fr_FR", "de_CH", "ar_EG"]

    @Test("The sign can't separate thousands, so it is the decimal sign", arguments: regions,
          [("85.5", 85.5), ("1.5", 1.5), ("0.25", 0.25), ("0.125", 0.125), ("1.2345", 1.2345), (".5", 0.5),
           ("1234.567", 1234.567), ("30", 30), ("30\t", 30)])
    func decimal(region: String, typed: (text: String, number: Double)) {
        for text in [typed.text, typed.text.replacing(".", with: ",")] {
            #expect(number(text, region) == typed.number, "\(text)")
        }
    }

    @Test("A sign before exactly three digits separates thousands only where the region does it with that sign",
          arguments: [("en_US", 1.234, 1234), ("de_DE", 1234, 1.234), ("nb_NO", 1.234, 1.234), ("fr_FR", 1.234, 1.234),
                      ("de_CH", 1.234, 1.234), ("ar_EG", 1.234, 1.234)])
    func thousands(region: String, period: Double, comma: Double) {
        #expect(number("1.234", region) == period)
        #expect(number("1,234", region) == comma)
        #expect(number("1.500", region) == (period < 2 ? 1.5 : 1500))
        #expect(number("1,500", region) == (comma < 2 ? 1.5 : 1500))
    }

    @Test("Several signs are read where the region writes them so",
          arguments: ["en_US": ["1,234.50", "1,234.5"], "de_DE": ["1.234,50"], "nb_NO": ["1 234,5", "1 234.5"],
                      "fr_FR": ["1 234,5"], "de_CH": ["1'234.5", "1’234.5"]])
    func severalSigns(region: String, typed: [String]) {
        for text in typed { #expect(number(text, region) == 1234.5, "\(text)") }
    }

    @Test("Millions are separated twice", arguments: [("en_US", "1,234,567"), ("de_DE", "1.234.567")])
    func millions(region: String, text: String) {
        #expect(number(text, region) == 1_234_567)
    }

    @Test("Signs that make no number are refused, not cut off",
          arguments: ["en_US": ["1.234,50", "1.2.3", "1,234,56"], "de_DE": ["1,234.50", "1.2.3", "1..5"],
                      "nb_NO": ["1,234.50", "1 234,567.8"]])
    func refused(region: String, typed: [String]) {
        for text in typed { #expect(number(text, region) == nil, "\(text)") }
    }

    /// The iPad's keyboard for numbers has letters and signs too (#142), and so has every hardware keyboard. The
    /// format's own reader takes 1 from 1a2.
    @Test("A number with something in it or behind it is refused, not cut off", arguments: regions,
          ["12a", "a12", "1a2", "1 2", "1 23", "1-2", "12/2", "1:2", "12%", "1e3", "12-", "-", "a", "1..5", "1.5.2",
           "1½", "½", "1²"])
    func notOneNumber(region: String, text: String) {
        #expect(number(text, region) == nil)
    }

    @Test("A space separates thousands, also where the region writes another sign", arguments: regions)
    func spacedThousands(region: String) {
        for space in [" ", "\u{A0}", "\u{202F}"] { #expect(number("1\(space)234", region) == 1234) }
    }

    @Test("A price may have its currency beside it, and nothing in it")
    func priceWithAWord() {
        let format = Decimal.FormatStyle.Currency(code: "NOK").locale(Locale(identifier: "nb_NO"))
        #expect(number("12", format) == 12)
        #expect(number("12 kr", format) == 12)
        #expect(number("1a2", format) == nil)
        #expect(number("1 2", format) == nil)
        #expect(number("1½", format) == nil)
    }

    @Test("An inch and a half typed as 1.500 is refused in Germany, where it is fifteen hundred")
    func noStripOfFifteenHundredInches() {
        var strips = NumberEntry(1, format: decimals("de_DE"), accepts: TileSettings.minimumSliverRange.contains)
        strips.text = "1.500"
        #expect(strips.takeTyped() == .none)
        strips.finish(over: 1)
        #expect(strips.text == "1")
        strips.text = "1.5"
        #expect(strips.takeTyped() == .use(1.5))
        #expect(!PageGeometry.marginRange.contains(1500))
    }

    @Test("A scale with three decimals is used, or refused where it reads as thousands",
          arguments: [("nb_NO", 140.625), ("en_US", 140.625), ("de_DE", nil)] as [(String, Double?)])
    func scaleWithThreeDecimals(region: String, expected: Double?) {
        var scale = NumberEntry(nil, format: decimals(region), accepts: TilePlanner.acceptsScale)
        scale.text = "140.625"
        #expect(scale.takeTyped() == (expected.map { .use($0) } ?? .none))
    }

    @Test("What a price field writes, it reads", arguments: regions + ["da_DK"])
    func prices(region: String) {
        let format = Decimal.FormatStyle.Currency(code: "DKK").locale(Locale(identifier: region))
        let price = Decimal(string: "1234.5")!
        #expect(number(format.format(price), format) == price)
        #expect(number("85.5", format) == Decimal(string: "85.5"))
        #expect(number("85,5", format) == Decimal(string: "85.5"))
    }

    @Test("A field for whole numbers refuses a decimal", arguments: regions)
    func wholeNumbers(region: String) {
        let format = IntegerFormatStyle<Int>.number.locale(Locale(identifier: region))
        #expect(number("85.5", format) == nil)
        #expect(number("85,5", format) == nil)
        #expect(number("1200", format) == 1200)
        #expect(number(format.format(1200), format) == 1200)
    }

    @Test("The field writes the number the region's way once typing ends")
    func writtenOut() {
        var scale = NumberEntry(nil, format: decimals("nb_NO"))
        scale.text = "85.5"
        #expect(scale.takeTyped() == .use(85.5))
        #expect(scale.text == "85.5")
        scale.finish(over: nil)
        #expect(scale.text == "85,5")
    }

    private func decimals(_ region: String) -> FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(0...4)).locale(Locale(identifier: region))
    }

    private func number(_ text: String, _ region: String) -> Double? { number(text, decimals(region)) }

    /// The number the field asks for; nil when the text is none.
    private func number<Format: RegionalFormat>(_ text: String, _ format: Format) -> Format.FormatInput? {
        var entry = NumberEntry(nil, format: format)
        entry.text = text
        guard case .use(let number) = entry.takeTyped() else { return nil }
        return number
    }
}
