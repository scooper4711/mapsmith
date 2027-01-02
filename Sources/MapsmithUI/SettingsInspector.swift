import MapsmithCore
import SwiftUI

/// Print settings, map scale and the resulting page count.
struct SettingsInspector: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var edges = model.edges
        Form {
            PrinterSection()

            Section("Scale") {
                scaleDescription
                // Near the top, so a sideways iPad shows it without scrolling.
                GridCheckToggle()
                if model.loadedMap != nil {
                    LabeledContent(model.crop == nil ? "Image size" : "Cropped image size",
                                   value: pixels(model.printedPixelSize))
                }
                DeferredNumberField(title: "Pixels per square", value: model.manualPixelsPerInch,
                                    prompt: detectedScale,
                                    commit: { model.setScale($0.map(ScaleEntry.pixelsPerSquare)) })
                if model.loadedMap != nil { squareFields }
                if model.manualPixelsPerInch != nil {
                    Button("Use Detected Scale") { model.manualPixelsPerInch = nil }
                }
            }

            Section("Edges") {
                GridCutToggle()
                LabeledNumberField(title: "Skip strips under (in)") {
                    NumberField(title: "Skip strips under (in)", value: $edges.skipStripsUnder,
                                format: .number.precision(.fractionLength(0...2)),
                                accepts: TileSettings.minimumSliverRange.contains)
                }
                Text("""
                    An edge row or column holding less map than this is trimmed instead of printed. \
                    Drag the map to choose which edge loses it.
                    """)
                    .font(.caption).foregroundStyle(.secondary)
            }

            if let cut = model.cut {
                resultSection(cut)
            } else if model.needsTooManyPages {
                Section("Result") {
                    Label("More than \(TilePlanner.maximumPagesPerSide) pages across or down",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        #if os(iOS)
        // The field being typed in is scrolled to the keyboard's edge; this leaves some air below it.
        .safeAreaPadding(.bottom, 12)
        #endif
        // Here rather than on the ink row, which is empty until there is an estimate.
        .task(id: model.inkEstimateKey) { await model.estimateInk() }
    }

    @ViewBuilder private var scaleDescription: some View {
        switch model.scaleSource {
        case .detected(let ppi)?:
            Label(String(format: "Grid detected: %.1f px per square", ppi), systemImage: "checkmark.circle")
                .foregroundStyle(.green)
        case let .fallback(ppi, description, reason)?:
            Label(String(format: "Using %@: %.1f px per inch", description, ppi),
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .help(reason)
        case .unavailable(let reason)?:
            Label("No grid found — enter pixels per square below", systemImage: "xmark.octagon")
                .foregroundStyle(.red)
                .help(reason)
        case nil:
            Text("Select a map").foregroundStyle(.secondary)
        }
    }

    /// The printed part as 1-inch squares across and down; the detected count is the placeholder.
    @ViewBuilder private var squareFields: some View {
        let size = model.printedPixelSize
        let entered = model.manualPixelsPerInch.map { ScaleEntry.squares(mapSize: size, pixelsPerInch: $0) }
        let detected = model.scaleSource?.pixelsPerInch.map { ScaleEntry.squares(mapSize: size, pixelsPerInch: $0) }
        DeferredNumberField(title: "Squares across", value: entered.map { Double($0.width) },
                            prompt: count(detected?.width)) { model.setScale($0.map(ScaleEntry.squaresAcross)) }
        DeferredNumberField(title: "Squares down", value: entered.map { Double($0.height) },
                            prompt: count(detected?.height)) { model.setScale($0.map(ScaleEntry.squaresDown)) }
        // Below the fields: above them it pushed Squares across under the iPad's keyboard.
        if model.plan?.rotated == true, !model.isCropping {
            Text("The map is turned to fit the pages better. Squares across runs from top to bottom here.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func count(_ squares: CGFloat?) -> String {
        squares.map { String(format: "%.1f", $0) } ?? ""
    }

    /// The detected scale, shown as the manual field's placeholder.
    private var detectedScale: String {
        model.scaleSource?.pixelsPerInch.map { String(format: "%.1f", $0) } ?? "e.g. 300"
    }

    private func resultSection(_ cut: MapCut) -> some View {
        let plan = cut.plan
        return Section("Result") {
            LabeledContent("Pages", value: "\(plan.columns) × \(plan.rows) = \(plan.sheetCount)")
            LabeledContent("Printed size", value: plan.printedInches.inchesText)
            if let leftOff = cut.leftOff {
                Text("\(leftOff.sentence) To print all of it, set Skip strips under to 0.")
                    .font(.callout)
                    .accessibilityIdentifier("leftOff")
            }
            InkCostRow()
            if plan.rotated {
                Text("Map turned 90° to fit the pages better.").font(.caption).foregroundStyle(.secondary)
            }
            Text("Print at 100% scale. Trim each page's white border where pages meet.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func pixels(_ size: CGSize) -> String {
        "\(Int(size.width)) × \(Int(size.height)) px"
    }
}

extension CGSize {
    /// Width by height in inches, for a size given in inches.
    var inchesText: String { String(format: "%.2f × %.2f in", width, height) }
}
