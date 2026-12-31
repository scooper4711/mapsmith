import SwiftUI

/// The View menu's ways to zoom the frontmost window's map, with the keys other apps use for it.
struct ZoomCommands: Commands {
    @FocusedValue(\.documentModel) private var model

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Button("Zoom In") { model?.zoom.zoomIn() }
                .keyboardShortcut("+")
                .disabled(!canZoom || model?.zoom.isAtLimit != false)
            Button("Zoom Out") { model?.zoom.zoomOut() }
                .keyboardShortcut("-")
                .disabled(!canZoom || model?.zoom.showsWholeMap != false)
            Button("Whole Map") { model?.zoom.showWholeMap() }
                .keyboardShortcut("0")
                .disabled(!canZoom || model?.zoom.showsWholeMap != false)
            Divider()
        }
    }

    /// Only the map with its pages zooms; the crop is chosen on the whole map.
    private var canZoom: Bool { model?.plan != nil && model?.isCropping == false }
}

extension FocusedValues {
    /// The model of the frontmost document window, for the menu bar.
    @Entry var documentModel: AppModel?
}
