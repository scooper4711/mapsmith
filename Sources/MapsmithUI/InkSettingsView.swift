import MapsmithCore
import SwiftUI

/// What each of a printer's ink cartridges costs and yields: the Ink pane of Settings on the Mac, the Ink Prices
/// sheet on the iPad.
struct InkSettingsView: View {
    let book: InkPriceBook

    @State private var printer = InkPrinterChoice.initialPrinter
    @State private var draft = InkSet(cartridges: [])
    // Room for 12 499,00 kr and 10 000 inside the border. On iOS the widths grow with the text size; the Mac's text is
    // smaller.
    #if os(iOS)
    @ScaledMetric private var priceWidth: CGFloat = 114
    @ScaledMetric private var pagesWidth: CGFloat = 72
    #else
    private let priceWidth: CGFloat = 102
    private let pagesWidth: CGFloat = 82
    #endif

    var body: some View {
        Form {
            InkPrinterChoice(printer: $printer)
            Section {
                ForEach(draft.cartridges.indices, id: \.self) { cartridgeRow($draft.cartridges[$0]) }
            } header: {
                Text("Cartridges")
            } footer: {
                Text("""
                    Enter what one cartridge costs and the number of pages it is rated for. Each cartridge has \
                    its own yield: a black cartridge, a color cartridge and an XL cartridge are rated differently, \
                    so look up every cartridge you use.

                    Find the yield on the ink maker's own web page for your printer or cartridge (look for \
                    "Specifications" or "Supplies"), or on the cartridge's box. Use the standard page yield for \
                    plain-paper documents, measured to ISO/IEC 24711 on A4 pages at 5% coverage. Don't use the \
                    photo yield (for example 4x6 prints), which counts a different, much smaller page. If the \
                    page lists several yields for a cartridge, take the one for text or document pages.

                    These settings only work out the cost estimate. They don't change what the printer prints or \
                    which ink it uses.

                    Choose which ink each cartridge supplies for a map. Some printers have two blacks, such as a \
                    dye black for photos and a pigment black for plain paper; maps use only one, so set the other \
                    to "Exclude from estimate". It then needs no price or yield.

                    If you use third-party cartridges, enter the yield the seller states, or a lower figure if it \
                    states none. They are often cheaper but rated for fewer pages.
                    """)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        #if os(macOS)
        .frame(width: 560, height: 600)
        #endif
        .onChange(of: printer, initial: true) { loadDraft() }
        .onChange(of: draft) { book.save(draft, for: printer) }
    }

    /// One line where it fits (the Mac, the iPad); two on an iPhone, where one line squeezed the name to nothing
    /// and made each row several lines tall.
    private func cartridgeRow(_ cartridge: Binding<InkCartridge>) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                // A small ideal width lets the screen alone pick the layout, so a long name wraps in its column
                // instead of sending only its own row to two lines.
                Text(cartridge.wrappedValue.name)
                    .frame(minWidth: 60, idealWidth: 60, maxWidth: .infinity, alignment: .leading)
                inkPicker(cartridge).frame(width: 140)
                priceField(cartridge)
                pagesField(cartridge)
            }
            VStack(alignment: .leading) {
                HStack {
                    Text(cartridge.wrappedValue.name)
                    Spacer()
                    inkPicker(cartridge)
                }
                // Under each other where large text leaves no room side by side.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        priceField(cartridge)
                        pagesField(cartridge)
                    }
                    VStack(alignment: .trailing) {
                        priceField(cartridge)
                        pagesField(cartridge)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private func inkPicker(_ cartridge: Binding<InkCartridge>) -> some View {
        Picker("Ink", selection: cartridge.ink) {
            ForEach(InkColor.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .help("""
            Which ink this cartridge supplies when pricing a map. Choose "Exclude from estimate" for a cartridge \
            the map doesn't use, such as a photo black. It then needs no price or yield. This only affects \
            the cost estimate, not what the printer does.
            """)
    }

    private func priceField(_ cartridge: Binding<InkCartridge>) -> some View {
        NumberField(title: "Price", value: cartridge.price, format: .currency(code: Self.currencyCode))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .frame(width: priceWidth)
            .disabled(cartridge.wrappedValue.ink == .unused)
    }

    private func pagesField(_ cartridge: Binding<InkCartridge>) -> some View {
        HStack {
            NumberField(title: "Pages", value: cartridge.ratedPages, format: .number)
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: pagesWidth)
            Text("pages").foregroundStyle(.secondary).fixedSize()
        }
    }

    private func loadDraft() {
        draft = book.savedSet(for: printer) ?? .defaults(from: PrinterSupplies.list(for: printer))
    }

    static var currencyCode: String { Locale.current.currency?.identifier ?? "USD" }
}

extension InkColor {
    var title: String {
        switch self {
        case .cyan: "Cyan"
        case .magenta: "Magenta"
        case .yellow: "Yellow"
        case .black: "Black"
        case .unused: "Exclude from estimate"
        }
    }
}
