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
    /// The text last made from a number: text that still equals it wasn't typed.
    private var shown: String
    /// Numbers passed on that haven't come back as the value yet, oldest first, as the field writes them: a number
    /// may come back with a rounding error.
    private var awaited: [String] = []

    public init(_ value: Number?, format: Format) {
        self.format = format
        shown = value.map(format.format) ?? ""
        text = shown
    }

    /// The number typed since the last call, unless the field would show `value` the same way. Text that is no number
    /// asks for nothing.
    public mutating func takeTyped(over value: Number?) -> Edit {
        guard text != shown else { return .none }
        let typed = number
        guard typed != nil || isEmpty, written(typed) != written(value) else { return .none }
        if awaited.last != written(typed) { awaited.append(written(typed)) }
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
        guard text != shown else { return }
        write(number ?? value)
    }

    private var isEmpty: Bool { text.allSatisfy(\.isWhitespace) }

    private var number: Number? { isEmpty ? nil : try? format.parseStrategy.parse(text) }

    private func written(_ value: Number?) -> String { value.map(format.format) ?? "" }

    private mutating func write(_ value: Number?) {
        awaited = []
        shown = written(value)
        text = shown
    }
}
