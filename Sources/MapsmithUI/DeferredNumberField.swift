import SwiftUI

/// A number field that passes on what is typed only once typing pauses, or on Return, so a value
/// such as 150 isn't acted on at 1 and 15 along the way.
struct DeferredNumberField: View {
    static let pause = Duration.milliseconds(600)
    /// Decimals shown.
    static let fractionDigits = 2

    let title: String
    /// The value set elsewhere; nil shows the prompt.
    let value: Double?
    let prompt: String
    let commit: (Double?) -> Void
    @State private var draft: Double?

    var body: some View {
        LabeledNumberField(title: title) {
            TextField(title, value: $draft, format: .number.precision(.fractionLength(0...Self.fractionDigits)),
                      prompt: Text(prompt))
        }
            .onSubmit { commitDraft() }
            .onChange(of: value, initial: true) { draft = value }
            .task(id: draft) {
                guard !Self.showSame(draft, value) else { return }
                try? await Task.sleep(for: Self.pause)
                if !Task.isCancelled { commitDraft() }
            }
    }

    private func commitDraft() {
        if !Self.showSame(draft, value) { commit(draft) }
    }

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

/// A number field with its title beside it. A Mac form shows a text field's title; an iOS form doesn't, so there
/// the title is a label of its own and the number sits on the right.
struct LabeledNumberField<Field: View>: View {
    let title: String
    @ViewBuilder let field: () -> Field

    var body: some View {
        #if os(iOS)
        LabeledContent(title) {
            field()
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                // Narrow, so the title gets the room and isn't cut short.
                .frame(maxWidth: 64)
        }
        #else
        field()
        #endif
    }
}
