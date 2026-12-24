#if os(iOS)
import MapsmithCore
import Observation
import TablesideShared
import UIKit

/// The iPad's print settings: there is no Page Setup, so the user picks the paper and the printer's unprintable
/// border, and the printer whose ink prices to use. All three are remembered.
@MainActor @Observable
final class PrintSetup {
    private enum Key {
        static let paper = "PaperChoice"
        static let margin = "PaperMarginInches"
        static let printer = "InkPrinterName"
        static let printerURL = "InkPrinterURL"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var paper: StandardPaper { didSet { defaults.set(paper.rawValue, forKey: Key.paper) } }
    var marginInches: Double { didSet { defaults.set(marginInches, forKey: Key.margin) } }
    /// The printer chosen with the printer picker; empty until one is.
    private(set) var printerName: String
    /// The chosen printer, so the print panel starts on it.
    private(set) var printerURL: URL?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        paper = defaults.string(forKey: Key.paper).flatMap(StandardPaper.init(rawValue:))
            ?? .regionalDefault(regionCode: Locale.current.region?.identifier)
        // double(forKey:) also reads a number given as text, as a launch argument is.
        marginInches = defaults.object(forKey: Key.margin) == nil
            ? Double(StandardPaper.defaultMarginInches) : defaults.double(forKey: Key.margin)
        printerName = defaults.string(forKey: Key.printer) ?? ""
        printerURL = defaults.url(forKey: Key.printerURL)
    }

    var page: PageGeometry { PageGeometry(paper: paper, marginInches: CGFloat(marginInches)) }

    var paperName: String { paper.title }

    /// Shows the system printer picker and remembers the printer chosen.
    func choosePrinter() {
        let picker = UIPrinterPickerController(initiallySelectedPrinter: printerURL.map(UIPrinter.init(url:)))
        let remember: UIPrinterPickerController.CompletionHandler = { [weak self] picker, chosen, _ in
            guard chosen, let printer = picker.selectedPrinter else { return }
            MainActor.assumeIsolated { self?.remember(printer) }
        }
        // The iPad shows the picker as a popover, which needs a view to point at; without one it never appears.
        if UIDevice.current.userInterfaceIdiom == .pad, let anchor = PopoverAnchor.topmost() {
            picker.present(from: anchor.rect, in: anchor.view, animated: true, completionHandler: remember)
        } else {
            picker.present(animated: true, completionHandler: remember)
        }
    }

    /// Shows the print panel for a tile PDF, which prints exactly as laid out.
    func printTiles(_ data: Data, title: String) throws {
        try ActualSizePrinter(paperSize: paper.size, printerURL: printerURL).print(data, title: title)
    }

    private func remember(_ printer: UIPrinter) {
        printerName = printer.displayName
        printerURL = printer.url
        defaults.set(printerName, forKey: Key.printer)
        defaults.set(printerURL, forKey: Key.printerURL)
    }
}

/// Where the iPad's printer popover points: the middle of the view on top, which is the sheet when one is showing.
@MainActor
private enum PopoverAnchor {
    static func topmost() -> (view: UIView, rect: CGRect)? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow }
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        guard let view = top?.view else { return nil }
        return (view, CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1))
    }
}

/// The supplies of a printer, which AirPrint doesn't list; the ink settings start from the standard four inks.
enum PrinterSupplies {
    static func list(for printerName: String) -> [PrinterSupply] { [] }
}
#endif
