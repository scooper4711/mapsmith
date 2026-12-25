import MapsmithCore
import SwiftUI

/// A number field that keeps what is typed until typing ends, whatever SwiftUI redraws meanwhile (#115). `NumberEntry`
/// holds the text; a field bound to the number itself can lose digits that are typed quickly.
struct NumberField<Format: ParseableFormatStyle>: View
where Format.FormatOutput == String, Format.FormatInput: Equatable {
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

    init(title: String, value: Format.FormatInput?, format: Format, prompt: String? = nil, pause: Duration? = nil,
         use: @escaping (Format.FormatInput?) -> Void) {
        (self.title, self.value, self.prompt, self.pause, self.use) = (title, value, prompt, pause, use)
        _entry = State(initialValue: NumberEntry(value, format: format))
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
    /// A field for a number that can't be missing: emptying the field leaves the number as it was.
    init(title: String, value: Binding<Format.FormatInput>, format: Format) {
        self.init(title: title, value: value.wrappedValue, format: format) { typed in
            if let typed { value.wrappedValue = typed }
        }
    }
}

/// A number field that passes on what is typed only once typing pauses, or on Return, so a value
/// such as 150 isn't acted on at 1 and 15 along the way. An accessory, such as a button, can follow the number.
struct DeferredNumberField<Accessory: View>: View {
    let title: String
    /// The value set elsewhere; nil shows the prompt.
    let value: Double?
    let prompt: String
    let commit: (Double?) -> Void
    let accessory: Accessory

    init(title: String, value: Double?, prompt: String, commit: @escaping (Double?) -> Void,
         @ViewBuilder accessory: () -> Accessory) {
        (self.title, self.value, self.prompt, self.commit) = (title, value, prompt, commit)
        self.accessory = accessory()
    }

    var body: some View {
        LabeledNumberField(title: title) {
            NumberField(title: title, value: value, format: .number.precision(.fractionLength(0...2)), prompt: prompt,
                        pause: .milliseconds(600), use: commit)
        } accessory: {
            accessory
        }
    }
}

extension DeferredNumberField where Accessory == EmptyView {
    init(title: String, value: Double?, prompt: String, commit: @escaping (Double?) -> Void) {
        self.init(title: title, value: value, prompt: prompt, commit: commit) { EmptyView() }
    }
}

/// A number field with its title beside it, and an optional accessory after the number. A Mac form shows a text
/// field's title; an iOS form doesn't, so there the title is a label of its own and the number sits on the right.
/// The number has a border: without one it looks like the facts beside it, a detected number most of all (#113).
struct LabeledNumberField<Field: View, Accessory: View>: View {
    let title: String
    @ViewBuilder let field: () -> Field
    @ViewBuilder let accessory: () -> Accessory

    var body: some View {
        #if os(iOS)
        LabeledContent(title) {
            HStack {
                field()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.decimalPad)
                    // Narrow, so the title gets the room and isn't cut short.
                    .frame(maxWidth: 80)
                accessory()
            }
        }
        #else
        // On the number's baseline: a narrow form wraps the title to two lines and puts the number on the first.
        HStack(alignment: .firstTextBaseline) {
            field()
                .textFieldStyle(.roundedBorder)
            accessory()
        }
        #endif
    }
}

extension LabeledNumberField where Accessory == EmptyView {
    init(title: String, @ViewBuilder field: @escaping () -> Field) {
        self.init(title: title, field: field) { EmptyView() }
    }
}
