import MapsmithCore
import SwiftUI

/// A number field that keeps what is typed until typing ends, whatever SwiftUI redraws meanwhile (#115). `NumberEntry`
/// holds the text; a field bound to the number itself can lose digits that are typed quickly.
struct NumberField<Format: RegionalFormat>: View {
    let title: String
    /// The value set elsewhere; nil shows the prompt.
    let value: Format.FormatInput?
    /// Nil leaves the title as the prompt. An empty one takes its place, and on iOS a field without a label of its own
    /// then has no name for VoiceOver.
    let prompt: String?
    /// How long typing rests before the number is used; nil uses each number at once.
    let pause: Duration?
    let use: (Format.FormatInput?) -> Void
    @State private var entry: NumberEntry<Format>
    @FocusState private var isFocused: Bool

    init(title: String, entry: NumberEntry<Format>, value: Format.FormatInput?, prompt: String? = nil,
         pause: Duration? = nil, use: @escaping (Format.FormatInput?) -> Void) {
        (self.title, self.value, self.prompt, self.pause, self.use) = (title, value, prompt, pause, use)
        _entry = State(initialValue: entry)
    }

    var body: some View {
        TextField(title, text: $entry.text, prompt: prompt.map { Text($0) })
            .focused($isFocused)
            .onSubmit { finish() }
            .onChange(of: isFocused) { if !isFocused { finish() } }
            .onChange(of: value) { entry.show(value) }
            .task(id: entry.text) {
                if let pause { try? await Task.sleep(for: pause) }
                if !Task.isCancelled { useTyped() }
            }
    }

    private func useTyped() {
        if case .use(let number) = entry.takeTyped() { use(number) }
    }

    private func finish() {
        useTyped()
        entry.finish(over: value)
    }
}

extension NumberField {
    /// A field for a number that can't be missing: emptying the field leaves the number as it was, and so does one it
    /// doesn't accept.
    init(title: String, value: Binding<Format.FormatInput>, format: Format,
         accepts: @escaping (Format.FormatInput) -> Bool = { _ in true }) {
        let entry = NumberEntry(value.wrappedValue, format: format, accepts: accepts)
        self.init(title: title, entry: entry, value: value.wrappedValue) { typed in
            if let typed { value.wrappedValue = typed }
        }
    }
}

/// A field for a number of the scale. It passes on what is typed only once typing pauses, or
/// on Return, so a value such as 150 isn't acted on at 1 and 15 along the way.
struct DeferredNumberField: View {
    let title: String
    /// The value set elsewhere; nil shows the prompt.
    let value: Double?
    let prompt: String
    let commit: (Double?) -> Void

    var body: some View {
        let entry = NumberEntry(value, format: .number.precision(.fractionLength(0...2)),
                                accepts: TilePlanner.acceptsScale)
        LabeledNumberField(title: title) {
            NumberField(title: title, entry: entry, value: value, prompt: prompt, pause: .milliseconds(600),
                        use: commit)
        }
    }
}

/// A number field with its title beside it. A Mac form shows a text field's title; an iOS form doesn't, so there the
/// title is a label of its own and the number sits on the right.
/// The number has a border: without one it looks like the facts beside it, a detected number most of all (#113).
struct LabeledNumberField<Field: View>: View {
    let title: String
    @ViewBuilder let field: () -> Field

    #if os(iOS)
    /// On an iPad the keyboard of a number pad goes away when another field is tapped, and doesn't come back (#142).
    private static var keyboard: UIKeyboardType {
        UIDevice.current.userInterfaceIdiom == .pad ? .numbersAndPunctuation : .decimalPad
    }
    #endif

    var body: some View {
        #if os(iOS)
        // Not LabeledContent: beside a map on the iPad it cuts a long title short, or lets its second line run out of
        // the row.
        HStack {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
            field()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .keyboardType(Self.keyboard)
                // That keyboard would offer words above the keys.
                .autocorrectionDisabled()
                .frame(width: 80)
                .accessibilityLabel(title)
        }
        #else
        field()
            .textFieldStyle(.roundedBorder)
        #endif
    }
}
