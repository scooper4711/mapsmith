import SwiftUI

/// What every deferred number field shares.
enum DeferredNumber {
    static let pause = Duration.milliseconds(600)
    /// Decimals shown.
    static let fractionDigits = 2
    static let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...fractionDigits))

    /// Whether two values look the same in the field. Focus passing through a field writes back the number as
    /// shown, and that rounding isn't an edit: 2184 px at 85 px a square shows 25.69 squares, which taken as typed
    /// would make the scale 85.01. The price: retyping what the field shows doesn't change the value behind it
    /// (85.004 shows as 85 and stays 85.004), which at under 0.005 px a square makes no difference to a print.
    static func showSame(_ first: Double?, _ second: Double?) -> Bool {
        guard let first, let second else { return first == nil && second == nil }
        let factor = pow(10, Double(fractionDigits))
        return (first * factor).rounded() == (second * factor).rounded()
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
    @State private var draft: Double?

    init(title: String, value: Double?, prompt: String, commit: @escaping (Double?) -> Void,
         @ViewBuilder accessory: () -> Accessory) {
        (self.title, self.value, self.prompt, self.commit) = (title, value, prompt, commit)
        self.accessory = accessory()
    }

    var body: some View {
        LabeledNumberField(title: title) {
            TextField(title, value: $draft, format: DeferredNumber.format, prompt: Text(prompt))
        } accessory: {
            accessory
        }
            .onSubmit { commitDraft() }
            .onChange(of: value, initial: true) { draft = value }
            .task(id: draft) {
                guard !DeferredNumber.showSame(draft, value) else { return }
                try? await Task.sleep(for: DeferredNumber.pause)
                if !Task.isCancelled { commitDraft() }
            }
    }

    private func commitDraft() {
        if !DeferredNumber.showSame(draft, value) { commit(draft) }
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
