import Foundation

/// A number format that knows the region it writes for.
public protocol RegionalFormat: ParseableFormatStyle where FormatOutput == String, FormatInput: Equatable {
    var locale: Locale { get }
    /// Whether words or signs may stand beside the number, as in "12 kr".
    static var hasUnit: Bool { get }
}

extension FloatingPointFormatStyle: RegionalFormat where Value == Double {
    public static var hasUnit: Bool { false }
}
extension IntegerFormatStyle: RegionalFormat where Value == Int {
    public static var hasUnit: Bool { false }
}
extension Decimal.FormatStyle.Currency: RegionalFormat {
    public static var hasUnit: Bool { true }
}

extension RegionalFormat {
    /// The number somebody typed; nil when it is none. A period and a comma both count as the decimal sign wherever
    /// they can't separate thousands: the format's own reader takes the other region's sign for a separator or stops
    /// there, and 85.5 became 85 without a word.
    func number(typed text: String) -> FormatInput? {
        guard isOneNumber(text), let sign = DecimalSign(in: text, locale: locale) else { return nil }
        if sign.isPresent, FormatInput.self is any BinaryInteger.Type { return nil }
        return try? parseStrategy.parse(sign.text)
    }

    /// The format's own reader stops at the first thing it doesn't know and keeps what came before: 1a2 became 1.
    private func isOneNumber(_ text: String) -> Bool {
        guard let first = text.firstIndex(where: \.isDigit), let last = text.lastIndex(where: \.isDigit)
        else { return false }
        let separators = ".,'’" + (locale.decimalSeparator ?? "") + (locale.groupingSeparator ?? "")
        let groups = text[first...last].split(omittingEmptySubsequences: false, whereSeparator: \.isWhitespace)
        let isUnbroken = groups.allSatisfy { $0.allSatisfy { $0.isDigit || separators.contains($0) } }
        // A space between digits separates thousands or nothing.
        let isGrouped = groups.dropFirst().allSatisfy { $0.prefix(while: \.isDigit).count == 3 }
        let before = text[..<first], after = text[text.index(after: last)...]
        guard isUnbroken, isGrouped, !before.contains(where: \.isNumber), !after.contains(where: \.isNumber)
        else { return false }
        return Self.hasUnit || (before.isOnly("+-.,") && after.isOnly(".,"))
    }
}

/// Finds the decimal sign in a typed number.
struct DecimalSign {
    /// What was typed, with the region's own decimal sign.
    let text: String
    private(set) var isPresent = false

    /// Nil when the periods and commas make no number.
    init?(in typed: String, locale: Locale) {
        let regional: Character = locale.decimalSeparator == "." ? "." : ","
        let signs = Self.signs(in: typed)
        guard let last = signs.last else {
            text = typed
            return
        }
        if signs.count > 1 {
            let digits = typed[typed.index(after: last)...].prefix(while: \.isNumber)
            let grouped = typed[typed.index(after: signs[0])..<digits.endIndex]
            guard typed[signs[0]] != regional, Self.isGrouped(grouped, decimal: regional) else { return nil }
            text = typed
            isPresent = typed[last] == regional
        } else if typed[last] == regional || !Self.canGroup(typed, at: last, locale: locale) {
            text = typed.replacingCharacters(in: last...last, with: String(regional))
            isPresent = true
        } else {
            text = typed
        }
    }

    /// The periods and commas that touch a digit, without those of a currency such as "kr.".
    private static func signs(in text: String) -> [String.Index] {
        text.indices.filter { index in
            guard text[index] == "." || text[index] == "," else { return false }
            let before = text[..<index].last, after = text[text.index(after: index)...].first
            return before?.isNumber == true || (after?.isNumber == true && before?.isLetter != true)
        }
    }

    /// Thousands are separated by the region's own sign, which in Norway and France is a space and so neither a period
    /// nor a comma, before exactly three digits, and after one to three that don't start with a zero.
    private static func canGroup(_ text: String, at sign: String.Index, locale: Locale) -> Bool {
        guard locale.groupingSeparator == String(text[sign]) else { return false }
        let before = text[..<sign].filter(\.isNumber)
        let after = text[text.index(after: sign)...].prefix(while: \.isNumber)
        return after.count == 3 && (1...3).contains(before.count) && before.first?.wholeNumberValue != 0
    }

    /// Whether the signs of `text`, of which there are several, separate thousands and at most end in `decimal`.
    private static func isGrouped(_ text: Substring, decimal: Character) -> Bool {
        var whole = text
        if let sign = text.lastIndex(of: decimal) {
            guard text[text.index(after: sign)...].allSatisfy(\.isNumber) else { return false }
            whole = text[..<sign]
        }
        let groups = whole.split(separator: decimal == "." ? "," : ".", omittingEmptySubsequences: false)
        return groups.allSatisfy { $0.count == 3 && $0.allSatisfy(\.isNumber) }
    }
}

private extension Character {
    /// A digit of any script; `isNumber` also counts ½ and ², which the reader skips.
    var isDigit: Bool { unicodeScalars.first?.properties.numericType == .decimal }
}

private extension Substring {
    func isOnly(_ signs: String) -> Bool { allSatisfy { $0.isWhitespace || signs.contains($0) } }
}
