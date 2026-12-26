import Foundation

/// The text of a number field, and the number it stands for.
///
/// What is typed belongs to the field until typing ends. A SwiftUI field bound to the number itself can be redrawn
/// with an older number while keys still arrive, and then the typed digits are gone (#115).
public struct NumberEntry<Format: ParseableFormatStyle>
where Format.FormatOutput == String, Format.FormatInput: Equatable {
    public typealias Number = Format.FormatInput

    /// What typing asks for.
    public enum Edit: Equatable {
        case none
        /// The number to use from now on; nil when the field was emptied.
        case use(Number?)
    }

    /// What the field shows; typing changes it.
    public var text: String
    private let format: Format
    /// Whether the field's owner can use a number; one it can't is treated like text that is no number.
    private let accepts: (Number) -> Bool
    /// The number last passed on or set elsewhere, as the field writes it. Typing is compared with this one, not with
    /// the value last drawn, which can be older: a number typed and changed back would be missed.
    private var latest: String
    /// Numbers passed on that haven't come back as the value yet, oldest first, as the field writes them: a number
    /// may come back with a rounding error.
    private var awaited: [String] = []

    public init(_ value: Number?, format: Format, accepts: @escaping (Number) -> Bool = { _ in true }) {
        self.format = format
        self.accepts = accepts
        latest = value.map(format.format) ?? ""
        text = latest
    }

    /// The number typed since the last call, unless the field would write it the same way as the latest one. Text that
    /// is no number asks for nothing.
    public mutating func takeTyped() -> Edit {
        guard text != latest else { return .none }
        let typed = number
        guard typed != nil || isEmpty, written(typed) != latest else { return .none }
        latest = written(typed)
        awaited.append(latest)
        return .use(typed)
    }

    /// The value changed. A number that was typed here comes back this way, maybe late, and leaves the text alone; one
    /// set elsewhere replaces it.
    public mutating func show(_ value: Number?) {
        if let index = awaited.firstIndex(of: written(value)) {
            awaited.removeFirst(index + 1)
        } else {
            write(value)
        }
    }

    /// Typing ended: the text is written out as the number it stands for, or as `value` when it is none.
    public mutating func finish(over value: Number?) {
        guard isEmpty || text != latest else { return awaited = [] }
        write(number ?? value)
    }

    private var isEmpty: Bool { text.allSatisfy(\.isWhitespace) }

    private var number: Number? {
        guard !isEmpty, let parsed = try? format.parseStrategy.parse(text), accepts(parsed) else { return nil }
        return parsed
    }

    private func written(_ value: Number?) -> String { value.map(format.format) ?? "" }

    private mutating func write(_ value: Number?) {
        awaited = []
        latest = written(value)
        text = latest
    }
}
