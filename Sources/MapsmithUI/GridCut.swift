import MapsmithCore
import SwiftUI

/// Whether the pages meet on the map's grid lines, and what that costs on this map.
struct GridCutToggle: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // The words are under the switch, as with Show Grid.
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Cut pages along the grid", isOn: isOn)
                .disabled(model.scaleSource?.foundGrid != true)
                .accessibilityHint(explanation)
                .accessibilityIdentifier("cutAlongGrid")
            Text(explanation)
                .font(.caption).foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    /// Off where no grid was found, whatever is remembered for the maps that have one.
    private var isOn: Binding<Bool> {
        Binding(get: { model.cutsAlongGrid }, set: { model.edges.cutsAlongGrid = $0 })
    }

    /// What the switch costs on this map, or why it has no effect or can't be used; otherwise what it does.
    private var explanation: String {
        guard let source = model.scaleSource else { return "Works once a map is open." }
        guard source.foundGrid else { return "Mapsmith found no grid on this map, so the pages can't follow it." }
        return model.cut?.fallBackReason ?? model.cut?.gridCost?.switchHint
            ?? "Keeps every square whole where pages meet."
    }
}

/// Above the line under the map: why the pages don't follow the grid, or how many pages that costs. Most maps have
/// neither, and then it takes no room.
struct GridCutHint: View {
    let cut: MapCut
    let settingsAreBeside: Bool

    var body: some View {
        if let words {
            Text(words)
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityIdentifier("gridCutHint")
                .onChange(of: words, initial: true) { AccessibilityNotification.Announcement(words).post() }
        }
    }

    private var words: String? {
        cut.fallBackReason ?? cut.gridCost?.mapHint(settingsAreBehindButton: !settingsAreBeside)
    }
}
